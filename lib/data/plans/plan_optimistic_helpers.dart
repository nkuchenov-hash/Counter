part of '../database_service.dart';

/// Dated/backlog optimistic overlay state for Planning + Lists instant UI.

/// Wall **dateKey** → (**planRowIdForBackend** → task) merged on top of server list until PATCH lands.
/// Dateless backlog rows use [_kBacklogOptimisticDayKey], not a calendar day.
final Map<String, Map<String, PlanningTask>> _planningOptimisticByDateKey = {};

const String _kBacklogOptimisticDayKey = '__backlog__';

// Pending plan deletes remain hidden through background refetch/realtime.
final Set<String> _optimisticDeletedPlanKeys = <String>{};

extension PlanOptimisticOverlayExtension on DatabaseService {
  /// Non-virtual Time View moves are one locally durable scalar batch.
  Future<bool> persistMaterializedTimeViewCascade(List<PlanningTask> tasks) {
    final patches = <PlanningBulkPatch>[];
    for (final t in tasks) {
      final current = _findCachedPlanningTaskForEdit(t.planRowIdForBackend, planBusinessId: t.planRowId);
      if (current == null || t.planRowIdForBackend.startsWith('virt-') ||
          !canMutateLocallyCreatedPlan(current)) return Future.value(false);
      patches.add(PlanningBulkPatch(
        planRowId: current.planRowIdForBackend, planBusinessId: current.planRowId,
        startTimeDisplay: t.startTime, endDateTimeDisplay: t.endDateTime, clearEnd: t.endDateTime == null,
      ));
    }
    return bulkUpdatePlans(patches, suppressAppSnack: true);
  }

  bool _isOptimisticPlanDeleted(PlanningTask task) =>
      _optimisticDeletedPlanKeys.contains(task.planRowIdForBackend.trim()) ||
      _optimisticDeletedPlanKeys.contains((task.planRowId ?? '').trim()) ||
      _optimisticDeletedPlanKeys.contains((task.pocketRecordId ?? '').trim());

  // Recovery projection is journal metadata, never a PATCH field. Preserve
  // the exact visible row (including UTC and complete tag metadata), even if
  // its confirmed day snapshot was evicted before the next process start.
  Map<String, dynamic>? _planRecoveryProjection(PlanningTask? task, String businessId) {
    if (task == null || task.isSynced || _planBusinessUuidFromTask(task) != businessId ||
        (!DatabaseService._isLikelyPocketBaseRowId(task.pocketRecordId ?? '') &&
            task.pocketRecordId != 'optimistic-$businessId')) {
      return null;
    }
    return {
      ..._planningTaskToDayCacheMap(task),
      'tags': _planTagSnapshot(task.tags),
      'created': task.createdAt?.toUtc().toIso8601String(),
      'updated': task.updatedAt?.toUtc().toIso8601String(),
    };
  }

