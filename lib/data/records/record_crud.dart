part of '../database_service.dart';

extension RecordCrudExtension on DatabaseService {
  Map<String, dynamic> _buildRecordPatchUpdates({
    String? title,
    DateTime? startTime,
    DateTime? endTime,
    int? categoryId,
    String? note,
    String? notesDeltaJson,
    String? tags,
    List<Map<String, dynamic>>? checklist,
    bool syncSourcePlan = false,
    bool clearSourcePlan = false,
    String? sourcePlanPocketRecordId,
    bool clearDeferredCategoryIntent = false,
  }) {
    var categoryForPatch = categoryId;
    var shouldPatchCategory = categoryId != null;
    String? deferredPlan;
    if (syncSourcePlan && !clearSourcePlan) {
      final sp0 = DatabaseService.pocketRelationIdOrNull(
        sourcePlanPocketRecordId,
      );
      if (sp0 != null) {
        final pc = _tryResolveCategoryIdFromSourcePlanPbIdSync(sp0);
        if (_planLocalCategoryIdIsConcrete(pc)) {
          categoryForPatch = pc;
          shouldPatchCategory = true;
        } else {
          deferredPlan = sp0;
        }
      }
    }
    final updates = <String, dynamic>{
      if (syncSourcePlan || clearDeferredCategoryIntent) _recordEditPlanCategoryIntent: deferredPlan,
    };
    if (title != null) updates['title'] = title;
    if (endTime != null) {
      updates['end_time'] = endTime.toUtc().toIso8601String();
      updates['status'] = 'stopped';
    }
    if (startTime != null) {
      updates['start_time'] = startTime.toUtc().toIso8601String();
      // Editing only the start is not a request to restart the record.
    }
    if (shouldPatchCategory && categoryForPatch != null) {
      // @DATA_MAP: records.category_id AND records.category_link are BOTH
      // PocketBase relations → categories.id (15-char). Never send business slug alone.
      final pair = _recordCategoryDualityForLocalId(categoryForPatch);
      if (pair != null) {
        updates['category_id'] = pair.relationId;
        updates['category_link'] = pair.relationId;
      } else if (categoryId != null) {
        // Explicit picker/create selection must not silently drop / Life-fallback.
        DatabaseService._log(
          'RECORD_CATEGORY_PATCH_UNRESOLVED localId=$categoryForPatch',
        );
      }
    }
    if (note != null) updates['note'] = note;
    if (notesDeltaJson != null) {
      final nd = notesDeltaJson.trim();
      if (nd.isEmpty) {
        updates['notes_delta'] = null;
      } else {
        try {
          updates['notes_delta'] = jsonDecode(nd);
        } catch (_) {
          updates['notes_delta'] = null;
        }
      }
    }
    if (tags != null) {
      final t = tags.trim();
      if (t.isNotEmpty) updates['tags'] = t;
    }
    if (checklist != null) updates['checklist'] = checklist;
    if (syncSourcePlan) {
      if (clearSourcePlan) {
        updates['source_plan_id'] = null;
      } else {
        final sp = DatabaseService.pocketRelationIdOrNull(
          sourcePlanPocketRecordId,
        );
        if (sp != null) updates['source_plan_id'] = sp;
      }
    }
    return updates;
  }

