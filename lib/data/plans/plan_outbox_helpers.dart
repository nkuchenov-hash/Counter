part of '../database_service.dart';
const String _planCreateAtomicTagsKey = '__create_tags_atomic';
const String _planCreateRecurringOccurrenceKey = '__recurring_occurrence';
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
    return p.startsWith('optimistic-') ? p.substring('optimistic-'.length) : p;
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
        updatedAt: DateTime.now(),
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

  /// Resolve a mutation by an exact owned business identity. A system-ID-only
  /// legacy caller may use that ID, but an ambiguous or foreign row never
  /// authorizes PATCH/DELETE or a receipt.
  Future<RecordModel?> _ownedPlanMutationTarget({
    required String owner,
    required String token,
    required String businessId,
    required String originalInput,
    required bool Function() active,
  }) async {
    final legacySystemId = DatabaseService._isLikelyPocketBaseRowId(businessId) &&
        businessId == originalInput;
    final result = await _pb.collection(PbCollections.plans).getList(
      page: 1, perPage: 2,
      fields: 'id,plan_id,user_id',
      filter: 'user_id = "${_escapeForPbFilter(owner)}" && '
          '(plan_id = "${_escapeForPbFilter(businessId)}"'
          '${legacySystemId ? ' || id = "${_escapeForPbFilter(businessId)}"' : ''})',
      headers: {'Authorization': token},
    ).timeout(const Duration(seconds: 12));
    if (!active() || _pb.authStore.token != token) throw ClientException(statusCode: 503);
    if (result.items.isEmpty) return null;
    if (result.items.length != 1) throw ClientException(statusCode: 409);
    final row = result.items.single;
    if (row.getStringValue('user_id') != owner ||
        !DatabaseService._isLikelyPocketBaseRowId(row.id) ||
        (row.getStringValue('plan_id') != businessId &&
            !(legacySystemId && row.id == businessId))) {
      throw ClientException(statusCode: 503);
    }
    return row;
  }

  bool _isExactPlanCreateReceipt(RecordModel row, String owner, String businessId) =>
      DatabaseService._isLikelyPocketBaseRowId(row.id) &&
      row.getStringValue('user_id') == owner &&
      row.getStringValue('plan_id') == businessId;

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

  /// An optimistic card with a captured durable create can be edited before
  /// its PocketBase ID arrives. A merely painted (unstaged) card cannot.
  bool canMutateLocallyCreatedPlan(PlanningTask task) {
    final row = task.planRowIdForBackend.trim();
    if (!row.startsWith('optimistic-')) return row.isNotEmpty;
    final business = task.planRowId?.trim() ?? '';
    return business.isNotEmpty && row == 'optimistic-$business' &&
        _isCurrentPlanOwner(_userIdForWhere) &&
        _hasPendingPlanMutationForBusinessId(business) &&
        !_isOptimisticPlanDeleted(task);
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
        normalized[_planCreateAtomicTagsKey] = true;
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
    final recoveryProjection = _planRecoveryProjection(
      _findCachedPlanningTaskForEdit(originalInput, planBusinessId: businessId),
      businessId,
    );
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
          recoveryProjection: recoveryProjection,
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
      final atomicTags = body.remove(_planCreateAtomicTagsKey) == true;
      final recurring = body.remove(_planCreateRecurringOccurrenceKey) == true;
      if (body['plan_id'] != businessId) {
        fail('invalid_plan_create_identity');
        return false;
      }
      body['user_id'] = owner;
      final token = _pb.authStore.token;
      bool sameCreateSession() => active() && _pb.authStore.token == token;
      try {
        if (recurring) {
          return await _replayRecurringMaterialization(body, owner: owner, businessId: businessId,
            token: token, tagsSnapshot: tagsSnapshot, active: sameCreateSession);
        }
        final existing = await _ownedPlanMutationTarget(
          owner: owner, token: token, businessId: businessId,
          originalInput: '', active: sameCreateSession,
        );
        if (!sameCreateSession()) return false;
        if (existing == null) {
          final category = await resolveQueuedPlanCreateCategory(
            body['category_id'],
          ).timeout(const Duration(seconds: 12));
          if (!sameCreateSession()) return false;
          if (category == null) {
            fail('План пока не сохранён. Повторю автоматически.');
            return false;
          }
          body['category_id'] = category;
        }
        final replayTags = _planTagsFromSnapshot(tagsSnapshot);
        if (existing == null && tagsSnapshot is List) {
          body[kPbPlanTagsExpand] = await _pbTagRecordIdsFromTags(replayTags)
              .timeout(const Duration(seconds: 12));
        }
        if (!sameCreateSession()) return false;
        var record = existing != null
            ? await _pb.collection(PbCollections.plans).getOne(existing.id,
                expand: kPbPlanTagsExpand, headers: {'Authorization': token})
                .timeout(const Duration(seconds: 12))
            : await _pb.collection(PbCollections.plans).create(body: body,
                expand: kPbPlanTagsExpand, headers: {'Authorization': token})
                .timeout(const Duration(seconds: 12));
        if (!sameCreateSession()) return false;
        if (!_isExactPlanCreateReceipt(record, owner, businessId) ||
            (existing != null && record.id != existing.id)) {
          throw ClientException(statusCode: 503);
        }
        // A legacy create can have committed before its separate tag write.
        // Never patch tags onto a row that has not proved its exact identity.
        final currentTags = record.data[kPbPlanTagsExpand];
        if (!atomicTags && existing != null && replayTags.isNotEmpty &&
            currentTags is List && currentTags.isEmpty) {
          final ids = await _pbTagRecordIdsFromTags(replayTags)
              .timeout(const Duration(seconds: 12));
          if (!sameCreateSession()) return false;
          record = await _pb.collection(PbCollections.plans).update(
                record.id, body: {kPbPlanTagsExpand: ids},
                expand: kPbPlanTagsExpand, headers: {'Authorization': token})
              .timeout(const Duration(seconds: 12));
          if (!sameCreateSession()) return false;
          if (!_isExactPlanCreateReceipt(record, owner, businessId) ||
              record.id != existing.id) throw ClientException(statusCode: 503);
        }
        // The confirmed POST/lookup is the receipt. A passive catalog
        // refresh cannot prevent acknowledging this already persisted row.
        final tagCatalog = cachedUserTagsCatalog;
        final merged = record;
        final fromServer = _planningTaskFromPocketRecord(
          merged,
          pocketTagCatalog: tagCatalog,
        );
        if (!sameCreateSession()) return false;
        _upsertPlanInUserCache(fromServer);
        _rememberVerifiedPlanUntilListed(fromServer);
        _allPlansUserCacheFetchedAt = DateTime.now();
        // The journal receipt is still pending here. The caller clears
        // display-only state after acknowledgement, without canceling updates.
        return true;
      } on ClientException catch (e) {
        if (!sameCreateSession()) return false;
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
        if (!sameCreateSession()) return false;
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
      final token = _pb.authStore.token;
      String? pbId;
      try {
        final target = await _ownedPlanMutationTarget(
          owner: owner, token: token, businessId: businessId,
          originalInput: originalInput, active: active,
        );
        if (!active()) return false;
        if (target == null) {
          fail('resolve_failed:plans/update');
          return false;
        }
        pbId = target.id;
        // A scalar edit may never rewrite business identity. Resolve tag
        // changes before dispatch and PATCH both fields together.
        patchBody.remove('plan_id');
        List<String>? replayTagIds;
        if (tagsRaw is List) {
          replayTagIds = [
            for (final e in tagsRaw)
              if (e != null) e.toString().trim(),
          ].where((s) => s.isNotEmpty).toList();
          if (replayTagIds.any((id) => !DatabaseService._isLikelyPocketBaseRowId(id))) {
            throw ClientException(statusCode: 503);
          }
        } else if (tagsSnapshot is List) {
          replayTagIds = await _pbTagRecordIdsFromTags(
            _planTagsFromSnapshot(tagsSnapshot),
          ).timeout(const Duration(seconds: 12));
        }
        if (!active() || _pb.authStore.token != token) return false;
        if (replayTagIds != null) patchBody[kPbPlanTagsExpand] = replayTagIds;
        if (patchBody.isEmpty) return true;
        final merged = await _pb.collection(PbCollections.plans).update(
          pbId, body: patchBody, expand: kPbPlanTagsExpand,
          headers: {'Authorization': token},
        ).timeout(const Duration(seconds: 12));
        if (!active() || _pb.authStore.token != token) return false;
        if (merged.id != pbId || merged.getStringValue('user_id') != owner ||
            merged.getStringValue('plan_id') != target.getStringValue('plan_id')) {
          throw ClientException(statusCode: 503);
        }
        final taskFromServer = _planningTaskFromPocketRecord(
          merged, pocketTagCatalog: cachedUserTagsCatalog,
        );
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

    if (kind == PlanMutationOutbox.kindPlanRecurrenceSkip) {
      final token = _pb.authStore.token;
      final payload = item['payload'];
      if (payload is! Map) { fail('invalid_recurring_skip'); return false; }
      try {
        return await _replayRecurringSkip(Map<String, dynamic>.from(payload),
          owner: owner, businessId: businessId, token: token,
          active: () => active() && _pb.authStore.token == token);
      } on ClientException catch (e) {
        if (active()) {
          report(SyncDiagnosticOperation.planDelete, e.statusCode);
          if (e.statusCode == 401 || e.statusCode == 403) offlineSync.setAuthPaused(true, message: 'HTTP ${e.statusCode}');
          fail('recurrence_skip_HTTP_${e.statusCode}');
        }
        return false;
      } catch (_) {
        if (active()) fail('recurrence_skip_failed');
        return false;
      }
    }

    if (kind == PlanMutationOutbox.kindPlanDelete) {
      final token = _pb.authStore.token;
      late final String pbId;
      try {
        final target = await _ownedPlanMutationTarget(
          owner: owner, token: token, businessId: businessId,
          originalInput: originalInput, active: active,
        );
        if (!active()) return false;
        if (target == null) {
          fail('resolve_failed:plans/delete');
          return false;
        }
        pbId = target.id;
      } on ClientException catch (e) {
        if (!active()) return false;
        if (e.statusCode == 401 || e.statusCode == 403) {
          offlineSync.setAuthPaused(true, message: 'HTTP ${e.statusCode}');
        }
        fail('HTTP ${e.statusCode}');
        return false;
      } catch (_) {
        if (active()) fail('resolve_failed:plans/delete');
        return false;
      }
      try {
        if (!active()) return false;
        await _pb.collection(PbCollections.plans).delete(
          pbId, headers: {'Authorization': token},
        ).timeout(const Duration(seconds: 12));
        if (!active()) return false;
        _removePlanFromUserCache(pbId);
        _removePlanFromUserCache(originalInput);
        return true;
      } on ClientException catch (e) {
        if (!active()) return false;
        // An absent row is not cancellation proof while another client may
        // still be creating this UUID. Keep the durable tombstone for recovery.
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
          if (code == 400 || code == 422) {
          _clearOptimisticPlanDeletion(originalInput, businessId, pbId);
          notifyPlanningRefresh(scheduleNetworkRefresh: false);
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
