part of '../database_service.dart';

extension RecordPendingProjectionExtension on DatabaseService {
  /// Rebuild local create shadows from the durable outbox after a restart or
  /// full PocketBase refresh. A server snapshot must not hide unflushed input.
  Future<void> _mergePendingRecordCreatesIntoRows(
    List<Map<String, dynamic>> rows,
    SharedPreferences prefs,
  ) async {
    final currentOwner = _userIdForWhere;
    if (currentOwner == null) return;
    final queue = await RecordMutationOutbox.load(prefs);
    if (_userIdForWhere != currentOwner) return;
    // The optimistic hide must survive closing the process after accepting a
    // delete, including a failed network dispatch. Unknown legacy owners
    // are not projected into a different signed-in account.
    for (final item in queue) {
      if (item['kind'] != RecordMutationOutbox.kindRecordDelete ||
          RecordMutationOutbox.ownerOf(item) != currentOwner ||
          const ['record_delete HTTP 400', 'record_delete HTTP 422'].contains(item['lastError'])) {
        continue;
      }
      _optimisticDeletedKeys.addAll(recordOutboxIdentityKeys(item));
    }
    final localStarts = <String>{};
    for (final item in queue) {
      final kind = (item['kind'] ?? '').toString();
      if (kind != RecordMutationOutbox.kindHighlanderStart &&
          kind != RecordMutationOutbox.kindRecordCreate) {
        continue;
      }
      final raw = item['payload'];
      if (raw is! Map) continue;
      final fields = Map<String, dynamic>.from(raw);
      final businessId = (fields['record_id'] ?? '').toString().trim();
      final owner = (fields['user_id'] ?? '').toString().trim();
      if (businessId.isEmpty || owner != currentOwner) continue;
      // A server-confirmed conflict is durable in the journal and retryable,
      // but is not a saved timeline interval and must not stop another timer.
      if (kind == RecordMutationOutbox.kindHighlanderStart &&
          item['lastError'] == 'record_start HTTP 409') {
        continue;
      }
      Map<String, dynamic>? shadow;
      for (final existing in _cachedFlatRecords) {
        if ((existing['record_id'] ?? '').toString().trim() == businessId) {
          shadow = existing;
          break;
        }
      }
      final index = rows.indexWhere(
        (r) => (r['record_id'] ?? '').toString().trim() == businessId,
      );
      if (index >= 0) {
        // A later locally accepted start may already have stopped this
        // record. Do not let an older server snapshot show two actives.
        if (shadow != null &&
            shadow['status'] == 'stopped' &&
            rows[index]['status'] == 'running') {
          rows[index] = <String, dynamic>{
            ...rows[index],
            'status': 'stopped',
            'end_time': shadow['end_time'],
            if (shadow['_localHandoffSuccessor'] != null)
              '_localHandoffSuccessor': shadow['_localHandoffSuccessor'],
          };
        }
        continue;
      }
      if (kind == RecordMutationOutbox.kindHighlanderStart) {
        // Only an uncommitted successor has a locally projected edge.
        // A server-confirmed identity may have been manually moved.
        localStarts.add(businessId);
      }
      rows.add(<String, dynamic>{
        ...fields,
        if (shadow != null) ...shadow,
        'id': shadow?['id'] ?? businessId,
        '_pb_record_id': '',
        '_highlanderPendingPost': true,
      });
    }
    // Stop operations are durable before PATCH. Rebuild the overlay when
    // volatile state was lost, but never project another owner's stop.
    final stops = queue.where((item) =>
        item['kind'] == RecordMutationOutbox.kindStopPatch &&
        item['owner_id'] == currentOwner).toList();
    if (stops.isNotEmpty) {
      final boundaries = primaryStopBoundaries(rows,
        isPrimary: (row) => row['user_id'] == currentOwner &&
            !_rowHasNonEmptyParent(row['parent_id']) && !_optimisticRowDeletedRaw(row));
      final byKey = <String, int>{};
      for (var index = 0; index < rows.length; index++) {
        final row = rows[index];
        if (row['user_id'] != currentOwner) continue;
        final business = (row['record_id'] ?? '').toString().trim();
        final pk = CategoryServiceExtension.recordsTablePk(row);
        if (business.isNotEmpty) byKey[business] = index;
        if (pk.isNotEmpty) byKey[pk] = index;
      }
      for (final item in stops) {
        final payload = item['payload'];
        if (payload is! Map) continue;
        final business = (item['businessId'] ?? '').toString().trim();
        final pb = (item['pocketBaseId'] ?? '').toString().trim();
        final index = byKey[business] ?? byKey[pb];
        if (index == null) continue;
        final row = rows[index];
        final capturedEnd = DateTime.tryParse((payload['end_time'] ?? '').toString());
        final start = primaryHandoffStart(row);
        if (capturedEnd == null || start == null || capturedEnd.isBefore(start)) continue;
        final rowBusiness = (row['record_id'] ?? '').toString().trim();
        final end = capPrimaryStop(capturedEnd, boundaries[rowBusiness.isEmpty ? pb : rowBusiness]);
        final localHandoff = row['_localHandoffSuccessor'] != null;
        final existingEnd = DateTime.tryParse((row['end_time'] ?? '').toString());
        if (!CategoryServiceExtension._isNocoRowSacredStopTarget(row) &&
            !(localHandoff && existingEnd != null && !end.isAfter(existingEnd))) continue;
        for (final key in [business, pb, CategoryServiceExtension.recordsTablePk(row)]) {
          if (key.isNotEmpty) _optimisticEndByKey[key] = _OptimisticEndPatch(end.toUtc());
        }
        rows[index] = {...row, 'end_time': end.toUtc().toIso8601String(), 'status': 'stopped'}
          ..remove('_localHandoffSuccessor');
      }
    }
    // With no in-memory shadow after restart, replay local start in cache
    // using the stored start_time. Do not recreate multiple running rows.
    projectPendingPrimaryHandoffs(
      rows,
      localStarts,
      isPrimary: (row) => !_rowHasNonEmptyParent(row['parent_id']),
      isOpen: CategoryServiceExtension._isNocoRowSacredStopTarget,
    );

  }
}