  Future<String?> writeRecord(
    String dateKey,
    String taskText, {
    int? categoryId,
    DateTime? explicitStartTime,
    DateTime? explicitEndTime,
    int? parentId,
    String? parentRecordId,
    String? sourcePlanPocketRecordId,
    String? stableCreateBusinessId,
  }) async {
    if (!_isInitialized || !_hasAuthenticatedUserId) return null;
    final owner = _pidForPbFilter;
    // Retrying an accepted local capture reuses its business UUID, not a new
    // record. Avoid duplicating an already-visible optimistic/server shadow.
    if (stableCreateBusinessId != null &&
        _cachedFlatRecords.any((row) =>
            row['record_id'] == stableCreateBusinessId)) {
      return stableCreateBusinessId;
    }
    // Each distinct submission is independent of prior in-flight writes.
    try {
      final parsed = getCleanTitleAndTags(taskText);
      final sourcePlanForPayloadEarly =
          !((parentRecordId?.trim().isNotEmpty ?? false) || parentId != null)
          ? DatabaseService.pocketRelationIdOrNull(sourcePlanPocketRecordId)
          : null;
      int? cid = categoryId;
      if (sourcePlanForPayloadEarly != null) {
        final planCat = resolveCurrentPlanCategoryForRecordStart(
          sourcePlanPocketRecordId: sourcePlanForPayloadEarly,
          uiCategoryId: categoryId,
        );
        if (_planLocalCategoryIdIsConcrete(planCat)) {
          cid = planCat;
        }
      }
      if (sourcePlanForPayloadEarly == null ||
          !_planLocalCategoryIdIsConcrete(cid)) {
        cid = identifyCategory(parsed.title)?.id ?? cid;
        cid = _resolveRecordCategoryIdWithSmartLink(parsed.title, cid);
        if (!_planLocalCategoryIdIsConcrete(cid)) {
          final inferred = _smartInferCategoryId(parsed.title);
          if (_planLocalCategoryIdIsConcrete(inferred)) {
            cid = inferred;
          }
        }
      }
      // Category hydration must never reject a user's record before it is
      // written to the offline outbox. Preserve an unresolved picker id.
      cid = _categoryIdResolvableForPbRecordPost(cid)
          ? cid : (cid ?? _resolveColdStartRecordCategoryId(null));
      final now = DatabaseService.getPlanetaryNow();
      final start = explicitStartTime ?? now;
      final explicitEnd = explicitEndTime?.toUtc();
      if (explicitEnd != null && !explicitEnd.isAfter(start.toUtc())) {
        DatabaseService._log(
          'writeRecord: explicit completed interval must have end after start',
        );
        return null;
      }
      final isExplicitCompleted = explicitEnd != null;
      final isStartingNow = explicitStartTime != null && !isExplicitCompleted;
      final status = isExplicitCompleted
          ? 'completed'
          : isStartingNow
          ? 'running'
          : (dateKey == _todayKey ? 'running' : 'completed');
      DateTime? endTime = isExplicitCompleted
          ? explicitEnd
          : isStartingNow
          ? null
          : (dateKey == _todayKey ? null : start);
      final startIso = start.toUtc().toIso8601String();
      final pr = parentRecordId?.trim();
      final hasParent = (pr != null && pr.isNotEmpty) || parentId != null;
      final sourcePlanForPayload = !hasParent
          ? DatabaseService.pocketRelationIdOrNull(sourcePlanPocketRecordId)
          : null;
      // Plan category from PocketBase must not run before primary Highlander shadow (§9 main thread).
      if (status == 'running') {
        final isPrimary = !hasParent;
        late final String runningRecordBizId;
        if (isPrimary) {
          runningRecordBizId = stableCreateBusinessId ?? DatabaseService._newClientRecordUuid();
          final runningFields = _nocoFieldsForPatch(<String, dynamic>{
            'user_id': owner,
            'record_id': runningRecordBizId,
            'status': 'running',
            'title': parsed.title,
            'start_time': startIso,
            'end_time': null,
            'category_id': _recordCategoryKeyForDurableCreate(cid),
            'type': 'record',
            'checklist': <Map<String, dynamic>>[],
            if (parsed.tags.isNotEmpty) 'tags': parsed.tags.join(','),
            'source_plan_id': ?sourcePlanForPayload,
          });
          if (pr != null && pr.isNotEmpty) {
            runningFields['parent_id'] = pr;
          } else if (parentId != null) {
            runningFields['parent_id'] = parentId.toString();
          }
          final predecessorStop = <String, String>{};
          _HighlanderRollbackToken? rollbackToken;
          final prevNet = _primaryHighlanderNetworkChain;
          final netDone = Completer<void>();
          _primaryHighlanderNetworkChain = prevNet.then((_) => netDone.future);
          try {
            final shadowPerf = Stopwatch()..start();
            var msSnap = 0;
            var msApply = 0;
            var acceptedLocally = false;
            try {
              _runBatchedRecordCacheTimelineNotifySync(() {
                final tSnap = Stopwatch()..start();
                final beforeLen = _cachedFlatRecords.length;
                final runningSnapshots =
                    _snapshotRunningRowsForHighlanderRollback();
                msSnap = tSnap.elapsedMilliseconds;
                final tApply = Stopwatch()..start();
                acceptedLocally = _startAtomicTaskSequenceApplyLocalPrimary(
                  createBody: runningFields,
                  predecessorStop: predecessorStop,
                );
                if (!acceptedLocally) return;
                clearOptimisticTimelineUi();
                final appended = _cachedFlatRecords.length > beforeLen;
                rollbackToken = _HighlanderRollbackToken(
                  runningSnapshotsByIndex: runningSnapshots,
                  appendedPendingRow: appended,
                );
                _printAtomicCheckRunningCount();
                msApply = tApply.elapsedMilliseconds;
              });
            } finally {
              if (kDebugMode) {
                debugPrint(
                  '[SHADOW_PERF] cache+notify=${shadowPerf.elapsedMilliseconds}ms '
                  '(snapshot_running=${msSnap}ms local_apply=${msApply}ms; '
                  'bottleneck=${msSnap >= msApply ? "_snapshotRunningRowsForHighlanderRollback" : "clearOptimistic+_startAtomicTaskSequenceApplyLocalPrimary+_printAtomicCheckRunningCount"})',
                );
              }
            }
            if (!acceptedLocally) {
              _brainSnackError(t(currentLocale.value, 'time_conflict'));
              if (!netDone.isCompleted) netDone.complete();
              return null;
            }
            final staged = await _enqueueHighlanderStartMutation(
              runningFields,
              // With a cold cache, "no local predecessor" is not a fact.
              // Keep capture durable and resolve after owned hydration.
              hasCapturedHandoff: predecessorStop.isNotEmpty ||
                  _lastSuccessfulRecordsNetworkFetchAt != null,
              predecessorStop: predecessorStop.isEmpty ? null : predecessorStop,
            );
            if (!staged) {
              _runBatchedRecordCacheTimelineNotifySync(() {
                if (_cachedFlatRecords.isNotEmpty &&
                    _cachedFlatRecords.last['record_id'] == runningRecordBizId) {
                  _restoreHighlanderRollbackToken(rollbackToken);
                } else {
                  _cachedFlatRecords = [
                    for (final row in _cachedFlatRecords)
                      if (row['record_id'] != runningRecordBizId) row,
                  ];
                }
              });
              _showRecordNotSavedError();
              if (!netDone.isCompleted) netDone.complete();
              return null;
            }
            unawaited(() async {
              try {
                await prevNet;
                await flushPendingRecordMutations();
              } catch (e) {
                DatabaseService._log('record outbox flush failed: $e');
              } finally {
                if (!netDone.isCompleted) netDone.complete();
              }
            }());
            return runningRecordBizId;
          } catch (e, st) {
            DatabaseService._log(
              'writeRecord primary Highlander local phase: $e',
            );
            DatabaseService._log(st.toString());
            clearOptimisticTimelineUi();
            if (!netDone.isCompleted) netDone.complete();
            rethrow;
          }
        }
        runningRecordBizId = stableCreateBusinessId ?? DatabaseService._newClientRecordUuid();
        final runningFields = _nocoFieldsForPatch(<String, dynamic>{
          'user_id': owner,
          'record_id': runningRecordBizId,
          'status': 'running',
          'title': parsed.title,
          'start_time': startIso,
          'end_time': null,
          'category_id': _recordCategoryKeyForDurableCreate(cid),
          'type': 'record',
          'checklist': <Map<String, dynamic>>[],
          if (parsed.tags.isNotEmpty) 'tags': parsed.tags.join(','),
          'source_plan_id': ?sourcePlanForPayload,
        });
        if (pr != null && pr.isNotEmpty) {
          runningFields['parent_id'] = pr;
        } else if (parentId != null) {
          runningFields['parent_id'] = parentId.toString();
        }
        if (!await _stageChildRecordHandoff(
          fields: runningFields,
          startIso: startIso,
          parentRecordId: pr,
          parentId: parentId,
        )) {
          return null;
        }
        return runningRecordBizId;
      } else {
        // A plan may be uncached/offline. Never wait for its remote category
        // before staging the completed interval; the replay resolves it.
        final cidForCompleted = cid;
        final conflict = !hasParent && endTime != null && endTime.isAfter(start)
            ? findFirstOverlappingRecordInCache(start, endTime)
            : null;
        if (conflict != null) {
          _reportRecordTimeConflict(conflict);
          return null;
        }
        final completedFields = _nocoFieldsForPatch(<String, dynamic>{
          'user_id': owner,
          'record_id': stableCreateBusinessId ?? DatabaseService._newClientRecordUuid(),
          'status': 'completed',
          'title': parsed.title,
          'start_time': startIso,
          'end_time': endTime?.toUtc().toIso8601String(),
          'category_id': _recordCategoryKeyForDurableCreate(cidForCompleted),
          'type': 'record',
          'checklist': <Map<String, dynamic>>[],
          if (parsed.tags.isNotEmpty) 'tags': parsed.tags.join(','),
          'source_plan_id': ?sourcePlanForPayload,
        });
        if (pr != null && pr.isNotEmpty) {
          completedFields['parent_id'] = pr;
        } else if (parentId != null) {
          completedFields['parent_id'] = parentId.toString();
        }
        _appendPendingRecordCreateShadow(completedFields);
        final staged = await _enqueueRecordCreateMutation(completedFields);
        if (!staged) {
          final businessId = completedFields['record_id'];
          _cachedFlatRecords = [
            for (final row in _cachedFlatRecords)
              if (row['record_id'] != businessId) row,
          ];
          _notifyTimelineAfterRecordCacheMutation();
          _showRecordNotSavedError();
          return null;
        }
        unawaited(flushPendingRecordMutations());
        return completedFields['record_id'] as String;
      }
    } catch (e, st) {
      DatabaseService._log('writeRecord failed: $e');
      DatabaseService._log(st);
      final isChildPost =
          (parentRecordId?.trim().isNotEmpty ?? false) || parentId != null;
      if (!isChildPost) {
        clearOptimisticTimelineUi();
      }
      return null;
    }
  }

