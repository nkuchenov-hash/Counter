part of '../database_service.dart';
bool _planMutationRetriableHttpCode(int code) {
  if (code == 401 || code == 403 || code == 404) return false;
  if (code == 400 || code == 422) return false;
  if (code >= 200 && code < 300) return false;
  return true;
}
extension PlanOutboxSyncExtension on DatabaseService {
  /// Drains queued PocketBase **plans** mutations (offline outbox). Safe to call from [SyncManager].
  Future<void> flushPendingPlanMutations() async {
    if (!_isInitialized || !_hasAuthenticatedUserId) return;
    if (!_isPlansTableConfigured) return;
    if (_planMutationOutboxFlushInFlight) return;
    if (offlineSync.authPaused) return;
    final sessionProfile = currentProfileId;
    final sessionToken = _pb.authStore.token;
    bool sameSession() => currentProfileId == sessionProfile &&
        _pb.authStore.token == sessionToken;
    _planMutationOutboxFlushInFlight = true;
    offlineSync.setSyncing(true);
    try {
      await ensurePocketBaseReady();
      if (_pbHttpBackoffActive) return;
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      final snapshot = await PlanMutationOutbox.load(prefs);
      if (snapshot.isEmpty) return;
      var allSynced = true;
      for (final raw in snapshot) {
        final item = Map<String, dynamic>.from(raw);
        final scoped = item[PlanMutationOutbox.draftOwnerKey] != null;
        if (scoped && !sameSession()) break;
        if (!PlanMutationOutbox.visibleToOwner(item, sessionProfile)) continue;
        final receipt = PlanMutationOutbox.receiptForItem(item);
        _rememberPendingPlanMutation(receipt);
        // The direct creation path owns this business ID until POST finishes.
        // Never race its write-ahead outbox replay against the original POST.
        if (receipt != null &&
            item['kind'] == PlanMutationOutbox.kindPlanCreate &&
            _directPlanCreatesInFlight.contains(receipt.businessId)) {
          allSynced = false;
          break; // normal in-flight work, not a failed mutation
        }
        final ok = await _flushOnePlanOutboxEntry(
          item, prefs, canContinue: scoped ? sameSession : null,
        );
        if (scoped && !sameSession()) break;
        if (ok) {
          final removed = await _acknowledgePlanMutation(receipt);
          if (scoped && !sameSession()) break;
          if (removed && receipt != null &&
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
        allSynced = false;
        await PlanMutationOutbox.markRetryIfCurrent(
          prefs,
          receipt,
          lastError: offlineSync.lastError ?? 'sync_failed',
        );
        break;
      }
      if (allSynced) offlineSync.clearErrors();
      await offlineSync.refreshPendingCount();
    } finally {
      offlineSync.setSyncing(false);
      _planMutationOutboxFlushInFlight = false;
    }
  }

  /// Alias for [flushPendingPlanMutations].
  Future<void> flushPendingPlanCreates() => flushPendingPlanMutations();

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
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      await PlanMutationOutbox.removePendingForBusinessId(prefs, businessId);
      _pendingPlanMutationRevisionByBusinessId.remove(businessId.trim());
      unawaited(offlineSync.refreshPendingCount());
    } catch (e) {
      DatabaseService._log('PLAN_OUTBOX_CANCEL: $e');
    }
  }

