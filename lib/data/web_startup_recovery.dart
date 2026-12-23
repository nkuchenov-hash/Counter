part of 'database_service.dart';

Timer? _webStartupRecoveryTimer;

extension WebStartupRecoveryExtension on DatabaseService {
  /// Web display cache and durable mutation journal are two different things.
  /// Never let a stalled IndexedDB queue gate the authenticated shell. Until
  /// its projection is recovered, new local mutations cannot be accepted
  /// against stale history. No queue is interpreted as empty or discarded.
  Future<void> _restoreWebDisplayBeforeJournal() async {
    final owner = currentProfileId;
    final generation = _recordsSessionGeneration;
    WebRecordJournal.startupRecoveryPending = true;
    print('WEB_BOOT_STAGE stage=display_cache status=start');
    await bootstrapTimelineRecordsCacheFromPrefsAtBoot(
      criticalOnly: true,
      restorePending: false,
    );
    await restorePlansWarmSnapshotsFromDiskAtBoot();
    await restoreTimelineWarmSnapshotsFromDiskAtBoot();
    if (currentProfileId != owner || generation != _recordsSessionGeneration) {
      return;
    }
    _settingsController.add(_settings);
    _categoryController.add(List.from(_rules));
    _tasksController.add(List.from(_tasksCache));
    _isInitialized = true;
    _registerAppLifecycleObserverOnce();
    print('WEB_BOOT_STAGE stage=display_cache status=ready');
    StartupLog.scheduleAfterFirstFrame(
      'webJournalRecovery',
      () => _recoverWebStartupJournal(owner, generation),
    );
  }

  Future<void> _recoverWebStartupJournal(
    String? owner,
    int generation,
  ) async {
    bool sameOwner() => owner != null &&
        currentProfileId == owner &&
        generation == _recordsSessionGeneration &&
        _pocketBase?.authStore.isValid == true;
    if (!sameOwner()) return;
    _webStartupRecoveryTimer?.cancel();
    _webStartupRecoveryTimer = null;
    final warning = Timer(const Duration(milliseconds: 800), () {
      if (!sameOwner() || !WebRecordJournal.startupRecoveryPending) return;
      offlineSync.markPlanJournalUnavailable();
      offlineSync.markRecordJournalUnavailable();
      print('WEB_BOOT_STAGE stage=journal status=waiting');
    });
    try {
      // A failure is not an empty journal. Both paths keep original local
      // payloads, and only the current owner can receive their projection.
      await Future.wait<void>([
        restorePendingPlanDeletionsAtBoot(reportJournalFailure: true),
        bootstrapTimelineRecordsCacheFromPrefsAtBoot(
          criticalOnly: true,
          reportJournalFailure: true,
        ),
      ]);
      if (!sameOwner()) return;
      _notifyTimelineAfterRecordCacheMutation();
      notifyPlanningRefresh(scheduleNetworkRefresh: false);
      WebRecordJournal.startupRecoveryPending = false;
      print('WEB_BOOT_STAGE stage=journal status=ready');
      unawaited(_loadRulesFromNoco().catchError((Object _, StackTrace _) {}));
      unawaited(offlineSync.refreshPendingCount());
      unawaited(_runDeferredBootWorkAfterFirstShell());
    } catch (_) {
      if (!sameOwner()) return;
      offlineSync.markPlanJournalUnavailable();
      offlineSync.markRecordJournalUnavailable();
      print('WEB_BOOT_STAGE stage=journal status=retry');
      _webStartupRecoveryTimer = Timer(const Duration(seconds: 5), () {
        _webStartupRecoveryTimer = null;
        unawaited(_recoverWebStartupJournal(owner, generation));
      });
    } finally {
      warning.cancel();
    }
  }
}
