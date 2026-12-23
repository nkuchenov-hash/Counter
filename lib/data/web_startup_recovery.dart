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
    unawaited(refreshForegroundData());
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
      // A read-only foreground pull may already be running. Finish it
      // before scheduling the normal journal-aware pull.
      await _foregroundDataRefreshFuture;
      if (sameOwner()) unawaited(_runDeferredBootWorkAfterFirstShell());
    } catch (error) {
      if (!sameOwner()) return;
      offlineSync.markPlanJournalUnavailable();
      offlineSync.markRecordJournalUnavailable();
      print('WEB_BOOT_STAGE stage=journal status=retry error=${error.runtimeType}');
      _webStartupRecoveryTimer = Timer(const Duration(seconds: 5), () {
        _webStartupRecoveryTimer = null;
        unawaited(_recoverWebStartupJournal(owner, generation));
      });
    } finally {
      warning.cancel();
    }
  }
}

extension WebStartupRecordReadExtension on DatabaseService {
  /// In a journal recovery session only a GET is permitted before the normal
  /// realtime/drain path. The current owner's token has already been checked
  /// by the foreground caller. Realtime reconciliation may mutate history.
  Future<void> _readWebRecordsDuringJournalRecovery() async {
    await _fetchRecordsIntoCache(forceNetwork: true);
  }

  /// Only the display cache may be seeded while the durable overlay is
  /// unreadable. Never replace existing local projections or persist a
  /// provisional response. Never treat an empty response as a recovered queue.
  void _publishWebReadOnlyRecords(List<Map<String, dynamic>> rows) {
    if (_cachedFlatRecords.isNotEmpty || rows.isEmpty) return;
    _cachedFlatRecords = List<Map<String, dynamic>>.from(rows);
    _markTimelineDayIndexDirty();
    _notifyTimelineAfterRecordCacheMutation();
    print('WEB_BOOT_STAGE stage=remote_records status=visible count=${rows.length}');
  }

  Future<bool> _applyJournalOverlayForRecordRead(
    List<Map<String, dynamic>> rows,
    SharedPreferences prefs,
    bool Function() stillCurrent,
  ) async {
    if (kIsWeb && WebRecordJournal.startupRecoveryPending) {
      if (stillCurrent()) _publishWebReadOnlyRecords(rows);
      return false;
    }
    try {
      await _mergePendingRecordCreatesIntoRows(rows, prefs);
      return true;
    } catch (error) {
      if (!kIsWeb) rethrow;
      if (stillCurrent()) {
        // A local journal failure is not a PocketBase transport failure.
        offlineSync.markRecordJournalUnavailable();
        print('WEB_BOOT_STAGE stage=record_overlay status=retry error=${error.runtimeType}');
      }
      return false;
    }
  }

  @visibleForTesting
  Future<bool> debugApplyJournalOverlayForRecordRead(
    List<Map<String, dynamic>> rows,
    SharedPreferences prefs,
  ) => _applyJournalOverlayForRecordRead(rows, prefs, () => true);
}
