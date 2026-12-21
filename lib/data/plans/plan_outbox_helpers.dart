part of '../database_service.dart';
bool _planMutationRetriableHttpCode(int code) {
  if (code == 401 || code == 403 || code == 404) return false;
  if (code == 400 || code == 422) return false;
  if (code >= 200 && code < 300) return false;
  return true;
}
extension PlanOutboxSyncExtension on DatabaseService {
  String? get _verifiedPlanDraftAlias {
    final rec = _pocketBase?.authStore.record;
    if (rec == null || rec.id != _userIdForWhere) return null;
    final alias = (rec.data['user_id'] ?? '').toString().trim();
    return alias.isNotEmpty && alias == currentProfileId ? alias : null;
  }

  bool _isCurrentPlanOwner(String? owner) =>
      owner != null && owner == _userIdForWhere &&
      (owner == currentProfileId || _verifiedPlanDraftAlias != null);

  bool _ownsPlanReceipt(PlanMutationReceipt receipt) =>
      _isCurrentPlanOwner(_userIdForWhere) &&
      receipt.belongsTo(_userIdForWhere, _verifiedPlanDraftAlias);

  String _outboxBusinessPlanId(
    String planRowIdForBackend, {
    String? planBusinessId,
  }) {
    final biz = (planBusinessId ?? '').trim();
    if (biz.isNotEmpty && !biz.startsWith('optimistic-')) return biz;
    final p = planRowIdForBackend.trim();
    for (final t in _allPlansUserCache) {
      if (t.planRowIdForBackend == p || (t.planRowId ?? '').trim() == p) {
        final rowBiz = (t.planRowId ?? '').trim();
        if (rowBiz.isNotEmpty && !rowBiz.startsWith('optimistic-')) {
          return rowBiz;
        }
      }
    }
    for (final m in _planningOptimisticByDateKey.values) {
      for (final t in m.values) {
        if (t.planRowIdForBackend == p || (t.planRowId ?? '').trim() == p) {
          final rowBiz = (t.planRowId ?? '').trim();
          if (rowBiz.isNotEmpty && !rowBiz.startsWith('optimistic-')) {
            return rowBiz;
          }
        }
      }
    }
    return p;
  }

  String? _tryResolvePlanPbIdFromCacheOnly(
    String planRowIdForBackend, {
    String? planBusinessId,
  }) {
    final p = planRowIdForBackend.trim();
    if (p.isEmpty) return null;
    if (DatabaseService._isLikelyPocketBaseRowId(p)) return p;
    final keys = <String>{
      p,
      if ((planBusinessId ?? '').trim().isNotEmpty) planBusinessId!.trim(),
    };
    PlanningTask? found;
    for (final t in _allPlansUserCache) {
      if (keys.contains(t.planRowIdForBackend) ||
          keys.contains((t.planRowId ?? '').trim())) {
        found = t;
        break;
      }
    }
    if (found == null) {
      for (final m in _planningOptimisticByDateKey.values) {
        for (final t in m.values) {
          if (keys.contains(t.planRowIdForBackend) ||
              keys.contains((t.planRowId ?? '').trim())) {
            found = t;
            break;
          }
        }
        if (found != null) break;
      }
    }
    if (found == null) return null;
    final pb = found.pocketRecordId?.trim() ?? '';
    if (pb.startsWith('optimistic-')) return null;
    if (DatabaseService._isLikelyPocketBaseRowId(pb)) return pb;
    final backend = found.planRowIdForBackend.trim();
    if (DatabaseService._isLikelyPocketBaseRowId(backend)) return backend;
    return null;
  }

  PlanningTask? _findCachedPlanningTaskForEdit(
    String planRowIdForBackend, {
    String? planBusinessId,
  }) {
    final p = planRowIdForBackend.trim();
    if (p.isEmpty) return null;
    final keys = <String>{
      p,
      if ((planBusinessId ?? '').trim().isNotEmpty) planBusinessId!.trim(),
    };
    // Optimistic overlays are the latest local truth. They must win over
    // the base cache so repeated local-first edits (for example Notes done ->
    // undone) toggle from the state currently visible to the user.
    for (final m in _planningOptimisticByDateKey.values) {
      for (final t in m.values) {
        if (keys.contains(t.planRowIdForBackend) ||
            keys.contains((t.planRowId ?? '').trim()) ||
            keys.contains((t.pocketRecordId ?? '').trim())) {
          return t;
        }
      }
    }
    for (final t in _allPlansUserCache) {
      if (keys.contains(t.planRowIdForBackend) ||
          keys.contains((t.planRowId ?? '').trim()) ||
          keys.contains((t.pocketRecordId ?? '').trim())) {
        return t;
      }
    }
    return null;
  }

