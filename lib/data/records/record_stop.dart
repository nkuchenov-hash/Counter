part of '../database_service.dart';

extension RecordStopExtension on DatabaseService {
  /// PocketBase PATCH stop after [resolvedPbId] is known (shadow or awaited resolve).
  Future<bool> _patchStopRecordNetworkPhase(
    String originalInput,
    String resolvedPbId,
    DateTime stopUtc,
  ) async {
    final nowIso = stopUtc.toIso8601String();
    DatabaseService._log(
      'PATCH_ID_TRACE: stopRecordByDocId pb id=$resolvedPbId',
    );
    final stopFields = _nocoFieldsForPatch(<String, dynamic>{
      'end_time': nowIso,
      'status': 'stopped',
    });
    final stopCode = await _patchRecordsRowWith404Recovery(
      originalQueryId: originalInput,
      restId: resolvedPbId,
      fields: stopFields,
      debugPbClientException: true,
    );
    if (stopCode == 404) {
      _purgeGhostRecordById(resolvedPbId);
      _clearOptimisticStopKeysForRecord(originalInput);
      if (_lastRecordsPatchSkippedDeadLetter) {
        _brainSnackError(t(currentLocale.value, 'error_stop_dead_letter_skip'));
      } else {
        _snackStopHttpFailure(404);
      }
      return false;
    }
    final ok = stopCode >= 200 && stopCode < 300;
    if (ok) {
      _clearOptimisticStopKeysForRecord(originalInput);
      AppSnack.updated();
      unawaited(offlineSync.refreshPendingCount());
      return true;
    }
    if (stopCode == 401 || stopCode == 403) {
      await _enqueueStopPatchMutation(
        stopTimeIso: stopUtc.toIso8601String(),
        originalInput: originalInput,
        pocketBaseId: resolvedPbId,
        error: stopCode,
        syncStatus: RecordMutationOutbox.syncStatusPausedAuth,
      );
      offlineSync.setAuthPaused(true, message: 'HTTP $stopCode');
      _snackStopHttpFailure(stopCode);
      return true;
    }
    if (_recordMutationRetriableHttpCode(stopCode)) {
      await _enqueueStopPatchMutation(
        stopTimeIso: stopUtc.toIso8601String(),
        originalInput: originalInput,
        pocketBaseId: resolvedPbId,
        error: stopCode,
      );
      offlineSync.setConnectivityOffline(true);
      return true;
    }
    _clearOptimisticStopKeysForRecord(originalInput);
    _notifyTimelineAfterRecordCacheMutation();
    _snackStopHttpFailure(stopCode);
    return false;
  }

