part of 'database_service.dart';

Timer? _webStartupRecoveryTimer;
Timer? _webPlanStartupRecoveryTimer;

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
    int generation, {
    bool recoverRecords = true,
    bool recoverPlans = true,
  }) async {
    final authOwner = _pocketBase?.authStore.record?.id;
    bool sameOwner() => owner != null &&
        authOwner != null &&
        currentProfileId == owner &&
        generation == _recordsSessionGeneration &&
        _pocketBase?.authStore.record?.id == authOwner &&
        _pocketBase?.authStore.isValid == true;
    if (!sameOwner()) return;

    Future<void> recoverLane({required bool records}) async {
      bool pending() => records
          ? WebRecordJournal.recordStartupRecoveryPending
          : WebRecordJournal.planStartupRecoveryPending;
      if (!sameOwner() || !pending()) return;
      if (records) {
        _webStartupRecoveryTimer?.cancel();
        _webStartupRecoveryTimer = null;
      } else {
        _webPlanStartupRecoveryTimer?.cancel();
        _webPlanStartupRecoveryTimer = null;
      }
      final lane = records ? 'records' : 'plans';
      void markUnavailable() {
        if (records) {
          offlineSync.markRecordJournalUnavailable();
        } else {
          offlineSync.markPlanJournalUnavailable();
        }
      }
      final warning = Timer(const Duration(milliseconds: 800), () {
        if (!sameOwner() || !pending()) return;
        markUnavailable();
        print('WEB_BOOT_STAGE stage=journal lane=$lane status=waiting');
      });
      try {
        if (records) {
          await bootstrapTimelineRecordsCacheFromPrefsAtBoot(
            criticalOnly: true,
            reportJournalFailure: true,
          );
        } else {
          await restorePendingPlanDeletionsAtBoot(reportJournalFailure: true);
        }
        if (!sameOwner()) return;
        if (records) {
          _notifyTimelineAfterRecordCacheMutation();
          WebRecordJournal.recordStartupRecoveryPending = false;
        } else {
          notifyPlanningRefresh(scheduleNetworkRefresh: false);
          WebRecordJournal.planStartupRecoveryPending = false;
        }
        print('WEB_BOOT_STAGE stage=journal lane=$lane status=ready');
      } catch (error) {
        if (!sameOwner()) return;
        markUnavailable();
        print('WEB_BOOT_STAGE stage=journal lane=$lane status=retry error=${error.runtimeType}');
        final timer = Timer(const Duration(seconds: 5), () {
          if (records) {
            _webStartupRecoveryTimer = null;
          } else {
            _webPlanStartupRecoveryTimer = null;
          }
          unawaited(_recoverWebStartupJournal(owner, generation,
            recoverRecords: records, recoverPlans: !records));
        });
        if (records) {
          _webStartupRecoveryTimer = timer;
        } else {
          _webPlanStartupRecoveryTimer = timer;
        }
        return;
      } finally {
        warning.cancel();
      }

      // Never let one queue's read/migration failure block the other queue's
      // captures. The healthy lane's writes and replay use its projected
      // original journal, not the remote-only display snapshot.
      if (WebRecordJournal.startupRecoveryPending) {
        await _foregroundDataRefreshFuture;
        if (sameOwner() && WebRecordJournal.startupRecoveryPending) {
          unawaited(refreshForegroundData());
        }
        return;
      }

      // The second successful lane alone resumes the complete boot. The
      // independent authenticated GET might still be running.
      print('WEB_BOOT_STAGE stage=journal status=ready');
      unawaited(_loadRulesFromNoco().catchError((Object _, StackTrace _) {}));
      unawaited(offlineSync.refreshPendingCount());
      await _foregroundDataRefreshFuture;
      if (sameOwner()) unawaited(_runDeferredBootWorkAfterFirstShell());
    }

    await Future.wait<void>([
      if (recoverRecords) recoverLane(records: true),
      if (recoverPlans) recoverLane(records: false),
    ]);
  }
}