  /// In-memory cache patch so timeline UI can refresh immediately when the record sheet closes.
  RecordOptimisticApplyResult applyOptimisticRecordRowEdit({
    required String recordId,
    String? title,
    DateTime? startTime,
    DateTime? endTime,
    int? categoryId,
    String? note,
    String? notesDeltaJson,
    String? tags,
    List<Map<String, dynamic>>? checklist,
    bool syncSourcePlan = false,
    bool clearSourcePlan = false,
    String? sourcePlanPocketRecordId,
  }) {
    const noop = RecordOptimisticApplyResult(
      updatedFlatCache: false,
      updatedPendingMap: false,
      categoryApplied: false,
    );
    if (!_isInitialized || !_hasAuthenticatedUserId) return noop;
    final originalInput = recordId.trim();
    if (originalInput.isEmpty) return noop;
    final resolved =
        _tryResolveRecordIdFromCacheOnly(originalInput) ?? originalInput;
    var updatedFlat = false;
    var updatedPending = false;
    var categoryApplied = false;
    String? dayKey;
    Map<String, dynamic>? beforeRow, expectedRow, beforePending, expectedPending;

    final idx = _indexOfCachedRecordRow(resolved, originalInput);
    if (idx >= 0) {
      final row = _cachedFlatRecords[idx];
      beforeRow = Map<String, dynamic>.from(row);
      if (title != null) row['title'] = title;
      final storedStart = CategoryServiceExtension._parseDateTimeUtc(
        row['start_time'] ?? row['startTime'],
      );
      final storedEnd = CategoryServiceExtension._parseDateTimeUtc(
        row['end_time'] ?? row['endTime'],
      );
      final effectiveStart = startTime?.toUtc() ?? storedStart;
      final effectiveEnd = endTime?.toUtc() ?? storedEnd;
      final hasTimePatch = startTime != null || endTime != null;
      final invalidTimePatch =
          hasTimePatch &&
          effectiveStart != null &&
          effectiveEnd != null &&
          !effectiveEnd.isAfter(effectiveStart);
      final timeConflict = hasTimePatch && _findRecordIntervalExpansionConflict(
        row: row, id: originalInput, oldStart: storedStart, oldEnd: storedEnd,
        newStart: effectiveStart, newEnd: effectiveEnd,
      ) != null;
      if (invalidTimePatch || timeConflict) {
        DatabaseService._log(
          'applyOptimisticRecordRowEdit: rejected invalid interval end<=start record=$originalInput',
        );
      } else {
        if (startTime != null) {
          row['start_time'] = startTime.toUtc().toIso8601String();
        }
        if (endTime != null) {
          row['end_time'] = endTime.toUtc().toIso8601String();
          row['status'] = 'stopped';
          row['_localRecordExplicitEnd'] = true;
        }
      }
      var resolvedCategoryId = categoryId;
      var shouldWriteCategory = categoryId != null;
      if (syncSourcePlan && !clearSourcePlan) {
        final sp = DatabaseService.pocketRelationIdOrNull(
          sourcePlanPocketRecordId,
        );
        if (sp != null) {
          final ic = _tryResolveCategoryIdFromSourcePlanPbIdSync(sp);
          if (_planLocalCategoryIdIsConcrete(ic)) {
            resolvedCategoryId = ic;
            shouldWriteCategory = true;
          }
        }
      }
      if (shouldWriteCategory && resolvedCategoryId != null) {
        categoryApplied =
            _applyLocalRecordCategoryDualityToRow(row, resolvedCategoryId) ||
            categoryApplied;
      }
      if (note != null) row['note'] = note;
      if (notesDeltaJson != null) row['notes_delta'] = notesDeltaJson;
      if (tags != null) {
        final t = tags.trim();
        if (t.isNotEmpty) row['tags'] = t;
      }
      if (checklist != null) row['checklist'] = checklist;
      if (syncSourcePlan) {
        if (clearSourcePlan) {
          row['source_plan_id'] = null;
        } else {
          final sp = DatabaseService.pocketRelationIdOrNull(
            sourcePlanPocketRecordId,
          );
          if (sp != null) row['source_plan_id'] = sp;
        }
      }
      row['_localRecordEditRevision'] = ++_recordEditProjectionRevision;
      expectedRow = Map<String, dynamic>.from(row);
      updatedFlat = true;
      dayKey ??= _recordEditCalendarDayKeyFromRow(row);
    }

    final pend = _optimisticPendingStartRecordMap;
    if (pend != null &&
        _pendingStartRecordMatchesKey(pend, originalInput, resolved)) {
      beforePending = Map<String, dynamic>.from(pend);
      if (title != null) pend['title'] = title;
      if (startTime != null) {
        pend['startTime'] = startTime.toUtc();
      }
      if (endTime != null) {
        pend['endTime'] = endTime.toUtc();
        pend['status'] = 'stopped';
        pend['_localRecordExplicitEnd'] = true;
      }
      var resolvedCategoryId = categoryId;
      var shouldWriteCategory = categoryId != null;
      if (syncSourcePlan && !clearSourcePlan) {
        final sp = DatabaseService.pocketRelationIdOrNull(
          sourcePlanPocketRecordId,
        );
        if (sp != null) {
          final ic = _tryResolveCategoryIdFromSourcePlanPbIdSync(sp);
          if (_planLocalCategoryIdIsConcrete(ic)) {
            resolvedCategoryId = ic;
            shouldWriteCategory = true;
          }
        }
      }
      if (shouldWriteCategory && resolvedCategoryId != null) {
        categoryApplied =
            _applyTimelineRecordMapCategory(pend, resolvedCategoryId) ||
            categoryApplied;
      }
      if (note != null) pend['note'] = note;
      if (notesDeltaJson != null) pend['notes_delta'] = notesDeltaJson;
      if (checklist != null) pend['checklist'] = checklist;
      pend['_localRecordEditRevision'] = ++_recordEditProjectionRevision;
      expectedPending = Map<String, dynamic>.from(pend);
      updatedPending = true;
      dayKey ??= (pend['calendarDayStr'] ?? '').toString().trim();
      _optimisticPendingStartRecordMap = pend;
    }

    if (updatedFlat || updatedPending) {
      _invalidateTimelineReadCachesAfterRecordEdit(
        dayKey: dayKey?.isNotEmpty == true ? dayKey : null,
      );
      _notifyTimelineAfterRecordCacheMutation();
    }

    return RecordOptimisticApplyResult(
      updatedFlatCache: updatedFlat,
      updatedPendingMap: updatedPending,
      categoryApplied: categoryApplied,
      beforeRow: beforeRow, expectedRow: expectedRow,
      beforePending: beforePending, expectedPending: expectedPending,
    );
  }

