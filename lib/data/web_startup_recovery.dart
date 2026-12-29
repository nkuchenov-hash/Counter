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

  /// Receive authenticated records independently of durable queue recovery.
  /// Only queue replay and mutating reconciliation require recovered lanes.
  Future<void> _refreshWebWhileJournalRecovers(bool Function() sameOwner) async {
    if (WebRecordJournal.recordStartupRecoveryPending &&
        WebRecordJournal.planStartupRecoveryPending) {
      await _readWebRecordsDuringJournalRecovery(sameOwner);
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
      readRecords: () => _readWebRecordsDuringJournalRecovery(sameOwner),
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

  /// Read and subscribe concurrently, even when both local queues are
  /// unreadable. A late SSE handshake must catch up events missed before it.
  Future<void> _readWebRecordsDuringJournalRecovery(bool Function() sameOwner) async {
    var startedPull = false;
    await lifeOsPrioritizeForegroundSnapshot(
      connectRealtime: () async {
        if (_recordsRealtimeUnsubscribe != null) return;
        await _startRecordsRealtimeSubscription();
        if (startedPull && sameOwner() && _recordsRealtimeUnsubscribe != null) {
          _realtimeTransportGapDetected = true;
          _scheduleRealtimeGapCatchUp();
        }
      },
      pullSnapshot: () async {
        if (!sameOwner()) return;
        startedPull = true;
        await _fetchRecordsIntoCache(forceNetwork: true);
      },
      drainOutbox: () async {},
    );
  }

  /// Update the provisional display on every valid nonempty server snapshot,
  /// including warm reloads. Preserve identifiable local queue shadows until
  /// the original durable queue can be read. An empty provisional response
  /// still cannot erase a warm cache or masquerade as confirmed empty.
  void _publishWebReadOnlyRecords(
    List<Map<String, dynamic>> rows,
    bool Function() stillCurrent, {
    int? requestSequence,
    int? changeSequence,
    String? fetchOwner,
  }) {
    if (rows.isEmpty || !stillCurrent()) return;
    final shadows = _cachedFlatRecords.where((row) =>
        row['_highlanderPendingPost'] == true ||
        row['_localHandoffSuccessor'] != null).toList();
    _cachedFlatRecords = List<Map<String, dynamic>>.from(rows);
    if (requestSequence != null) _recordsLastAppliedFetchSequence = requestSequence;
    if (changeSequence != null && fetchOwner != null) {
      _replayRecordRealtimeOverFetchedSnapshot(changeSequence, fetchOwner);
    }
    for (final shadow in shadows) {
      final biz = (shadow['record_id'] ?? '').toString().trim();
      if (biz.isEmpty) continue;
      final index = _cachedFlatRecords.indexWhere((row) => row['record_id'] == biz);
      if (index < 0) {
        _cachedFlatRecords.add(shadow);
      } else if (shadow['_highlanderPendingPost'] == true ||
          CategoryServiceExtension._isNocoRowSacredStopTarget(_cachedFlatRecords[index])) {
        _cachedFlatRecords[index] = shadow;
      }
    }
    _projectRecoveredDisplayHandoffs();
    _markTimelineDayIndexDirty();
    _notifyTimelineAfterRecordCacheMutation();
    print('WEB_BOOT_STAGE stage=remote_records status=visible count=${rows.length}');
    final key = _scopedDataCacheKey(DatabaseService._cacheRecordsFlatKey);
    final owner = currentProfileId;
    final generation = _recordsSessionGeneration;
    // Persist the displayed projection (including any preserved local
    // pending shadows), never as mutation queue authority.
    final snapshot = List<Map<String, dynamic>>.from(_cachedFlatRecords);
    final displaySequence = _recordsChangeSequence;
    unawaited(() async {
      try {
        final json = await compute(_encodeRecordsFlatForPrefs, snapshot);
        if (!stillCurrent() ||
            currentProfileId != owner ||
            generation != _recordsSessionGeneration ||
            displaySequence != _recordsChangeSequence ||
            !WebRecordJournal.recordStartupRecoveryPending) return;
        await _persistRecordsBootCache(key, json);
      } catch (_) {}
    }());
  }

  /// While waiting for the authoritative predecessor's SSE update, a newly
  /// received successor must not leave the prior displayed active timer
  /// running. Use adjacent interval projection only in this provisional copy;
  /// no synthetic server writes, no history repair.
  void _projectRecoveredDisplayHandoffs() {
    final boundaries = primaryStopBoundaries(_cachedFlatRecords,
      isPrimary: (row) => !_rowHasNonEmptyParent(row['parent_id']));
    for (var i = 0; i < _cachedFlatRecords.length; i++) {
      final row = _cachedFlatRecords[i];
      if (_rowHasNonEmptyParent(row['parent_id']) ||
          !CategoryServiceExtension._isNocoRowSacredStopTarget(row)) continue;
      final biz = (row['record_id'] ?? '').toString().trim();
      final end = boundaries[biz.isEmpty ? (row['id'] ?? '').toString() : biz];
      if (end == null) continue;
      _cachedFlatRecords[i] = {...row, 'status': 'stopped',
        'end_time': end.toUtc().toIso8601String()};
    }
  }

  /// A slow cache read may still paint before server data arrives. Never
  /// replace a newer REST/SSE result, an owner switch, or an optimistic row.
  Future<String?> _readWarmRecordsSnapshot(
      String key, String owner, SharedPreferences prefs, {
      Future<String?>? sourceForTest,
  }) async {
    final generation = _recordsSessionGeneration;
    final fetchSequence = _recordsLastAppliedFetchSequence;
    final changeSequence = _recordsChangeSequence;
    final read = sourceForTest ?? WebRecordJournal.readRecordsSnapshot(key);
    bool waiting = true;
    unawaited(read.then((raw) {
      if (waiting || raw == null || _cachedFlatRecords.isNotEmpty ||
          currentProfileId != owner || generation != _recordsSessionGeneration ||
          fetchSequence != _recordsLastAppliedFetchSequence ||
          changeSequence != _recordsChangeSequence) return;
      try {
        final decoded = jsonDecode(raw);
        if (decoded is! List) return;
        _cachedFlatRecords = [
          for (final e in decoded) if (e is Map) Map<String, dynamic>.from(e),
        ];
        _markTimelineDayIndexDirty();
        _notifyTimelineAfterRecordCacheMutation();
      } catch (_) {}
    }, onError: (Object _, StackTrace __) {}));
    try {
      return await read.timeout(const Duration(milliseconds: 180),
        onTimeout: () => prefs.getString(key));
    } finally { waiting = false; }
  }

  @visibleForTesting
  Future<String?> debugReadWarmRecordsSnapshotForJournalTest(
      String key, String owner, SharedPreferences prefs, Future<String?> source) =>
      _readWarmRecordsSnapshot(key, owner, prefs, sourceForTest: source);

  Future<bool> _applyJournalOverlayForRecordRead(
    List<Map<String, dynamic>> rows,
    SharedPreferences prefs,
    bool Function() stillCurrent, {
    int? requestSequence,
    int? changeSequence,
    String? fetchOwner,
    Future<void> Function()? mergeForTest,
  }) async {
    if (kIsWeb && WebRecordJournal.recordStartupRecoveryPending) {
      if (stillCurrent()) _publishWebReadOnlyRecords(rows, stillCurrent,
        requestSequence: requestSequence, changeSequence: changeSequence,
        fetchOwner: fetchOwner);
      return false;
    }
    final verifiedServerRows = kIsWeb ? List<Map<String,dynamic>>.of(rows) : rows;
    try {
      if (mergeForTest != null) { await mergeForTest(); } else { await _mergePendingRecordCreatesIntoRows(rows, prefs); }
      return true;
    } catch (error) {
      if (!kIsWeb) rethrow;
      if (stillCurrent()) {
        // A local journal failure is not a PocketBase transport failure.
        WebRecordJournal.recordStartupRecoveryPending = true;
        offlineSync.markRecordJournalUnavailable();
        // A journal can fail after boot too. Continue showing authenticated
        // server rows with the existing pending shadows, then recover the
        // original queue; do not overwrite or interpret it as empty.
        _publishWebReadOnlyRecords(verifiedServerRows, stillCurrent,
          requestSequence: requestSequence, changeSequence: changeSequence, fetchOwner: fetchOwner);
        final owner = currentProfileId;
        final generation = _recordsSessionGeneration;
        _webStartupRecoveryTimer ??= Timer(const Duration(seconds: 5), () {
          _webStartupRecoveryTimer = null;
          unawaited(_recoverWebStartupJournal(owner, generation,
            recoverRecords: true, recoverPlans: false));
        });
        print('WEB_BOOT_STAGE stage=record_overlay status=retry error=${error.runtimeType}');
      }
      return false;
    }
  }

  @visibleForTesting
  Future<bool> debugApplyJournalOverlayForRecordRead(
    List<Map<String, dynamic>> rows,
    SharedPreferences prefs, {Future<void> Function()? mergeForTest}
  ) => _applyJournalOverlayForRecordRead(rows, prefs, () => true, mergeForTest: mergeForTest);
}