extension WebStartupRecordReadExtension on DatabaseService {
  /// Local journal tests can inject an isolated, non-production auth store.
  @visibleForTesting
  PocketBase? debugSwapPocketBaseForJournalTest(PocketBase? replacement) {
    final previous = _pocketBase;
    _pocketBase = replacement;
    return previous;
  }

  /// On partial recovery, only the ready lane may start its realtime and
  /// replay. Unrecovered records may still read owned display rows.
  Future<void> _refreshWebWhileJournalRecovers(bool Function() sameOwner) async {
    if (WebRecordJournal.recordStartupRecoveryPending &&
        WebRecordJournal.planStartupRecoveryPending) {
      await _readWebRecordsDuringJournalRecovery();
      return;
    }
    if (!WebRecordJournal.recordStartupRecoveryPending) {
      await lifeOsPrioritizeForegroundSnapshot(
        connectRealtime: _startRecordsRealtimeSubscription,
        pullSnapshot: () async {
          if (sameOwner()) await _fetchRecordsIntoCache(forceNetwork: true);
        },
        drainOutbox: () async {
          if (sameOwner()) await flushPendingRecordMutations();
        },
      );
      return;
    }
    await lifeOsReadForegroundRecordsAndPlans(
      readRecords: _readWebRecordsDuringJournalRecovery,
      readPlans: () => lifeOsPrioritizeForegroundSnapshot(
        connectRealtime: _startPlansRealtimeSubscription,
        pullSnapshot: () async {
          if (!sameOwner()) return;
          await _ensureAllPlansUserCacheFresh(force: true);
          if (!sameOwner()) return;
          await _loadPlanningTasksForToday();
          if (!sameOwner()) return;
          notifyPlanningRefresh(scheduleNetworkRefresh: false);
          persistPlansWarmSnapshotsToDisk();
        },
        drainOutbox: () async {
          if (sameOwner()) await flushPendingPlanMutations();
        },
      ),
    );
  }

  /// In a journal recovery session only a GET is permitted before the normal
  /// realtime/drain path. The current owner's token has already been checked
  /// by the foreground caller. Realtime reconciliation may mutate history.
  Future<void> _readWebRecordsDuringJournalRecovery() async {
    await _fetchRecordsIntoCache(forceNetwork: true);
  }

  /// Only the display cache may be seeded while the durable overlay is
  /// unreadable. Persist the confirmed owned server rows separately for a
  /// warm reload, never as the durable queue or an authoritative empty result.
  /// Do not overwrite an existing local projection with a provisional read.
  void _publishWebReadOnlyRecords(
    List<Map<String, dynamic>> rows,
    bool Function() stillCurrent,
  ) {
    if (_cachedFlatRecords.isNotEmpty || rows.isEmpty) return;
    _cachedFlatRecords = List<Map<String, dynamic>>.from(rows);
    _markTimelineDayIndexDirty();
    _notifyTimelineAfterRecordCacheMutation();
    print('WEB_BOOT_STAGE stage=remote_records status=visible count=${rows.length}');
    final key = _scopedDataCacheKey(DatabaseService._cacheRecordsFlatKey);
    final owner = currentProfileId;
    final generation = _recordsSessionGeneration;
    // The full journal-aware pull will supersede this cache after recovery.
    // Preserve the exact captured rows rather than a mutable later projection.
    final snapshot = List<Map<String, dynamic>>.from(rows);
    unawaited(() async {
      try {
        final json = await compute(_encodeRecordsFlatForPrefs, snapshot);
        if (!stillCurrent() ||
            currentProfileId != owner ||
            generation != _recordsSessionGeneration ||
            !WebRecordJournal.recordStartupRecoveryPending) return;
        await _persistRecordsBootCache(key, json);
      } catch (_) {
        // The visible rows are independent of a best-effort display cache.
      }
    }());
  }

  Future<bool> _applyJournalOverlayForRecordRead(
    List<Map<String, dynamic>> rows,
    SharedPreferences prefs,
    bool Function() stillCurrent,
  ) async {
    if (kIsWeb && WebRecordJournal.recordStartupRecoveryPending) {
      if (stillCurrent()) _publishWebReadOnlyRecords(rows, stillCurrent);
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