  String? _cachedRecordSourcePlanId(Map<String, dynamic> row) {
    final raw =
        normalizeLinkScalar(row['source_plan_id']) ?? row['source_plan_id'];
    return DatabaseService.pocketRelationIdOrNull(raw?.toString());
  }

  /// Returns true when category fields were written.
  bool _applyLocalRecordCategoryDualityToRow(
    Map<String, dynamic> row,
    int categoryId,
  ) {
    final pair = _recordCategoryDualityForLocalId(categoryId);
    if (pair == null) return false;
    row['category_id'] = pair.relationId;
    row['category_link'] = pair.relationId;
    row['categoryId'] = categoryId;
    row['_expanded_category'] = <String, dynamic>{
      'id': pair.relationId,
      'category_id': pair.businessId,
      'name': getCategoryRuleById(categoryId)?.name,
    };
    return true;
  }

  String? _recordEditCalendarDayKeyFromRow(Map<String, dynamic> row) {
    final stUtc = CategoryServiceExtension._parseDateTimeUtc(row['start_time']);
    if (stUtc != null) {
      return _timelineDeviceLocalDayKeyFromUtc(stUtc);
    }
    final timelineStart = row['startTime'];
    if (timelineStart is DateTime) {
      return _timelineDeviceLocalDayKeyFromUtc(timelineStart.toUtc());
    }
    final cd = (row['calendarDayStr'] ?? '').toString().trim();
    if (cd.length >= 10) return cd.substring(0, 10);
    return null;
  }

