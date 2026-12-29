part of '../database_service.dart';

/// Each completed reorder is projected and staged atomically; the outbox
/// coalesces remote PATCHes, not the durable capture of user gestures.
final Set<Future<bool>> _planOrderLocalStages = {};

extension PlanOrderSyncExtension on DatabaseService {
  /// Navigation/pause can await local acceptance already in progress.
  Future<void> flushPlanningOrderSyncNow() async {
    await Future.wait(_planOrderLocalStages.toList());
  }

  /// Persist only the changed scalar order fields through the same local
  /// transaction as the other plan bulk edits.
  Future<void> persistPlanningTaskOrder(
    List<PlanningTask> ordered, {
    List<PlanningTask>? baselineBeforeReorder,
  }) async {
    if (!_isInitialized || !_hasAuthenticatedUserId ||
        !_isPlansTableConfigured) return;
    final owner = _userIdForWhere;
    if (!_isCurrentPlanOwner(owner)) return;
    final baseline = {
      for (final t in baselineBeforeReorder ?? const <PlanningTask>[])
        t.planRowIdForBackend: t.order,
    };
    final changes = <({PlanningTask before, PlanningTask after, Map<String, dynamic> fields})>[];
    for (final t in ordered) {
      if (!canMutateLocallyCreatedPlan(t)) continue;
      final id = t.planRowIdForBackend.trim();
      if (id.isEmpty || id.startsWith('virt-')) continue;
      if (baseline[id] == t.order) continue;
      final current = _findCachedPlanningTaskForEdit(id, planBusinessId: t.planRowId);
      if (current == null || _isOptimisticPlanDeleted(current)) {
        AppSnack.failed();
        return;
      }
      if (current.order == t.order) continue;
      changes.add((
        before: current,
        after: current.copyWith(order: t.order, isSynced: false),
        fields: {'order': t.order},
      ));
    }
    if (changes.isEmpty) return;
    final operation = _stagePlanScalarBatch(changes);
    _planOrderLocalStages.add(operation);
    try {
      if (!await operation && _isCurrentPlanOwner(owner)) {
        AppSnack.failed();
      }
    } finally {
      _planOrderLocalStages.remove(operation);
    }
  }
}
