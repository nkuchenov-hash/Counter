part of '../database_service.dart';

// Serialize PATCH writes per record. Network writes dispatched by rapid Notes
// autosaves must reach PocketBase in the same order as local revisions.
// This queue is network-only: record UI updates remain fully optimistic.
final Map<String, Future<void>> _recordPatchNetworkTails =
    <String, Future<void>>{};

extension RecordOutboxSyncExtension on DatabaseService {
  Future<bool> _patchRecordUpdateNetworkPhase({
    required String originalInput,
    required String resolvedPbId,
    required String businessId,
    required Map<String, dynamic> updates,
    Map<String, dynamic>? rollbackRow,
    int rollbackIndex = -1,
  }) async {
    final previous = _recordPatchNetworkTails[resolvedPbId];
    final released = Completer<void>();
    final tail = released.future;
    _recordPatchNetworkTails[resolvedPbId] = tail;
    try {
      if (previous != null) await previous;
      return await _patchRecordUpdateNetworkPhaseInOrder(
        originalInput: originalInput,
        resolvedPbId: resolvedPbId,
        businessId: businessId,
        updates: updates,
        rollbackRow: rollbackRow,
        rollbackIndex: rollbackIndex,
      );
    } finally {
      if (identical(_recordPatchNetworkTails[resolvedPbId], tail)) {
        _recordPatchNetworkTails.remove(resolvedPbId);
      }
      released.complete();
    }
  }


  void _appendPendingRecordCreateShadow(Map<String, dynamic> fields) {
    final businessId = (fields['record_id'] ?? '').toString().trim();
    if (businessId.isEmpty) return;
    final local = <String, dynamic>{
      ...fields,
      'id': businessId,
      '_pb_record_id': '',
      '_highlanderPendingPost': true,
    };
    _cachedFlatRecords = [..._cachedFlatRecords, local];
    _notifyTimelineAfterRecordCacheMutation();
  }

  void _showRecordNotSavedError() =>
      AppSnack.show(t(currentLocale.value, 'record_create_not_saved'), error: true);