  /// True when [localCategoryId] can be written to records.category_id / category_link.
  bool canResolveRecordCategoryForPbPatch(int? localCategoryId) {
    return _recordCategoryDualityForLocalId(localCategoryId) != null;
  }

  /// Dual PB relation fields for an explicit local category selection (PATCH body).
  ({String categoryId, String categoryLink})? recordDualCategoryRelationFields(
    int? localCategoryId,
  ) {
    final pair = _recordCategoryDualityForLocalId(localCategoryId);
    if (pair == null) return null;
    return (categoryId: pair.relationId, categoryLink: pair.relationId);
  }

  /// Visible local category id for a record key (flat cache, then pending map).
  int? visibleRecordCategoryLocalIdForKey(String recordKey) {
    final key = recordKey.trim();
    if (key.isEmpty) return null;
    final resolved = _tryResolveRecordIdFromCacheOnly(key) ?? key;
    final idx = _indexOfCachedRecordRow(resolved, key);
    if (idx >= 0) {
      return categoryIdFromRecordRow(_cachedFlatRecords[idx]);
    }
    final pend = _optimisticPendingStartRecordMap;
    if (pend != null && _pendingStartRecordMatchesKey(pend, key, resolved)) {
      return resolvedCategoryIdForRecord(pend);
    }
    return null;
  }

