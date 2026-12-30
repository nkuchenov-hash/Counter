import 'package:counter/data/local_sync/category_mutation_outbox.dart';
import 'package:counter/data/local_sync/plan_mutation_outbox.dart';
import 'package:counter/data/local_sync/record_mutation_outbox.dart';
import 'package:counter/data/local_sync/web_record_journal.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Global offline / sync indicator state rendered by shell presentation.
///
/// **Invariant:** red sync-error banner for known pending failures or an
/// unreadable local journal or unowned plan operation. Other stale errors with
/// empty, readable queues are suppressed.
class OfflineSyncController extends ChangeNotifier {
  bool isOffline = false;
  int pendingCount = 0;
  int recordsOutboxCount = 0;
  int plansOutboxCount = 0;
  bool _planJournalUnavailable = false;
  String? _countedPlanOwner;
  String? _countedPlanLegacyOwner;
  bool _unownedPlansRetained = false;
  bool _recordJournalUnavailable = false;
  bool _unownedRecordCapturesRetained = false;
  String? _countedRecordOwner;
  bool _categoryJournalUnavailable = false;
  String? _countedCategoryOwner;
  bool get journalNeedsAttention => planJournalNeedsAttention ||
      _recordJournalUnavailable || _unownedRecordCapturesRetained ||
      _categoryJournalUnavailable;
  bool get planJournalNeedsAttention =>
      _planJournalUnavailable || _unownedPlansRetained;

  void markPlanJournalUnavailable() {
    _countRefreshGeneration++;
    if (_planJournalUnavailable) return;
    _planJournalUnavailable = true;
    notifyListeners();
  }
  void markRecordJournalUnavailable() {
    _countRefreshGeneration++;
    if (_recordJournalUnavailable) return;
    _recordJournalUnavailable = true;
    notifyListeners();
  }

  int categoriesOutboxCount = 0;
  String? Function()? categoryOwnerResolver;
  String? Function()? planOwnerResolver;
  String? Function()? recordOwnerResolver;
  String? Function()? planLegacyDraftOwnerResolver;
  int Function()? sessionGenerationResolver;
  int _countRefreshGeneration = 0;

  /// Clear only volatile account diagnostics. Never remove journal contents.
  void resetSession() {
    _countRefreshGeneration++;
    pendingCount = recordsOutboxCount = plansOutboxCount = categoriesOutboxCount = 0;
    _countedRecordOwner = _countedCategoryOwner = _countedPlanOwner = _countedPlanLegacyOwner = null;
    _planJournalUnavailable = _recordJournalUnavailable = _categoryJournalUnavailable = false;
    _unownedPlansRetained = _unownedRecordCapturesRetained = false;
    isSyncing = authPaused = isOffline = false;
    lastError = null;
    notifyListeners();
  }

  @override
  void dispose() {
    _countRefreshGeneration++;
    super.dispose();
  }
  bool isSyncing = false;
  bool authPaused = false;
  String? lastError;

  /// Red sync-error banner: failed work or a journal that cannot safely drain.
  bool get hasBlockingSyncError =>
      !authPaused &&
      (journalNeedsAttention || (pendingCount > 0 &&
      lastError != null && lastError!.isNotEmpty));

  bool get isFullySynced =>
      !isSyncing &&
      !authPaused &&
      !hasBlockingSyncError &&
      pendingCount == 0;

  bool get shouldShowBanner =>
      isSyncing || authPaused || hasBlockingSyncError || pendingCount > 0;

  /// Mirrors [OfflineSyncStatusBar] label branches for diagnostics.
  String get bannerKindLabel {
    if (isSyncing) return 'syncing';
    if (authPaused) return 'auth_paused';
    if (hasBlockingSyncError) return 'sync_error';
    if (isOffline) return 'offline_pending';
    if (pendingCount > 0) return 'online_pending';
    return 'unknown';
  }

  void setConnectivityOffline(bool offline) {
    if (isOffline == offline) return;
    isOffline = offline;
    notifyListeners();
  }

  void setSyncing(bool syncing) {
    if (isSyncing == syncing) return;
    isSyncing = syncing;
    notifyListeners();
  }

