part of '../database_service.dart';

// Serialize PATCH writes per record. Network writes dispatched by rapid Notes
// autosaves must reach PocketBase in the same order as local revisions.
// This queue is network-only: record UI updates remain fully optimistic.
final Map<String, Future<void>> _recordPatchNetworkTails =
    <String, Future<void>>{};

extension RecordOutboxSyncExtension on DatabaseService {
  Future<bool> _patchRecordUpdateNetworkPhase({
    required String owner,
    required String originalInput,
    required String resolvedPbId,
    required String businessId,
    required Map<String, dynamic> updates,
    Map<String, dynamic>? rollbackRow,
    Map<String, dynamic>? expectedRow,
  }) async {
    final previous = _recordPatchNetworkTails[resolvedPbId];
    final released = Completer<void>();
    final tail = released.future;
    _recordPatchNetworkTails[resolvedPbId] = tail;
    try {
      if (previous != null) await previous;
      return await _patchRecordUpdateNetworkPhaseInOrder(
        owner: owner,
        originalInput: originalInput,
        resolvedPbId: resolvedPbId,
        businessId: businessId,
        updates: updates,
        rollbackRow: rollbackRow,
        expectedRow: expectedRow,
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
          owner: (fields['user_id'] ?? '').toString(),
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

  String _outboxBusinessIdForRecord(String originalInput) {
    final id = originalInput.trim();
    if (id.isEmpty) return id;
    final pending = _optimisticPendingStartRecordMap;
    if (pending != null && _pendingStartRecordMatchesKey(pending, id, id)) {
      final biz = (pending['record_id'] ?? '').toString().trim();
      if (biz.isNotEmpty) return biz;
    }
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
    required String owner,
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
          owner: owner,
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

  Future<bool> _enqueueRecordDeleteMutation({
    required String owner,
    required String originalInput,
    required String businessId,
    String? pocketBaseId,
    Object? error,
    String syncStatus = RecordMutationOutbox.syncStatusPending,
  }) async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      if (businessId.trim().isEmpty) return false;
      await RecordMutationOutbox.enqueue(
        prefs,
        RecordMutationOutbox.newRecordDeleteItem(
          owner: owner,
          businessId: businessId.trim(),
          pocketBaseId: pocketBaseId?.trim(),
          originalQueryId: originalInput.trim(),
          error: error,
          syncStatus: syncStatus,
        ),
      );
      unawaited(offlineSync.refreshPendingCount());
      return true;
    } catch (e) {
      DatabaseService._log('RECORD_OUTBOX_ENQUEUE delete: $e');
      return false;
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
      if (_androidSyncDiagnostics && !_recordOutboxBackoffActive &&
          _pbHttpBackoffActive) {
        // This lookup is part of an owned mutation, not a bulk refresh.
        // Leave older unresolved aliases queued during the read cooldown.
        return (await _existingRecordForCreate(businessId))?.id;
      }
      final resolved = await _resolveRecordIdForStopOrDelete(businessId);
      if (DatabaseService._isLikelyPocketBaseRowId(resolved)) return resolved;
    } catch (_) {}
    return null;
  }
  Future<void> flushPendingRecordMutations() async {
    if (!_isInitialized || !_hasAuthenticatedUserId ||
        (kIsWeb && WebRecordJournal.recordStartupRecoveryPending)) return;
    if (_recordMutationOutboxFlushInFlight || offlineSync.authPaused ||
        (_androidSyncDiagnostics && offlineSync.isOffline)) return;
    _recordMutationOutboxFlushInFlight = true;
    final completion = Completer<void>();
    _recordMutationOutboxFlushCompletion = completion;
    offlineSync.setSyncing(true);
    try {
      // A slow /api/health preflight must not prevent an authenticated
      // durable write from reaching PocketBase. Honor confirmed transport
      // failures; a timed-out Android health probe only cools down reads.
      await ensurePocketBaseReady(verifyReachability: false);
      if (_recordOutboxBackoffActive) {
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
      final legacyProofs = <String, bool>{};
      for (final original in pending) {
        if (offlineSync.authPaused || _recordOutboxBackoffActive ||
            !_pb.authStore.isValid || _pb.authStore.record?.id != ownerId) {
          break;
        }
        var item = original;
        final kind = item['kind'];
        final owner = RecordMutationOutbox.ownerOf(item);
        if (owner != null && owner != ownerId) continue;
        if (owner == null) {
          if (kind == RecordMutationOutbox.kindHighlanderStart ||
              kind == RecordMutationOutbox.kindRecordCreate) {
            // Missing or conflicting capture identity is never guessed.
            continue;
          }
          // Legacy mutations must prove the original exact PocketBase row,
          // not merely resolve an equal business UUID in the current account.
          final stored = (item['pocketBaseId'] ?? '').toString().trim();
          final originalId = (item['originalQueryId'] ?? '').toString().trim();
          final exact = DatabaseService._isLikelyPocketBaseRowId(stored) ? stored : originalId;
          var proved = legacyProofs[exact] ?? false;
          if (!legacyProofs.containsKey(exact) &&
              DatabaseService._isLikelyPocketBaseRowId(exact)) {
            try {
              final row = await _pb.collection(PbCollections.records).getOne(exact);
              proved = row.id == exact &&
                  DatabaseService._pbRecordRowUserIdString(row) == ownerId;
            } on ClientException catch (e) {
              if (e.statusCode == 401) {
                if (_isCurrentRecordCreateOwner(ownerId)) offlineSync.setAuthPaused(true, message: 'HTTP 401');
                break;
              }
              if (e.statusCode != 404 && e.statusCode != 403) {
                if (_isCurrentRecordCreateOwner(ownerId)) offlineSync.setLastError('record_owner_proof_unavailable');
                break;
              }
            } catch (_) {
              if (_isCurrentRecordCreateOwner(ownerId)) offlineSync.setLastError('record_owner_proof_unavailable');
              break;
            }
          }
          if (!_isCurrentRecordCreateOwner(ownerId)) break;
          legacyProofs[exact] = proved;
          if (!proved) {
            offlineSync.setLastError('record_legacy_owner_unverified');
            blocked = true;
            barriers.defer(item);
            continue;
          }
          item = {...item, 'pocketBaseId': exact};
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
            if (offlineSync.authPaused || _recordOutboxBackoffActive ||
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
        if (offlineSync.authPaused || _recordOutboxBackoffActive ||
            !_pb.authStore.isValid || _pb.authStore.record?.id != ownerId) {
          break;
        }
        String? replayError;
        final ok = await _flushOneRecordOutboxEntry(
          item,
          expectedOwner: ownerId,
          allowIdentityRecovery: !blocked && owner != null,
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
          final unplaced = error == 'record_start HTTP 409';
          barriers.defer(item, placementConflict: unplaced);
          if (unplaced) refreshAfterReplay = true;
          if (offlineSync.authPaused || _recordOutboxBackoffActive ||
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
      _recordMutationOutboxFlushCompletion = null;
      completion.complete();
      offlineSync.setSyncing(isSyncFlushInFlight && !offlineSync.authPaused);
      unawaited(offlineSync.refreshPendingCount());
    }
  }

  // Resolve a stale REST id by user-scoped business UUID.
  Future<int> _replayRecordPatchWithBusinessIdRecovery({
    required String businessId,
    required String originalInput,
    required String pbId,
    required String expectedOwner,
    required Map<String, dynamic> fields,
    required bool allowIdentityRecovery,
    ValueChanged<int>? onHttpFailure,
  }) async {
    final ownerId = expectedOwner;
    if (!_isCurrentRecordCreateOwner(ownerId)) return 401;
    final code = await _patchRecordsRowWith404Recovery(
      expectedOwnerId: ownerId,
      verifyReachability: !_androidSyncDiagnostics,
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
        expectedOwnerId: ownerId,
        verifyReachability: !_androidSyncDiagnostics,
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

  // A queued timer stop is distinct from a manual time edit. The server
  // atomically decides whether the captured boundary still applies.
  Future<int> _replayConditionalRecordStop({
    required String businessId,
    required String pbId,
    required String owner,
    required String endTime,
    required bool allowIdentityRecovery,
    ValueChanged<int>? onHttpFailure,
  }) async {
    Future<int> send(String id) async {
      if (!_isCurrentRecordCreateOwner(owner)) return 401;
      final token = _pb.authStore.token;
      try {
        final response = await _pb.send<Map<String, dynamic>>(
          '/api/lifeos/record-handoff/stop',
          method: 'POST',
          headers: {'Authorization': token},
          body: {'recordId': id, 'businessId': businessId, 'endTime': endTime},
        ).timeout(const Duration(seconds: 12));
        if (!_isCurrentRecordCreateOwner(owner)) return 401;
        if (_pb.authStore.token != token) return 503;
        final row = response['record'];
        if (row is! Map || row['id'] != id || row['user_id'] != owner ||
            (row['record_id'] != businessId && businessId != id) ||
            !const ['stopped', 'completed'].contains(row['status']) ||
            CategoryServiceExtension._parseDateTimeUtc(row['end_time']) == null) {
          return 503; // An unverified response never acknowledges the journal.
        }
        final model = RecordModel.fromJson(Map<String, dynamic>.from(row));
        return _upsertFlatRecordFromPbModel(model, suppressTimelineNotify: true)
            ? 200 : 503;
      } on ClientException catch (e) {
        onHttpFailure?.call(e.statusCode);
        return e.statusCode;
      } catch (_) {
        return 0;
      }
    }

    final code = await send(pbId);
    if (code != 404 || !allowIdentityRecovery || businessId == pbId ||
        !_isCurrentRecordCreateOwner(owner)) {
      return code;
    }
    try {
      final existing = await _existingRecordForCreate(businessId);
      if (existing == null || existing.id == pbId ||
          !_isCurrentRecordCreateOwner(owner)) {
        return code;
      }
      return await send(existing.id);
    } on ClientException catch (e) {
      onHttpFailure?.call(e.statusCode);
      return e.statusCode;
    } catch (_) {
      return 0;
    }
  }

  Future<bool> _flushOneRecordOutboxEntry(
    Map<String, dynamic> item, {
    required String expectedOwner,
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
          await _loadRulesFromNoco(verifyReachability: !_androidSyncDiagnostics);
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
        predecessor: item['predecessorStop'] is Map
            ? Map<String, dynamic>.from(item['predecessorStop'] as Map)
            : null,
        refreshAfterCreate: false,
        outboxReplay: true,
        onHttpFailure: http?.observe,
      );
      if (failureCode == null) return true;
      if (failureCode == 409) {
        report(SyncDiagnosticOperation.recordStart, http?.forOutcome(409));
        fail('record_start HTTP 409');
        return false; // Conflict did not mutate the server. Keep this draft.
      }
      if (!_recordOutboxBackoffActive &&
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
      final stopCode = await _replayConditionalRecordStop(
        businessId: businessId,
        pbId: pbId,
        owner: expectedOwner,
        endTime: stopIso,
        allowIdentityRecovery: allowIdentityRecovery,
        onHttpFailure: http?.observe,
      );
      if (_pb.authStore.record?.id != expectedOwner) return false;
      if (stopCode >= 200 && stopCode < 300) {
        _optimisticEndByKey.remove(originalInput);
        _clearOptimisticStopKeysForRecord(businessId);
        _notifyTimelineAfterRecordCacheMutation();
        return true;
      }
      if (!_recordOutboxBackoffActive) {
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
        expectedOwner: expectedOwner,
        fields: _nocoFieldsForPatch(updates),
        allowIdentityRecovery: allowIdentityRecovery,
        onHttpFailure: http?.observe,
      );
      if (_pb.authStore.record?.id != expectedOwner) return false;
      if (patchCode >= 200 && patchCode < 300) {
        _notifyTimelineAfterRecordCacheMutation();
        return true;
      }
      if (!_recordOutboxBackoffActive) {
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
      var confirmedId = pbId;
      var delCode = await _deleteRecordsRowWithFallback(
        expectedOwnerId: expectedOwner,
        verifyReachability: false,
        restId: confirmedId,
        onHttpFailure: http?.observe,
      );
      if (!_isCurrentRecordCreateOwner(expectedOwner)) return false;
      if (delCode == 404 && allowIdentityRecovery && businessId != pbId) {
        // A stale row ID is not proof that the business record is gone.
        try {
          final existing = await _existingRecordForCreate(businessId);
          if (!_isCurrentRecordCreateOwner(expectedOwner)) return false;
          if (existing != null) {
            if (existing.id == pbId) {
              fail('record_delete_identity_still_exists');
              return false;
            }
            confirmedId = existing.id;
            delCode = await _deleteRecordsRowWithFallback(
              expectedOwnerId: expectedOwner,
              verifyReachability: false,
              restId: confirmedId,
              onHttpFailure: http?.observe,
            );
            // Another 404 after re-resolution is not a confirmed deletion.
            if (delCode == 404) {
              fail('record_delete_identity_changed');
              return false;
            }
          }
        } on ClientException catch (e) {
          delCode = e.statusCode;
          if (delCode == 404) delCode = 503;
        } catch (_) {
          delCode = 0;
        }
      }
      if (!_isCurrentRecordCreateOwner(expectedOwner)) return false;
      if (delCode == 404 || (delCode >= 200 && delCode < 300)) {
        // Clear only the confirmed owned row. A late full-list read must not
        // revive it, including an idempotent DELETE response.
        for (final id in {pbId, confirmedId}) {
          _rememberConfirmedRecordChange(id, null);
          _removeCachedFlatRecordByPk(id);
        }
        for (final key in [businessId, originalInput, pbId, confirmedId]) {
          _optimisticDeletedKeys.remove(key);
        }
        _notifyTimelineAfterRecordCacheMutation();
        return true;
      }
      if (delCode == 400 || delCode == 422) {
        _optimisticDeletedKeys.removeAll(recordOutboxIdentityKeys(item));
        _notifyTimelineAfterRecordCacheMutation();
        _snackDeleteHttpFailure(delCode);
      }
      if (!_recordOutboxBackoffActive) {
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
    if (!_isCurrentRecordCreateOwner(userId)) throw AuthenticatedUserIdRequiredException();
    final token = _pb.authStore.token;
    final result = await _pb.collection(PbCollections.records).getList(
      page: 1,
      perPage: 2,
      filter:
          'user_id = "${_escapeForPbFilter(userId)}" && '
          'record_id = "${_escapeForPbFilter(businessId)}"',
      headers: {'Authorization': token},
    ).timeout(const Duration(seconds: 12));
    if (!_isCurrentRecordCreateOwner(userId)) {
      throw ClientException(statusCode: 401);
    }
    if (_pb.authStore.token != token) throw ClientException(statusCode: 503);
    if (result.items.isEmpty) return null;
    if (result.items.length != 1) throw ClientException(statusCode: 409);
    final found = result.items.single;
    if (DatabaseService._pbRecordRowUserIdString(found) != userId ||
        found.getStringValue('record_id') != businessId ||
        !DatabaseService._isLikelyPocketBaseRowId(found.id)) {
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
      if (_recordOutboxBackoffActive) return 0;
      final businessId = (payload['record_id'] ?? '').toString().trim();
      if (businessId.isEmpty) return 400;
      final capturedOwner = (payload['user_id'] ?? '').toString().trim();
      if (!_isCurrentRecordCreateOwner(capturedOwner)) return 401;
      final existing = await _existingRecordForCreate(businessId);
      if (!_isCurrentRecordCreateOwner(capturedOwner)) return 401;
      if (existing != null) {
        return _upsertFlatRecordFromPbModel(existing) ? null : 403;
      }
      final sourcePlan = DatabaseService.pocketRelationIdOrNull(
        payload['source_plan_id']?.toString(),
      );
      if (sourcePlan != null) {
        final category = await _resolveCategoryIdFromSourcePlanPbId(
          sourcePlan, verifyReachability: false,
        );
        if (!_isCurrentRecordCreateOwner(capturedOwner)) return 401;
        if (_planLocalCategoryIdIsConcrete(category)) {
          final pair = _recordCategoryDualityForLocalId(category!);
          if (pair != null) {
            payload['category_id'] = pair.relationId;
            payload['category_link'] = pair.relationId;
          }
        }
      }
      // Rehydrate missing category relations before POST, while the original
      // UUID-keyed create remains safe in the persistent outbox.
      if (!_normalizeRecordCategoryFieldsForPbApi(
        Map<String, dynamic>.from(payload),
      )) {
        try {
          await _loadRulesFromNoco(verifyReachability: !_androidSyncDiagnostics);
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

  /// Keep the immediate local handoff; reconcile durable starts transactionally
  /// using actual start time on the server, including starts without a local
  /// predecessor. Never fall back to a plain create on an older server.
  Future<int?> _runHighlanderStartServerPhase(
    Map<String, dynamic> runningFields, {
    Map<String, dynamic>? predecessor,
    bool refreshAfterCreate = true,
    bool outboxReplay = false,
    ValueChanged<int>? onHttpFailure,
  }) async {
    try {
      final capturedOwner = (runningFields['user_id'] ?? '').toString().trim();
      if (!_isCurrentRecordCreateOwner(capturedOwner)) return 401;
      final androidReplay = outboxReplay && _androidSyncDiagnostics;
      final sp = runningFields['source_plan_id'];
      if (sp != null) {
        final planId =
            DatabaseService.pocketRelationIdOrNull(sp.toString()) ??
            sp.toString().trim();
        if (planId.isNotEmpty) {
          final pc = await _resolveCategoryIdFromSourcePlanPbId(
            planId,
            verifyReachability: !androidReplay,
          );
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
      if (outboxReplay ? _recordOutboxBackoffActive : _pbHttpBackoffActive) {
        return 0;
      }
      if (!_isCurrentRecordCreateOwner(capturedOwner)) return 401;
      final token = _pb.authStore.token;
      final businessId = (runningFields['record_id'] ?? '').toString().trim();
      final start = primaryHandoffStart(runningFields);
      if (businessId.isEmpty || start == null) return 400;

      final fields = _recordsPatchFieldsJsonStrings(
        _nocoFieldsForPatch({
          ...runningFields,
          'start_time': start.toUtc().toIso8601String(),
          // The local projection may cap a pending start at a known next row.
          // It is not a manual stop. The authoritative neighbor decides the cap.
          'end_time': null,
          'status': 'running',
        }),
      );
      if (!_normalizeRecordCategoryFieldsForPbApi(fields)) return 400;
      final hint = (predecessor?['pocketBaseId'] ?? '').toString().trim();
      final request = _pb.send<Map<String, dynamic>>(
        '/api/lifeos/record-handoff/start',
        method: 'POST',
        headers: {'Authorization': token},
        body: {
          'record': fields,
          'predecessorId':
              DatabaseService._isLikelyPocketBaseRowId(hint) ? hint : '',
        },
      );
      // A hung transport must not pin the drain. The handoff route is
      // idempotent on this unchanged record_id and captured start instant.
      final response = await (androidReplay
          ? request.timeout(const Duration(seconds: 12))
          : request);
      if (!_isCurrentRecordCreateOwner(capturedOwner)) return 401;
      // The response can arrive across token refresh or logout/login to the
      // same profile. Retry the stable business ID rather than pausing auth.
      if (_pb.authStore.token != token) {
        return 503;
      }
      final raw = response['record'];
      if (raw is! Map ||
          raw['user_id'] != capturedOwner ||
          raw['record_id'] != businessId ||
          !DatabaseService._isLikelyPocketBaseRowId(raw['id']?.toString() ?? '')) {
        return 503;
      }
      final created = RecordModel.fromJson(Map<String, dynamic>.from(raw));
      final updates = response['updatedRecords'];
      final reconciled = <RecordModel>[];
      if (updates != null) {
        if (updates is! List) return 503;
        for (final row in updates) {
          if (row is! Map ||
              row['user_id'] != capturedOwner ||
              !DatabaseService._isLikelyPocketBaseRowId(
                row['id']?.toString() ?? '',
              )) {
            return 503;
          }
          reconciled.add(RecordModel.fromJson(Map<String, dynamic>.from(row)));
        }
      }
      var cached = false;
      _runBatchedRecordCacheTimelineNotifySync(() {
        for (final record in reconciled) {
          _upsertFlatRecordFromPbModel(record, suppressTimelineNotify: true);
        }
        cached = _upsertFlatRecordFromPbModel(
          created,
          suppressTimelineNotify: true,
        );
      });
      if (!cached) return 503;
      await _finalizeRecordCreateHandshake(pocketCreatedRecordId: created.id);
      if (refreshAfterCreate && _isCurrentRecordCreateOwner(capturedOwner)) {
        try {
          await _fetchRecordsIntoCache(forceNetwork: true);
        } catch (_) {}
      }
      return null;
    } on ClientException catch (e) {
      onHttpFailure?.call(e.statusCode);
      return e.statusCode;
    } catch (e) {
      DatabaseService._log('HIGHLANDER server phase failed: $e');
      return 0;
    }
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