  void _applyCachedRecordCategoryAt(int index, int categoryId) {
    if (index < 0 || index >= _cachedFlatRecords.length) return;
    _applyLocalRecordCategoryDualityToRow(
      _cachedFlatRecords[index],
      categoryId,
    );
  }

  void _propagatePlanAutoCategoryToLoadedLinkedRecords({
    required String planPocketId,
    required int oldCategoryId,
    required int newCategoryId,
  }) {
    final planId = DatabaseService.pocketRelationIdOrNull(planPocketId);
    if (planId == null) return;
    if (!_planLocalCategoryIdIsConcrete(oldCategoryId) ||
        !_planLocalCategoryIdIsConcrete(newCategoryId) ||
        oldCategoryId == newCategoryId) {
      return;
    }
    final targets =
        <
          ({
            int index,
            String originalInput,
            String businessId,
            String? pbId,
            Map<String, dynamic> rollback,
          })
        >[];
    for (var i = 0; i < _cachedFlatRecords.length; i++) {
      final row = _cachedFlatRecords[i];
      if (_cachedRecordSourcePlanId(row) != planId) continue;
      final current = categoryIdFromRecordRow(row);
      if (current != oldCategoryId) continue;
      final pbId = _pbSystemIdFromCachedRecordRow(row);
      final biz = (row['record_id'] ?? '').toString().trim();
      final original = (pbId != null && pbId.isNotEmpty) ? pbId : biz;
      if (original.isEmpty || biz.isEmpty) continue;
      targets.add((
        index: i,
        originalInput: original,
        businessId: biz,
        pbId: pbId,
        rollback: Map<String, dynamic>.from(row),
      ));
    }
    if (targets.isEmpty) return;
    for (final t in targets) {
      _applyCachedRecordCategoryAt(t.index, newCategoryId);
    }
    _notifyTimelineAfterRecordCacheMutation();
    for (final t in targets) {
      unawaited(
        _patchLoadedLinkedRecordCategory(
          originalInput: t.originalInput,
          businessId: t.businessId,
          pocketBaseId: t.pbId,
          expectedRow: Map<String, dynamic>.from(_cachedFlatRecords[t.index]),
          rollbackRow: t.rollback,
          newCategoryId: newCategoryId,
        ),
      );
    }
  }

  Future<void> _patchLoadedLinkedRecordCategory({
    required String originalInput,
    required String businessId,
    required String? pocketBaseId,
    required Map<String, dynamic> expectedRow,
    required Map<String, dynamic> rollbackRow,
    required int newCategoryId,
  }) async {
    final owner = _pidForPbFilter;
    final pair = _recordCategoryDualityForLocalId(newCategoryId);
    if (pair == null) {
      _restoreRecordIfUnchanged(rollbackRow, expectedRow);
      return;
    }
    final ok = await _stageRecordEdit(
      owner: owner, originalInput: originalInput, businessId: businessId,
      pocketBaseId: pocketBaseId,
      fields: {'category_id': pair.relationId, 'category_link': pair.relationId,
        _recordEditPlanCategoryIntent: null},
    );
    if (!ok && _userIdForWhere == owner) {
      _restoreRecordIfUnchanged(rollbackRow, expectedRow);
      AppSnack.failed();
    }
  }

