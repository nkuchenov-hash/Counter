part of '../database_service.dart';

extension RecordStopExtension on DatabaseService {
  /// Accept an explicit stop locally before any REST identity lookup or conditional stop request.
  /// The durable operation captures the original stop time and auth owner.
  /// The server preserves an already-final manual boundary. Remote acknowledgement is independent of the visible timer transition.
  Future<bool> stopRecordByDocId(String recordId) async {
    if (!_isInitialized || !_hasAuthenticatedUserId) {
      _brainSnackError(t(currentLocale.value, 'error_stop_brain_not_ready'));
      return false;
    }
    final originalInput = recordId.trim();
    if (originalInput.isEmpty) {
      _brainSnackError(t(currentLocale.value, 'error_stop_empty_doc_id'));
      return false;
    }
    final owner = _pidForPbFilter;
    final businessId = _outboxBusinessIdForRecord(originalInput);
    if (businessId.isEmpty || _stopRecordInFlightKeys.contains(businessId)) {
      return false;
    }
    if (_optimisticEndByKey.containsKey(businessId)) return true;
    final cachedId = _tryResolveRecordIdFromCacheOnly(originalInput);
    final candidate = cachedId ?? originalInput;
    final pbId = DatabaseService._isLikelyPocketBaseRowId(candidate) ? candidate : '';
    final bounds = primaryStopBoundaries(_cachedFlatRecords,
      isPrimary: (row) => row['user_id'] == owner &&
          !_rowHasNonEmptyParent(row['parent_id']) && !_optimisticRowDeletedRaw(row));
    final end = capPrimaryStop(DatabaseService.getPlanetaryNow().toUtc(), bounds[businessId]);
    _stopRecordInFlightKeys.add(businessId);
    _applyOptimisticStopUiSnapshot(originalInput, end);
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      await RecordMutationOutbox.enqueue(prefs,
        RecordMutationOutbox.newStopPatchItem(
          businessId: businessId, pocketBaseId: pbId,
          originalQueryId: originalInput, endTimeIso: end.toIso8601String(),
          owner: owner,
        ),
      );
      unawaited(offlineSync.refreshPendingCount());
      if (_userIdForWhere == owner) {
        AppSnack.updated();
        unawaited(flushPendingRecordMutations());
      }
      return true;
    } catch (e) {
      DatabaseService._log('RECORD_OUTBOX_ENQUEUE stop: $e');
      if (_userIdForWhere == owner) {
        _clearOptimisticStopKeysForRecord(originalInput);
        AppSnack.failed();
      }
      return false;
    } finally {
      _stopRecordInFlightKeys.remove(businessId);
    }
  }

  Future<bool> stopRecord(String recordId) async => stopRecordByDocId(recordId);
}
