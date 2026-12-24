part of 'database_service.dart';

@visibleForTesting
Future<void> lifeOsRetryAfterActiveRefresh(Future<void>? active,
    bool Function() sameOwner, Future<void> Function() retry) async {
  try { await active; } catch (_) {}
  if (sameOwner()) await retry();
}

extension DbConnectivityExtension on DatabaseService {
  Future<void> _maybeVerifyPocketBaseReachable() {
    final active = _pbHealthProbeInFlight;
    if (active != null) return active;
    late final Future<void> run;
    run = _verifyPocketBaseReachabilityBody().whenComplete(() {
      if (identical(_pbHealthProbeInFlight, run)) _pbHealthProbeInFlight = null;
    });
    _pbHealthProbeInFlight = run;
    return run;
  }

  Future<void> _verifyPocketBaseReachabilityBody() async {
    final now = DateTime.now();
    final until = _pbReadBackoffUntil;
    if (until != null && now.isBefore(until)) {
      return;
    }
    final nextHealth = _pbHealthProbeRetryAt;
    if (nextHealth != null && now.isBefore(nextHealth)) return;
    final lastProbe = _pbLastHealthProbeAt;
    if (lastProbe != null &&
        _pbLastHealthOk == true &&
        now.difference(lastProbe) < DatabaseService._kMinGapHealthWhenOk) {
      return;
    }
    final report = _captureSyncFailure();
    final generation = _recordsSessionGeneration;
    try {
      await _pb.health.check().timeout(const Duration(seconds: 3));
      if (generation != _recordsSessionGeneration) return;
      // Health is not authoritative evidence that a concurrent authenticated
      // request succeeded or that a server throttle has expired.
      _pbHealthProbeRetryAt = null;
      _pbLastHealthProbeAt = DateTime.now();
      final wasOk = _pbLastHealthOk;
      _pbLastHealthOk = true;
      if (kDebugMode && wasOk != true) {
        debugPrint('[PB] /api/health OK — $kPocketBaseUrl');
      }
    } catch (e) {
      if (generation != _recordsSessionGeneration) return;
      report(SyncDiagnosticOperation.serverCheck, e is ClientException ? e.statusCode : null);
      _registerPocketBaseUnreachable(e);
    }
  }

  void _registerPocketBaseUnreachable(Object e) {
    final until = DateTime.now().add(const Duration(seconds: DatabaseService._pbCircuitCooldownSeconds));
    // No HTTP response from an optional probe says nothing about a specific
    // authenticated operation. Pace only the next probe, not data traffic.
    _pbHealthProbeRetryAt = until;
    if (e is ClientException && e.statusCode > 0) {
      _pbNextAllowedNetworkAt = until;
      if (_isInitialized) _scheduleAppOpenSyncRetry();
    }
    if (_androidSyncDiagnostics) {
      syncDiagnostics.updateCooldown(_pbReadBackoffUntil);
    }
    _pbLastHealthProbeAt = DateTime.now();
    final wasOk = _pbLastHealthOk;
    _pbLastHealthOk = false;
    if (kDebugMode && wasOk != false) {
      debugPrint(
        '[PB] /api/health failed — circuit ${DatabaseService._pbCircuitCooldownSeconds}s: $e',
      );
    }
  }

  void _clearPocketBaseConnectivityBackoff() {
    _pbNextAllowedNetworkAt = null;
    _pbReadFailureUntil = null;
    if (_androidSyncDiagnostics) syncDiagnostics.updateCooldown(null);
  }

  bool _isPbCircuitWorthyFailure(Object e) {
    if (e is ClientException) {
      final c = e.statusCode;
      if (c == 404 || c == 408 || c == 425 || c == 429) return true;
      if (c >= 500) return true;
      if (c <= 0) return true;
      final blob = '${e.originalError} $e'.toLowerCase();
      if (blob.contains('socket') ||
          blob.contains('connection refused') ||
          blob.contains('failed host lookup') ||
          blob.contains('network is unreachable') ||
          blob.contains('timed out') ||
          blob.contains('connection reset')) {
        return true;
      }
    }
    final s = e.toString().toLowerCase();
    return e is TimeoutException ||
        s.contains('socketexception') ||
        s.contains('connection refused') ||
        s.contains('failed host lookup') ||
        s.contains('connection reset') ||
        s.contains('err_connection_refused');
  }

  void _maybeOpenPbCircuitFromListFailure(Object e, String reason) {
    if (!_isPbCircuitWorthyFailure(e)) return;
    final until = DateTime.now().add(
      const Duration(seconds: DatabaseService._pbCircuitCooldownSeconds),
    );
    final isBulkRead = const {'fetchTags', 'fetchRecords', 'fetchPlans',
      'fetchCategories', 'fetchAllCategories', 'foregroundAuthRefresh'}.contains(reason);
    if (isBulkRead &&
        (e is! ClientException || e.statusCode <= 0)) {
      _pbReadFailureUntil = until;
    } else {
      _pbNextAllowedNetworkAt = until;
    }
    if (_androidSyncDiagnostics) syncDiagnostics.updateCooldown(_pbReadBackoffUntil);
    if (_isInitialized && isBulkRead) _scheduleAppOpenSyncRetry();
    if (kDebugMode) {
      debugPrint(
        '[PB] $reason — circuit ${DatabaseService._pbCircuitCooldownSeconds}s (404/connection): $e',
      );
    }
  }

  /// Same as [_maybeVerifyPocketBaseReachable] — used from [_loadInner] (debug builds).
  Future<void> _debugPocketBaseHealth() async {
    await _maybeVerifyPocketBaseReachable();
  }

  void _scheduleAppOpenSyncRetry() {
    _appOpenSyncRetryTimer?.cancel();
    final owner = currentProfileId;
    final generation = _recordsSessionGeneration;
    final until = _pbReadBackoffUntil;
    final remaining = until?.difference(DateTime.now()) ?? Duration.zero;
    final delay = remaining.isNegative ? Duration.zero : remaining;
    _appOpenSyncRetryTimer = Timer(
      delay + const Duration(milliseconds: 250),
      () async {
        _appOpenSyncRetryTimer = null;
        bool sameOwner() => _isInitialized && owner != null && owner.isNotEmpty &&
            currentProfileId == owner && generation == _recordsSessionGeneration;
        if (!sameOwner()) return;
        // If a swallowed list failure scheduled this retry while a foreground
        // refresh was still active, wait for that refresh and actually retry.
        await lifeOsRetryAfterActiveRefresh(_foregroundDataRefreshFuture, sameOwner, refreshForegroundData);
      },
    );
  }

}