  void _applyOptimisticPlanningTaskPatch({
    required String planRowId,
    String? planBusinessId,
    String? title,
    int? categoryId,
    bool? isDone,
    String? notesPlain,
    String? notesDeltaJson,
    List<Map<String, dynamic>>? checklist,
    int? parentPlanId,
    int? order,
    DateTime? startTime,
    DateTime? startTimeDisplay,
    DateTime? endDateTime,
    DateTime? endDateTimeDisplay,
    bool clearEnd = false,
    List<Tag>? tags,
    String? planInitialDateKey,
    bool? planIsPostponed,
    bool patchPlanAlarmRecurrence = false,
    String? planRrule,
    int? planReminderOffset,
    List<String>? planExceptionDates,
  }) {
    final current = _findCachedPlanningTaskForEdit(
      planRowId,
      planBusinessId: planBusinessId,
    );
    if (current == null) return;
    final oldStartWall = current.startTime;
    final newStartWallInput = startTimeDisplay ?? startTime;
    final next = _coalescePlanningTaskWallUtcFields(
      current.copyWith(
        title: title,
        categoryId: categoryId,
        isDone: isDone,
        notesPlain: notesPlain,
        notesDeltaJson: notesDeltaJson,
        checklist: checklist,
        parentPlanId: parentPlanId,
        order: order,
        startTime: newStartWallInput,
        endDateTime: endDateTimeDisplay ?? endDateTime,
        clearEnd: clearEnd,
        tags: tags,
        initialDateKey: planInitialDateKey,
        isPostponed: planIsPostponed,
        rrule: patchPlanAlarmRecurrence ? planRrule : null,
        exceptionDates: patchPlanAlarmRecurrence ? planExceptionDates : null,
        reminderOffset: patchPlanAlarmRecurrence ? planReminderOffset : null,
        clearRrule:
            patchPlanAlarmRecurrence && (planRrule ?? '').trim().isEmpty,
        clearReminderOffset:
            patchPlanAlarmRecurrence && planReminderOffset == null,
        isSynced: false,
        startUtcInstant: newStartWallInput != null
            ? _profileUtcFromWall(newStartWallInput).toUtc()
            : current.startUtcInstant,
        endUtcInstant: clearEnd
            ? null
            : ((endDateTimeDisplay ?? endDateTime) != null
                  ? _profileUtcFromWall(
                      (endDateTimeDisplay ?? endDateTime)!,
                    ).toUtc()
                  : current.endUtcInstant),
        clearEndUtc: clearEnd,
      ),
    );
    if (newStartWallInput != null && next.startTime != null) {
      final instants = _planUtcInstants(next);
      if (instants != null) {
        _logPlanTimeEditWallToUtc(
          planId: (planBusinessId ?? planRowId).trim(),
          oldWall: oldStartWall,
          newWall: newStartWallInput,
          storedUtc: instants.startUtc,
          projectedWall: next.startTime!,
        );
      }
    }
    applyOptimisticPlanningTask(next);
    notifyPlanningRefresh(scheduleNetworkRefresh: false);
  }

  Future<void> _propagateRecordAutoCategoryToLinkedPlan({
    required String planPocketId,
    required int oldCategoryId,
    required int newCategoryId,
  }) async {
    final planId = DatabaseService.pocketRelationIdOrNull(planPocketId);
    if (planId == null) return;
    final task = _findCachedPlanningTaskForEdit(planId);
    if (task == null) return;
    if (task.categoryId != oldCategoryId) return;
    await updatePlanningTask(
      planId,
      planBusinessId: task.planRowId,
      categoryId: newCategoryId,
      suppressAppSnack: true,
    );
  }

  Future<String?> _resolvePlanPbIdForOutboxReplay({
    required String businessId,
    String? pocketBaseId,
    required String originalQueryId,
  }) async {
    final stored = pocketBaseId?.trim();
    if (stored != null &&
        stored.isNotEmpty &&
        DatabaseService._isLikelyPocketBaseRowId(stored)) {
      return stored;
    }
    final cached = _tryResolvePlanPbIdFromCacheOnly(
      originalQueryId,
      planBusinessId: businessId,
    );
    if (cached != null && cached.isNotEmpty) return cached;
    try {
      final resolved = await _resolvePlanRestId(
        originalQueryId,
        planBusinessId: businessId,
      );
      if (DatabaseService._isLikelyPocketBaseRowId(resolved)) return resolved;
    } catch (_) {}
    return null;
  }

  Future<void> _cancelPendingPlanMutationsForBusinessId(
    String businessId,
  ) async {
    try {
      final owner = _userIdForWhere;
      final alias = _verifiedPlanDraftAlias;
      if (owner == null || !_isCurrentPlanOwner(owner)) return;
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      await PlanMutationOutbox.removePendingForBusinessId(prefs, businessId,
          owner: owner, legacyDraftOwner: alias);
      if (!_isCurrentPlanOwner(owner)) return;
      _pendingPlanMutationRevisionByBusinessId.remove(businessId.trim());
      unawaited(offlineSync.refreshPendingCount());
    } catch (e) {
      DatabaseService._log('PLAN_OUTBOX_CANCEL: $e');
    }
  }

