part of '../database_service.dart';

// Serialize PATCH writes per record. Network writes dispatched by rapid Notes
// autosaves must reach PocketBase in the same order as local revisions.
// This queue is network-only: record UI updates remain fully optimistic.
final Map<String, Future<void>> _recordPatchNetworkTails =
    <String, Future<void>>{};

/// All known aliases must remain ordered, including legacy REST ids.
@visibleForTesting
Set<String> recordOutboxIdentityKeys(Map<String, dynamic> item) => {
  for (final field in ['businessId', 'pocketBaseId', 'originalQueryId'])
    if ((item[field] ?? '').toString().trim().isNotEmpty)
      (item[field] ?? '').toString().trim(),
};

/// Preliminary eligibility; server ownership and child status still need proof.
@visibleForTesting
bool recordOutboxCanBypassBlockedEntries(
  Map<String, dynamic> item,
  Set<String> deferredKeys,
) {
  if (item['kind'] != RecordMutationOutbox.kindRecordUpdate) return false;
  final businessId = (item['businessId'] ?? '').toString().trim();
  final pbId = (item['pocketBaseId'] ?? '').toString().trim();
  if (businessId.isEmpty || DatabaseService.pocketRelationIdOrNull(pbId) != pbId ||
      pbId.isEmpty) return false;
  if (recordOutboxIdentityKeys(item).any(deferredKeys.contains)) return false;
  final payload = item['payload'];
  const metadataFields = {'title', 'note', 'notes_delta', 'checklist'};
  return payload is Map && payload.isNotEmpty &&
      payload.keys.every(metadataFields.contains);
}