  Future<TimelineRecord?> updateRecord({
    required String recordId,
    String? title,
    DateTime? startTime,
    DateTime? endTime,
    int? categoryId,
    String? note,
    String? notesDeltaJson,
    /// Comma-separated tag **names** (@DATA_MAP `records.tags` string). Omitted when null or blank.
    String? tags,
    List<Map<String, dynamic>>? checklist,
    bool syncSourcePlan = false,
    bool clearSourcePlan = false,
    String? sourcePlanPocketRecordId,
    bool bypassConflictCheck = false,
    bool alreadyAppliedOptimistically = false,
    RecordOptimisticApplyResult? optimisticApply,
  }) async {
    if (!_isInitialized || !_hasAuthenticatedUserId) return null;
    final owner = _pidForPbFilter;
    final originalInput = recordId.trim();
    if (originalInput.isEmpty || !_isCurrentRecordCreateOwner(owner)) return null;
    final businessId = _outboxBusinessIdForRecord(originalInput);
    var applied = optimisticApply;
    try {
      final cacheRid =
          _tryResolveRecordIdFromCacheOnly(originalInput) ?? originalInput;
      final existingIndex = _indexOfCachedRecordRow(cacheRid, originalInput);
      final pending = _optimisticPendingStartRecordMap;
      final liveRow = existingIndex >= 0 ? _cachedFlatRecords[existingIndex] :
          (pending != null && _pendingStartRecordMatchesKey(pending, originalInput, cacheRid)
              ? pending : null);
      if (liveRow == null || liveRow['user_id']?.toString() != owner) {
        _rollbackRecordEdit(applied);
        AppSnack.failed();
        return null;
      }
      final existingRow = optimisticApply?.beforeRow ?? optimisticApply?.beforePending ?? liveRow;
      if (startTime != null || endTime != null) {
        final storedStart = CategoryServiceExtension._parseDateTimeUtc(
          existingRow['start_time'] ?? existingRow['startTime'],
        );
        final storedEnd = CategoryServiceExtension._parseDateTimeUtc(
          existingRow['end_time'] ?? existingRow['endTime'],
        );
        final effectiveStart = startTime?.toUtc() ?? storedStart;
        final effectiveEnd = endTime?.toUtc() ?? storedEnd;
        if (effectiveStart != null &&
            effectiveEnd != null &&
            !effectiveEnd.isAfter(effectiveStart)) {
          DatabaseService._log(
            'updateRecord: rejected invalid interval end<=start record=$originalInput',
          );
          _rollbackRecordEdit(applied);
          return null;
        }
        final conflict = _findRecordIntervalExpansionConflict(
                row: existingRow,
                id: originalInput,
                oldStart: storedStart,
                oldEnd: storedEnd,
                newStart: effectiveStart,
                newEnd: effectiveEnd,
              );
        if (conflict != null) {
          _reportRecordTimeConflict(conflict);
          _rollbackRecordEdit(applied);
          return null;
        }
      }
      final oldCategoryId = categoryIdFromRecordRow(existingRow);
      final autoCategoryId = _resolveCategoryIdForEditedTitle(
        newTitle: title,
        oldTitle: existingRow['title']?.toString(),
        currentCategoryId: oldCategoryId,
        manualCategoryChanged: categoryId != null || syncSourcePlan,
      );
      final effectiveCategoryId = categoryId ?? autoCategoryId;
      final updates = _buildRecordPatchUpdates(
        title: title,
        startTime: startTime,
        endTime: endTime,
        categoryId: effectiveCategoryId,
        clearDeferredCategoryIntent: effectiveCategoryId != null && effectiveCategoryId != oldCategoryId,
        note: note,
        notesDeltaJson: notesDeltaJson,
        tags: tags,
        checklist: checklist,
        syncSourcePlan: syncSourcePlan,
        clearSourcePlan: clearSourcePlan,
        sourcePlanPocketRecordId: sourcePlanPocketRecordId,
      );
      if (_userIdForWhere != owner) return null;
      if (effectiveCategoryId != null && !updates.containsKey('category_id') &&
          updates[_recordEditPlanCategoryIntent] is! String) {
        _rollbackRecordEdit(applied);
        AppSnack.failed();
        return null;
      }
      if (updates.isEmpty) {
        return _timelineRecordFromCacheInput(originalInput);
      }
      if (!alreadyAppliedOptimistically) {
        applied = applyOptimisticRecordRowEdit(
        recordId: originalInput,
        title: title,
        startTime: startTime,
        endTime: endTime,
        categoryId: effectiveCategoryId,
        note: note,
        notesDeltaJson: notesDeltaJson,
        tags: tags,
        checklist: checklist,
        syncSourcePlan: syncSourcePlan,
        clearSourcePlan: clearSourcePlan,
        sourcePlanPocketRecordId: sourcePlanPocketRecordId,
        );
      }
      final shadowRid = _tryResolveRecordIdFromCacheOnly(originalInput);
      final accepted = await _stageRecordEdit(
        owner: owner, originalInput: originalInput, businessId: businessId,
        pocketBaseId: shadowRid, fields: updates,
        optimisticRevision: applied?.expectedRow?['_localRecordEditRevision'] ??
            applied?.expectedPending?['_localRecordEditRevision'],
      );
      if (_userIdForWhere != owner) return null;
      if (!accepted) {
        _rollbackRecordEdit(applied);
        AppSnack.failed();
        return null;
      }
      if (autoCategoryId != null &&
          oldCategoryId != null &&
          oldCategoryId != autoCategoryId) {
        final sourcePlanId = _cachedRecordSourcePlanId(existingRow);
        if (sourcePlanId != null) {
          unawaited(
            _propagateRecordAutoCategoryToLinkedPlan(
              planPocketId: sourcePlanId,
              oldCategoryId: oldCategoryId,
              newCategoryId: autoCategoryId,
            ),
          );
        }
      }
      return _timelineRecordFromCacheInput(originalInput);
    } catch (_) {
      if (_userIdForWhere != owner) return null;
      _rollbackRecordEdit(applied);
      AppSnack.failed();
      return null;
    }
  }

