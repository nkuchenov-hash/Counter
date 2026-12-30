import 'dart:async';

import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter/foundation.dart';
import 'package:counter/data/database_service.dart';
import 'package:counter/data/local_sync/web_record_journal.dart';

/// No-response transport errors recover quickly without hammering a server.
/// Confirmed semantic conflicts and authorization failures retain their
/// longer bounded retry; they are not fixed by faster network requests.
@visibleForTesting
int lifeOsOutgoingRetryCapSeconds(String? error, {required bool authPaused}) {
  if (authPaused) return 300;
  final value = (error ?? '').toLowerCase();
  if (RegExp(r'http\s+0(?:\D|$)').hasMatch(value) ||
      value.contains('timeoutexception') || value.contains('socketexception') ||
      value.contains('connection reset') || value.contains('failed host lookup') ||
      value.contains('network is unreachable') || value.contains('deferred_existing_backoff')) return 15;
  return 300;
}

/// Only a real route transition can require an incoming catch-up. Ignore
/// order/duplicate interface notifications and the initial connectivity sample.
@visibleForTesting
String lifeOsNetworkRouteSignature(List<ConnectivityResult> results) =>
    (results.map((result) => result.name).toSet().toList()..sort()).join(',');

@visibleForTesting
bool lifeOsNetworkRouteNeedsCatchUp(String? previous, List<ConnectivityResult> results) =>
    previous != null && results.isNotEmpty &&
    results.any((result) => result != ConnectivityResult.none) &&
    previous != lifeOsNetworkRouteSignature(results);

/// Watches connectivity and continuously drains local PocketBase mutation
/// outboxes whenever a valid online session can reach the server.
///
/// The outboxes are durability only: there is no user-facing pending-sync flow
/// and no manual retry is required.
class SyncManager {
  SyncManager._();
  static final SyncManager instance = SyncManager._();

  static const Duration _pendingRetryDelay = Duration(seconds: 2);

  StreamSubscription<List<ConnectivityResult>>? _sub;
  Timer? _pendingDrainTimer;
  Timer? _offlineRecoveryTimer;
  int _offlineRecoveryAttempts = 0;
  bool _attached = false;
  String? _lastNetworkRoute;
  int _networkEventRevision = 0;
  int _subscriptionGeneration = 0;
  bool _drainInFlight = false;
  int _stalledDrainAttempts = 0;
  int _sessionEpoch = 0;
  int? _initialProbeEpoch;
  bool _isCurrent(int epoch) => _attached && epoch == _sessionEpoch;

  /// Invalidates pending timers and continuations without discarding journals
  /// or replacing the device-wide connectivity subscription on every login.
  void resetSession() {
    _sessionEpoch++;
    _networkEventRevision++;
    _lastNetworkRoute = null;
    _pendingDrainTimer?.cancel();
    _pendingDrainTimer = null;
    _offlineRecoveryTimer?.cancel();
    _offlineRecoveryTimer = null;
    _offlineRecoveryAttempts = 0;
    _stalledDrainAttempts = 0;
    _drainInFlight = false;
  }

  void attachIfNeeded() {
    if (_attached) return;
    _attached = true;
    _sessionEpoch++;
    final db = DatabaseService.instance;
    db.offlineSync.addListener(_onSyncStateChanged);
    final subscription = ++_subscriptionGeneration;
    _sub = Connectivity().onConnectivityChanged.listen((results) {
      if (subscription == _subscriptionGeneration) _onConnectivity(results);
    });
    unawaited(_probeInitialConnectivity());
  }

  Future<void> _probeInitialConnectivity() async {
    final epoch = _sessionEpoch;
    if (!_isCurrent(epoch) || _initialProbeEpoch == epoch) return;
    _initialProbeEpoch = epoch;
    final revision = _networkEventRevision;
    try {
      try {
        final results = await Connectivity().checkConnectivity();
        if (_isCurrent(epoch) && revision == _networkEventRevision) _applyConnectivity(results);
      } catch (_) {}
      if (!_isCurrent(epoch)) return;
      final db = DatabaseService.instance;
      if (kIsWeb && (!db.isInitialized || WebRecordJournal.startupRecoveryPending)) return;
      await db.offlineSync.refreshPendingCount();
      if (_isCurrent(epoch)) _onSyncStateChanged();
    } finally {
      if (_initialProbeEpoch == epoch) _initialProbeEpoch = null;
    }
  }