  /// Stops a record via PocketBase `records` PATCH — the argument must resolve to PB row **`id`** (15-char).
  /// Legacy column `record_id` (UUID) is mapped internally but must not be passed from UI as the primary key.
  /// Returns **`true` only** for **2xx** (not 404). Optimistic UI reverts when the request fails.
  Future<bool> stopRecordByDocId(String recordId) async {
    if (!_isInitialized) {
      debugPrint(
        '[ABORT_REASON] Exiting early because: !_isInitialized (_isInitialized=$_isInitialized). No PATCH.',
      );
      _brainSnackError(t(currentLocale.value, 'error_stop_brain_not_ready'));
      return false;
    }
    if (!_hasAuthenticatedUserId) {
      debugPrint(
        '[ABORT_REASON] Exiting early because: PocketBase auth record id is missing (_isInitialized=$_isInitialized, currentProfileId=$currentProfileId). No PATCH.',
      );
      _brainSnackError(t(currentLocale.value, 'error_stop_brain_not_ready'));
      return false;
    }
    var rid = recordId.trim();
    if (rid.isEmpty) {
      debugPrint(
        '[ABORT_REASON] Exiting early because: trimmed recordId is empty. No PATCH.',
      );
      _brainSnackError(t(currentLocale.value, 'error_stop_empty_doc_id'));
      return false;
    }
    if (_stopRecordInFlightKeys.contains(rid)) {
      return false;
    }
    _stopRecordInFlightKeys.add(rid);
    final originalInput = rid;
    final stopUtc = DatabaseService.getPlanetaryNow().toUtc();
    _applyOptimisticStopUiSnapshot(originalInput, stopUtc);

    final shadowRid = _tryResolveRecordIdFromCacheOnly(originalInput);
    if (shadowRid != null &&
        DatabaseService._isLikelyPocketBaseRowId(shadowRid)) {
      unawaited(
        _patchStopRecordNetworkPhase(originalInput, shadowRid, stopUtc)
            .catchError((Object e, StackTrace st) async {
              DatabaseService._log('stopRecordByDocId shadow async: $e');
              DatabaseService._log(st.toString());
              if (e is ClientException) {
                final code = e.statusCode;
                if (code == 401 || code == 403) {
                  await _enqueueStopPatchMutation(
                    stopTimeIso: stopUtc.toIso8601String(),
                    originalInput: originalInput,
                    pocketBaseId: shadowRid,
                    error: code,
                    syncStatus: RecordMutationOutbox.syncStatusPausedAuth,
                  );
                  offlineSync.setAuthPaused(true, message: 'HTTP $code');
                  _snackStopHttpFailure(code);
                  return true;
                }
                if (_recordMutationRetriableHttpCode(code)) {
                  await _enqueueStopPatchMutation(
                    stopTimeIso: stopUtc.toIso8601String(),
                    originalInput: originalInput,
                    pocketBaseId: shadowRid,
                    error: code,
                  );
                  offlineSync.setConnectivityOffline(true);
                  return true;
                }
              } else if (_recordMutationRetriableHttpCode(0)) {
                await _enqueueStopPatchMutation(
                  stopTimeIso: stopUtc.toIso8601String(),
                  originalInput: originalInput,
                  pocketBaseId: shadowRid,
                  error: e,
                );
                offlineSync.setConnectivityOffline(true);
                return true;
              }
              _clearOptimisticStopKeysForRecord(originalInput);
              _notifyTimelineAfterRecordCacheMutation();
              if (e is ClientException) {
                _snackStopHttpFailure(e.statusCode);
              } else {
                _brainSnackError(
                  t(currentLocale.value, 'error_prefix').replaceAll('%s', '$e'),
                );
              }
              return false;
            })
            .whenComplete(() {
              _stopRecordInFlightKeys.remove(originalInput);
            }),
      );
      return true;
    }

    try {
      rid = await _resolveRecordIdForStopOrDelete(rid);
      if (!DatabaseService._isLikelyPocketBaseRowId(rid)) {
        debugPrint(
          '[ABORT_REASON] After resolve, rid="$rid" is not a PocketBase row id segment (fails _isLikelyPocketBaseRowId). Throwing LegacyIdResolutionException.',
        );
        throw LegacyIdResolutionException(originalInput);
      }
      return await _patchStopRecordNetworkPhase(originalInput, rid, stopUtc);
    } on LegacyIdResolutionException catch (e, st) {
      debugPrint('UI ERROR: $e');
      debugPrint(
        '[ABORT_REASON] LegacyIdResolutionException — could not map input to PB row id: $e',
      );
      DatabaseService._log('stopRecordByDocId: $e');
      DatabaseService._log(st.toString());
      _clearOptimisticStopKeysForRecord(originalInput);
      _notifyTimelineAfterRecordCacheMutation();
      _brainSnackError(t(currentLocale.value, 'error_stop_id_unresolved'));
      return false;
    } on ClientException catch (e, st) {
      debugPrint('UI ERROR: $e');
      debugPrint(
        '[ABORT_REASON] stopRecordByDocId: PocketBase ClientException status=${e.statusCode} $e',
      );
      DatabaseService._log('stopRecordByDocId failed: $e');
      DatabaseService._log(st.toString());
      final code = e.statusCode;
      if (code == 401 || code == 403) {
        await _enqueueStopPatchMutation(
          stopTimeIso: stopUtc.toIso8601String(),
          originalInput: originalInput,
          pocketBaseId: rid,
          error: code,
          syncStatus: RecordMutationOutbox.syncStatusPausedAuth,
        );
        offlineSync.setAuthPaused(true, message: 'HTTP $code');
        _snackStopHttpFailure(code);
        return true;
      }
      if (_recordMutationRetriableHttpCode(code)) {
        await _enqueueStopPatchMutation(
          stopTimeIso: stopUtc.toIso8601String(),
          originalInput: originalInput,
          pocketBaseId: rid,
          error: code,
        );
        offlineSync.setConnectivityOffline(true);
        return true;
      }
      _clearOptimisticStopKeysForRecord(originalInput);
      _notifyTimelineAfterRecordCacheMutation();
      _snackStopHttpFailure(code);
      return false;
    } catch (e, st) {
      debugPrint('UI ERROR: $e');
      debugPrint(
        '[ABORT_REASON] stopRecordByDocId: unexpected exception before/after PATCH: $e',
      );
      DatabaseService._log('stopRecordByDocId failed: $e');
      DatabaseService._log(st.toString());
      if (_recordMutationRetriableHttpCode(0)) {
        await _enqueueStopPatchMutation(
          stopTimeIso: stopUtc.toIso8601String(),
          originalInput: originalInput,
          pocketBaseId: rid,
          error: e,
        );
        offlineSync.setConnectivityOffline(true);
        return true;
      }
      _clearOptimisticStopKeysForRecord(originalInput);
      _notifyTimelineAfterRecordCacheMutation();
      _brainSnackError(
        t(currentLocale.value, 'error_prefix').replaceAll('%s', '$e'),
      );
      return false;
    } finally {
      _stopRecordInFlightKeys.remove(originalInput);
    }
  }

  /// Alias for [stopRecordByDocId] (Sacred Law / singleton stop).
  Future<bool> stopRecord(String recordId) async => stopRecordByDocId(recordId);
}