  Future<bool> _enqueueHighlanderStartMutation(
    Map<String, dynamic> runningFields, {
    bool hasCapturedHandoff = false,
    Map<String, String>? predecessorStop,
    Object? error,
    String syncStatus = RecordMutationOutbox.syncStatusPending,
  }) async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      final normalized =
          jsonDecode(jsonEncode(runningFields)) as Map<String, dynamic>;
      final businessId = (normalized['record_id'] ?? '').toString().trim();
      if (businessId.isEmpty) return false;
      await RecordMutationOutbox.enqueue(
        prefs,
        RecordMutationOutbox.newHighlanderStartItem(
          businessId: businessId,
          runningFields: normalized,
          hasCapturedHandoff: hasCapturedHandoff,
          predecessorStop: predecessorStop,
          error: error,
          syncStatus: syncStatus,
        ),
      );
      unawaited(offlineSync.refreshPendingCount());
      return true;
    } catch (e) {
      DatabaseService._log('RECORD_OUTBOX_ENQUEUE highlander: $e');
      return false;
    }
  }

  /// Child start is a local atomic handoff: the stops and create enter the
  /// same durable queue before their first network request.
  Future<bool> _stageChildRecordHandoff({
    required Map<String, dynamic> fields,
    required String startIso,
    String? parentRecordId,
    int? parentId,
  }) async {
    final bizId = (fields['record_id'] ?? '').toString().trim();
    if (bizId.isEmpty) return false;
    final beforeRows = List<Map<String, dynamic>>.from(_cachedFlatRecords);
    final nextRows = <Map<String, dynamic>>[];
    final stopItems = <Map<String, dynamic>>[];
    final pr = parentRecordId?.trim();
    for (final row in beforeRows) {
      var sameParent = false;
      if (pr != null && pr.isNotEmpty) {
        sameParent = _parentFieldEqualsRecordId(row, pr);
      } else if (parentId != null) {
        sameParent =
            CategoryServiceExtension._rowInt(row['parent_id']) == parentId;
      }
      if (!sameParent ||
          !CategoryServiceExtension._isNocoRowSacredStopTarget(row)) {
        nextRows.add(row);
        continue;
      }
      final id = CategoryServiceExtension.recordsTablePk(row);
      if (id.isEmpty) {
        nextRows.add(row);
        continue;
      }
      final biz = (row['record_id'] ?? '').toString().trim();
      stopItems.add(
        RecordMutationOutbox.newStopPatchItem(
          businessId: biz.isNotEmpty ? biz : id,
          pocketBaseId: id,
          originalQueryId: biz.isNotEmpty ? biz : id,
          endTimeIso: startIso,
        ),
      );
      nextRows.add(<String, dynamic>{
        ...row,
        'end_time': startIso,
        'status': 'stopped',
      });
    }
    _runBatchedRecordCacheTimelineNotifySync(() {
      _cachedFlatRecords = nextRows;
      _appendPendingRecordCreateShadow(fields);
    });
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      await RecordMutationOutbox.enqueueAll(prefs, [
        ...stopItems,
        RecordMutationOutbox.newRecordCreateItem(
          businessId: bizId,
          fields: fields,
        ),
      ]);
      unawaited(offlineSync.refreshPendingCount());
      unawaited(flushPendingRecordMutations());
      return true;
    } catch (e) {
      DatabaseService._log('writeRecord child persistence failed: $e');
      if (_cachedFlatRecords.isNotEmpty &&
          _cachedFlatRecords.last['record_id'] == bizId) {
        _cachedFlatRecords = beforeRows;
        _notifyTimelineAfterRecordCacheMutation();
      }
      _showRecordNotSavedError();
      return false;
    }
  }

  Future<bool> _enqueueRecordCreateMutation(
    Map<String, dynamic> fields,
  ) async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      final normalized = jsonDecode(jsonEncode(fields)) as Map<String, dynamic>;
      final businessId = (normalized['record_id'] ?? '').toString().trim();
      if (businessId.isEmpty) return false;
      await RecordMutationOutbox.enqueue(
        prefs,
        RecordMutationOutbox.newRecordCreateItem(
          businessId: businessId,
          fields: normalized,
        ),
      );
      unawaited(offlineSync.refreshPendingCount());
      return true;
    } catch (e) {
      DatabaseService._log('RECORD_OUTBOX_ENQUEUE create: $e');
      return false;
    }
  }

  Future<void> _enqueueStopPatchMutation({
    required String stopTimeIso,
    required String originalInput,
    required String pocketBaseId,
    Object? error,
    String syncStatus = RecordMutationOutbox.syncStatusPending,
  }) async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      final businessId = _outboxBusinessIdForRecord(originalInput);
      if (businessId.isEmpty) return;
      await RecordMutationOutbox.enqueue(
        prefs,
        RecordMutationOutbox.newStopPatchItem(
          businessId: businessId,
          pocketBaseId: pocketBaseId.trim(),
          originalQueryId: originalInput.trim(),
          endTimeIso: stopTimeIso,
          error: error,
          syncStatus: syncStatus,
        ),
      );
      unawaited(offlineSync.refreshPendingCount());
    } catch (e) {
      DatabaseService._log('RECORD_OUTBOX_ENQUEUE stop: $e');
    }
  }

  String _outboxBusinessIdForRecord(String originalInput) {
    final id = originalInput.trim();
    if (id.isEmpty) return id;
    for (final row in _cachedFlatRecords) {
      final pk = CategoryServiceExtension.recordsTablePk(row);
      final biz = (row['record_id'] ?? '').toString().trim();
      if (pk == id || biz == id) {
        if (biz.isNotEmpty) return biz;
        return id;
      }
    }
    return id;
  }

  TimelineRecord? _timelineRecordFromCacheInput(String originalInput) {
    final idx = _indexOfCachedRecordRow(originalInput, originalInput);
    if (idx < 0) return null;
    final row = _cachedFlatRecords[idx];
    final sysId = CategoryServiceExtension.recordsTablePk(row);
    return TimelineRecord.fromMap(
      _rowToRecordMap(row),
      systemId: sysId.isNotEmpty ? sysId : originalInput,
      timezoneOffsetHours: _settings.timezoneOffsetHours,
    );
  }

  Future<void> _enqueueRecordUpdateMutation({
    required String originalInput,
    required String businessId,
    required Map<String, dynamic> patchFields,
    String? pocketBaseId,
    Object? error,
    String syncStatus = RecordMutationOutbox.syncStatusPending,
  }) async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      final normalized =
          jsonDecode(jsonEncode(patchFields)) as Map<String, dynamic>;
      if (businessId.trim().isEmpty || normalized.isEmpty) return;
      await RecordMutationOutbox.enqueue(
        prefs,
        RecordMutationOutbox.newRecordUpdateItem(
          businessId: businessId.trim(),
          patchFields: normalized,
          pocketBaseId: pocketBaseId?.trim(),
          originalQueryId: originalInput.trim(),
          error: error,
          syncStatus: syncStatus,
        ),
      );
      unawaited(offlineSync.refreshPendingCount());
    } catch (e) {
      DatabaseService._log('RECORD_OUTBOX_ENQUEUE update: $e');
    }
  }

  Future<void> _enqueueRecordDeleteMutation({
    required String originalInput,
    required String businessId,
    String? pocketBaseId,
    Object? error,
    String syncStatus = RecordMutationOutbox.syncStatusPending,
  }) async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      if (businessId.trim().isEmpty) return;
      await RecordMutationOutbox.enqueue(
        prefs,
        RecordMutationOutbox.newRecordDeleteItem(
          businessId: businessId.trim(),
          pocketBaseId: pocketBaseId?.trim(),
          originalQueryId: originalInput.trim(),
          error: error,
          syncStatus: syncStatus,
        ),
      );
      unawaited(offlineSync.refreshPendingCount());
    } catch (e) {
      DatabaseService._log('RECORD_OUTBOX_ENQUEUE delete: $e');
    }
  }
  Future<String?> _resolveRecordPbIdForOutboxReplay({
    required String businessId,
    String? pocketBaseId,
  }) async {
    final stored = pocketBaseId?.trim();
    if (stored != null &&
        stored.isNotEmpty &&
        DatabaseService._isLikelyPocketBaseRowId(stored)) {
      return stored;
    }
    final cached = _tryResolveRecordIdFromCacheOnly(businessId);
    if (cached != null &&
        cached.isNotEmpty &&
        DatabaseService._isLikelyPocketBaseRowId(cached)) {
      return cached;
    }
    try {
      final resolved = await _resolveRecordIdForStopOrDelete(businessId);
      if (DatabaseService._isLikelyPocketBaseRowId(resolved)) return resolved;
    } catch (_) {}
    return null;
  }
  Future<void> flushPendingRecordMutations() async {
    if (!_isInitialized || !_hasAuthenticatedUserId) return;
    if (_recordMutationOutboxFlushInFlight || offlineSync.authPaused) return;
    _recordMutationOutboxFlushInFlight = true;
    offlineSync.setSyncing(true);
    try {
      // A slow /api/health preflight must not prevent an authenticated
      // durable write from ever reaching PocketBase. Honor an existing
      // circuit cooldown; the SyncManager will retry the retained queue.
      await ensurePocketBaseReady(verifyReachability: false);
      if (_pbHttpBackoffActive) {
        if (offlineSync.pendingCount > 0) {
          DatabaseService.logSyncFlushFailure(
            collection: PbCollections.records,
            operation: 'record_drain',
            message: 'deferred_existing_backoff',
          );
        }
        return;
      }
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      // Snapshot for iteration only. Never replace the whole queue afterwards:
      // new user writes can arrive while a PocketBase request is in flight.
      final pending = await RecordMutationOutbox.load(prefs);
      final ownerId = _pb.authStore.record?.id ?? '';
      if (ownerId.isEmpty || !_pb.authStore.isValid) return;
      if (pending.isNotEmpty && offlineSync.pendingCount == 0) {
        await offlineSync.refreshPendingCount();
      }
      final barriers = _RecordReplayBarriers();
      final deferredKeys = barriers.keys;
      var blocked = false;
      var bypassChecksRemaining = 8;
      var refreshAfterReplay = false;
      for (final item in pending) {
        if (offlineSync.authPaused || _pbHttpBackoffActive ||
            !_pb.authStore.isValid || _pb.authStore.record?.id != ownerId) {
          break;
        }
        final createFields = item['payload'];
        final kind = item['kind'];
        if ((kind == RecordMutationOutbox.kindHighlanderStart ||
                kind == RecordMutationOutbox.kindRecordCreate) &&
            (createFields is! Map || createFields['user_id'] != ownerId)) {
          // A shared legacy journal can contain another profile's capture.
          // Preserve it, but never replay or block this owner's lane with it.
          continue;
        }
        final operationId = (item['operationId'] ?? '').toString().trim();
        final keys = recordOutboxIdentityKeys(item);
        if (operationId.isEmpty || keys.isEmpty) {
          offlineSync.setLastError(operationId.isEmpty
              ? 'record_outbox_missing_operation_id'
              : 'record_outbox_missing_identity');
          break;
        }
        if (blocked) {
          if (!barriers.allowsCreate(item)) {
            if (!recordOutboxCanBypassBlockedEntries(item, deferredKeys) ||
                bypassChecksRemaining <= 0) {
              barriers.defer(item);
              continue;
            }
            bypassChecksRemaining--;
            final independent = await _canReplayIndependentChildEdit(
              item, deferredKeys, ownerId,
            );
            if (offlineSync.authPaused || _pbHttpBackoffActive ||
                !_pb.authStore.isValid || _pb.authStore.record?.id != ownerId) {
              break;
            }
            if (independent == null) break;
            if (!independent) {
              barriers.defer(item);
              continue;
            }
          }
          // Do not send an operation superseded during the proof read.
          final current = await RecordMutationOutbox.load(prefs);
          if (!current.any((entry) => entry['operationId'] == operationId)) {
            barriers.defer(item);
            continue;
          }
        }
        if (offlineSync.authPaused || _pbHttpBackoffActive ||
            !_pb.authStore.isValid || _pb.authStore.record?.id != ownerId) {
          break;
        }
        String? replayError;
        final ok = await _flushOneRecordOutboxEntry(
          item,
          allowIdentityRecovery: !blocked,
          deferredParentKeys: {
            ...deferredKeys, ...barriers.parentKeys,
          },
          onFailure: (error) => replayError = error,
        );
        if (_pb.authStore.record?.id != ownerId) break;
        if (ok) {
          await RecordMutationOutbox.acknowledge(prefs, operationId);
          refreshAfterReplay = true;
        } else {
          final error = replayError ?? 'sync_failed';
          await RecordMutationOutbox.markFailure(
            prefs,
            operationId,
            error: error,
          );
          blocked = true;
          barriers.defer(item, placementConflict: error == 'record_start HTTP 409');
          if (offlineSync.authPaused || _pbHttpBackoffActive ||
              !recordOutboxFailureAllowsIndependentReplay(error)) {
            break;
          }
        }
      }
      // Each accepted create already populated the local cache from the
      // server response. Refresh the full timeline only after durable acks.
      // Keep that optional read separate from write success and never run it
      // using a different account or during an active cooldown.
      if (refreshAfterReplay &&
          !offlineSync.authPaused &&
          !_pbHttpBackoffActive &&
          _pb.authStore.isValid &&
          _pb.authStore.record?.id == ownerId) {
        unawaited(_fetchRecordsIntoCache(forceNetwork: true)
            .then<void>((_) {}, onError: (Object _, StackTrace _) {}));
      }
    } finally {
      _recordMutationOutboxFlushInFlight = false;
      offlineSync.setSyncing(isSyncFlushInFlight && !offlineSync.authPaused);
      unawaited(offlineSync.refreshPendingCount());
    }
  }

  // Resolve a stale REST id by user-scoped business UUID.
  Future<int> _replayRecordPatchWithBusinessIdRecovery({
    required String businessId,
    required String originalInput,
    required String pbId,
    required Map<String, dynamic> fields,
    required bool allowIdentityRecovery,
    ValueChanged<int>? onHttpFailure,
  }) async {
    final ownerId = _pb.authStore.record?.id;
    final code = await _patchRecordsRowWith404Recovery(
      originalQueryId: originalInput,
      restId: pbId,
      fields: fields,
      onHttpFailure: onHttpFailure,
    );
    if (code != 404 || !allowIdentityRecovery || businessId.isEmpty) return code;
    if (!_pb.authStore.isValid || _pb.authStore.record?.id != ownerId) return 401;
    try {
      final existing = await _existingRecordForCreate(businessId);
      if (existing == null || existing.id == pbId ||
          !_pb.authStore.isValid || _pb.authStore.record?.id != ownerId) {
        return code;
      }
      _upsertFlatRecordFromPbModel(existing);
      // Never pass the old dead-letter alias to the new row.
      return await _patchRecordsRowWith404Recovery(
        originalQueryId: existing.id,
        restId: existing.id,
        fields: fields,
      onHttpFailure: onHttpFailure,
      );
    } on ClientException catch (e) {
      onHttpFailure?.call(e.statusCode);
      return e.statusCode;
    } catch (_) {
      return 0;
    }
  }

  Future<bool> _flushOneRecordOutboxEntry(
    Map<String, dynamic> item, {
    bool allowIdentityRecovery = true,
    required Set<String> deferredParentKeys,
    required ValueChanged<String> onFailure,
  }) async {
    void fail(String error) {
      onFailure(error);
      offlineSync.setLastError(error);
    }

    final report = _captureSyncFailure();
    final http = _androidSyncDiagnostics ? SyncHttpFailureCapture() : null;
    final kind = (item['kind'] ?? '').toString();
    if (kind == RecordMutationOutbox.kindRecordCreate) {
      final wrapped = item['payload'];
      if (wrapped is! Map) {
        fail('record_create_missing_payload');
        return false;
      }
      final payload = Map<String, dynamic>.from(wrapped);
      final failureCode = await _runRecordCreateServerPhase(
        payload, deferredParentKeys: deferredParentKeys,
      );
      if (failureCode == null) return true;
      // Do not hide a blocked outgoing queue behind a working incoming stream.
      // Log only operation metadata; never dump event content or auth tokens.
      DatabaseService.logSyncFlushFailure(
        collection: PbCollections.records,
        operation: RecordMutationOutbox.kindRecordCreate,
        businessId: _bizKey(item),
        httpStatus: failureCode,
        message: 'durable_create_retained',
      );
      if (failureCode == 401 || failureCode == 403) {
        offlineSync.setAuthPaused(true, message: 'HTTP $failureCode');
        return false;
      }
      fail('record_create HTTP $failureCode');
      return false;
    }
    if (kind == RecordMutationOutbox.kindHighlanderStart) {
      final wrapped = item['payload'];
      if (wrapped is! Map) {
        fail('record_start_missing_payload');
        return false;
      }
      final payload = Map<String, dynamic>.from(wrapped);
      final capturedOwner = (payload['user_id'] ?? '').toString().trim();
      if (!_isCurrentRecordCreateOwner(capturedOwner)) {
        fail('record_start HTTP 401');
        return false;
      }
      final businessId = (item['businessId'] ?? payload['record_id'] ?? '')
          .toString()
          .trim();
      if (kDebugMode) {
        debugPrint(
          'RECORD_OUTBOX_CREATE_PAYLOAD op=highlander_start '
          'businessId=${businessId.isEmpty ? '-' : businessId} '
          'category_id=${payload['category_id']} category_link=${payload['category_link']} '
          'source_plan_id=${payload['source_plan_id']}',
        );
      }
      // A stale category catalog is a synchronization dependency, not a
      // reason to reject or recategorize a locally accepted record.
      if (!_normalizeRecordCategoryFieldsForPbApi(
        payload,
        logBusinessId: businessId.isEmpty ? null : businessId,
      )) {
        try {
          await _loadRulesFromNoco();
        } catch (_) {}
        payload
          ..clear()
          ..addAll(Map<String, dynamic>.from(wrapped));
        if (!_normalizeRecordCategoryFieldsForPbApi(
          payload,
          logBusinessId: businessId.isEmpty ? null : businessId,
        )) {
          // Lost response: an already committed UUID can be acknowledged.
          try {
            if (businessId.isNotEmpty && _isCurrentRecordCreateOwner(capturedOwner)) {
              final existing = await _existingRecordForCreate(businessId);
              if (!_isCurrentRecordCreateOwner(capturedOwner)) return false;
              if (existing != null) {
                return _upsertFlatRecordFromPbModel(existing);
              }
            }
          } on ClientException catch (e) {
            report(SyncDiagnosticOperation.recordStart, e.statusCode);
            if (e.statusCode == 401 || e.statusCode == 403) {
              offlineSync.setAuthPaused(true, message: 'HTTP ${e.statusCode}');
            } else {
              fail('record_start HTTP ${e.statusCode}');
            }
            return false;
          } catch (_) {
            fail('record_start HTTP 0');
            return false;
          }
          report(SyncDiagnosticOperation.recordCategoryResolve);
          fail('record_create_waiting_for_category');
          return false; // Keep the original durable outbox item.
        }
      }
      final priorFailure = syncDiagnostics.latest;
      final failureCode = await _runHighlanderStartServerPhase(
        payload,
        capturedHandoff: item['handoffVersion'] == 1,
        predecessor: item['predecessorStop'] is Map
            ? Map<String, dynamic>.from(item['predecessorStop'] as Map)
            : null,
        refreshAfterCreate: false,
        onHttpFailure: http?.observe,
      );
      if (failureCode == null) return true;
      if (failureCode == 409) {
        report(SyncDiagnosticOperation.recordStart, http?.forOutcome(409));
        fail('record_start HTTP 409');
        return false; // Conflict did not mutate the server. Keep this draft.
      }
      if (!_pbHttpBackoffActive &&
          identical(priorFailure, syncDiagnostics.latest)) {
        report(SyncDiagnosticOperation.recordStart, http?.forOutcome(failureCode));
      }
      if (failureCode == 401 || failureCode == 403) {
        offlineSync.setAuthPaused(true, message: 'HTTP $failureCode');
        return false;
      }
      if (_recordMutationRetriableHttpCode(failureCode)) {
        fail('HTTP $failureCode');
        DatabaseService.logSyncFlushFailure(
          collection: PbCollections.records,
          operation: RecordMutationOutbox.kindHighlanderStart,
          businessId: businessId,
          pocketBaseId: (item['pocketBaseId'] ?? '').toString(),
          httpStatus: failureCode,
        );
        return false;
      }
      fail('record_start HTTP $failureCode');
      DatabaseService.logSyncFlushFailure(
        collection: PbCollections.records,
        operation: RecordMutationOutbox.kindHighlanderStart,
        businessId: businessId,
        pocketBaseId: (item['pocketBaseId'] ?? '').toString(),
        httpStatus: failureCode,
      );
      // Validation errors require repair; never silently erase user input.
      return false;
    }
    if (kind == RecordMutationOutbox.kindStopPatch) {
      final originalInput =
          (item['originalQueryId'] ?? item['businessId'] ?? '')
              .toString()
              .trim();
      final storedId = (item['pocketBaseId'] ?? '').toString().trim();
      final businessId = (item['businessId'] ?? originalInput).toString().trim();
      if (originalInput.isEmpty || businessId.isEmpty) {
        fail('record_stop_missing_identity');
        return false;
      }
      final pbId = await _resolveRecordPbIdForOutboxReplay(
        businessId: businessId,
        pocketBaseId: storedId,
      );
      if (pbId == null || pbId.isEmpty) {
        fail('record_stop_waiting_for_create');
        return false;
      }
      final storedPayload = item['payload'];
      final storedEnd = storedPayload is Map
          ? (storedPayload['end_time'] ?? '').toString().trim()
          : '';
      // Legacy stop journal entries lacked an end_time. Their enqueue time
      // is a closer boundary than the current clock after reconnect.
      final createdAt = item['createdAt'];
      if (storedEnd.isEmpty && (createdAt is! int || createdAt <= 0)) {
        fail('record_stop_missing_capture_time');
        return false;
      }
      final stopIso = storedEnd.isNotEmpty
          ? storedEnd
          : DateTime.fromMillisecondsSinceEpoch(
              createdAt as int,
              isUtc: true,
            ).toIso8601String();
      final stopFields = _nocoFieldsForPatch(<String, dynamic>{
        'end_time': stopIso,
        'status': 'stopped',
      });
      final stopCode = await _replayRecordPatchWithBusinessIdRecovery(
        businessId: businessId,
        originalInput: originalInput,
        pbId: pbId,
        fields: stopFields,
        allowIdentityRecovery: allowIdentityRecovery,
        onHttpFailure: http?.observe,
      );
      if (stopCode >= 200 && stopCode < 300) {
        _clearOptimisticStopKeysForRecord(originalInput);
        _notifyTimelineAfterRecordCacheMutation();
        return true;
      }
      if (!_pbHttpBackoffActive) {
        report(SyncDiagnosticOperation.recordStop, http?.forOutcome(stopCode));
      }
      if (stopCode == 401 || stopCode == 403) {
        offlineSync.setAuthPaused(true, message: 'HTTP $stopCode');
        return false;
      }
      fail('record_stop HTTP $stopCode');
      DatabaseService.logSyncFlushFailure(
        collection: PbCollections.records,
        operation: RecordMutationOutbox.kindStopPatch,
        businessId: businessId,
        pocketBaseId: pbId,
        httpStatus: stopCode,
      );
      return false;
    }
    if (kind == RecordMutationOutbox.kindRecordUpdate) {
      final wrapped = item['payload'];
      if (wrapped is! Map || wrapped.isEmpty) {
        fail('record_update_missing_payload');
        return false;
      }
      final updates = Map<String, dynamic>.from(wrapped);
      final businessId = _bizKey(item);
      final originalInput = (item['originalQueryId'] ?? businessId)
          .toString()
          .trim();
      final pbId = await _resolveRecordPbIdForOutboxReplay(
        businessId: businessId,
        pocketBaseId: (item['pocketBaseId'] ?? '').toString(),
      );
      if (pbId == null || pbId.isEmpty) {
        fail('resolve_failed:records/update');
        DatabaseService.logSyncFlushFailure(
          collection: PbCollections.records,
          operation: RecordMutationOutbox.kindRecordUpdate,
          businessId: businessId,
          message: 'unresolved_pb_id',
        );
        return false;
      }
      final patchCode = await _replayRecordPatchWithBusinessIdRecovery(
        businessId: businessId,
        originalInput: originalInput,
        pbId: pbId,
        fields: _nocoFieldsForPatch(updates),
        allowIdentityRecovery: allowIdentityRecovery,
        onHttpFailure: http?.observe,
      );
      if (patchCode >= 200 && patchCode < 300) {
        _notifyTimelineAfterRecordCacheMutation();
        return true;
      }
      if (!_pbHttpBackoffActive) {
        report(SyncDiagnosticOperation.recordUpdate, http?.forOutcome(patchCode));
      }
      if (patchCode == 401 || patchCode == 403) {
        offlineSync.setAuthPaused(true, message: 'HTTP $patchCode');
        return false;
      }
      fail('record_update HTTP $patchCode');
      DatabaseService.logSyncFlushFailure(
        collection: PbCollections.records,
        operation: RecordMutationOutbox.kindRecordUpdate,
        businessId: businessId,
        pocketBaseId: pbId,
        httpStatus: patchCode,
      );
      return false;
    }
    if (kind == RecordMutationOutbox.kindRecordDelete) {
      final businessId = _bizKey(item);
      final originalInput = (item['originalQueryId'] ?? businessId)
          .toString()
          .trim();
      final pbId = await _resolveRecordPbIdForOutboxReplay(
        businessId: businessId,
        pocketBaseId: (item['pocketBaseId'] ?? '').toString(),
      );
      if (pbId == null || pbId.isEmpty) {
        fail('resolve_failed:records/delete');
        return false;
      }
      final delCode = await _deleteRecordsRowWithFallback(
        originalQueryId: originalInput,
        restId: pbId,
        onHttpFailure: http?.observe,
      );
      if (delCode == 404) {
        _purgeGhostRecordById(pbId);
        return true;
      }
      if (delCode >= 200 && delCode < 300) {
        _notifyTimelineAfterRecordCacheMutation();
        return true;
      }
      if (!_pbHttpBackoffActive) {
        report(SyncDiagnosticOperation.recordDelete, http?.forOutcome(delCode));
      }
      if (delCode == 401 || delCode == 403) {
        offlineSync.setAuthPaused(true, message: 'HTTP $delCode');
        return false;
      }
      fail('record_delete HTTP $delCode');
      DatabaseService.logSyncFlushFailure(
        collection: PbCollections.records,
        operation: RecordMutationOutbox.kindRecordDelete,
        businessId: businessId,
        pocketBaseId: pbId,
        httpStatus: delCode,
      );
      return false;
    }
    fail('record_outbox_unknown_kind');
    return false;
  }

  String _bizKey(Map<String, dynamic> item) =>
      (item['businessId'] ?? '').toString().trim();

  /// A read-before-retry makes a create with a stable business UUID idempotent,
  /// including when PocketBase committed a request but its response timed out.
  bool _isCurrentRecordCreateOwner(String owner) =>
      owner.isNotEmpty && _pb.authStore.isValid &&
      _pb.authStore.record?.id == owner;

  Future<RecordModel?> _existingRecordForCreate(String businessId) async {
    final userId = (_pb.authStore.record?.id ?? '').trim();
    if (userId.isEmpty) throw AuthenticatedUserIdRequiredException();
    final result = await _pb.collection(PbCollections.records).getList(
      page: 1,
      perPage: 1,
      filter:
          'user_id = "${_escapeForPbFilter(userId)}" && '
          'record_id = "${_escapeForPbFilter(businessId)}"',
    );
    if (!_isCurrentRecordCreateOwner(userId)) {
      throw ClientException(statusCode: 401);
    }
    if (result.items.isEmpty) return null;
    final found = result.items.first;
    if (DatabaseService._pbRecordRowUserIdString(found) != userId) {
      throw ClientException(statusCode: 403);
    }
    return found;
  }

  /// Plain creates (completed records and child records) do not stop primary
  /// records. A confirmed existing UUID is an acknowledgement, not a re-POST.
  Future<int?> _runRecordCreateServerPhase(
    Map<String, dynamic> payload, {
    Set<String> deferredParentKeys = const {},
  }) async {
    try {
      await ensurePocketBaseReady(verifyReachability: false);
      if (_pbHttpBackoffActive) return 0;
      final businessId = (payload['record_id'] ?? '').toString().trim();
      if (businessId.isEmpty) return 400;
      final capturedOwner = (payload['user_id'] ?? '').toString().trim();
      if (!_isCurrentRecordCreateOwner(capturedOwner)) return 401;
      final existing = await _existingRecordForCreate(businessId);
      if (!_isCurrentRecordCreateOwner(capturedOwner)) return 401;
      if (existing != null) {
        return _upsertFlatRecordFromPbModel(existing) ? null : 403;
      }
      // Rehydrate missing category relations before POST, while the original
      // UUID-keyed create remains safe in the persistent outbox.
      if (!_normalizeRecordCategoryFieldsForPbApi(
        Map<String, dynamic>.from(payload),
      )) {
        try {
          await _loadRulesFromNoco();
        } catch (_) {}
      }
      final createdId = await _createRecordPb(
        payload, deferredParentKeys: deferredParentKeys,
      );
      if (createdId == null || createdId.trim().isEmpty) {
        if (!_pb.authStore.isValid) return 401;
        return _lastRecordCreateFailureHttpCode > 0
            ? _lastRecordCreateFailureHttpCode
            : 0;
      }
      await _finalizeRecordCreateHandshake(pocketCreatedRecordId: createdId);
      _notifyTimelineAfterRecordCacheMutation();
      return null;
    } on ClientException catch (e) {
      return e.statusCode;
    } catch (e) {
      DatabaseService._log('record create replay failed: $e');
      return 0;
    }
  }

  /// Replay the two boundaries captured by the app. A batch groups the
  /// submitted PATCH/POST; it never asks PocketBase to choose a predecessor.
  Future<int?> _runHighlanderStartServerPhase(
    Map<String, dynamic> runningFields, {
    bool capturedHandoff = false,
    Map<String, dynamic>? predecessor,
    bool refreshAfterCreate = true,
    ValueChanged<int>? onHttpFailure,
  }) async {
    try {
      final sp = runningFields['source_plan_id'];
      if (sp != null) {
        final planId =
            DatabaseService.pocketRelationIdOrNull(sp.toString()) ??
            sp.toString().trim();
        if (planId.isNotEmpty) {
          final pc = await _resolveCategoryIdFromSourcePlanPbId(planId);
          if (_planLocalCategoryIdIsConcrete(pc)) {
            final resolved = _resolveColdStartRecordCategoryId(pc);
            if (_categoryIdResolvableForPbRecordPost(resolved)) {
              final pair = _recordCategoryDualityForLocalId(resolved);
              if (pair != null) {
                runningFields['category_id'] = pair.relationId;
                runningFields['category_link'] = pair.relationId;
              }
            }
          }
        }
      }
      await ensurePocketBaseReady(verifyReachability: false);
      if (_pbHttpBackoffActive) return 0;
      final businessId = (runningFields['record_id'] ?? '').toString().trim();
      if (businessId.isEmpty) return 400;
      final capturedOwner = (runningFields['user_id'] ?? '').toString().trim();
      if (!_isCurrentRecordCreateOwner(capturedOwner)) return 401;
      final existing = await _existingRecordForCreate(businessId);
      if (!_isCurrentRecordCreateOwner(capturedOwner)) return 401;
      if (existing != null) {
        return _upsertFlatRecordFromPbModel(existing) ? null : 403;
      }

      if ((runningFields['start_time'] ?? '').toString().trim().isEmpty) {
        return 400;
      }
      if ((runningFields['user_id'] ?? '').toString() != _pidForPbFilter) {
        return 401;
      }
      // An older queued start didn't record the preceding row. Reconstruct
      // only from the latest owned timeline, and do not invent a stop.
      if (!capturedHandoff) {
        final migrationCode = _recoverUncapturedHandoff(runningFields);
        if (migrationCode.$1 == 503) onHttpFailure?.call(503);
        if (migrationCode.$1 != null) return migrationCode.$1;
        predecessor = migrationCode.$2;
      }
      if ((runningFields['user_id'] ?? '').toString() != _pidForPbFilter) {
        return 401;
      }
      _recordCacheTimelineNotifyBatchDepth++;
      try {
        String? createdId;
        if (predecessor == null) {
          createdId = await _createRecordPb(runningFields);
        } else {
          final outcome = await _sendCapturedPrimaryHandoff(
            runningFields,
            predecessor,
          );
          if (outcome.$1 != null) {
            onHttpFailure?.call(outcome.$1!);
            return outcome.$1;
          }
          createdId = outcome.$2;
        }
        if (createdId == null || createdId.trim().isEmpty) {
          if (!_pb.authStore.isValid) return 401;
          final last = _lastRecordCreateFailureHttpCode;
          return last > 0 ? last : 500;
        }
        await _finalizeRecordCreateHandshake(pocketCreatedRecordId: createdId);
        if (refreshAfterCreate) {
          try {
            await _fetchRecordsIntoCache(forceNetwork: true);
          } catch (_) {}
        }
        _notifyTimelineAfterRecordCacheMutation();
        return null;
      } finally {
        _recordCacheTimelineNotifyBatchDepth--;
      }
    } on ClientException catch (e) {
      onHttpFailure?.call(e.statusCode);
      return e.statusCode;
    } catch (e) {
      DatabaseService._log('HIGHLANDER server phase failed: $e');
      return 0;
    }
  }

  /// Use the installed SDK's ordinary transactional batch API. The only
  /// server lookups are exact identities (retry idempotency and fetching the
  /// predecessor ID if it was created offline), never an interval scan.
  Future<(int?, String?)> _sendCapturedPrimaryHandoff(
    Map<String, dynamic> incoming,
    Map<String, dynamic> stop,
  ) async {
    final owner = _pb.authStore.record?.id ?? '';
    if (owner.isEmpty || !_pb.authStore.isValid || incoming['user_id'] != owner) {
      return (401, null);
    }
    final business = (stop['businessId'] ?? '').toString().trim();
    final explicitId = (stop['pocketBaseId'] ?? '').toString().trim();
    final requestedEnd = DateTime.tryParse((stop['end_time'] ?? '').toString());
    final start = primaryHandoffStart(incoming);
    if (requestedEnd == null ||
        start == null ||
        !requestedEnd.isAtSameMomentAs(start)) {
      return (400, null);
    }
    final records = _pb.collection(PbCollections.records);
    final previous = DatabaseService._isLikelyPocketBaseRowId(explicitId)
        ? await records.getOne(explicitId)
        : business.isEmpty ? null : await _existingRecordForCreate(business);
    if (!_pb.authStore.isValid || _pb.authStore.record?.id != owner) {
      return (401, null);
    }
    if (previous == null || previous.data['user_id'] != owner) return (503, null);
    if ((business.isNotEmpty && previous.data['record_id'] != business) ||
        _rowHasNonEmptyParent(previous.data['parent_id'])) {
      return (409, null);
    }
    final previousFields = _recordMapFromPb(previous);
    final savedEnd = CategoryServiceExtension._parseDateTimeUtc(
      previousFields['end_time'],
    );
    final oldStart = primaryHandoffStart(previousFields);
    if (oldStart == null || requestedEnd.isBefore(oldStart)) return (409, null);
    if (savedEnd != null && !savedEnd.isAtSameMomentAs(requestedEnd)) {
      return (409, null); // Another/manual stop wins. Don't overwrite it.
    }
    if (savedEnd == null &&
        !CategoryServiceExtension._isNocoRowSacredStopTarget(previousFields)) {
      return (409, null);
    }
    final merged = _recordsPatchFieldsJsonStrings(
      _nocoFieldsForPatch(Map<String, dynamic>.of(incoming)),
    );
    if (!_normalizeRecordCategoryFieldsForPbApi(merged)) return (400, null);
    final batch = _pb.createBatch();
    final writes = batch.collection(PbCollections.records);
    if (savedEnd == null) {
      writes.update(previous.id, body: _nocoFieldsForPatch({
        'end_time': requestedEnd.toUtc().toIso8601String(),
        'status': 'stopped',
      }));
    }
    writes.create(body: merged);
    final results = await batch.send();
    if (!_pb.authStore.isValid || _pb.authStore.record?.id != owner) {
      return (401, null);
    }
    if (results.length != (savedEnd == null ? 2 : 1) ||
        results.any((r) => r.status < 200 || r.status >= 300 || r.body is! Map)) {
      return (503, null);
    }
    for (final item in results) {
      final result = RecordModel.fromJson(Map<String, dynamic>.from(item.body as Map));
      _upsertFlatRecordFromPbModel(result, suppressTimelineNotify: true);
    }
    final created = (results.last.body as Map)['id']?.toString();
    return created == null || created.isEmpty ? (503, null) : (null, created);
  }

  /// Legacy journal entries lack a captured predecessor. Use a fresh,
  /// owner-filtered cache on the client. Never fetch the archive here.
  (int?, Map<String, dynamic>?) _recoverUncapturedHandoff(
    Map<String, dynamic> incoming,
  ) {
    if (!_pb.authStore.isValid || incoming['user_id'] != _pidForPbFilter) {
      return (401, null);
    }
    if (_lastSuccessfulRecordsNetworkFetchAt == null || _pbHttpBackoffActive) {
      return (503, null);
    }
    final rows = _cachedFlatRecords;
    // A prior reconnect can already have painted the tentative stop; the
    // marker identifies only the predecessor of this exact journal entry.
    final business = incoming['record_id'];
    final shadow = rows.where((r) => r['record_id'] == business);
    if (shadow.length != 1) return (409, null);
    final local = shadow.single;
    if (local['end_time'] != null) {
      incoming['end_time'] = local['end_time'];
      incoming['status'] = local['status'];
    }
    final known = rows.where((r) => r['_localHandoffSuccessor'] == business);
    if (known.length == 1) {
      final left = known.single;
      final oldKey = (left['record_id'] ?? '').toString().trim();
      final oldPbId = CategoryServiceExtension.recordsTablePk(left);
      return (null, {
        'businessId': oldKey,
        'pocketBaseId': oldPbId,
        'end_time': incoming['start_time'],
      });
    }
    if (known.isNotEmpty) return (409, null);
    // If hydration proves the immediately preceding record was already
    // closed and there is no overlap, no predecessor update is needed.
    final actualRows = [
      for (final row in rows)
        if (row['record_id'] != business) Map<String, dynamic>.of(row),
      Map<String, dynamic>.of(incoming),
    ];
    final before = List<Map<String, dynamic>>.of(actualRows);
    if (!_projectCachedPrimaryHandoff(actualRows, actualRows.length - 1)) {
      return (409, null);
    }
    for (var i = 0; i < actualRows.length - 1; i++) {
      if (identical(actualRows[i], before[i])) continue;
      final previous = before[i];
      return (null, {
        'businessId': (previous['record_id'] ?? '').toString().trim(),
        'pocketBaseId': CategoryServiceExtension.recordsTablePk(previous),
        'end_time': incoming['start_time'],
      });
    }
    incoming['end_time'] = actualRows.last['end_time'];
    incoming['status'] = actualRows.last['status'];
    return (null, null);
  }

  /// Highlander server phase runs after the immediate local handoff preview.
  Future<void> _highlanderPrimaryServerSync({
    required _HighlanderRollbackToken? rollbackToken,
    required Map<String, dynamic> runningFields,
  }) async {
    final failureCode = await _runHighlanderStartServerPhase(runningFields);
    if (failureCode == null) {
      clearOptimisticTimelineUi(notifyTimeline: false);
      unawaited(offlineSync.refreshPendingCount());
      return;
    }
    if (failureCode == 401 || failureCode == 403) {
      await _enqueueHighlanderStartMutation(
        runningFields,
        error: failureCode,
        syncStatus: RecordMutationOutbox.syncStatusPausedAuth,
      );
      offlineSync.setAuthPaused(true, message: 'HTTP $failureCode');
      final loc = currentLocale.value;
      final msg = failureCode == 401
          ? t(loc, 'error_record_create_unauthorized')
          : t(loc, 'error_record_create_forbidden');
      _brainSnackError(msg);
      return;
    }
    if (_recordMutationRetriableHttpCode(failureCode)) {
      await _enqueueHighlanderStartMutation(runningFields, error: failureCode);
      offlineSync.setConnectivityOffline(true);
      return;
    }
    DatabaseService._log('HIGHLANDER server phase failed: HTTP $failureCode');
    await _runBatchedRecordCacheTimelineNotify(() async {
      _restoreHighlanderRollbackToken(rollbackToken);
      clearOptimisticTimelineUi();
      _printAtomicCheckRunningCount();
    });
    AppSnack.failed();
  }
}
