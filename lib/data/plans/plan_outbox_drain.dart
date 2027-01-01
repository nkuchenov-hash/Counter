part of '../database_service.dart';

extension PlanOutboxDrainExtension on DatabaseService {
  Future<void> _drainPlanAndCategoryWrites() async {
    if (!_androidSyncDiagnostics || _recordOutboxBackoffActive || offlineSync.authPaused) return;
    await Future.wait<void>([flushPendingPlanMutations(), flushPendingCategoryMutations()]);
  }

  /// A new local write during a drain gets one follow-up pass, but retry
  /// timer calls do not spin the worker on an unchanged failed operation.
  void _requestPlanMutationDrain() {
    if (_planMutationOutboxFlushInFlight) {
      _planMutationDrainRequested = true;
      return;
    }
    unawaited(flushPendingPlanMutations());
  }

  /// Drains queued PocketBase **plans** mutations (offline outbox). Safe to call from [SyncManager].
  Future<void> flushPendingPlanMutations() async {
    if (!_isInitialized || !_hasAuthenticatedUserId ||
        (kIsWeb && WebRecordJournal.planStartupRecoveryPending)) return;
    if (!_isPlansTableConfigured) return;
    if (_planMutationOutboxFlushInFlight) return;
    if (offlineSync.authPaused) return;
    final sessionProfile = currentProfileId;
    final sessionOwner = _userIdForWhere;
    if (sessionOwner == null || !_isCurrentPlanOwner(sessionOwner)) return;
    final sessionToken = _pb.authStore.token;
    bool sameSession() =>
        _pb.authStore.isValid &&
        currentProfileId == sessionProfile &&
        _userIdForWhere == sessionOwner &&
        _pb.authStore.token == sessionToken;
    final completion = Completer<void>();
    _planMutationDrainCompletion = completion;
    _planMutationOutboxFlushInFlight = true;
    _planMutationDrainRequested = false;
    offlineSync.setSyncing(true);
    try {
      await ensurePocketBaseReady(verifyReachability: false);
      if (_recordOutboxBackoffActive) return;
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      final snapshot = await PlanMutationOutbox.load(prefs);
      if (snapshot.isEmpty) return;
      if (offlineSync.pendingCount == 0) await offlineSync.refreshPendingCount();

      await PlanMutationOutbox.replayIndependent(
        snapshot,
        owner: sessionOwner,
        legacyDraftOwner: _verifiedPlanDraftAlias,
        canContinue: () =>
            sameSession() && !offlineSync.authPaused && !_recordOutboxBackoffActive,
        replay: (item) async {
          final receipt = PlanMutationOutbox.receiptForItem(item);
          if (receipt == null) {
            offlineSync.setLastError('invalid_plan_operation');
            return false;
          }
          _rememberPendingPlanMutation(receipt);
          // Don't race the original POST; unrelated rows may still proceed.
          if (_directPlanCreatesInFlight.contains((sessionOwner, receipt.businessId))) {
            return false;
          }
          String? replayError;
          final ok = await _flushOnePlanOutboxEntry(
            item,
            prefs,
            canContinue: sameSession,
            onFailure: (error) => replayError = error,
          );
          if (!sameSession()) return false;
          if (!ok) {
            await PlanMutationOutbox.markRetryIfCurrent(
              prefs,
              receipt,
              lastError: replayError ?? 'sync_failed',
            );
            return false;
          }
          final removed = await _acknowledgePlanMutation(receipt);
          if (!sameSession() || !removed) return false;
          if (receipt.kind == PlanMutationOutbox.kindPlanCreate ||
              receipt.kind == PlanMutationOutbox.kindPlanUpdate) {
            if (!_hasPendingPlanMutationForBusinessId(receipt.businessId)) {
              clearOptimisticPlanningForPlanRow(receipt.businessId);
              _purgeOptimisticPlanRowsFromUserCache(receipt.businessId);
              final row = (item['pocketBaseId'] ?? '').toString().trim();
              if (row.isNotEmpty && !row.startsWith('optimistic-')) {
                clearOptimisticPlanningForPlanRow(row);
              }
            }
            notifyPlanningRefresh(scheduleNetworkRefresh: false);
          } else if ((receipt.kind == PlanMutationOutbox.kindPlanDelete ||
              receipt.kind == PlanMutationOutbox.kindPlanRecurrenceSkip) &&
              !_hasPendingPlanMutationForBusinessId(receipt.businessId)) {
            final original = (item['originalQueryId'] ?? receipt.businessId).toString();
            final row = (item['pocketBaseId'] ?? '').toString();
            clearOptimisticPlanningForPlanRow(original);
            clearOptimisticPlanningForPlanRow(receipt.businessId);
            clearOptimisticPlanningForPlanRow(row);
            _clearOptimisticPlanDeletion(original, receipt.businessId, row);
            if (receipt.kind == PlanMutationOutbox.kindPlanRecurrenceSkip) {
              _optimisticDeletedPlanKeys.remove('optimistic-${receipt.businessId}');
            }
            notifyPlanningRefresh(scheduleNetworkRefresh: false);
          }
          return true;
        },
      );
      await offlineSync.refreshPendingCount();
    } finally {
      _planMutationOutboxFlushInFlight = false;
      _planMutationDrainCompletion = null;
      completion.complete();
      offlineSync.setSyncing(isSyncFlushInFlight && !offlineSync.authPaused);
      if (_planMutationDrainRequested) {
        _planMutationDrainRequested = false;
        _requestPlanMutationDrain();
      }
    }
  }

  /// Alias for [flushPendingPlanMutations].
  Future<void> flushPendingPlanCreates() => flushPendingPlanMutations();
}