  void _rememberPendingPlanMutation(PlanMutationReceipt? receipt) {
    if (receipt == null || !_ownsPlanReceipt(receipt)) return;
    _pendingPlanMutationRevisionByBusinessId[receipt.businessId] =
        receipt.revision;
  }

  bool _hasPendingPlanMutationForBusinessId(String? businessId) {
    final key = businessId?.trim() ?? '';
    return key.isNotEmpty &&
        _pendingPlanMutationRevisionByBusinessId.containsKey(key);
  }

  Future<bool> _acknowledgePlanMutation(PlanMutationReceipt? receipt) async {
    if (receipt == null) return false;
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      final removed = await PlanMutationOutbox.acknowledge(prefs, receipt);
      if (removed && _ownsPlanReceipt(receipt)) {
        // Revisions are per operation, not per business ID: both create
        // and update can independently have revision 1.
        final queue = await PlanMutationOutbox.load(prefs);
        if (!_ownsPlanReceipt(receipt)) return removed;
        final remaining = queue
            .where((item) => item['businessId'] == receipt.businessId &&
                PlanMutationOutbox.visibleToOwner(item, _userIdForWhere,
                    legacyDraftOwner: _verifiedPlanDraftAlias))
            .map(PlanMutationOutbox.receiptForItem)
            .whereType<PlanMutationReceipt>()
            .lastOrNull;
        if (remaining != null) {
          _rememberPendingPlanMutation(remaining);
        } else if (_pendingPlanMutationRevisionByBusinessId[receipt.businessId] ==
            receipt.revision) {
          _pendingPlanMutationRevisionByBusinessId.remove(receipt.businessId);
        }
      }
      await offlineSync.refreshPendingCount();
      return removed;
    } catch (e) {
      DatabaseService._log('PLAN_OUTBOX_ACK: $e');
      return false;
    }
  }

  List<Map<String, dynamic>> _planTagSnapshot(List<Tag> tags) =>
      <Map<String, dynamic>>[
        for (final tag in tags)
          <String, dynamic>{
            'id': tag.pbRecordId,
            'tag_id': tag.tagId,
            'name': tag.name,
            'color': tag.color,
            'icon': tag.icon,
            'sort_order': tag.sortOrder,
            'domain': tag.domain,
            'default_plan_duration_minutes': tag.defaultPlanDurationMinutes,
          },
      ];

  List<Tag> _planTagsFromSnapshot(dynamic raw) => <Tag>[
    if (raw is List)
      for (final item in raw)
        if (item is Map) Tag.fromPocketJson(Map<String, dynamic>.from(item)),
  ];

  Future<PlanMutationReceipt?> _enqueuePlanCreateMutation(
    Map<String, dynamic> body, {
    required String businessId,
    List<Tag>? tags,
    String? draftOwner,
    Object? error,
    String syncStatus = PlanMutationOutbox.syncStatusPending,
  }) async {
    final owner = body['user_id'];
    final token = _pocketBase?.authStore.token;
    try {
      if (owner is! String || owner.isEmpty || !_isCurrentPlanOwner(owner)) return null;
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      final normalized = jsonDecode(jsonEncode(body)) as Map<String, dynamic>;
      if (tags != null) {
        normalized[PlanMutationOutbox.payloadTagsSnapshotKey] =
            _planTagSnapshot(tags);
      }
      final receipt = await PlanMutationOutbox.enqueue(
        prefs,
        {
        ...PlanMutationOutbox.newPlanCreateItem(
          businessId: businessId,
          payload: normalized,
          owner: owner,
          error: error,
          syncStatus: syncStatus,
        ),
        if (draftOwner != null) PlanMutationOutbox.draftOwnerKey: draftOwner,
        },
        canMutateDraft: (id) => id == owner && _isCurrentPlanOwner(id) && token == _pocketBase?.authStore.token,
        legacyDraftOwner: _verifiedPlanDraftAlias,
      );
      _rememberPendingPlanMutation(receipt);
      unawaited(offlineSync.refreshPendingCount());
      return receipt;
    } catch (e) {
      offlineSync.markPlanJournalUnavailable();
      DatabaseService._log('PLAN_OUTBOX_ENQUEUE create failed');
      return null;
    }
  }

  Future<PlanMutationReceipt?> _enqueuePlanUpdateMutation({
    required String originalInput,
    required String businessId,
    required Map<String, dynamic> patchFields,
    String? pocketBaseId,
    List<String>? tagsLinkPbIds,
    Object? error,
    String syncStatus = PlanMutationOutbox.syncStatusPending,
  }) async {
    final caller = _userIdForWhere;
    final token = _pocketBase?.authStore.token;
    try {
      if (caller == null || !_isCurrentPlanOwner(caller)) return null;
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      final normalized =
          jsonDecode(jsonEncode(patchFields)) as Map<String, dynamic>;
      if (businessId.trim().isEmpty ||
          (normalized.isEmpty && tagsLinkPbIds == null)) {
        return null;
      }
      final receipt = await PlanMutationOutbox.enqueue(
        prefs,
        PlanMutationOutbox.newPlanUpdateItem(
          businessId: businessId.trim(),
          patchFields: normalized,
          owner: caller,
          pocketBaseId: pocketBaseId?.trim(),
          originalQueryId: originalInput.trim(),
          tagsLinkPbIds: tagsLinkPbIds,
          error: error,
          syncStatus: syncStatus,
        ),
        canMutateDraft: (owner) => owner == caller && _isCurrentPlanOwner(owner) &&
            token == _pocketBase?.authStore.token,
        legacyDraftOwner: _verifiedPlanDraftAlias,
      );
      _rememberPendingPlanMutation(receipt);
      unawaited(offlineSync.refreshPendingCount());
      return receipt;
    } catch (e) {
      offlineSync.markPlanJournalUnavailable();
      DatabaseService._log('PLAN_OUTBOX_ENQUEUE update failed');
      return null;
    }
  }

  Future<PlanMutationReceipt?> _enqueuePlanDeleteMutation({
    required String originalInput,
    required String businessId,
    String? pocketBaseId,
    Object? error,
    String syncStatus = PlanMutationOutbox.syncStatusPending,
  }) async {
    final caller = _userIdForWhere;
    final token = _pocketBase?.authStore.token;
    try {
      if (caller == null || !_isCurrentPlanOwner(caller)) return null;
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      if (businessId.trim().isEmpty) return null;
      final receipt = await PlanMutationOutbox.enqueue(
        prefs,
        PlanMutationOutbox.newPlanDeleteItem(
          businessId: businessId.trim(),
          owner: caller,
          pocketBaseId: pocketBaseId?.trim(),
          originalQueryId: originalInput.trim(),
          error: error,
          syncStatus: syncStatus,
        ),
        canMutateDraft: (owner) => owner == caller && _isCurrentPlanOwner(owner) &&
            token == _pocketBase?.authStore.token,
        legacyDraftOwner: _verifiedPlanDraftAlias,
      );
      _rememberPendingPlanMutation(receipt);
      unawaited(offlineSync.refreshPendingCount());
      return receipt;
    } catch (e) {
      offlineSync.markPlanJournalUnavailable();
      DatabaseService._log('PLAN_OUTBOX_ENQUEUE delete failed');
      return null;
    }
  }

  Future<bool> _flushOnePlanOutboxEntry(
    Map<String, dynamic> item,
    SharedPreferences prefs, {
    bool Function()? canContinue,
    required ValueChanged<String> onFailure,
  }) async {
    void fail(String error) {
      onFailure(error);
      offlineSync.setLastError(error);
    }

    bool active() => canContinue?.call() ?? true;
    if (!active()) return false;
    final owner = _userIdForWhere;
    if (owner == null || !_isCurrentPlanOwner(owner) ||
        !PlanMutationOutbox.visibleToOwner(item, owner, legacyDraftOwner: _verifiedPlanDraftAlias)) {
      fail('plan_owner_unverified');
      return false;
    }
    final report = _captureSyncFailure();
    final kind = (item['kind'] ?? '').toString();
    final businessId = (item['businessId'] ?? '').toString().trim();
    final originalInput = (item['originalQueryId'] ?? businessId)
        .toString()
        .trim();

    if (kind == PlanMutationOutbox.kindPlanCreate) {
      final wrapped = item['payload'];
      if (wrapped is! Map) {
        fail('invalid_plan_payload');
        return false;
      }
      final body = Map<String, dynamic>.from(wrapped);
      final tagsSnapshot = body.remove(
        PlanMutationOutbox.payloadTagsSnapshotKey,
      );
      body['user_id'] = owner;
      try {
        String? existingId;
        try {
          final biz = _escapeForPbFilter(businessId);
          final uid = _escapeForPbFilter(owner);
          final existing = await _pb.collection(PbCollections.plans)
              .getFirstListItem('plan_id = "$biz" && user_id = "$uid"');
          existingId = existing.id;
        } on ClientException catch (e) {
          if (e.statusCode != 404) rethrow;
        }
        if (!active()) return false;
        if (existingId == null || existingId.isEmpty) {
          final category = await resolveQueuedPlanCreateCategory(
            body['category_id'],
          );
          if (category == null) {
            fail('План пока не сохранён. Повторю автоматически.');
            return false;
          }
          body['category_id'] = category;
        }
        if (!active()) return false;
        var record = existingId != null && existingId.isNotEmpty
            ? await _pb.collection(PbCollections.plans).getOne(existingId)
            : await _pb.collection(PbCollections.plans).create(body: body);
        if (!active()) return false;
        final replayTags = _planTagsFromSnapshot(tagsSnapshot);
        if (replayTags.isNotEmpty || tagsSnapshot is List) {
          if (!active()) return false;
          await _syncPlanTagsPocket(record.id, replayTags, canContinue: active);
          if (!active()) return false;
          record = await _pb
              .collection(PbCollections.plans)
              .getOne(record.id, expand: kPbPlanTagsExpand);
        }
        if (!active()) return false;
        final tagCatalog = await _fetchPlanAndListTagCatalog();
        final merged = record;
        final fromServer = _planningTaskFromPocketRecord(
          merged,
          pocketTagCatalog: tagCatalog,
        );
        if (!active()) return false;
        _upsertPlanInUserCache(fromServer);
        _allPlansUserCacheFetchedAt = DateTime.now();
        // The journal receipt is still pending here. The caller clears
        // display-only state after acknowledgement, without canceling updates.
        return true;
      } on ClientException catch (e) {
        if (!active()) return false;
        report(SyncDiagnosticOperation.planCreate, e.statusCode);
        final code = e.statusCode;
        _debugPrintPocketBaseClientException(
          operation: 'plan outbox create',
          e: e,
          payload: body,
        );
        if (code == 401 || code == 403) {
          offlineSync.setAuthPaused(true, message: 'HTTP $code');
          return false;
        }
        // A validation error is NOT successful delivery. Retain the
        // durable create so a future corrected retry can recover it.
        // The sync manager backs off instead of busy-looping on a 400.
        fail('Не удалось завершить сохранение плана.');
        DatabaseService.logSyncFlushFailure(
          collection: PbCollections.plans,
          operation: PlanMutationOutbox.kindPlanCreate,
          businessId: businessId,
          httpStatus: code,
          message: e.response['message']?.toString(),
        );
        return false;
      } catch (e) {
        if (!active()) return false;
        report(SyncDiagnosticOperation.planCreate);
          fail('$e');
          DatabaseService.logSyncFlushFailure(
            collection: PbCollections.plans,
            operation: PlanMutationOutbox.kindPlanCreate,
            businessId: businessId,
            message: e.toString(),
          );
        return false;
      }
    }

    if (kind == PlanMutationOutbox.kindPlanUpdate) {
      final wrapped = item['payload'];
      if (wrapped is! Map) {
        fail('invalid_plan_payload');
        return false;
      }
      final rawPayload = Map<String, dynamic>.from(wrapped);
      final tagsRaw = rawPayload.remove(PlanMutationOutbox.payloadTagsLinkKey);
      final tagsSnapshot = rawPayload.remove(
        PlanMutationOutbox.payloadTagsSnapshotKey,
      );
      final patchBody = Map<String, dynamic>.from(rawPayload);
      patchBody.remove('user_id');
      if (patchBody.isEmpty && tagsRaw == null && tagsSnapshot == null) {
        return true;
      }
      final pbId = await _resolvePlanPbIdForOutboxReplay(
        businessId: businessId,
        pocketBaseId: (item['pocketBaseId'] ?? '').toString(),
        originalQueryId: originalInput,
      );
      if (!active()) return false;
      if (pbId == null || pbId.isEmpty) {
        fail('resolve_failed:plans/update');
        DatabaseService.logSyncFlushFailure(
          collection: PbCollections.plans,
          operation: PlanMutationOutbox.kindPlanUpdate,
          businessId: businessId,
          message: 'unresolved_pb_id',
        );
        return false;
      }
      try {
        if (!active()) return false;
        if (patchBody.isNotEmpty) {
          await _pb
              .collection(PbCollections.plans)
              .update(pbId, body: patchBody);
        }
        if (!active()) return false;
        List<String>? replayTagIds;
        if (tagsRaw is List) {
          replayTagIds = [
            for (final e in tagsRaw)
              if (e != null) e.toString().trim(),
          ].where((s) => s.isNotEmpty).toList();
        } else if (tagsSnapshot is List) {
          replayTagIds = await _pbTagRecordIdsFromTags(
            _planTagsFromSnapshot(tagsSnapshot),
          );
        }
        if (!active()) return false;
        if (replayTagIds != null) {
          await _pb
              .collection(PbCollections.plans)
              .update(
                pbId,
                body: <String, dynamic>{kPbPlanTagsExpand: replayTagIds},
              );
        }
        if (!active()) return false;
        final tagCatalog = await _fetchPlanAndListTagCatalog();
        if (!active()) return false;
        final merged = await _pb
            .collection(PbCollections.plans)
            .getOne(pbId, expand: kPbPlanTagsExpand);
        final taskFromServer = _planningTaskFromPocketRecord(
          merged,
          pocketTagCatalog: tagCatalog,
        );
        if (!active()) return false;
        _upsertPlanInUserCache(taskFromServer);
        _allPlansUserCacheFetchedAt = DateTime.now();
        return true;
      } on ClientException catch (e) {
        if (!active()) return false;
        report(SyncDiagnosticOperation.planUpdate, e.statusCode);
        final code = e.statusCode;
        _debugPrintPocketBaseClientException(
          operation: 'plan outbox update',
          e: e,
          payload: patchBody,
        );
        if (code == 401 || code == 403) {
          offlineSync.setAuthPaused(true, message: 'HTTP $code');
          return false;
        }
          fail('HTTP $code');
          DatabaseService.logSyncFlushFailure(
            collection: PbCollections.plans,
            operation: PlanMutationOutbox.kindPlanUpdate,
            businessId: businessId,
            pocketBaseId: pbId,
            httpStatus: code,
            message: e.response['message']?.toString(),
          );
        return false;
      } catch (e) {
        if (!active()) return false;
        report(SyncDiagnosticOperation.planUpdate);
          fail('$e');
          DatabaseService.logSyncFlushFailure(
            collection: PbCollections.plans,
            operation: PlanMutationOutbox.kindPlanUpdate,
            businessId: businessId,
            pocketBaseId: pbId,
            message: e.toString(),
          );
        return false;
      }
    }

    if (kind == PlanMutationOutbox.kindPlanDelete) {
      final pbId = await _resolvePlanPbIdForOutboxReplay(
        businessId: businessId,
        pocketBaseId: (item['pocketBaseId'] ?? '').toString(),
        originalQueryId: originalInput,
      );
      if (!active()) return false;
      if (pbId == null || pbId.isEmpty) {
        fail('resolve_failed:plans/delete');
        return false;
      }
      try {
        if (!active()) return false;
        await _pb.collection(PbCollections.plans).delete(pbId);
        if (!active()) return false;
        _removePlanFromUserCache(pbId);
        _removePlanFromUserCache(originalInput);
        clearOptimisticPlanningForPlanRow(originalInput);
        clearOptimisticPlanningForPlanRow(pbId);
        _clearOptimisticPlanDeletion(originalInput, businessId, pbId);
        notifyPlanningRefresh(scheduleNetworkRefresh: false);
        return true;
      } on ClientException catch (e) {
        if (!active()) return false;
        if (e.statusCode == 404) {
          _removePlanFromUserCache(pbId);
          _removePlanFromUserCache(originalInput);
          _clearOptimisticPlanDeletion(originalInput, businessId, pbId);
          notifyPlanningRefresh(scheduleNetworkRefresh: false);
          return true;
        }
        final code = e.statusCode;
        report(SyncDiagnosticOperation.planDelete, code);
        _debugPrintPocketBaseClientException(
          operation: 'plan outbox delete',
          e: e,
          payload: <String, dynamic>{'pbId': pbId},
        );
        if (code == 401 || code == 403) {
          offlineSync.setAuthPaused(true, message: 'HTTP $code');
          return false;
        }
          fail('HTTP $code');
          DatabaseService.logSyncFlushFailure(
            collection: PbCollections.plans,
            operation: PlanMutationOutbox.kindPlanDelete,
            businessId: businessId,
            pocketBaseId: pbId,
            httpStatus: code,
            message: e.response['message']?.toString(),
          );
        return false;
      } catch (e) {
        if (!active()) return false;
        report(SyncDiagnosticOperation.planDelete);
          fail('$e');
          DatabaseService.logSyncFlushFailure(
            collection: PbCollections.plans,
            operation: PlanMutationOutbox.kindPlanDelete,
            businessId: businessId,
            pocketBaseId: pbId,
            message: e.toString(),
          );
        return false;
      }
    }
    fail('unknown_plan_operation');
    return false;
  }

  /// Durable write-ahead staging for a plan edit. The optimistic cache is already
  /// visible before this awaits SharedPreferences; PocketBase network I/O starts only
  /// after the mutation survives process death.
  Future<PlanMutationReceipt?> _stagePlanUpdateWriteAhead({
    required String originalInput,
    required String businessId,
    required Map<String, dynamic> patchBody,
    String? pocketBaseId,
    List<Tag>? tags,
  }) async {
    final scalarBody = Map<String, dynamic>.from(patchBody);
    scalarBody.remove('user_id');
    if (tags != null) {
      scalarBody[PlanMutationOutbox.payloadTagsSnapshotKey] = _planTagSnapshot(
        tags,
      );
    }
    final receipt = await _enqueuePlanUpdateMutation(
      originalInput: originalInput,
      businessId: businessId,
      patchFields: scalarBody,
      pocketBaseId: pocketBaseId,
    );
    await offlineSync.refreshPendingCount();
    return receipt;
  }

  // --- Immediate update/delete network phase (not flush/replay) ---

  Future<bool> _patchPlanUpdateNetworkPhase({
    required String originalInput,
    required String resolvedPbId,
    required String businessId,
    required PlanMutationReceipt? writeAheadReceipt,
    required Map<String, dynamic> patchBody,
    List<Tag>? tags,
    bool suppressAppSnack = false,
  }) async {
    if (writeAheadReceipt == null) {
      if (!suppressAppSnack) AppSnack.failed();
      return false;
    }
    final sessionToken = _pocketBase?.authStore.token;
    bool sameSession() => _ownsPlanReceipt(writeAheadReceipt) &&
        sessionToken == _pocketBase?.authStore.token &&
        (_pocketBase?.authStore.isValid ?? false);
    if (!sameSession()) return true; // retained for original owner
    final scalarBody = Map<String, dynamic>.from(patchBody);
    scalarBody.remove('user_id');
    try {
      if (scalarBody.isNotEmpty) {
        await _pb
            .collection(PbCollections.plans)
            .update(resolvedPbId, body: scalarBody);
      }
      if (!sameSession()) return true;
      if (tags != null) {
        await _syncPlanTagsPocket(resolvedPbId, tags, canContinue: sameSession);
      }
      if (!sameSession()) return true;
      final tagCatalog = await _fetchPlanAndListTagCatalog();
      if (!sameSession()) return true;
      final merged = await _pb
          .collection(PbCollections.plans)
          .getOne(resolvedPbId, expand: kPbPlanTagsExpand);
      final taskFromServer = _planningTaskFromPocketRecord(
        merged,
        pocketTagCatalog: tagCatalog,
      );
      if (!sameSession()) return true;
      _upsertPlanInUserCache(taskFromServer);
      _allPlansUserCacheFetchedAt = DateTime.now();
      final acknowledged = await _acknowledgePlanMutation(writeAheadReceipt);
      if (!sameSession()) return true;
      if (acknowledged) {
        clearOptimisticPlanningForPlanRow(originalInput);
        clearOptimisticPlanningForPlanRow(resolvedPbId);
      }
      notifyPlanningRefresh(scheduleNetworkRefresh: false);
      return true;
    } on ClientException catch (e) {
      if (!sameSession()) return true;
      final code = e.statusCode;
      if (code == 401 || code == 403) {
        offlineSync.setAuthPaused(true, message: 'HTTP $code');
        if (!suppressAppSnack) AppSnack.failed();
        return true;
      }
      if (_planMutationRetriableHttpCode(code)) {
        offlineSync.setConnectivityOffline(true);
        return true;
      }
      offlineSync.setLastError('HTTP $code');
      if (!suppressAppSnack) AppSnack.failed();
      return false;
    } catch (e, st) {
      if (!sameSession()) return true;
      DatabaseService._log('PATCH_PLAN_NETWORK: $e');
      DatabaseService._log(st.toString());
      if (_planMutationRetriableHttpCode(0)) {
        offlineSync.setConnectivityOffline(true);
        return true;
      }
      offlineSync.setLastError('plan_update_failed');
      if (!suppressAppSnack) AppSnack.failed();
      return false;
    }
  }

  Future<({bool ok, bool queued})> _deletePlanNetworkPhase({
    required String originalInput,
    required String resolvedPbId,
    required String businessId,
  }) async {
    // The active list is already hidden by the caller's optimistic tombstone.
    // Stage the delete durably before attempting PocketBase I/O.
    final token = _pocketBase?.authStore.token;
    final owner = _userIdForWhere;
    final receipt = await _enqueuePlanDeleteMutation(
      originalInput: originalInput,
      businessId: businessId,
      pocketBaseId: resolvedPbId,
    );
    if (!_isCurrentPlanOwner(owner) || token != _pocketBase?.authStore.token) {
      return (ok: receipt != null, queued: receipt != null);
    }
    if (receipt == null) {
      _clearOptimisticPlanDeletion(originalInput, businessId, resolvedPbId);
      notifyPlanningRefresh(scheduleNetworkRefresh: false);
      return (ok: false, queued: false);
    }
    bool sameSession() => _ownsPlanReceipt(receipt) &&
        token == _pocketBase?.authStore.token &&
        (_pocketBase?.authStore.isValid ?? false);
    if (!sameSession()) return (ok: true, queued: true);
    if (receipt.draftOwner != null) {
      unawaited(flushPendingPlanMutations());
      return (ok: true, queued: true);
    }
    try {
      await _pb.collection(PbCollections.plans).delete(resolvedPbId);
      if (!sameSession()) return (ok: true, queued: true);
      await _acknowledgePlanMutation(receipt);
      if (!sameSession()) return (ok: true, queued: true);
      _removePlanFromUserCache(originalInput);
      _removePlanFromUserCache(resolvedPbId);
      clearOptimisticPlanningForPlanRow(originalInput);
      clearOptimisticPlanningForPlanRow(resolvedPbId);
      _clearOptimisticPlanDeletion(originalInput, businessId, resolvedPbId);
      notifyPlanningRefresh(scheduleNetworkRefresh: false);
      _notifyTimelineAfterRecordCacheMutation();
      return (ok: true, queued: false);
    } on ClientException catch (e) {
      if (!sameSession()) return (ok: true, queued: true);
      final code = e.statusCode;
      if (code == 404) {
        await _acknowledgePlanMutation(receipt);
        if (!sameSession()) return (ok: true, queued: true);
        _removePlanFromUserCache(resolvedPbId);
        _removePlanFromUserCache(originalInput);
        _clearOptimisticPlanDeletion(originalInput, businessId, resolvedPbId);
        notifyPlanningRefresh(scheduleNetworkRefresh: false);
        return (ok: true, queued: false);
      }
      if (code == 401 || code == 403) {
        offlineSync.setAuthPaused(true, message: 'HTTP $code');
        return (ok: true, queued: true);
      }
      if (_planMutationRetriableHttpCode(code)) {
        offlineSync.setConnectivityOffline(true);
        return (ok: true, queued: true);
      }
    } catch (e, st) {
      if (!sameSession()) return (ok: true, queued: true);
      DatabaseService._log('DELETE_PLAN_NETWORK: $e');
      DatabaseService._log(st.toString());
      if (_planMutationRetriableHttpCode(0)) {
        offlineSync.setConnectivityOffline(true);
        return (ok: true, queued: true);
      }
    }
    // Validation failure: restore active UI, retain the unconfirmed intent.
    offlineSync.setLastError('plan_delete_failed');
    _clearOptimisticPlanDeletion(originalInput, businessId, resolvedPbId);
    notifyPlanningRefresh(scheduleNetworkRefresh: false);
    return (ok: false, queued: false);
  }
  /// Reject an unstable plan create before issuing any remote request.
  /// The optimistic row must not impersonate a saved plan.
  bool _rejectUnstagedPlanCreate(String optimisticId) {
    clearOptimisticPlanningForPlanRow(optimisticId);
    notifyPlanningRefresh(scheduleNetworkRefresh: false);
    DatabaseService._log('ADD_PLAN: durable queue unavailable; creation aborted');
    return false;
  }

  /// Create with an honest persistence receipt for agent/UI surfaces.
  /// addPlanningTask returns true for both an acknowledged PocketBase POST
  /// and a successfully queued offline write; callers must not treat those
  /// two states as equivalent.
  Future<({bool accepted, bool pendingSync, String clientPlanId})>
      addPlanningTaskWithReceipt(PlanningTask task, {
        bool preserveExplicitSchedule = false,
      }) async {
    final clientPlanId = DatabaseService._newClientRecordUuid();
    final accepted = await this.addPlanningTask(
      task, clientPlanId: clientPlanId,
      allowDeferredCategoryRelation: true,
      preserveExplicitSchedule: preserveExplicitSchedule);
    final queued = _hasPendingPlanMutationForBusinessId(clientPlanId);
    // A POST/ACK alone is not proof that the intended day is visible.
    // Read back the owned server row, repair a missing wall-day anchor and
    // reconcile the cache BEFORE telling Viktor the plan was added.
    final confirmed = accepted && !queued
        ? await _confirmAgentPlanOnRequestedDay(task, clientPlanId,
            verifyExactTime: preserveExplicitSchedule)
        : false;
    return (
      accepted: accepted,
      pendingSync: queued || (accepted && !confirmed),
      clientPlanId: clientPlanId,
    );
  }

  Future<bool> _confirmAgentPlanOnRequestedDay(
      PlanningTask requested, String clientPlanId, {
        bool verifyExactTime = false,
      }) async {
    final key = requested.dateKey.trim();
    if (key.length < 10) return false;
    final targetDay = key.substring(0, 10);
    try {
      final id = _escapeForPbFilter(clientPlanId);
      final uid = _escapeForPbFilter(_pidForPbFilter);
      var row = await _pb.collection(PbCollections.plans)
          .getFirstListItem('plan_id = "$id" && user_id = "$uid"');
      // An untimed creation must retain a real day, not land in Lists.
      final rawStart = (row.data['start_time'] ?? '').toString().trim();
      final rawEnd = (row.data['end_time'] ?? '').toString().trim();
      final anchor = (row.data['initial_date_key'] ?? '').toString().trim();
      if (requested.startTime == null && rawStart.isEmpty &&
          rawEnd.isEmpty && anchor != targetDay) {
        row = await _pb.collection(PbCollections.plans).update(
          row.id, body: {'initial_date_key': targetDay, 'is_postponed': false});
      }
      final confirmed = _planningTaskFromPocketRecord(
        row, pocketTagCatalog: const <Tag>[]);
      if (confirmed.dateKey != targetDay ||
          (confirmed.planRowId ?? '').trim() != clientPlanId) {
        offlineSync.setLastError('План сохранён, но дата в Планировщике не подтверждена.');
        return false;
      }
      if (verifyExactTime) {
        final expected = _planUtcInstants(requested);
        final actual = _planUtcInstants(confirmed);
        if (expected == null || actual == null ||
            expected.startUtc != actual.startUtc ||
            expected.endUtc != actual.endUtc) {
          offlineSync.setLastError('Точное время сохранённого плана не подтверждено.');
          return false;
        }
      }
      _upsertPlanInUserCache(confirmed);
      _rememberVerifiedPlanUntilListed(confirmed);
      notifyPlanningRefresh(
        scheduleNetworkRefresh: false, immediateLocal: true);
      final day = DateTime.parse(targetDay);
      return planningDayTasksSnapshot(day)
          .any((p) => (p.planRowId ?? '').trim() == clientPlanId);
    } catch (e) {
      DatabaseService._log('VIKTOR_PLAN_READBACK: $e');
      offlineSync.setLastError('План отправлен, но отображение пока не подтверждено.');
      return false;
    }
  }


}
