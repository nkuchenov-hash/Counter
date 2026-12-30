part of '../database_service.dart';

// Local-only metadata: never pass this field to PocketBase.
const _recordEditPlanCategoryIntent = '_local_plan_category_intent';
List<Map<String, dynamic>> _recordDurableEditProjection = [];
final Map<String, Map<String, dynamic>> _recordTentativeEdits = {};
int _recordEditProjectionRevision = 0;
bool _recordEditDrainRequested = false;

extension RecordPendingProjectionExtension on DatabaseService {
  /// Keep exact journal receipts and protect newer unsaved projections while
  /// a prior network request or full-list read is awaiting a response.
  Future<bool> _stageRecordEdit({
    required String owner, required String originalInput, required String businessId,
    required Map<String, dynamic> fields, String? pocketBaseId,
    Object? optimisticRevision,
  }) async {
    if (businessId.isEmpty || !_isCurrentRecordCreateOwner(owner)) return false;
    final generation = _recordsSessionGeneration;
    final item = RecordMutationOutbox.newRecordUpdateItem(
      owner: owner, businessId: businessId, originalQueryId: originalInput,
      pocketBaseId: DatabaseService._isLikelyPocketBaseRowId(pocketBaseId ?? '')
          ? pocketBaseId : null,
      patchFields: Map<String, dynamic>.from(fields),
    );
    final id = item['operationId'] as String;
    _recordTentativeEdits[id] = {...item,
      if (optimisticRevision != null) '_localOptimisticEditRevision': optimisticRevision,
    };
    _recordEditProjectionRevision++;
    var accepted = false;
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      if (generation != _recordsSessionGeneration ||
          !_isCurrentRecordCreateOwner(owner)) return false;
      var revision = _recordEditProjectionRevision;
      final receipt = await RecordMutationOutbox.enqueueEdit(prefs, item);
      if (receipt == null) return false;
      var queue = receipt;
      accepted = true;
      final raced = revision != _recordEditProjectionRevision;
      _recordTentativeEdits.remove(id);
      _recordEditProjectionRevision++;
      if (!raced) revision = _recordEditProjectionRevision;
      // A stage receipt can be followed by a newer enqueue or acknowledgement
      // before its continuation runs. Never replace that projection with an
      // older journal snapshot. Re-read only when a concurrent mutation raced.
      while (generation == _recordsSessionGeneration &&
          _isCurrentRecordCreateOwner(owner) && revision != _recordEditProjectionRevision) {
        revision = _recordEditProjectionRevision;
        queue = await RecordMutationOutbox.load(prefs);
      }
      if (generation == _recordsSessionGeneration && _isCurrentRecordCreateOwner(owner)) {
        _recordDurableEditProjection = queue.where((entry) =>
            RecordMutationOutbox.ownerOf(entry) == owner).toList();
        _recordEditProjectionRevision++;
        unawaited(offlineSync.refreshPendingCount());
        if (_recordMutationOutboxFlushInFlight) {
          _recordEditDrainRequested = true;
        } else {
          unawaited(flushPendingRecordMutations());
        }
      }
      return true;
    } catch (e) {
      if (_isCurrentRecordCreateOwner(owner) && generation == _recordsSessionGeneration) {
        offlineSync.markRecordJournalUnavailable();
      }
      DatabaseService._log('RECORD_EDIT_STAGE_FAILED ${e.runtimeType}');
      return accepted;
    } finally {
      _recordTentativeEdits.remove(id);
      _recordEditProjectionRevision++;
    }
  }

  void _forgetRecordEditProjection(String operationId) {
    _recordDurableEditProjection.removeWhere((e) => e['operationId'] == operationId);
    _recordEditProjectionRevision++;
  }

  void _markRecordEditProjectionFailure(String operationId, String error) {
    for (final entry in _recordDurableEditProjection) {
      if (entry['operationId'] == operationId) entry['lastError'] = error;
    }
    _recordEditProjectionRevision++;
  }

  void _resetRecordEditProjection() {
    _recordDurableEditProjection = [];
    _recordTentativeEdits.clear();
    _recordEditDrainRequested = false;
    _recordEditProjectionRevision++;
  }

  void _rollbackRecordEdit(RecordOptimisticApplyResult? apply) {
    if (apply == null) return;
    _restoreRecordIfUnchanged(apply.beforeRow, apply.expectedRow,
        allowMatchingLocalRevision: true);
    if (apply.beforePending != null && apply.expectedPending != null &&
        mapEquals(_optimisticPendingStartRecordMap, apply.expectedPending)) {
      _optimisticPendingStartRecordMap = apply.beforePending;
      _notifyTimelineAfterRecordCacheMutation();
    }
  }

  bool _recordEditTargetsRow(Map<String, dynamic> item, Map<String, dynamic> row) {
    final owner = RecordMutationOutbox.ownerOf(item);
    if (owner == null || owner != _userIdForWhere || row['user_id']?.toString() != owner) return false;
    final business = (item['businessId'] ?? '').toString().trim();
    final pk = CategoryServiceExtension.recordsTablePk(row);
    final rowBusiness = (row['record_id'] ?? '').toString().trim();
    return business.isNotEmpty && (business == rowBusiness || business == pk ||
        (rowBusiness.isEmpty && pk.isNotEmpty && item['pocketBaseId'] == pk));
  }

  // Project only whitelisted scalar record fields from a verified owner.
  // Never create a missing server row from an edit or paint a new overlap.
  void _overlayPendingRecordEditsOnRow(
    Map<String, dynamic> row, List<Map<String, dynamic>> rows, {
    String? skipOperationId,
    Iterable<Map<String, dynamic>>? journal,
  }) {
    final queue = <Map<String, dynamic>>[
      ...(journal ?? _recordDurableEditProjection),
      ..._recordTentativeEdits.values,
    ];
    if (queue.isEmpty) return;
    final intents = queue.where((entry) => _recordEditTargetsRow(entry, row)).toList();
    if (intents.isEmpty) return;
    for (var i = 0; i < intents.length; i++) {
      final entry = intents[i];
      if (entry['kind'] != RecordMutationOutbox.kindRecordUpdate ||
          entry['operationId'] == skipOperationId ||
          const ['record_update HTTP 400', 'record_update HTTP 422', 'record_update HTTP 409'].contains(entry['lastError'])) continue;
      final fields = entry['payload'];
      if (fields is! Map) continue;
      row['_localRecordEditRevision'] = entry['_localOptimisticEditRevision'] ?? entry['operationId'];
      for (final k in ['title', 'note', 'notes_delta', 'tags', 'checklist', 'source_plan_id']) {
        if (fields.containsKey(k)) row[k] = fields[k];
      }
      final relation = DatabaseService.pocketRelationIdOrNull(fields['category_link']?.toString());
      if (relation != null && fields['category_id'] == relation) {
        final rule = getCategoryRuleByBackendRowId(relation);
        if (rule != null) {
          _applyLocalRecordCategoryDualityToRow(row, rule.id);
        } else {
          row['category_id'] = row['category_link'] = relation;
          row.remove('categoryId');
          row.remove('_expanded_category');
        }
      }
      if (!fields.containsKey('start_time') && !fields.containsKey('end_time')) continue;
      final laterStop = intents.skip(i + 1).any((e) => e['kind'] == RecordMutationOutbox.kindStopPatch);
      final oldStart = primaryHandoffStart(row);
      final oldEnd = DateTime.tryParse((row['end_time'] ?? '').toString());
      final start = fields.containsKey('start_time')
          ? DateTime.tryParse(fields['start_time'].toString()) : oldStart;
      final end = fields.containsKey('end_time') && !laterStop
          ? DateTime.tryParse(fields['end_time'].toString()) : oldEnd;
      if (start == null || (end != null && !end.isAfter(start))) continue;
      final max = DateTime.utc(9999);
      final expands = oldStart == null || start.isBefore(oldStart) || (end ?? max).isAfter(oldEnd ?? max);
      if (expands && !_rowHasNonEmptyParent(row['parent_id']) && rows.any((other) {
        if (other['user_id'] != row['user_id'] || _recordEditTargetsRow(entry, other) ||
            _rowHasNonEmptyParent(other['parent_id']) || _optimisticRowDeletedRaw(other)) return false;
        final otherStart = primaryHandoffStart(other);
        final otherEnd = DateTime.tryParse((other['end_time'] ?? '').toString()) ?? max;
        return otherStart != null && _rangesOverlap(start, end ?? max, otherStart, otherEnd);
      })) continue;
      if (fields.containsKey('start_time')) row['start_time'] = fields['start_time'];
      if (fields.containsKey('end_time') && !laterStop) {
        row['end_time'] = fields['end_time'];
        if (fields['status'] == 'stopped') row['status'] = 'stopped';
        row['_localRecordExplicitEnd'] = true;
      }
    }
  }

  /// Rebuild local create shadows from the durable outbox after a restart or
  /// full PocketBase refresh. A server snapshot must not hide unflushed input.
  Future<void> _mergePendingRecordCreatesIntoRows(
    List<Map<String, dynamic>> rows,
    SharedPreferences prefs,
  ) async {
    final currentOwner = _userIdForWhere;
    if (currentOwner == null) return;
    final revision = _recordEditProjectionRevision;
    final session = _recordsSessionGeneration;
    final queue = await RecordMutationOutbox.load(prefs);
    if (_userIdForWhere != currentOwner || session != _recordsSessionGeneration) return;
    if (revision == _recordEditProjectionRevision) {
      _recordDurableEditProjection = queue.where((e) => RecordMutationOutbox.ownerOf(e) == currentOwner).toList();
    }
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
    final editKeys = <String>{
      for (final entry in [..._recordDurableEditProjection, ..._recordTentativeEdits.values])
        if (entry['kind'] == RecordMutationOutbox.kindRecordUpdate)
          (entry['businessId'] ?? '').toString(),
    }..remove('');
    if (editKeys.isNotEmpty) {
      for (var i = 0; i < rows.length; i++) {
        if (!editKeys.contains(rows[i]['record_id']?.toString()) &&
            !editKeys.contains(CategoryServiceExtension.recordsTablePk(rows[i]))) continue;
        final row = Map<String, dynamic>.from(rows[i]);
        _overlayPendingRecordEditsOnRow(row, rows);
        rows[i] = row;
      }
    }
  }
}
