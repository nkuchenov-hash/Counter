part of '../database_service.dart';

/// Internal durable create-outbox metadata; never sent as a collection field.
const _priorityCreatePayloadKey = '_explicit_priority_v1';

class _ExplicitPriorityCreateRejected implements Exception {
  const _ExplicitPriorityCreateRejected(this.cause);
  final ClientException cause;
}

extension PlanExplicitPriorityCreateExtension on DatabaseService {
  ({Map<String, dynamic> metadata,
    List<PlanningTask> before, List<PlanningTask> shifted})?
      _prepareExplicitPriorityCreate(
    PlanningTask task,
    String clientPlanId,
    Set<String> fixedTagIds,
  ) {
    final instants = _planUtcInstants(task);
    if (instants == null || instants.endUtc == null ||
        !instants.endUtc!.isAfter(instants.startUtc)) return null;
    final startWall = _profileWallFromUtc(instants.startUtc);
    final endWall = _profileWallFromUtc(instants.endUtc!);
    final day = DateTime(startWall.year, startWall.month, startWall.day);
    final endDay = DateTime(endWall.year, endWall.month, endWall.day);
    final windowEnd = _profileUtcFromWall(DateTime(
      endDay.year, endDay.month, endDay.day + 1,
    )).toUtc();
    final windowStart = _profileUtcFromWall(day).toUtc();

    final byId = <String, PlanningTask>{};
    final intervals = <ExplicitPlanInterval>[];
    final fixedPbTags = <String>{
      for (final id in fixedTagIds)
        if (DatabaseService._isLikelyPocketBaseRowId(id)) id,
    };
    for (final tag in _userTagsCatalogCache) {
      final id = tag.pbRecordId;
      if (id != null && DatabaseService._isLikelyPocketBaseRowId(id) &&
          fixedTagIds.contains(tag.tagId.toString())) {
        fixedPbTags.add(id);
      }
    }

    // One bounded visible date window, including overnight intervals. No
    // network or whole-history normalization is needed for the proposal.
    final dates = <DateTime>{
      DateTime(day.year, day.month, day.day - 1), day, endDay,
    };
    for (final date in dates) {
      for (final p in planningDayTasksSnapshot(date)) {
        if (p.planRowId == clientPlanId) continue;
        final pi = _planUtcInstants(p);
        if (pi == null) continue;
        final end = pi.endUtc ?? pi.startUtc.add(Duration(
          minutes: resolvePlanDurationMinutesFromTags(p.tags),
        ));
        if (!end.isAfter(windowStart) || !pi.startUtc.isBefore(windowEnd)) continue;
        final id = p.planRowIdForBackend;
        if (byId.containsKey(id)) continue;
        byId[id] = p;
        final fixed = isPlanFixedInTimeView(p, fixedTagIds) ||
            p.isDone || !p.isSynced || pi.endUtc == null ||
            !DatabaseService._isLikelyPocketBaseRowId(p.pocketRecordId ?? '') ||
            (p.rrule ?? '').trim().isNotEmpty ||
            (p.recurrenceInstanceDateKey ?? '').trim().isNotEmpty ||
            id.startsWith('virt-') || id.startsWith('optimistic-') ||
            pi.startUtc.isBefore(windowStart);
        intervals.add(ExplicitPlanInterval(
          id: id, startUtc: pi.startUtc, endUtc: end, fixed: fixed,
        ));
      }
    }

    final proposal = resolveExplicitPlanInsertion(
      anchor: ExplicitPlanInterval(
        id: clientPlanId, startUtc: instants.startUtc,
        endUtc: instants.endUtc!, fixed: true,
      ),
      existing: intervals, windowEndUtc: windowEnd,
    );
    if (!proposal.accepted) {
      final title = byId[proposal.conflictingPlanId]?.title;
      AppSnack.warning(
        proposal.failure == ExplicitPlanInsertionFailure.fixedConflict
          ? t(currentLocale.value, 'plan_explicit_fixed_conflict')
              .replaceFirst('%s', title ?? '')
          : t(currentLocale.value, 'plan_explicit_cascade_unavailable'),
      );
      return null;
    }
    final before = <PlanningTask>[];
    final shifted = <PlanningTask>[];
    final moves = <Map<String, dynamic>>[];
    for (final move in proposal.moves) {
      final original = byId[move.id]!;
      final previous = _planUtcInstants(original)!;
      before.add(original);
      shifted.add(_reprojectPlanningTaskWallTimes(original.copyWith(
        startUtcInstant: move.startUtc,
        endUtcInstant: move.endUtc,
        isSynced: false,
      )));
      moves.add({
        'id': original.pocketRecordId!,
        'before_start': previous.startUtc.toIso8601String(),
        'before_end': previous.endUtc!.toIso8601String(),
        'start_time': move.startUtc.toIso8601String(),
        'end_time': move.endUtc.toIso8601String(),
      });
    }
    return (
      metadata: {
        'owner': _pidForPbFilter,
        'moves': moves,
        'fixed_tag_ids': fixedPbTags.toList(),
      },
      before: before,
      shifted: shifted,
    );
  }

