part of '../database_service.dart';

extension PlanOutboxDrainExtension on DatabaseService {
  /// Drains queued PocketBase **plans** mutations (offline outbox). Safe to call from [SyncManager].
  Future<void> flushPendingPlanMutations() async {
    if (!_isInitialized || !_hasAuthenticatedUserId) return;
    if (!_isPlansTableConfigured) return;
    if (_planMutationOutboxFlushInFlight) return;
    if (offlineSync.authPaused) return;
    final sessionProfile = currentProfileId;
    final sessionToken = _pb.authStore.token;
    bool sameSession() =>
        _pb.authStore.isValid &&
        currentProfileId == sessionProfile &&
        _pb.authStore.token == sessionToken;
    _planMutationOutboxFlushInFlight = true;
    offlineSync.setSyncing(true);
    try {
      await ensurePocketBaseReady(verifyReachability: false);
      if (_pbHttpBackoffActive) return;
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      final snapshot = await PlanMutationOutbox.load(prefs);
      if (snapshot.isEmpty) return;

      for (final raw in snapshot) {
        final item = Map<String, dynamic>.from(raw);
        if (!sameSession() || offlineSync.authPaused || _pbHttpBackoffActive)
          break;
        if (!PlanMutationOutbox.visibleToOwner(item, sessionProfile)) continue;
        final receipt = PlanMutationOutbox.receiptForItem(item);
        _rememberPendingPlanMutation(receipt);
        // The direct creation path owns this business ID until POST finishes.
        // Never race its write-ahead outbox replay against the original POST.
        if (receipt != null &&
            item['kind'] == PlanMutationOutbox.kindPlanCreate &&
            _directPlanCreatesInFlight.contains(receipt.businessId)) {
          break; // normal in-flight work, not a failed mutation
        }
        String? replayError;
        final ok = await _flushOnePlanOutboxEntry(
          item,
          prefs,
          canContinue: sameSession,
          onFailure: (error) => replayError = error,
        );
        if (!sameSession()) break;
        if (ok) {
          final removed = await _acknowledgePlanMutation(receipt);
          if (!sameSession()) break;
          if (removed &&
              receipt != null &&
              (receipt.kind == PlanMutationOutbox.kindPlanCreate ||
                  receipt.kind == PlanMutationOutbox.kindPlanUpdate)) {
            if (!_hasPendingPlanMutationForBusinessId(receipt.businessId)) {
              clearOptimisticPlanningForPlanRow(receipt.businessId);
              _purgeOptimisticPlanRowsFromUserCache(receipt.businessId);
              final row = (item['pocketBaseId'] ?? '').toString().trim();
              if (row.isNotEmpty && !row.startsWith('optimistic-')) {
                clearOptimisticPlanningForPlanRow(row);
              }
            }
            notifyPlanningRefresh(scheduleNetworkRefresh: false);
          }
          continue;
        }
        await PlanMutationOutbox.markRetryIfCurrent(
          prefs,
          receipt,
          lastError: replayError ?? 'sync_failed',
        );
        break;
      }
      await offlineSync.refreshPendingCount();
    } finally {
      _planMutationOutboxFlushInFlight = false;
      offlineSync.setSyncing(isSyncFlushInFlight && !offlineSync.authPaused);
    }
  }

  /// Alias for [flushPendingPlanMutations].
  Future<void> flushPendingPlanCreates() => flushPendingPlanMutations();
}