  void setAuthPaused(bool paused, {String? message}) {
    authPaused = paused;
    if (paused) isSyncing = false;
    if (message != null) lastError = message;
    if (paused && message != null) {
      _syncDiagPrint('SYNC_BANNER_ERROR: auth_paused message=$message');
    }
    notifyListeners();
  }

  void setLastError(String? error) {
    if (error == null || error.isEmpty) {
      if (lastError != null) {
        lastError = null;
        notifyListeners();
      }
      return;
    }
    lastError = error;
    _syncDiagPrint(
      'SYNC_BANNER_ERROR: $error pending=$pendingCount '
      'records=$recordsOutboxCount plans=$plansOutboxCount',
    );
    if (pendingCount == 0 && !authPaused) {
      suppressStaleErrorIfEmptyOutbox();
      return;
    }
    notifyListeners();
  }

  void clearErrors() {
    authPaused = false;
    lastError = null;
    notifyListeners();
  }

  /// Drop in-memory [lastError] when outboxes are empty — never user-facing.
  bool suppressStaleErrorIfEmptyOutbox() {
    if (authPaused || pendingCount != 0) return false;
    if (lastError == null || lastError!.isEmpty) {
      if (isOffline) {
        isOffline = false;
        notifyListeners();
      }
      return false;
    }
    final stale = lastError;
    lastError = null;
    isOffline = false;
    _syncDiagPrint(
      'SYNC_STALE_ERROR_SUPPRESSED pending=0 lastError=$stale',
    );
    notifyListeners();
    return true;
  }

  /// UI safety guard — call before reading [shouldShowBanner].
  void ensureBannerInvariant({bool syncFlushInFlight = false}) {
    suppressStaleErrorIfEmptyOutbox();
    reconcileStuckSyncingBanner(syncFlushInFlight: syncFlushInFlight);
  }

  /// Clears [isSyncing] when queues are empty and no flush is in flight.
  void reconcileStuckSyncingBanner({bool syncFlushInFlight = false}) {
    if (pendingCount == 0 &&
        recordsOutboxCount == 0 &&
        plansOutboxCount == 0 &&
        categoriesOutboxCount == 0 &&
        isSyncing &&
        !syncFlushInFlight) {
      setSyncing(false);
    }
  }

  /// When outboxes are empty and auth is valid: drop stale in-memory error/offline flags.
  void reconcileAfterDrain() {
    if (authPaused) return;
    reconcileStuckSyncingBanner();
    suppressStaleErrorIfEmptyOutbox();
  }

  /// Boot / foreground: load prefs counts, reconcile empty queues, notify UI.
  Future<void> bootstrapFromOutboxes({bool pbBackoffActive = false}) async {
    final session = sessionGenerationResolver?.call();
    final owner = recordOwnerResolver?.call();
    await refreshPendingCount(reconcile: true);
    if (session != sessionGenerationResolver?.call() || owner != recordOwnerResolver?.call()) return;
    suppressStaleErrorIfEmptyOutbox();
    _syncDiagPrint(
      'SYNC_BOOTSTRAP pending=$pendingCount records=$recordsOutboxCount '
      'plans=$plansOutboxCount lastError=${lastError ?? '-'} '
      'authPaused=$authPaused backoff=$pbBackoffActive',
    );
  }

  static String? _lastVisibleDiagSignature;
  static bool _visibleDiagLoggedThisBoot = false;

  /// Called when the banner becomes visible — uses [print] (works in release web).
  Future<void> logVisibleBannerState({
    required String bannerKind,
    String? routeTab,
    bool pbBackoffActive = false,
  }) async {
    await refreshPendingCount();
    ensureBannerInvariant();
    final sig =
        '$bannerKind|$pendingCount|${lastError ?? ''}|$authPaused|'
        '$recordsOutboxCount|$plansOutboxCount|$pbBackoffActive';
    if (_visibleDiagLoggedThisBoot && _lastVisibleDiagSignature == sig) {
      return;
    }
    _lastVisibleDiagSignature = sig;
    _visibleDiagLoggedThisBoot = true;
    _syncDiagPrint(
      'SYNC_BANNER_VISIBLE pendingCount=$pendingCount '
      'lastError=${lastError ?? '-'} authPaused=$authPaused '
      'kind=$bannerKind isOffline=$isOffline isSyncing=$isSyncing '
      'recordsOutbox=$recordsOutboxCount plansOutbox=$plansOutboxCount '
      'blockingError=$hasBlockingSyncError backoff=$pbBackoffActive '
      'controller=#$hashCode route=${routeTab ?? '-'}',
    );
  }