  /// Link accepts the local journal before the remote identity/category lookup.
  Future<bool> patchRecordSourcePlanLink({
    required String recordId,
    required String sourcePlanPocketRecordId,
  }) async {
    if (DatabaseService.pocketRelationIdOrNull(sourcePlanPocketRecordId) == null) return false;
    return await updateRecord(recordId: recordId, syncSourcePlan: true,
        sourcePlanPocketRecordId: sourcePlanPocketRecordId) != null;
  }

  /// Alias for [updateRecord] (PocketBase row PATCH by record id).
  Future<TimelineRecord?> patchRecord({
    required String recordId,
    String? title,
    DateTime? startTime,
    DateTime? endTime,
    int? categoryId,
    String? note,
    String? notesDeltaJson,
    String? tags,
    List<Map<String, dynamic>>? checklist,
    bool syncSourcePlan = false,
    bool clearSourcePlan = false,
    String? sourcePlanPocketRecordId,
    bool bypassConflictCheck = false,
  }) => updateRecord(
    recordId: recordId,
    title: title,
    startTime: startTime,
    endTime: endTime,
    categoryId: categoryId,
    note: note,
    notesDeltaJson: notesDeltaJson,
    tags: tags,
    checklist: checklist,
    syncSourcePlan: syncSourcePlan,
    clearSourcePlan: clearSourcePlan,
    sourcePlanPocketRecordId: sourcePlanPocketRecordId,
    bypassConflictCheck: bypassConflictCheck,
  );

  Future<bool> deleteRecordByDocId(String recordId) async {
    if (!_isInitialized || !_hasAuthenticatedUserId) return false;
    final owner = _pidForPbFilter;
    final originalInput = recordId.trim();
    if (originalInput.isEmpty) return false;
    final businessId = _outboxBusinessIdForRecord(originalInput);
    final resolved = _tryResolveRecordIdFromCacheOnly(originalInput) ?? originalInput;
    final pbId = DatabaseService._isLikelyPocketBaseRowId(resolved) ? resolved : null;
    final keys = _collectRecordKeysFromCache(originalInput)..add(businessId);
    final newlyHidden = <String>{};
    for (final k in keys) {
      if (k.isNotEmpty && _optimisticDeletedKeys.add(k)) newlyHidden.add(k);
    }
    _notifyTimelineAfterRecordCacheMutation();
    final staged = await _enqueueRecordDeleteMutation(
      owner: owner, originalInput: originalInput, businessId: businessId,
      pocketBaseId: pbId,
    );
    if (!staged) {
      if (_userIdForWhere == owner) {
        _optimisticDeletedKeys.removeAll(newlyHidden);
        _notifyTimelineAfterRecordCacheMutation();
        AppSnack.failed();
      }
      return false;
    }
    if (_userIdForWhere == owner) {
      AppSnack.deleted();
      unawaited(flushPendingRecordMutations());
    }
    return true;
  }

  Future<void> deleteRecord(String recordId) async {
    await deleteRecordByDocId(recordId);
  }

  Future<void> updateRecordChecklist(
    String recordId,
    List<Map<String, dynamic>> checklist,
  ) async {
    if (!_isInitialized || !_hasAuthenticatedUserId) return;
    final originalInput = recordId.trim();
    if (originalInput.isEmpty) return;
    unawaited(updateRecord(recordId: originalInput, checklist: checklist));
  }
}