  /// Restore only the optimistic changes owned by this transaction.
  /// A later edit to an affected card must not be overwritten by rollback.
  void _rollbackExplicitPriorityMoves(
    List<PlanningTask> before, List<PlanningTask> shifted,
  ) {
    for (var i = 0; i < before.length; i++) {
      final old = before[i];
      final pending = shifted[i];
      final current = _findCachedPlanningTaskForEdit(
        old.planRowIdForBackend, planBusinessId: old.planRowId,
      );
      if (current == null ||
          current.startUtcInstant != pending.startUtcInstant ||
          current.endUtcInstant != pending.endUtcInstant ||
          _hasPendingPlanMutationForBusinessId(old.planRowId ?? '')) {
        continue;
      }
      clearOptimisticPlanningForPlanRow(old.planRowIdForBackend);
      _upsertPlanInUserCache(old);
    }
    notifyPlanningRefresh(scheduleNetworkRefresh: false, immediateLocal: true);
  }

  /// Shared direct/replay path. The server verifies all moves and commits
  /// the anchor + moved plans atomically; the outbox retains the entire
  /// request until read-back succeeds. No fallback to independent writes.
  Future<RecordModel> _submitExplicitPriorityCreate(
    Map<String, dynamic> body,
  ) async {
    final plan = Map<String, dynamic>.from(body);
    final raw = plan.remove(_priorityCreatePayloadKey);
    if (raw is! Map || raw['owner'] != _pidForPbFilter) {
      throw StateError('Explicit insertion owner does not match session');
    }
    late final Map<String, dynamic> result;
    try {
      result = await _pb.send<Map<String, dynamic>>(
        PbAppApiRoutes.explicitPlanInsertion,
        method: 'POST',
        body: {
          'plan': plan,
          'moves': raw['moves'],
          'fixed_tag_ids': raw['fixed_tag_ids'],
        },
      );
    } on ClientException catch (error) {
      // Only a definitive rejection from the transaction endpoint itself
      // permits rollback. A later read-back failure may follow a commit.
      if (const {400, 409, 422}.contains(error.statusCode)) {
        throw _ExplicitPriorityCreateRejected(error);
      }
      rethrow;
    }
    final id = result['id'];
    final movedIds = result['moved_ids'];
    if (result['ok'] != true || id is! String ||
        !DatabaseService._isLikelyPocketBaseRowId(id) || movedIds is! List) {
      throw StateError('Unverifiable explicit plan transaction receipt');
    }
    final catalog = await _fetchPlanAndListTagCatalog();
    for (final movedId in movedIds) {
      if (movedId is! String ||
          !DatabaseService._isLikelyPocketBaseRowId(movedId)) {
        throw StateError('Invalid moved plan ID');
      }
      try {
        final saved = await _pb.collection(PbCollections.plans)
            .getOne(movedId, expand: kPbPlanTagsExpand);
        final actual = _planningTaskFromPocketRecord(
          saved, pocketTagCatalog: catalog,
        );
        if (!_hasPendingPlanMutationForBusinessId(actual.planRowId ?? '')) {
          clearOptimisticPlanningForPlanRow(movedId);
          _upsertPlanInUserCache(actual);
          _rememberVerifiedPlanUntilListed(actual);
        }
      } on ClientException catch (error) {
        if (error.statusCode != 404) rethrow;
        // A later legitimate deletion does not invalidate a committed replay.
        clearOptimisticPlanningForPlanRow(movedId);
        _removePlanFromUserCache(movedId);
      }
    }
    return _pb.collection(PbCollections.plans).getOne(
      id, expand: kPbPlanTagsExpand,
    );
  }
}