/// Only classified local/validation failures may be isolated.
@visibleForTesting
bool recordOutboxFailureAllowsIndependentReplay(String error) {
  return const {
    'record_create_waiting_for_category',
    'record_stop_waiting_for_create',
    'resolve_failed:records/update',
    'resolve_failed:records/delete',
  }.contains(error) ||
      RegExp(r'^record_(create|start|stop|update|delete) HTTP (400|404|422)$')
          .hasMatch(error);
}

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
  // Even metadata PATCHes on primary records invoke interval hooks.
  Future<bool?> _canReplayIndependentChildEdit(
    Map<String, dynamic> item,
    Set<String> deferredKeys,
    String ownerId,
  ) async {
    if (!recordOutboxCanBypassBlockedEntries(item, deferredKeys)) return false;
    final id = (item['pocketBaseId'] ?? '').toString().trim();
    try {
      final row = await _pb.collection(PbCollections.records).getOne(id);
      final parent = (row.data['parent_id'] ?? '').toString().trim();
      return _pb.authStore.isValid &&
          _pb.authStore.record?.id == ownerId &&
          row.id == id &&
          row.data['user_id'] == ownerId &&
          row.data['record_id'] == _bizKey(item) &&
          DatabaseService.pocketRelationIdOrNull(parent) == parent &&
          parent.isNotEmpty &&
          !deferredKeys.contains(parent);
    } on ClientException catch (e) {
      if (e.statusCode == 404) return false;
      if (e.statusCode == 401 || e.statusCode == 403) {
        offlineSync.setAuthPaused(true, message: 'HTTP ${e.statusCode}');
      } else {
        offlineSync.setLastError('record_bypass_probe HTTP ${e.statusCode}');
      }
      return null;
    } catch (_) {
      offlineSync.setLastError('record_bypass_probe_failed');
      return null;
    }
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
      final deferredKeys = <String>{};
      var blocked = false;
      var bypassChecksRemaining = 8;
      var refreshAfterReplay = false;
      for (final item in pending) {
        if (offlineSync.authPaused || _pbHttpBackoffActive ||
            !_pb.authStore.isValid || _pb.authStore.record?.id != ownerId) {
          break;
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
          if (bypassChecksRemaining <= 0) break;
          if (!recordOutboxCanBypassBlockedEntries(item, deferredKeys)) {
            deferredKeys.addAll(keys);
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
            deferredKeys.addAll(keys);
            continue;
          }
          // Do not send an edit superseded during the proof read.
          final current = await RecordMutationOutbox.load(prefs);
          if (!current.any((entry) => entry['operationId'] == operationId)) {
            deferredKeys.addAll(keys);
            continue;
          }
        }
        if (offlineSync.authPaused || _pbHttpBackoffActive ||
            !_pb.authStore.isValid || _pb.authStore.record?.id != ownerId) {
          break;
        }
        final ok = await _flushOneRecordOutboxEntry(
          item,
          allowIdentityRecovery: !blocked,
        );
        if (_pb.authStore.record?.id != ownerId) break;
        if (ok) {
          await RecordMutationOutbox.acknowledge(prefs, operationId);
          final kind = item['kind'];
          if (kind == RecordMutationOutbox.kindRecordCreate ||
              kind == RecordMutationOutbox.kindHighlanderStart) {
            refreshAfterReplay = true;
          }
        } else {
          final error = offlineSync.lastError ?? 'sync_failed';
          await RecordMutationOutbox.markFailure(
            prefs,
            operationId,
            error: error,
          );
          blocked = true;
          deferredKeys.addAll(keys);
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
        try {
          await _fetchRecordsIntoCache(forceNetwork: true);
        } catch (_) {}
      }
      if ((await RecordMutationOutbox.load(prefs)).isEmpty) {
        offlineSync.clearErrors();
      }
    } finally {
      offlineSync.setSyncing(false);
      unawaited(offlineSync.refreshPendingCount());
      _recordMutationOutboxFlushInFlight = false;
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
  }) async {
    final report = _captureSyncFailure();
    final http = _androidSyncDiagnostics ? SyncHttpFailureCapture() : null;
    final kind = (item['kind'] ?? '').toString();
    if (kind == RecordMutationOutbox.kindRecordCreate) {
      final wrapped = item['payload'];
      if (wrapped is! Map) {
        offlineSync.setLastError('record_create_missing_payload');
        return false;
      }
      final payload = Map<String, dynamic>.from(wrapped);
      final failureCode = await _runRecordCreateServerPhase(payload);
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
      offlineSync.setLastError('record_create HTTP $failureCode');
      return false;
    }
    if (kind == RecordMutationOutbox.kindHighlanderStart) {
      final wrapped = item['payload'];
      if (wrapped is! Map) {
        offlineSync.setLastError('record_start_missing_payload');
        return false;
      }
      final payload = Map<String, dynamic>.from(wrapped);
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
            if (businessId.isNotEmpty) {
              final existing = await _existingRecordForCreate(businessId);
              if (existing != null) {
                _upsertFlatRecordFromPbModel(existing);
                return true;
              }
            }
          } on ClientException catch (e) {
            report(SyncDiagnosticOperation.recordStart, e.statusCode);
            if (e.statusCode == 401 || e.statusCode == 403) {
              offlineSync.setAuthPaused(true, message: 'HTTP ${e.statusCode}');
            } else {
              offlineSync.setLastError('record_start HTTP ${e.statusCode}');
            }
            return false;
          } catch (_) {
            offlineSync.setLastError('record_start HTTP 0');
            return false;
          }
          report(SyncDiagnosticOperation.recordCategoryResolve);
          offlineSync.setLastError('record_create_waiting_for_category');
          return false; // Keep the original durable outbox item.
        }
      }
      final priorFailure = syncDiagnostics.latest;
      final failureCode = await _runHighlanderStartServerPhase(
        payload,
        refreshAfterCreate: false,
        onHttpFailure: http?.observe,
      );
      if (failureCode == null) return true;
      if (!_pbHttpBackoffActive &&
          identical(priorFailure, syncDiagnostics.latest)) {
        report(SyncDiagnosticOperation.recordStart, http?.forOutcome(failureCode));
      }
      if (failureCode == 401 || failureCode == 403) {
        offlineSync.setAuthPaused(true, message: 'HTTP $failureCode');
        return false;
      }
      if (_recordMutationRetriableHttpCode(failureCode)) {
        offlineSync.setLastError('HTTP $failureCode');
        DatabaseService.logSyncFlushFailure(
          collection: PbCollections.records,
          operation: RecordMutationOutbox.kindHighlanderStart,
          businessId: businessId,
          pocketBaseId: (item['pocketBaseId'] ?? '').toString(),
          httpStatus: failureCode,
        );
        return false;
      }
      offlineSync.setLastError('record_start HTTP $failureCode');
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
        offlineSync.setLastError('record_stop_missing_identity');
        return false;
      }
      final pbId = await _resolveRecordPbIdForOutboxReplay(
        businessId: businessId,
        pocketBaseId: storedId,
      );
      if (pbId == null || pbId.isEmpty) {
        offlineSync.setLastError('record_stop_waiting_for_create');
        return false;
      }
      final storedPayload = item['payload'];
      final storedEnd = storedPayload is Map
          ? (storedPayload['end_time'] ?? '').toString().trim()
          : '';
      final stopIso = storedEnd.isNotEmpty
          ? storedEnd
          : DatabaseService.getPlanetaryNow().toUtc().toIso8601String();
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
        try {
          await _fetchRecordsIntoCache(forceNetwork: true);
        } catch (_) {}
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
      offlineSync.setLastError('record_stop HTTP $stopCode');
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
        offlineSync.setLastError('record_update_missing_payload');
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
        offlineSync.setLastError('resolve_failed:records/update');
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
        try {
          await _fetchRecordsIntoCache(forceNetwork: true);
        } catch (_) {}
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
      offlineSync.setLastError('record_update HTTP $patchCode');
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
        offlineSync.setLastError('resolve_failed:records/delete');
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
        try {
          await _fetchRecordsIntoCache(forceNetwork: true);
        } catch (_) {}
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
      offlineSync.setLastError('record_delete HTTP $delCode');
      DatabaseService.logSyncFlushFailure(
        collection: PbCollections.records,
        operation: RecordMutationOutbox.kindRecordDelete,
        businessId: businessId,
        pocketBaseId: pbId,
        httpStatus: delCode,
      );
      return false;
    }
    offlineSync.setLastError('record_outbox_unknown_kind');
    return false;
  }

  String _bizKey(Map<String, dynamic> item) =>
      (item['businessId'] ?? '').toString().trim();

  /// A read-before-retry makes a create with a stable business UUID idempotent,
  /// including when PocketBase committed a request but its response timed out.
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
    return result.items.isEmpty ? null : result.items.first;
  }

  /// Plain creates (completed records and child records) do not stop primary
  /// records. A confirmed existing UUID is an acknowledgement, not a re-POST.
  Future<int?> _runRecordCreateServerPhase(
    Map<String, dynamic> payload,
  ) async {
    try {
      await ensurePocketBaseReady(verifyReachability: false);
      if (_pbHttpBackoffActive) return 0;
      final businessId = (payload['record_id'] ?? '').toString().trim();
      if (businessId.isEmpty) return 400;
      final existing = await _existingRecordForCreate(businessId);
      if (existing != null) {
        _upsertFlatRecordFromPbModel(existing);
        return null;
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
      final createdId = await _createRecordPb(payload);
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

  /// Highlander server phase (PATCH old + POST new). Returns **null** on success, HTTP/synthetic code on failure.
  Future<int?> _runHighlanderStartServerPhase(
    Map<String, dynamic> runningFields, {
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
      final existing = await _existingRecordForCreate(businessId);
      if (existing != null) {
        _upsertFlatRecordFromPbModel(existing);
        return null;
      }

      _recordCacheTimelineNotifyBatchDepth++;
      try {
        final handoffIso = (runningFields['start_time'] ?? '')
            .toString()
            .trim();
        if (handoffIso.isEmpty) {
          return 500;
        }
        final serverPrimaries =
            await _fetchServerRunningSacredPrimariesByPbId();
        if (serverPrimaries.isEmpty) {
          DatabaseService._log(
            'SACRED_PREFLIGHT: no running primaries on server (POST new only)',
          );
        } else {
          DatabaseService._log(
            'SACRED_PREFLIGHT: server running primaries=${serverPrimaries.length} (PATCH to handoff start)',
          );
        }
        for (final e in serverPrimaries.entries) {
          final rid = e.key;
          final row = e.value;
          final oq = (row['record_id'] ?? '').toString().trim();
          final stopIso = _highlanderStopIsoForServerRow(
            handoffIsoUtc: handoffIso,
            serverRow: row,
          );
          final stopFields = _nocoFieldsForPatch(<String, dynamic>{
            'end_time': stopIso,
            'status': 'stopped',
          });
          final code = await _patchRecordsRowWith404Recovery(
            originalQueryId: oq.isNotEmpty ? oq : rid,
            restId: rid,
            fields: stopFields,
            onHttpFailure: onHttpFailure,
          );
          if (code == 404) {
            _purgeGhostRecordById(rid);
            continue;
          }
          if (code < 200 || code >= 300) {
            return code;
          }
        }
        final createdId = await _createRecordPb(runningFields);
        if (createdId == null || createdId.trim().isEmpty) {
          if (!_pb.authStore.isValid) return 401;
          final last = _lastRecordCreateFailureHttpCode;
          if (last > 0) return last;
          return 500;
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

  /// Highlander server phase (PATCH old + POST new). Runs **after** local shadow; may log [DISPATCH].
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