  static void resetVisibleDiagForNewSession() {
    _lastVisibleDiagSignature = null;
    _visibleDiagLoggedThisBoot = false;
  }

  void logTapRetry({required String phase}) {
    _syncDiagPrint(
      'SYNC_BANNER_$phase pendingCount=$pendingCount '
      'lastError=${lastError ?? '-'} authPaused=$authPaused '
      'blockingError=$hasBlockingSyncError '
      'recordsOutbox=$recordsOutboxCount plansOutbox=$plansOutboxCount',
    );
  }

  /// Call when PocketBase session is valid again (login / tap-to-retry) so flush can resume.
  void resumeAfterAuthIfNeeded() {
    if (!authPaused) return;
    authPaused = false;
    lastError = null;
    notifyListeners();
  }

  Future<void> refreshPendingCount({bool reconcile = false}) async {
    // Capture one identity before the first await. A slow journal read from a
    // previous account or superseded refresh must never publish its counts.
    final revision = ++_countRefreshGeneration;
    final session = sessionGenerationResolver?.call();
    final categoryOwner = (categoryOwnerResolver?.call() ?? '').trim();
    final planOwner = planOwnerResolver?.call();
    final legacyOwner = planLegacyDraftOwnerResolver?.call();
    final recordOwner = recordOwnerResolver?.call();
    bool current() => revision == _countRefreshGeneration &&
        session == sessionGenerationResolver?.call() &&
        categoryOwner == (categoryOwnerResolver?.call() ?? '').trim() &&
        planOwner == planOwnerResolver?.call() && legacyOwner == planLegacyDraftOwnerResolver?.call() &&
        recordOwner == recordOwnerResolver?.call();
    final hadJournalIssue = journalNeedsAttention;
    var planCount = _countedPlanOwner == planOwner && _countedPlanLegacyOwner == legacyOwner ? plansOutboxCount : 0;
    var recordCount = _countedRecordOwner == recordOwner ? recordsOutboxCount : 0;
    var categoryCount = _countedCategoryOwner == categoryOwner ? categoriesOutboxCount : 0;
    var planUnavailable = _planJournalUnavailable;
    var recordUnavailable = _recordJournalUnavailable;
    var categoryUnavailable = _categoryJournalUnavailable;
    var unownedPlans = _unownedPlansRetained;
    var unownedRecords = _unownedRecordCapturesRetained;
    try {
      final prefs = await SharedPreferences.getInstance();
      if (!current()) return;
      // Independent reads do not serialize three journals behind one another.
      // Publish a consistent owner-scoped snapshot only after each lane has
      // either a valid count or its retained, explicitly uncertain count.
      await Future.wait<void>([
        () async {
          try {
            if (kIsWeb && WebRecordJournal.planStartupRecoveryPending) throw StateError('Plan journal recovery pending');
            final all = await PlanMutationOutbox.load(prefs);
            planCount = all.where((item) => PlanMutationOutbox.visibleToOwner(item, planOwner,
                legacyDraftOwner: legacyOwner)).length;
            unownedPlans = all.any((item) => PlanMutationOutbox.ownerOf(item) == null);
            planUnavailable = false;
          } catch (_) { planUnavailable = true; }
        }(),
        () async {
          try {
            if (kIsWeb && WebRecordJournal.recordStartupRecoveryPending) throw StateError('Record journal recovery pending');
            final all = await RecordMutationOutbox.load(prefs);
            recordCount = 0;
            unownedRecords = false;
            for (final item in all) {
              final create = item['kind'] == RecordMutationOutbox.kindRecordCreate ||
                  item['kind'] == RecordMutationOutbox.kindHighlanderStart;
              final owner = RecordMutationOutbox.ownerOf(item);
              if (create && owner == null) unownedRecords = true;
              if (owner == null || recordOwnerResolver == null || owner == recordOwner) recordCount++;
            }
            recordUnavailable = false;
          } catch (_) { recordUnavailable = true; }
        }(),
        () async {
          try {
            final all = categoryOwner.isEmpty ? <Map<String, dynamic>>[] :
                await CategoryMutationOutbox.load(prefs, categoryOwner);
            categoryCount = all.length;
            categoryUnavailable = false;
          } catch (_) { categoryUnavailable = true; }
        }(),
      ]);
    } catch (_) {
      planUnavailable = recordUnavailable = categoryUnavailable = true;
    }
    if (!current()) return;
    _countedPlanOwner = planOwner;
    _countedPlanLegacyOwner = legacyOwner;
    _countedRecordOwner = recordOwner;
    _countedCategoryOwner = categoryOwner;
    plansOutboxCount = planCount;
    recordsOutboxCount = recordCount;
    categoriesOutboxCount = categoryCount;
    _planJournalUnavailable = planUnavailable;
    _recordJournalUnavailable = recordUnavailable;
    _categoryJournalUnavailable = categoryUnavailable;
    _unownedPlansRetained = unownedPlans;
    _unownedRecordCapturesRetained = unownedRecords;
    final next = recordCount + planCount + categoryCount;
    final changed = pendingCount != next || hadJournalIssue != journalNeedsAttention;
    pendingCount = next;
    if (pendingCount == 0) {
      final suppressed = suppressStaleErrorIfEmptyOutbox();
      if (!suppressed && changed) notifyListeners();
    } else {
      notifyListeners();
    }
  }

