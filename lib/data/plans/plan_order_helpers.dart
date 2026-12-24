part of '../database_service.dart';

/// Planning optimistic reorder, first-drag baseline, debounced diff-only order sync.

/// Planning reorder: debounced bulk PATCH of [order] only (@DATA_MAP `plans.order`, `user_id`).
const Duration _planOrderDebounce = Duration(seconds: 2);

Timer? _planOrderDebounceTimer;
List<PlanningTask>? _pendingPlanOrderSyncList;

/// `planRowId` → server `order` before the first drag of the current reorder session (for diff-only PATCH).
Map<String, int>? _planReorderBaselineByPlanId;

extension PlanOrderSyncExtension on DatabaseService {
  void _cancelPlanOrderDebounceTimer() {
    _planOrderDebounceTimer?.cancel();
    _planOrderDebounceTimer = null;
  }

  /// Seeds baseline **once** per reorder session from the list as shown **before** the drag (server orders).
  void _ensurePlanningOrderBaseline(List<PlanningTask> tasksWithServerOrders) {
    if (_planReorderBaselineByPlanId != null) return;
    final m = <String, int>{};
    for (final t in tasksWithServerOrders) {
      if (!canMutateLocallyCreatedPlan(t)) continue;
      final id = t.planRowIdForBackend.trim();
      if (id.isEmpty) continue;
      m[id] = t.order;
    }
    _planReorderBaselineByPlanId = m;
  }

  Future<bool> _persistPlanningTaskOrdersBulkNow(
    List<PlanningTask> ordered,
  ) async {
    if (!_isInitialized || !_hasAuthenticatedUserId) return false;
    if (!_isPlansTableConfigured) return false;

    final owner = _userIdForWhere;
    final token = _pocketBase?.authStore.token;
    bool sameOwner() => _isCurrentPlanOwner(owner) && token == _pocketBase?.authStore.token;
    if (!sameOwner()) return false;
    final baseline = _planReorderBaselineByPlanId;
    final changes = <({PlanningTask before, PlanningTask after, Map<String, dynamic> fields})>[];
    for (final t in ordered) {
      final id = t.planRowIdForBackend.trim();
      if (id.isEmpty) continue;
      if (id.startsWith('virt-')) {
        _rollbackPlanningOrderBaseline(ordered);
        return false;
      }
      final current = _findCachedPlanningTaskForEdit(id, planBusinessId: t.planRowId);
      if (current == null || _isOptimisticPlanDeleted(current)) {
        _rollbackPlanningOrderBaseline(ordered);
        return false;
      }
      final old = baseline?[id];
      if (old != null && old == t.order) continue;
      changes.add((
        before: current.copyWith(order: old ?? current.order),
        after: current.copyWith(order: t.order, isSynced: false),
        fields: {'order': t.order},
      ));
    }
    if (changes.isEmpty) return true;
    final ok = await _stagePlanScalarBatch(changes);
    if (!sameOwner()) return false;
    if (!ok) {
      DatabaseService._log('PLAN_REORDER_ROLLBACK reason=batch_stage_failed');
      try {
        final msg = t(currentLocale.value, 'plan_reorder_failed');
        if (!_notify.isClosed) _notify.add(msg);
      } catch (_) {}
      return false;
    }
    _planReorderBaselineByPlanId = null;
    DatabaseService._log('PLAN_REORDER_SUCCESS count=${changes.length}');
    return true;
  }

  void _rollbackPlanningOrderBaseline(List<PlanningTask> ordered) {
    final baseline = _planReorderBaselineByPlanId;
    if (baseline == null || baseline.isEmpty) return;
    for (final t in ordered) {
      final id = t.planRowIdForBackend.trim();
      if (id.isEmpty) continue;
      final old = baseline[id];
      if (old == null) continue;
      final current = _findCachedPlanningTaskForEdit(
        id,
        planBusinessId: t.planRowId,
      );
      if (current != null && current.order != old) {
        applyOptimisticPlanningTask(current.copyWith(order: old));
      }
    }
    notifyPlanningRefresh(scheduleNetworkRefresh: false);
    _planReorderBaselineByPlanId = null;
  }

  /// After navigation away or app pause: persist pending plan order immediately (no debounce).
  Future<void> flushPlanningOrderSyncNow() async {
    _cancelPlanOrderDebounceTimer();
    final pending = _pendingPlanOrderSyncList;
    _pendingPlanOrderSyncList = null;
    DatabaseService._log(
      'PLAN_ORDER_SYNC: immediate flush (${pending?.length ?? 0} pending task(s))',
    );
    if (pending == null || pending.isEmpty) return;
    await _persistPlanningTaskOrdersBulkNow(pending);
  }

  /// Debounced bulk PATCH: [order] only (@DATA_MAP.md). One PATCH per changed row.
  ///
  /// Pass [baselineBeforeReorder] as the task list **before** the drag (first drag in a session seeds diff
  /// baseline; further drags in the same session may pass the same argument — only the first non-null
  /// baseline is stored until a successful sync clears it).
  Future<void> persistPlanningTaskOrder(
    List<PlanningTask> ordered, {
    List<PlanningTask>? baselineBeforeReorder,
  }) async {
    if (!_isInitialized || !_hasAuthenticatedUserId) return;
    if (!_isPlansTableConfigured) return;

    final durable = ordered.where(canMutateLocallyCreatedPlan).toList();
    for (final task in durable) {
      applyOptimisticPlanningTask(task);
    }
    notifyPlanningRefresh(scheduleNetworkRefresh: false, immediateLocal: true);

    if (baselineBeforeReorder != null) {
      _ensurePlanningOrderBaseline(baselineBeforeReorder);
    }
    _pendingPlanOrderSyncList = durable;
    _cancelPlanOrderDebounceTimer();
    DatabaseService._log(
      'PLAN_ORDER_SYNC: debounce arm ${ordered.length} task(s) — fire in ${_planOrderDebounce.inSeconds}s',
    );
    _planOrderDebounceTimer = Timer(_planOrderDebounce, () {
      _planOrderDebounceTimer = null;
      final pending = _pendingPlanOrderSyncList;
      if (pending == null || pending.isEmpty) return;
      _pendingPlanOrderSyncList = null;
      DatabaseService._log(
        'PLAN_ORDER_SYNC: debounce elapsed — syncing ${pending.length} task(s)',
      );
      unawaited(_persistPlanningTaskOrdersBulkNow(pending));
    });
  }
}

/// @visibleForTesting Plan reorder baseline / pending-list harness.
extension PlanOrderSyncTestBridge on DatabaseService {
  @visibleForTesting
  Map<String, int>? debugPlanReorderBaselineForTest() {
    final m = _planReorderBaselineByPlanId;
    if (m == null) return null;
    return Map<String, int>.from(m);
  }

  @visibleForTesting
  List<String>? debugPendingPlanOrderIdsForTest() {
    final pending = _pendingPlanOrderSyncList;
    if (pending == null) return null;
    return [for (final t in pending) t.planRowIdForBackend];
  }

  @visibleForTesting
  void debugResetPlanOrderSyncForTest() {
    _cancelPlanOrderDebounceTimer();
    _pendingPlanOrderSyncList = null;
    _planReorderBaselineByPlanId = null;
  }
}