  /// Native boot has restored the authenticated owner's durable local state.
  /// Count pending mutations now, even when auth refresh/snapshot has no HTTP
  /// response. Never make journal visibility depend on a server round-trip.
  Future<void> localSessionReady() async {
    final epoch = _sessionEpoch;
    final db = DatabaseService.instance;
    final owner = db.currentProfileId;
    if (!_attached || !db.isInitialized || owner == null || owner.isEmpty) return;
    final authOwner = db.pocketBase.authStore.record?.id;
    if (authOwner == null || authOwner.isEmpty) return;
    if (_lastNetworkRoute == null && _initialProbeEpoch != epoch) unawaited(_probeInitialConnectivity());
    // The initial sample may have observed an empty pre-login queue and
    // suppressed a stale offline flag. Restore the actual known offline route.
    if (_lastNetworkRoute == ConnectivityResult.none.name) {
      db.offlineSync.setConnectivityOffline(true);
    }
    await db.offlineSync.bootstrapFromOutboxes(pbBackoffActive: db.pbHttpBackoffActive);
    if (_isCurrent(epoch) && db.isInitialized && db.currentProfileId == owner &&
        db.pocketBase.authStore.record?.id == authOwner) {
      _onSyncStateChanged();
    }
  }

  void _onConnectivity(List<ConnectivityResult> results) {
    if (!_attached || results.isEmpty) return;
    _networkEventRevision++;
    _applyConnectivity(results);
  }

  void _applyConnectivity(List<ConnectivityResult> results) {
    if (results.isEmpty) return;
    final catchUp = lifeOsNetworkRouteNeedsCatchUp(_lastNetworkRoute, results);
    _lastNetworkRoute = lifeOsNetworkRouteSignature(results);
    final onlyOffline = results.every((result) => result == ConnectivityResult.none);
    final sync = DatabaseService.instance.offlineSync;
    sync.setConnectivityOffline(onlyOffline);
    if (onlyOffline) {
      _pendingDrainTimer?.cancel();
      _pendingDrainTimer = null;
      _scheduleOfflineRecovery();
      return;
    }
    _offlineRecoveryTimer?.cancel();
    _offlineRecoveryTimer = null;
    _offlineRecoveryAttempts = 0;
    if (catchUp) DatabaseService.instance.scheduleIncomingSyncAfterNetworkChange();
    _schedulePendingDrain();
  }

  void _onSyncStateChanged() {
    if (!_attached) return;
    final sync = DatabaseService.instance.offlineSync;
    if (sync.pendingCount <= 0) {
      _pendingDrainTimer?.cancel();
      _pendingDrainTimer = null;
      _offlineRecoveryTimer?.cancel();
      _offlineRecoveryTimer = null;
      _offlineRecoveryAttempts = 0;
      _stalledDrainAttempts = 0;
      return;
    }
    if (sync.authPaused) {
      _offlineRecoveryTimer?.cancel();
      _offlineRecoveryTimer = null;
      // A write can be paused while reads/realtime continue to work. Verify
      // the session on the server and recover without requiring app resume.
      _schedulePendingDrain(delay: const Duration(seconds: 5));
      return;
    }
    if (sync.isOffline) {
      _pendingDrainTimer?.cancel();
      _pendingDrainTimer = null;
      _scheduleOfflineRecovery();
      return;
    }
    _offlineRecoveryTimer?.cancel();
    _offlineRecoveryTimer = null;
    _schedulePendingDrain();
  }

  /// Connectivity events only signal interface changes. A failed PocketBase
  /// write can mark the app offline while Wi-Fi remains connected forever.
  /// Probe only with durable pending work; never poll full collections.
  void _scheduleOfflineRecovery() {
    final sync = DatabaseService.instance.offlineSync;
    if (!_attached || sync.pendingCount <= 0 || !sync.isOffline ||
        sync.authPaused || (_offlineRecoveryTimer?.isActive ?? false)) {
      return;
    }
    final step = _offlineRecoveryAttempts > 3 ? 3 : _offlineRecoveryAttempts;
    final epoch = _sessionEpoch;
    _offlineRecoveryTimer = Timer(Duration(seconds: 2 * (1 << step)), () {
      if (!_isCurrent(epoch)) return;
      _offlineRecoveryTimer = null;
      unawaited(_probeOfflineRecovery());
    });
  }