  /// Rehydrate pending creates, existing-row edits and tombstones from the owner-scoped journal,
  /// never from a display snapshot. The legacy method name is kept for callers.
  Future<void> restorePendingPlanDeletionsAtBoot({
    bool reportJournalFailure = false,
  }) async {
    final owner = _userIdForWhere;
    final generation = _recordsSessionGeneration;
    final token = _pocketBase?.authStore.token;
    if (!_isCurrentPlanOwner(owner)) {
      if (reportJournalFailure) {
        throw StateError('No matching owner during local journal restoration');
      }
      return;
    }
    // A routine authRefresh rotates the token without changing the owner.
    // This local read must survive that rotation, but not logout/account change.
    bool sameOwnerSession() => _isCurrentPlanOwner(owner) &&
        generation == _recordsSessionGeneration &&
        (kIsWeb ? _pocketBase?.authStore.isValid == true &&
                _pocketBase?.authStore.record?.id == owner
            : token == _pocketBase?.authStore.token);
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      final queue = await PlanMutationOutbox.load(prefs);
      if (!sameOwnerSession()) {
        if (reportJournalFailure) {
          throw StateError('Session changed during local journal restoration');
        }
        return;
      }
      final creates = <String, Map<String, dynamic>>{};
      final updates = <String, PlanningTask>{};
      for (final item in queue) {
        if (!PlanMutationOutbox.visibleToOwner(item, owner,
            legacyDraftOwner: _verifiedPlanDraftAlias)) {
          continue;
        }
        final receipt = PlanMutationOutbox.receiptForItem(item);
        if (receipt == null) continue;
        _rememberPendingPlanMutation(receipt);
        final payload = item['payload'];
        if (receipt.kind == PlanMutationOutbox.kindPlanCreate) {
          if (payload is Map && payload['plan_id'] == receipt.businessId) {
            creates[receipt.businessId] = Map<String, dynamic>.from(payload);
          }
          continue;
        }
        if (receipt.kind == PlanMutationOutbox.kindPlanUpdate) {
          final before = creates[receipt.businessId];
          if (before != null && payload is Map) {
            final patch = Map<String, dynamic>.from(payload)
              ..remove('plan_id')..remove('user_id');
            final merged = mergePlanMutationPayloads(before, patch);
            if (patch.containsKey(PlanMutationOutbox.payloadTagsSnapshotKey) &&
                !patch.containsKey(PlanMutationOutbox.payloadTagsLinkKey)) {
              merged.remove(PlanMutationOutbox.payloadTagsLinkKey);
            }
            creates[receipt.businessId] = merged;
          } else {
            // Old journals contain only changed fields; without an exact
            // confirmed base we must not manufacture a partial plan.
            updates.remove(receipt.businessId);
            final raw = item[PlanMutationOutbox.recoveryProjectionKey];
            if (raw is Map &&
                raw['plan_row_id'] == receipt.businessId &&
                ((raw['pocketRecordId'] == item['pocketBaseId'] &&
                    DatabaseService._isLikelyPocketBaseRowId(
                      (raw['pocketRecordId'] ?? '').toString())) ||
                 (raw['pocketRecordId'] == 'optimistic-${receipt.businessId}' &&
                    item['originalQueryId'] == raw['pocketRecordId']))) {
              try {
                final map = Map<String, dynamic>.from(raw);
                final restored = _planningTaskFromOfflineDayMap(map).copyWith(
                  tags: _planTagsFromSnapshot(map['tags']),
                  createdAt: DateTime.tryParse((map['created'] ?? '').toString()),
                  updatedAt: DateTime.tryParse((map['updated'] ?? '').toString()),
                  isSynced: false,
                );
                updates[receipt.businessId] = restored;
              } catch (_) {
                // A corrupt optional projection cannot discard the mutation.
              }
            }
          }
          continue;
        }
        if (receipt.kind != PlanMutationOutbox.kindPlanDelete &&
            receipt.kind != PlanMutationOutbox.kindPlanRecurrenceSkip) continue;
        creates.remove(receipt.businessId);
        updates.remove(receipt.businessId);
        // Permanent validation failure restores the row for correction.
        if (item['lastError'] == 'HTTP 400' || item['lastError'] == 'HTTP 422') continue;
        _optimisticDeletedPlanKeys.add(receipt.businessId);
        for (final field in ['originalQueryId', 'pocketBaseId']) {
          final id = (item[field] ?? '').toString().trim();
          if (id.isNotEmpty) _optimisticDeletedPlanKeys.add(id);
        }
      }
      // A retry of Web journal recovery may run after a local action. Do
      // not replace an already-painted newer edit with the disk snapshot.
      final live = <String>{
        for (final day in _planningOptimisticByDateKey.values)
          for (final task in day.values)
            if (_planBusinessUuidFromTask(task) case final String id) id,
      };
      for (final entry in updates.entries) {
        if (live.contains(entry.key) || _optimisticDeletedPlanKeys.contains(entry.key) ||
            _isOptimisticPlanDeleted(entry.value)) continue;
        applyOptimisticPlanningTask(entry.value);
      }
      for (final entry in creates.entries) {
        if (live.contains(entry.key) || _optimisticDeletedPlanKeys.contains(entry.key)) continue;
        final fields = Map<String, dynamic>.from(entry.value);
        final tags = fields.remove(PlanMutationOutbox.payloadTagsSnapshotKey);
        final manualTagIds = fields.remove(PlanMutationOutbox.payloadTagsLinkKey);
        if (manualTagIds is List) fields[kPbPlanTagsExpand] = manualTagIds;
        final task = _planningTaskFromPocketRecord(RecordModel.fromJson({
          ...fields, 'id': 'optimistic-${entry.key}',
        }), pocketTagCatalog: cachedUserTagsCatalog);
        applyOptimisticPlanningTask(task.copyWith(
          isSynced: false,
          tags: manualTagIds is! List && tags is List ? _planTagsFromSnapshot(tags) : null,
        ));
      }
    } catch (_) {
      if (sameOwnerSession()) {
        offlineSync.markPlanJournalUnavailable();
      }
      if (reportJournalFailure) rethrow;
    }
  }

  bool _beginOptimisticPlanBulkDeletion(Iterable<String> ids) {
    var applied = false;
    for (final raw in ids) {
      final id = raw.trim();
      if (id.isEmpty || id.startsWith('virt-')) {
        continue;
      }
      _optimisticDeletedPlanKeys.add(id);
      final biz = _outboxBusinessPlanId(id);
      if (biz.isNotEmpty) _optimisticDeletedPlanKeys.add(biz);
      final pb = _tryResolvePlanPbIdFromCacheOnly(id);
      if (pb != null && pb.isNotEmpty) _optimisticDeletedPlanKeys.add(pb);
      applied = true;
    }
    if (applied) {
      notifyPlanningRefresh(scheduleNetworkRefresh: false);
    }
    return applied;
  }

  void _rollbackOptimisticPlanBulkDeletion(Iterable<String> ids) {
    for (final raw in ids) {
      final id = raw.trim();
      if (id.isEmpty || id.startsWith('virt-')) continue;
      final biz = _outboxBusinessPlanId(id);
      final pb = _tryResolvePlanPbIdFromCacheOnly(id);
      _clearOptimisticPlanDeletion(id, biz, pb ?? '');
    }
    notifyPlanningRefresh(scheduleNetworkRefresh: false);
    AppSnack.failed();
  }

  void _clearOptimisticPlanDeletion(
    String originalInput, String businessId, String pocketBaseId,
  ) {
    _optimisticDeletedPlanKeys.removeAll(
      <String>{originalInput.trim(), businessId.trim(), pocketBaseId.trim()},
    );
  }
  String _planOptimisticDayKeyFor(PlanningTask task) {
    var dk = task.dateKey.trim();
    if (dk.length >= 10) return dk.substring(0, 10);
    if (task.startTime != null) {
      final st = task.startTime!;
      return '${st.year}-${_two(st.month)}-${_two(st.day)}';
    }
    return _kBacklogOptimisticDayKey;
  }

  void _rekeyPlanningOptimisticByProfileTimezone() {
    final merged = <String, PlanningTask>{};
    for (final dayMap in _planningOptimisticByDateKey.values) {
      merged.addAll(dayMap);
    }
    _planningOptimisticByDateKey.clear();
    for (final t in merged.values) {
      final projected = _reprojectPlanningTaskWallTimes(t);
      final dk = _planOptimisticDayKeyFor(projected);
      _planningOptimisticByDateKey.putIfAbsent(
        dk,
        () => {},
      )[projected.planRowIdForBackend] = projected;
    }
    for (final m in _planningOptimisticByDateKey.values) {
      for (final k in m.keys.toList()) {
        final v = m[k];
        if (v != null) {
          m[k] = _reprojectPlanningTaskWallTimes(v);
        }
      }
    }
  }

  /// Apply client-side plan row for instant list updates; cleared when server PATCH succeeds.
  void applyOptimisticPlanningTask(PlanningTask task) {
    final pid = task.planRowIdForBackend.trim();
    if (pid.isEmpty || pid == '0') return;
    for (final m in _planningOptimisticByDateKey.values) {
      m.remove(pid);
    }
    final dk = _planOptimisticDayKeyFor(task);
    final projected = _coalescePlanningTaskWallUtcFields(task);
    _logPlanTimeCacheProjected(projected);
    _planningOptimisticByDateKey.putIfAbsent(dk, () => {})[pid] = projected;
    _upsertPlanInUserCache(projected);
  }

  void clearOptimisticPlanningForPlanRow(String planRowIdForBackend) {
    final p = planRowIdForBackend.trim();
    if (p.isEmpty) return;
    final keysToRemove = <String>{p};
    if (p.startsWith('optimistic-')) {
      final biz = p.substring('optimistic-'.length).trim();
      // Visual cleanup (e.g. after a drag) may not erase an unacknowledged
      // create/edit/delete or its only visible projection.
      if (_hasPendingPlanMutationForBusinessId(biz)) return;
      if (biz.isNotEmpty) keysToRemove.add(biz);
    }
    for (final m in _planningOptimisticByDateKey.values) {
      // Drag cleanup also calls this for confirmed system IDs. A local
      // receipt (not the visual gesture) owns the lifetime of that overlay.
      m.removeWhere((key, task) {
        if (!task.isSynced && _hasPendingPlanMutationForBusinessId(_planBusinessUuidFromTask(task))) {
          return false;
        }
        return keysToRemove.contains(key) ||
            keysToRemove.contains(_planBusinessUuidFromTask(task));
      });
    }
    if (p.startsWith('optimistic-')) {
      final clientPlanId = p.substring('optimistic-'.length).trim();
      if (clientPlanId.isNotEmpty) {
        _purgeOptimisticPlanRowsFromUserCache(clientPlanId);
      }
    }
  }

  List<PlanningTask> _mergePlanningOptimistic(
    String targetDayStr,
    List<PlanningTask> serverPlans,
  ) {
    final replacedRows = <String>{};
    final replacedBusinessIds = <String>{};
    final suppressedOccurrences = <String>{};
    for (final day in _planningOptimisticByDateKey.values) {
      replacedRows.addAll(day.keys);
      for (final task in day.values) {
        final id = _planBusinessUuidFromTask(task);
        if (id != null) replacedBusinessIds.add(id);
        _collectMaterializedRecurrenceSuppressionKeys(task, suppressedOccurrences);
      }
    }
    final filtered = serverPlans.where((t) {
      if (replacedRows.contains(t.planRowIdForBackend) ||
          replacedBusinessIds.contains(_planBusinessUuidFromTask(t)) ||
          _isOptimisticPlanDeleted(t)) return false;
      if (suppressedOccurrences.isEmpty || !t.planRowIdForBackend.startsWith('virt-')) return true;
      final virtual = _parseVirtualPlanRowId(t.planRowIdForBackend);
      return virtual == null ||
          !suppressedOccurrences.contains('${virtual.parentPocketId}|${virtual.instanceDateKey}');
    }).toList();
    final overlay = _planningOptimisticByDateKey[targetDayStr];
    if (overlay == null || overlay.isEmpty) {
      return dedupePlanningTasksForDisplay(
        filtered,
        traceSource: 'stream',
        dayKey: targetDayStr,
      );
    }
    final byId = <String, PlanningTask>{
      for (final t in filtered) t.planRowIdForBackend: t,
    };
    // Overlay wins for any row id present (tags/title edits until PATCH clears the overlay).
    for (final e in overlay.entries) {
      if (!_isOptimisticPlanDeleted(e.value)) byId[e.key] = e.value;
    }
    final merged = dedupePlanningTasksForDisplay(
      _dedupePlanningTasksByBusinessId(byId.values.toList()),
      traceSource: 'stream',
      dayKey: targetDayStr,
    );
    merged.sort((a, b) {
      if (a.isDone != b.isDone) return a.isDone ? 1 : -1;
      final o = a.order.compareTo(b.order);
      if (o != 0) return o;
      final at = a.startTime;
      final bt = b.startTime;
      if (at != bt) {
        if (at == null) return 1;
        if (bt == null) return -1;
        return at.compareTo(bt);
      }
      return a.title.compareTo(b.title);
    });
    return merged;
  }

  List<PlanningTask> _mergeBacklogOptimistic(List<PlanningTask> server) {
    final overlay = _planningOptimisticByDateKey[_kBacklogOptimisticDayKey];
    final replacedRows = <String>{};
    final replacedBusinessIds = <String>{};
    for (final entry in _planningOptimisticByDateKey.entries) {
      for (final task in entry.value.values) {
        if (entry.key != _kBacklogOptimisticDayKey && task.startTime == null) continue;
        replacedRows.add(task.planRowIdForBackend);
        final id = _planBusinessUuidFromTask(task);
        if (id != null) replacedBusinessIds.add(id);
      }
    }
    final byId = <String, PlanningTask>{
      for (final t in server)
        if (!_isOptimisticPlanDeleted(t) &&
            !replacedRows.contains(t.planRowIdForBackend) &&
            !replacedBusinessIds.contains(_planBusinessUuidFromTask(t)))
          t.planRowIdForBackend: t,
    };
    if (overlay == null || overlay.isEmpty) return byId.values.toList();
    for (final e in overlay.entries) {
      final t = e.value;
      if (t.startTime != null || _isOptimisticPlanDeleted(t)) continue;
      byId[e.key] = t;
    }
    final merged = byId.values.toList();
    merged.sort((a, b) {
      final o = a.order.compareTo(b.order);
      if (o != 0) return o;
      return a.title.compareTo(b.title);
    });
    return merged;
  }

  /// Instant backlog snapshot (cache + optimistic overlay) — no network.
  ///
  /// Backlog membership is defined by an unset `start_time`. Some legacy
  /// note rows retain a stale `dateKey` (for example from an old `end_time`);
  /// that metadata must not hide an otherwise undated note from Notes.
  List<PlanningTask> getBacklogPlansSnapshot({
    int? categoryId,
    bool includeCompleted = false,
  }) {
    final base = <PlanningTask>[];
    for (final t in _allPlansUserCache) {
      if (_isOptimisticPlanDeleted(t)) continue;
      final pid = t.planRowIdForBackend.trim();
      if (pid.startsWith('optimistic-') || pid.startsWith('virt-')) continue;
      if (!includeCompleted && t.isDone) continue;
      if (t.startTime != null) continue;
      if (t.rrule != null && t.rrule!.trim().isNotEmpty) continue;
      if (t.isBacklogChildItem) continue;
      if (categoryId != null && t.categoryId != categoryId) continue;
      base.add(t);
    }
    base.sort((a, b) {
      final o = a.order.compareTo(b.order);
      if (o != 0) return o;
      return a.title.compareTo(b.title);
    });
    return _mergeBacklogOptimistic(base);
  }
}