  void _rememberPendingPlanMutation(PlanMutationReceipt? receipt) {
    if (receipt == null) return;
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
      if (removed) {
        // Revisions are per operation, not per business ID: both create
        // and update can independently have revision 1.
        final queue = await PlanMutationOutbox.load(prefs);
        final remaining = queue
            .where((item) => item['businessId'] == receipt.businessId)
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
    try {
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
          error: error,
          syncStatus: syncStatus,
        ),
        if (draftOwner != null) PlanMutationOutbox.draftOwnerKey: draftOwner,
        },
      );
      _rememberPendingPlanMutation(receipt);
      unawaited(offlineSync.refreshPendingCount());
      return receipt;
    } catch (e) {
      DatabaseService._log('PLAN_OUTBOX_ENQUEUE create: $e');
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
    final caller = currentProfileId;
    final token = _pocketBase?.authStore.token;
    try {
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
          pocketBaseId: pocketBaseId?.trim(),
          originalQueryId: originalInput.trim(),
          tagsLinkPbIds: tagsLinkPbIds,
          error: error,
          syncStatus: syncStatus,
        ),
        canMutateDraft: (owner) => owner == caller &&
            owner == currentProfileId && token == _pocketBase?.authStore.token,
      );
      _rememberPendingPlanMutation(receipt);
      unawaited(offlineSync.refreshPendingCount());
      return receipt;
    } catch (e) {
      DatabaseService._log('PLAN_OUTBOX_ENQUEUE update: $e');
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
    final caller = currentProfileId;
    final token = _pocketBase?.authStore.token;
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      if (businessId.trim().isEmpty) return null;
      final receipt = await PlanMutationOutbox.enqueue(
        prefs,
        PlanMutationOutbox.newPlanDeleteItem(
          businessId: businessId.trim(),
          pocketBaseId: pocketBaseId?.trim(),
          originalQueryId: originalInput.trim(),
          error: error,
          syncStatus: syncStatus,
        ),
        canMutateDraft: (owner) => owner == caller &&
            owner == currentProfileId && token == _pocketBase?.authStore.token,
      );
      _rememberPendingPlanMutation(receipt);
      unawaited(offlineSync.refreshPendingCount());
      return receipt;
    } catch (e) {
      DatabaseService._log('PLAN_OUTBOX_ENQUEUE delete: $e');
      return null;
    }
  }

  Future<bool> _flushOnePlanOutboxEntry(
    Map<String, dynamic> item,
    SharedPreferences prefs, {
    bool Function()? canContinue,
  }) async {
    bool active() => canContinue?.call() ?? true;
    if (!active()) return false;
    final report = _captureSyncFailure();
    final kind = (item['kind'] ?? '').toString();
    final businessId = (item['businessId'] ?? '').toString().trim();
    final originalInput = (item['originalQueryId'] ?? businessId)
        .toString()
        .trim();

    if (kind == PlanMutationOutbox.kindPlanCreate) {
      final wrapped = item['payload'];
      if (wrapped is! Map) return true;
      final body = Map<String, dynamic>.from(wrapped);
      final tagsSnapshot = body.remove(
        PlanMutationOutbox.payloadTagsSnapshotKey,
      );
      body['user_id'] = _pidForPbFilter;
      try {
        final existingId = await _fetchPbPlanSysIdByPlanIdField(businessId);
        if (existingId == null || existingId.isEmpty) {
          final category = await resolveQueuedPlanCreateCategory(
            body['category_id'],
          );
          if (category == null) {
            offlineSync.setLastError('План пока не сохранён. Повторю автоматически.');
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
          await _syncPlanTagsPocket(record.id, replayTags);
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
        offlineSync.setLastError('Не удалось завершить сохранение плана.');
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
        if (_planMutationRetriableHttpCode(0)) {
          offlineSync.setLastError('$e');
          DatabaseService.logSyncFlushFailure(
            collection: PbCollections.plans,
            operation: PlanMutationOutbox.kindPlanCreate,
            businessId: businessId,
            message: e.toString(),
          );
          return false;
        }
        return true;
      }
    }

    if (kind == PlanMutationOutbox.kindPlanUpdate) {
      final wrapped = item['payload'];
      if (wrapped is! Map) return true;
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
        final cached = _tryResolvePlanPbIdFromCacheOnly(
          originalInput,
          planBusinessId: businessId,
        );
        if (cached == null || cached.isEmpty) {
          DatabaseService.logSyncFlushFailure(
            collection: PbCollections.plans,
            operation: PlanMutationOutbox.kindPlanUpdate,
            businessId: businessId,
            message: 'dropped_stale_no_cache',
          );
          return true;
        }
        offlineSync.setLastError('resolve_failed:plans/update');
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
        if (code == 404) {
          _removePlanFromUserCache(pbId);
          _removePlanFromUserCache(originalInput);
          notifyPlanningRefresh(scheduleNetworkRefresh: false);
          return true;
        }
        if (code == 401 || code == 403) {
          offlineSync.setAuthPaused(true, message: 'HTTP $code');
          return false;
        }
        if (_planMutationRetriableHttpCode(code)) {
          offlineSync.setLastError('HTTP $code');
          DatabaseService.logSyncFlushFailure(
            collection: PbCollections.plans,
            operation: PlanMutationOutbox.kindPlanUpdate,
            businessId: businessId,
            pocketBaseId: pbId,
            httpStatus: code,
            message: e.response['message']?.toString(),
          );
          return false;
        }
        return true;
      } catch (e) {
        if (!active()) return false;
        report(SyncDiagnosticOperation.planUpdate);
        if (_planMutationRetriableHttpCode(0)) {
          offlineSync.setLastError('$e');
          DatabaseService.logSyncFlushFailure(
            collection: PbCollections.plans,
            operation: PlanMutationOutbox.kindPlanUpdate,
            businessId: businessId,
            pocketBaseId: pbId,
            message: e.toString(),
          );
          return false;
        }
        return true;
      }
    }

    if (kind == PlanMutationOutbox.kindPlanDelete) {
      final pbId = await _resolvePlanPbIdForOutboxReplay(
        businessId: businessId,
        pocketBaseId: (item['pocketBaseId'] ?? '').toString(),
        originalQueryId: originalInput,
      );
      if (!active()) return false;
      if (pbId == null || pbId.isEmpty) return true;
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
        if (_planMutationRetriableHttpCode(code)) {
          offlineSync.setLastError('HTTP $code');
          DatabaseService.logSyncFlushFailure(
            collection: PbCollections.plans,
            operation: PlanMutationOutbox.kindPlanDelete,
            businessId: businessId,
            pocketBaseId: pbId,
            httpStatus: code,
            message: e.response['message']?.toString(),
          );
          return false;
        }
        return true;
      } catch (e) {
        if (!active()) return false;
        report(SyncDiagnosticOperation.planDelete);
        if (_planMutationRetriableHttpCode(0)) {
          offlineSync.setLastError('$e');
          DatabaseService.logSyncFlushFailure(
            collection: PbCollections.plans,
            operation: PlanMutationOutbox.kindPlanDelete,
            businessId: businessId,
            pocketBaseId: pbId,
            message: e.toString(),
          );
          return false;
        }
        return true;
      }
    }
    return true;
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
    final scalarBody = Map<String, dynamic>.from(patchBody);
    scalarBody.remove('user_id');
    try {
      if (scalarBody.isNotEmpty) {
        await _pb
            .collection(PbCollections.plans)
            .update(resolvedPbId, body: scalarBody);
      }
      if (tags != null) {
        await _syncPlanTagsPocket(resolvedPbId, tags);
      }
      final tagCatalog = await _fetchPlanAndListTagCatalog();
      final merged = await _pb
          .collection(PbCollections.plans)
          .getOne(resolvedPbId, expand: kPbPlanTagsExpand);
      final taskFromServer = _planningTaskFromPocketRecord(
        merged,
        pocketTagCatalog: tagCatalog,
      );
      _upsertPlanInUserCache(taskFromServer);
      _allPlansUserCacheFetchedAt = DateTime.now();
      final acknowledged = await _acknowledgePlanMutation(writeAheadReceipt);
      if (acknowledged) {
        clearOptimisticPlanningForPlanRow(originalInput);
        clearOptimisticPlanningForPlanRow(resolvedPbId);
      }
      notifyPlanningRefresh(scheduleNetworkRefresh: false);
      return true;
    } on ClientException catch (e) {
      final code = e.statusCode;
      if (code == 404) {
        final acknowledged = await _acknowledgePlanMutation(writeAheadReceipt);
        if (acknowledged) {
          _removePlanFromUserCache(resolvedPbId);
          _removePlanFromUserCache(originalInput);
        }
        notifyPlanningRefresh(scheduleNetworkRefresh: false);
        if (!suppressAppSnack) AppSnack.failed();
        return false;
      }
      if (code == 401 || code == 403) {
        offlineSync.setAuthPaused(true, message: 'HTTP $code');
        if (!suppressAppSnack) AppSnack.failed();
        return true;
      }
      if (_planMutationRetriableHttpCode(code)) {
        offlineSync.setConnectivityOffline(true);
        return true;
      }
      await _acknowledgePlanMutation(writeAheadReceipt);
      if (!suppressAppSnack) AppSnack.failed();
      return false;
    } catch (e, st) {
      DatabaseService._log('PATCH_PLAN_NETWORK: $e');
      DatabaseService._log(st.toString());
      if (_planMutationRetriableHttpCode(0)) {
        offlineSync.setConnectivityOffline(true);
        return true;
      }
      await _acknowledgePlanMutation(writeAheadReceipt);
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
    final receipt = await _enqueuePlanDeleteMutation(
      originalInput: originalInput,
      businessId: businessId,
      pocketBaseId: resolvedPbId,
    );
    if (receipt == null) {
      _clearOptimisticPlanDeletion(originalInput, businessId, resolvedPbId);
      notifyPlanningRefresh(scheduleNetworkRefresh: false);
      return (ok: false, queued: false);
    }
    if (receipt.draftOwner != null) {
      unawaited(flushPendingPlanMutations());
      return (ok: true, queued: true);
    }
    try {
      await _pb.collection(PbCollections.plans).delete(resolvedPbId);
      await _acknowledgePlanMutation(receipt);
      _removePlanFromUserCache(originalInput);
      _removePlanFromUserCache(resolvedPbId);
      clearOptimisticPlanningForPlanRow(originalInput);
      clearOptimisticPlanningForPlanRow(resolvedPbId);
      _clearOptimisticPlanDeletion(originalInput, businessId, resolvedPbId);
      notifyPlanningRefresh(scheduleNetworkRefresh: false);
      _notifyTimelineAfterRecordCacheMutation();
      return (ok: true, queued: false);
    } on ClientException catch (e) {
      final code = e.statusCode;
      if (code == 404) {
        await _acknowledgePlanMutation(receipt);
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
      DatabaseService._log('DELETE_PLAN_NETWORK: $e');
      DatabaseService._log(st.toString());
      if (_planMutationRetriableHttpCode(0)) {
        offlineSync.setConnectivityOffline(true);
        return (ok: true, queued: true);
      }
    }
    // Validation failure: restore active UI; do not retain a doomed delete.
    await _acknowledgePlanMutation(receipt);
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