  Future<void> _probeOfflineRecovery() async {
    final epoch = _sessionEpoch;
    final sync = DatabaseService.instance.offlineSync;
    if (!_attached || sync.pendingCount <= 0 || !sync.isOffline ||
        sync.authPaused) {
      return;
    }
    if (_offlineRecoveryAttempts < 3) _offlineRecoveryAttempts++;
    final revision = _networkEventRevision;
    try {
      final results = await Connectivity().checkConnectivity();
      if (!_isCurrent(epoch) || revision != _networkEventRevision) return;
      final hasNetwork = results.isNotEmpty &&
          !(results.length == 1 && results.first == ConnectivityResult.none);
      if (hasNetwork) {
        // The outbox attempt tests server reachability. If PocketBase is still
        // down, its failure re-arms this bounded recovery loop.
        sync.setConnectivityOffline(false);
        _schedulePendingDrain();
        return;
      }
    } catch (_) {}
    if (_isCurrent(epoch)) _scheduleOfflineRecovery();
  }

  /// A genuine foreground event gives durable work a fresh attempt. Never
  /// bypass the actual HTTP circuit, paused authorization, or active drain.
  void retryPendingOnForeground() {
    if (!_attached || _drainInFlight) return;
    final sync = DatabaseService.instance.offlineSync;
    if (sync.pendingCount <= 0 || sync.authPaused) return;
    if (sync.isOffline) {
      _scheduleOfflineRecovery();
      return;
    }
    _pendingDrainTimer?.cancel();
    _pendingDrainTimer = null;
    _schedulePendingDrain();
  }

  void _schedulePendingDrain({Duration delay = Duration.zero}) {
    if (!_attached || _drainInFlight || (_pendingDrainTimer?.isActive ?? false)) return;
    final epoch = _sessionEpoch;
    _pendingDrainTimer = Timer(delay, () {
      if (!_isCurrent(epoch)) return;
      _pendingDrainTimer = null;
      unawaited(_drainPendingMutations());
    });
  }

  Future<void> _drainPendingMutations() async {
    final epoch = _sessionEpoch;
    if (!_attached || _drainInFlight || (kIsWeb &&
        WebRecordJournal.recordStartupRecoveryPending &&
        WebRecordJournal.planStartupRecoveryPending)) return;
    final db = DatabaseService.instance;
    final sync = db.offlineSync;
    if (sync.pendingCount <= 0 || (sync.isOffline && !sync.authPaused)) return;
    if (kIsWeb && WebRecordJournal.startupRecoveryPending &&
        !(!WebRecordJournal.recordStartupRecoveryPending && sync.recordsOutboxCount > 0) &&
        !(!WebRecordJournal.planStartupRecoveryPending && sync.plansOutboxCount > 0) &&
        sync.categoriesOutboxCount <= 0) return;

    final countBefore = sync.pendingCount;
    _drainInFlight = true;
    try {
      if (sync.authPaused) {
        await db.retryAuthPausedOutgoingSync();
      } else {
        await db.flushPendingLocalMutations();
      }
    } catch (_) {
      // The durable outboxes keep failed mutations for the next automatic try.
    } finally {
      if (_isCurrent(epoch)) _drainInFlight = false;
    }

    if (!_isCurrent(epoch)) return;
    if (sync.pendingCount <= 0) {
      _stalledDrainAttempts = 0;
      _offlineRecoveryAttempts = 0;
      return;
    }
    if (sync.pendingCount < countBefore) _offlineRecoveryAttempts = 0;
    if (sync.isOffline && !sync.authPaused) {
      _scheduleOfflineRecovery();
      return;
    }
    final stalled = sync.authPaused || (sync.pendingCount >= countBefore &&
        (sync.lastError?.isNotEmpty ?? false));
    _stalledDrainAttempts = stalled
        ? (_stalledDrainAttempts < 8 ? _stalledDrainAttempts + 1 : 8)
        : 0;
    // Transient failures recover quickly; validation failures back off
    // automatically instead of hammering the endpoint every two seconds.
    final seconds = 2 * (1 << _stalledDrainAttempts);
    final cap = lifeOsOutgoingRetryCapSeconds(sync.lastError,authPaused:sync.authPaused);
    _schedulePendingDrain(delay: stalled
        ? Duration(seconds: seconds > cap ? cap : seconds)
        : _pendingRetryDelay);
  }

  Future<void> dispose() async {
    _attached = false;
    _subscriptionGeneration++;
    resetSession();
    DatabaseService.instance.offlineSync.removeListener(_onSyncStateChanged);
    final oldSub = _sub;
    _sub = null;
    _lastNetworkRoute = null;
    _networkEventRevision++;
    await oldSub?.cancel();
  }
}
