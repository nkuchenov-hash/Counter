part of '../database_service.dart';

extension RecordPendingProjectionExtension on DatabaseService {
  /// Rebuild local create shadows from the durable outbox after a restart or
  /// full PocketBase refresh. A server snapshot must not hide unflushed input.
  Future<void> _mergePendingRecordCreatesIntoRows(
    List<Map<String, dynamic>> rows,
    SharedPreferences prefs,
  ) async {
    final queue = await RecordMutationOutbox.load(prefs);
    final localStarts = <String>{};
    final capturedStops = <({String successor, Map<dynamic, dynamic> stop})>[];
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
      if (businessId.isEmpty || owner != _pidForPbFilter) continue;
      // A server-confirmed conflict is durable in the journal and retryable,
      // but is not a saved timeline interval and must not stop another timer.
      if (kind == RecordMutationOutbox.kindHighlanderStart &&
          item['lastError'] == 'record_start HTTP 409') {
        continue;
      }
      if (kind == RecordMutationOutbox.kindHighlanderStart) {
        final stop = item['predecessorStop'];
        if (item['handoffVersion'] != 1) {
          localStarts.add(businessId);
        } else if (stop is Map) {
          capturedStops.add((successor: businessId, stop: stop));
        }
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
      rows.add(<String, dynamic>{
        ...fields,
        if (shadow != null) ...shadow,
        'id': shadow?['id'] ?? businessId,
        '_pb_record_id': '',
        '_highlanderPendingPost': true,
      });
    }
    // With no in-memory shadow after restart, replay local start in cache
    // using the stored start_time. Do not recreate multiple running rows.
    if (capturedStops.isNotEmpty) {
      final byBusinessId = <String, int>{};
      final byPocketId = <String, int>{};
      for (var index = 0; index < rows.length; index++) {
        final r = rows[index];
        final business = (r['record_id'] ?? '').toString().trim();
        final pocket = CategoryServiceExtension.recordsTablePk(r);
        if (business.isNotEmpty) byBusinessId[business] = index;
        if (pocket.isNotEmpty) byPocketId[pocket] = index;
      }
      for (final capture in capturedStops) {
        final stop = capture.stop;
        final index = byBusinessId[stop['businessId']] ??
            byPocketId[stop['pocketBaseId']];
        if (index == null) continue;
        final r = rows[index];
        final end = DateTime.tryParse((stop['end_time'] ?? '').toString());
        final start = primaryHandoffStart(r);
        if (end == null || start == null || end.isBefore(start) ||
            _rowHasNonEmptyParent(r['parent_id']) ||
            !CategoryServiceExtension._isNocoRowSacredStopTarget(r)) continue;
        rows[index] = {
          ...r,
          'status': 'stopped',
          'end_time': end.toUtc().toIso8601String(),
          '_localHandoffSuccessor': capture.successor,
        };
      }
    }
    projectPendingPrimaryHandoffs(
      rows,
      localStarts,
      isPrimary: (row) => !_rowHasNonEmptyParent(row['parent_id']),
      isOpen: CategoryServiceExtension._isNocoRowSacredStopTarget,
    );
  }
}