  /// Release-safe diagnostics ([debugPrint] is stripped on web release builds).
  static void _syncDiagPrint(String line) {
    // ignore: avoid_print
    print(line);
  }
}


/// Typed, memory-only diagnostic: no raw exception, user or record fields.
enum SyncDiagnosticOperation {
  serverCheck(true),
  recordsRead(true),
  plansRead(true),
  plansDayRead(true),
  recordCreate(false),
  recordCategoryResolve(false),
  recordParentResolve(false),
  recordStart(false),
  recordStop(false),
  recordUpdate(false),
  recordDelete(false),
  planCreate(false),
  planUpdate(false),
  planDelete(false);

  const SyncDiagnosticOperation(this.isRead);
  final bool isRead;
}

typedef SyncFailureReporter =
    void Function(SyncDiagnosticOperation operation, [int? httpStatus]);

/// Some existing replay helpers return synthetic HTTP-style integers. Only
/// surface a code here if the transport actually reported it for this attempt.
class SyncHttpFailureCapture {
  int? _status;
  void observe(int status) => _status = status;
  int? forOutcome(int outcome) => _status == outcome ? _status : null;
}

class SyncDiagnosticFailure {
  const SyncDiagnosticFailure(this.operation, this.at, this.httpStatus);

  final SyncDiagnosticOperation operation;
  final DateTime at;
  final int? httpStatus;
}

class SyncDiagnostics extends ChangeNotifier {
  SyncDiagnostics({DateTime Function()? clock}) : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  int _epoch = 0;
  SyncDiagnosticFailure? _latest;
  DateTime? _cooldownUntil;
  SyncDiagnosticFailure? get latest => _latest;
  Duration get remainingCooldown =>
      _cooldownUntil?.difference(_clock()) ?? Duration.zero;

  SyncFailureReporter reporter(bool Function() isStillOwner) {
    final epoch = _epoch;
    return (operation, [httpStatus]) {
      if (_epoch != epoch || !isStillOwner()) return;
      final status = httpStatus != null && httpStatus >= 100 && httpStatus <= 599
          ? httpStatus
          : null;
      _latest = SyncDiagnosticFailure(operation, _clock(), status);
      notifyListeners();
    };
  }

  void updateCooldown(DateTime? until) {
    if (_cooldownUntil == until) return;
    _cooldownUntil = until;
    notifyListeners();
  }

  void resetSession() {
    _epoch++;
    final changed = _latest != null || _cooldownUntil != null;
    _latest = null;
    _cooldownUntil = null;
    if (changed) notifyListeners();
  }
}
