part of '../database_service.dart';

final Set<String> _timelineIntegrityWarningProfiles = <String>{};

extension RecordOverlapExtension on DatabaseService {
  /// Rebuilt with authoritative hydration/general edits, never by a warm
  /// primary Start. The index stores only currently open row positions.
  void _rebuildHighlanderIndex() {
    _highlanderActiveIndexes.clear();
    _highlanderKnownBusinessIds.clear();
    _highlanderLatestClosedEnd = null;
    for (var i = 0; i < _cachedFlatRecords.length; i++) {
      final row = _cachedFlatRecords[i];
      final businessId = (row['record_id'] ?? '').toString().trim();
      if (businessId.isNotEmpty) _highlanderKnownBusinessIds.add(businessId);
      if (_optimisticRowDeletedRaw(row)) continue;
      if (CategoryServiceExtension._isNocoRowActiveRunning(row)) {
        _highlanderActiveIndexes.add(i);
        continue;
      }
      if (_rowHasNonEmptyParent(row['parent_id'])) continue;
      final start = CategoryServiceExtension._parseDateTimeUtc(row['start_time']);
      final end = CategoryServiceExtension._parseDateTimeUtc(row['end_time']);
      if (start == null || end == null || !end.isAfter(start)) continue;
      final latest = _highlanderLatestClosedEnd;
      if (latest == null || end.isAfter(latest)) _highlanderLatestClosedEnd = end;
    }
    _highlanderIndexedRows = _cachedFlatRecords;
    _highlanderIndexedCount = _cachedFlatRecords.length;
    _highlanderIndexBuilds++;
  }

  void _ensureHighlanderIndex() {
    if (!identical(_highlanderIndexedRows, _cachedFlatRecords) ||
        _highlanderIndexedCount != _cachedFlatRecords.length) {
      _rebuildHighlanderIndex();
    }
  }

  bool _highlanderHasBusinessId(String id) {
    _ensureHighlanderIndex();
    return _highlanderKnownBusinessIds.contains(id);
  }

  Map<int, Map<String, dynamic>> _snapshotRunningRowsForHighlanderRollback() {
    _ensureHighlanderIndex();
    return {
      for (final index in _highlanderActiveIndexes)
        index: Map<String, dynamic>.from(_cachedFlatRecords[index]),
    };
  }

  void _restoreHighlanderRollbackToken(_HighlanderRollbackToken? token) {
    if (token == null) return;
    if (token.appendedPendingRow && _cachedFlatRecords.isNotEmpty) {
      _cachedFlatRecords.removeLast();
    }
    for (final e in token.runningSnapshotsByIndex.entries) {
      final i = e.key;
      if (i < _cachedFlatRecords.length) {
        _cachedFlatRecords[i] = Map<String, dynamic>.from(e.value);
      }
    }
  }

  /// P0: assertion uses the same bounded active index as the handoff.
  void _printAtomicCheckRunningCount() {
    assert(_highlanderActiveIndexes.where((i) =>
        !_rowHasNonEmptyParent(_cachedFlatRecords[i]['parent_id'])).length <= 1,
        'P0 TIMELINE INTEGRITY: multiple primary running records');
  }

  /// Validate before touching cache. Warm start changes only open rows and
  /// appends one pending record; no full-history clone or scan.
  void _startAtomicTaskSequenceApplyLocalPrimary({
    required Map<String, dynamic> createBody,
    required List<Map<String, String>> patchTargetsOut,
  }) {
    _ensureHighlanderIndex();
    patchTargetsOut.clear();
    final bizId = (createBody['record_id'] ?? '').toString().trim();
    final handoff = CategoryServiceExtension._parseDateTimeUtc(createBody['start_time']);
    if (bizId.isEmpty || handoff == null) throw StateError('Missing authorized handoff');
    final latest = _highlanderLatestClosedEnd;
    if (latest != null && latest.isAfter(handoff)) {
      throw StateError('Start conflicts with an existing completed interval');
    }
    final changes = <int, Map<String, dynamic>>{};
    final primaryKeys = <String>{};
    final activeIdentity = <String, Map<String, dynamic>>{};
    var openPrimaryCount = 0;
    for (final i in _highlanderActiveIndexes) {
      final row = _cachedFlatRecords[i];
      final pk = CategoryServiceExtension.recordsTablePk(row);
      final biz = (row['record_id'] ?? '').toString().trim();
      if (pk.isNotEmpty) activeIdentity[pk] = row;
      if (biz.isNotEmpty) activeIdentity[biz] = row;
      if (_rowHasNonEmptyParent(row['parent_id'])) continue;
      if ((_optimisticEndByKey[biz] ?? _optimisticEndByKey[pk]) == null &&
          ++openPrimaryCount > 1) {
        throw StateError('Multiple active records require conflict resolution');
      }
      if (pk.isNotEmpty) primaryKeys.add(pk);
      if (biz.isNotEmpty) primaryKeys.add(biz);
    }
    for (final i in _highlanderActiveIndexes) {
      final row = _cachedFlatRecords[i];
      // A child is closed only as part of the actual active parent handoff.
      var parent = normalizeLinkScalar(row['parent_id'])?.toString() ?? '';
      if (parent.isNotEmpty && parent != '0') {
        final seen = <String>{};
        while (!primaryKeys.contains(parent)) {
          if (!seen.add(parent)) throw StateError('Timeline hierarchy cycle');
          final ancestor = activeIdentity[parent];
          if (ancestor == null) throw StateError('Orphan active child requires review');
          parent = normalizeLinkScalar(ancestor['parent_id'])?.toString() ?? '';
        }
      }
      final start = CategoryServiceExtension._parseDateTimeUtc(row['start_time']);
      final pk = CategoryServiceExtension.recordsTablePk(row);
      final biz = (row['record_id'] ?? '').toString().trim();
      final priorStop = _optimisticEndByKey[biz] ?? _optimisticEndByKey[pk];
      final end = priorStop?.endUtc ?? handoff;
      if (start == null || start.isAfter(end) || end.isAfter(handoff)) {
        throw StateError('Conflicting timeline handoff');
      }
      if (pk.isNotEmpty) patchTargetsOut.add({'rid':pk,'oq':biz.isNotEmpty ? biz : pk});
      changes[i] = <String, dynamic>{
        ...row,
        'status': 'stopped',
        'end_time': end.toUtc().toIso8601String(),
        '_localHighlanderEnd': end.toUtc().toIso8601String(),
      };
    }
    final pending = <String, dynamic>{
      ...createBody, 'id': bizId, '_pb_record_id': '',
      'status': 'running', 'end_time': null, '_highlanderPendingPost': true,
    };
    for (final entry in changes.entries) {
      final row = entry.value;
      _cachedFlatRecords[entry.key] = row;
      if (!_rowHasNonEmptyParent(row['parent_id'])) {
        final start = CategoryServiceExtension._parseDateTimeUtc(row['start_time']);
        final end = CategoryServiceExtension._parseDateTimeUtc(row['end_time']);
        if (start != null && end != null && end.isAfter(start) &&
            (_highlanderLatestClosedEnd == null || end.isAfter(_highlanderLatestClosedEnd!))) {
          _highlanderLatestClosedEnd = end;
        }
      }
    }
    _highlanderActiveIndexes.clear();
    _highlanderActiveIndexes.add(_cachedFlatRecords.length);
    _cachedFlatRecords.add(pending);
    _highlanderKnownBusinessIds.add(bizId);
    _highlanderIndexedCount = _cachedFlatRecords.length;
    _highlanderIndexedRows = _cachedFlatRecords;
  }
  Map<String, dynamic>? _canonicalPrimaryRunningFlatRow() {
    final pend = _optimisticPendingStartRecordMap;
    if (pend != null &&
        pend['endTime'] == null &&
        CategoryServiceExtension.isRecordMapActuallyRunning(pend)) {
      return Map<String, dynamic>.from(pend);
    }
    Map<String, dynamic>? winner;
    DateTime? bestStart;
    _ensureHighlanderIndex();
    for (final index in _highlanderActiveIndexes) {
      final r = _cachedFlatRecords[index];
      if (_rowHasNonEmptyParent(r['parent_id'])) continue;
      if (!CategoryServiceExtension._isNocoRowActiveRunning(r)) continue;
      final merged = _mergeOptimisticIntoRecordMap(_rowToRecordMap(r));
      if (!CategoryServiceExtension.isRecordMapActuallyRunning(merged)) {
        continue;
      }
      final st = CategoryServiceExtension.startTimeFromRecord(merged);
      if (winner == null ||
          (st != null && (bestStart == null || st.isAfter(bestStart)))) {
        winner = merged;
        bestStart = st;
      }
    }
    return winner;
  }

  String? _businessIdFromCanonicalRunningRow(Map<String, dynamic>? row) {
    if (row == null) return null;
    final biz = (row['record_id'] ?? '').toString().trim();
    if (biz.isNotEmpty) return biz;
    final sys = (row['id'] ?? '').toString().trim();
    return sys.isEmpty ? null : sys;
  }

  /// One scan of [_cachedFlatRecords] for the newest primary running row id.
  String? resolveCanonicalPrimaryRunningBusinessId() {
    if (!_canonicalRunningBusinessIdCacheDirty) {
      return _cachedCanonicalRunningBusinessId;
    }
    _syncCanonicalRunningBusinessIdCache('resolve');
    return _cachedCanonicalRunningBusinessId;
  }

  String? get canonicalPrimaryRunningBusinessId =>
      resolveCanonicalPrimaryRunningBusinessId();

  void _resetCanonicalRunningBusinessIdCache() {
    _highlanderIndexedRows = null;
    _canonicalRunningBusinessIdCacheDirty = true;
    _cachedCanonicalRunningBusinessId = null;
  }

  /// Recompute running business id once (outside per-row VM loop).
  void _syncCanonicalRunningBusinessIdCache(String reason, {bool rebuildIndex = true}) {
    if (rebuildIndex) _rebuildHighlanderIndex();
    _cachedCanonicalRunningBusinessId =
        _businessIdFromCanonicalRunningRow(_canonicalPrimaryRunningFlatRow());
    _canonicalRunningBusinessIdCacheDirty = false;
  }

  /// Read-only integrity detection. Resume/reconnect is not permission to
  /// invent an end time. The durable journal replays authorized boundaries.
  Future<void> _reconcileDuplicatePrimaryRunningRecords() async {
    final profileId = currentProfileId;
    if (!_isInitialized || profileId == null || profileId.isEmpty) return;
    var running = 0;
    for (final row in _cachedFlatRecords) {
      if (_rowHasNonEmptyParent(row['parent_id'])) continue;
      if (!CategoryServiceExtension._isNocoRowActiveRunning(row)) continue;
      if (++running > 1) break;
    }
    if (running <= 1) {
      _timelineIntegrityWarningProfiles.remove(profileId);
      return;
    }
    if (_timelineIntegrityWarningProfiles.add(profileId)) {
      DatabaseService._log('P0_TIMELINE_INTEGRITY: conflicting primary records; no timestamps changed');
      offlineSync.setLastError('timeline_integrity_conflict');
      _brainSnackError(t(currentLocale.value, 'error_prefix').replaceAll('%s', 'Timeline integrity conflict'));
    }
  }
  /// Keys that identify the same record row as [excludeRecordId] (UUID, REST id, system id).
  Set<String> _excludeOverlapIdentityKeys(String excludeRecordId) {
    final q = excludeRecordId.trim();
    final out = <String>{};
    if (q.isEmpty) return out;
    out.add(q);
    try {
      for (final row in _cachedFlatRecords) {
        if (_rowHasNonEmptyParent(row['parent_id'])) continue;
        final data = _rowToRecordMap(row);
        final biz = (data['record_id'] ?? '').toString().trim();
        final pk = (data['id'] ?? '').toString().trim();
        final path = (data['backendRestPathId'] ?? data['nocoRestPathId'] ?? '')
            .toString()
            .trim();
        final sys =
            (data['backendNumericId'] ?? data['nocoSystemId'])
                ?.toString()
                .trim() ??
            '';
        final matches =
            q == biz ||
            q == pk ||
            (path.isNotEmpty && q == path) ||
            (sys.isNotEmpty && q == sys);
        if (matches) {
          if (biz.isNotEmpty) out.add(biz);
          if (pk.isNotEmpty) out.add(pk);
          if (path.isNotEmpty) out.add(path);
          if (sys.isNotEmpty) out.add(sys);
        }
      }
    } catch (_) {}
    return out.where((s) => s.isNotEmpty).toSet();
  }

  bool _recordMapOverlapsExcludeKeys(
    Map<String, dynamic> data,
    Set<String> excludeKeys,
  ) {
    if (excludeKeys.isEmpty) return false;
    final candidates = <String>{
      (data['record_id'] ?? '').toString().trim(),
      (data['id'] ?? '').toString().trim(),
      (data['backendRestPathId'] ?? data['nocoRestPathId'] ?? '')
          .toString()
          .trim(),
      if (data['backendNumericId'] != null)
        data['backendNumericId'].toString().trim(),
      if (data['nocoSystemId'] != null) data['nocoSystemId'].toString().trim(),
      if (data['docId'] != null && data['docId'] != 0)
        data['docId'].toString().trim(),
    }.where((s) => s.isNotEmpty).toSet();
    for (final c in candidates) {
      if (excludeKeys.contains(c)) return true;
    }
    return false;
  }

  /// Synchronous overlap probe on warm cache — safe before optimistic UI apply.
  Map<String, dynamic>? findFirstOverlappingRecordInCache(
    DateTime start,
    DateTime end, {
    String? excludeRecordId,
  }) {
    try {
      final now = DatabaseService.getPlanetaryNow();
      final excludeKeys =
          excludeRecordId == null || excludeRecordId.trim().isEmpty
          ? <String>{}
          : _excludeOverlapIdentityKeys(excludeRecordId);
      for (final row in _cachedFlatRecords) {
        if (_rowHasNonEmptyParent(row['parent_id'])) continue;
        final data = _rowToRecordMap(row);
        if (_recordMapOverlapsExcludeKeys(data, excludeKeys)) continue;
        final otherStart = CategoryServiceExtension.startTimeFromRecord(data);
        if (otherStart == null) continue;
        final otherEnd =
            CategoryServiceExtension.endTimeFromRecord(data) ?? now;
        if (_rangesOverlap(start, end, otherStart, otherEnd)) return data;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<Map<String, dynamic>?> findFirstOverlappingRecord(
    DateTime start,
    DateTime end, {
    String? excludeRecordId,
  }) async {
    try {
      final rows = await getRecords();
      final now = DatabaseService.getPlanetaryNow();
      final excludeKeys =
          excludeRecordId == null || excludeRecordId.trim().isEmpty
          ? <String>{}
          : _excludeOverlapIdentityKeys(excludeRecordId);
      for (final row in rows) {
        if (_rowHasNonEmptyParent(row['parent_id'])) continue;
        final data = _rowToRecordMap(row);
        if (_recordMapOverlapsExcludeKeys(data, excludeKeys)) continue;
        final otherStart = CategoryServiceExtension.startTimeFromRecord(data);
        if (otherStart == null) continue;
        final otherEnd =
            CategoryServiceExtension.endTimeFromRecord(data) ?? now;
        if (_rangesOverlap(start, end, otherStart, otherEnd)) return data;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  bool _rangesOverlap(DateTime a1, DateTime a2, DateTime b1, DateTime b2) =>
      a1.isBefore(a2) && b1.isBefore(b2) &&
      a1.isBefore(b2) && b1.isBefore(a2);

  /// Precise local validation for exceptional historical edits.
  bool _hasConflictingPrimaryInterval(DateTime start, DateTime? end, {
    String? excludeRecordId,
    bool allowOpenPredecessor = false,
  }) {
    if (end != null && end.isBefore(start)) return true;
    if (end == start) return false;
    var predecessors = 0;
    for (final row in _cachedFlatRecords) {
      if (_rowHasNonEmptyParent(row['parent_id'])) continue;
      if (_optimisticRowDeletedRaw(row)) continue;
      final pk = CategoryServiceExtension.recordsTablePk(row);
      final biz = (row['record_id'] ?? '').toString();
      if (excludeRecordId != null &&
          (pk == excludeRecordId || biz == excludeRecordId)) continue;
      final otherStart = CategoryServiceExtension._parseDateTimeUtc(row['start_time']);
      final otherEnd = (_optimisticEndByKey[biz] ?? _optimisticEndByKey[pk])?.endUtc ??
          CategoryServiceExtension._parseDateTimeUtc(row['end_time']);
      if (otherStart == null) continue;
      if (otherEnd != null && !otherEnd.isAfter(otherStart)) continue;
      if (end != null && !otherStart.isBefore(end)) continue;
      if (otherEnd != null && !start.isBefore(otherEnd)) continue;
      if (allowOpenPredecessor && otherEnd == null && otherStart.isBefore(start) &&
          ++predecessors == 1) continue;
      return true;
    }
    return false;
  }

  /// Legacy Stop-all is only an explicit stop of the unique primary.
  Future<bool> stopAllRunningRecords() async {
    if (!_isInitialized || !_hasAuthenticatedUserId) return false;
    Map<String, dynamic>? target;
    for (final row in _cachedFlatRecords) {
      if (_rowHasNonEmptyParent(row['parent_id']) ||
          !CategoryServiceExtension._isNocoRowActiveRunning(row)) continue;
      if (target != null) {
        offlineSync.setLastError('timeline_integrity_conflict');
        return false;
      }
      target = row;
    }
    if (target == null) return true;
    final biz = (target['record_id'] ?? '').toString().trim();
    return stopRecordByDocId(biz.isEmpty
        ? CategoryServiceExtension.recordsTablePk(target) : biz);
  }

  String get _todayKey => getTimelineDeviceLocalTodayDateKey();

  Future<bool> writeCompletedRecord(
    String title,
    DateTime startTime,
    DateTime endTime, {
    int? categoryId,
    String? note,
    String? notesDeltaJson,
    List<Map<String, dynamic>>? checklist,
  }) async {
    if (!_isInitialized || !_hasAuthenticatedUserId) return false;
    if (_writeRecordMutationInFlight) return false;
    _writeRecordMutationInFlight = true;
    try {
      final parsed = getCleanTitleAndTags(title);
      var cid = categoryId ?? defaultCategoryId;
      cid = identifyCategory(parsed.title)?.id ?? cid;
      cid = _resolveRecordCategoryIdWithSmartLink(parsed.title, cid);
      cid = _resolveColdStartRecordCategoryId(cid);
      if (!_categoryIdResolvableForPbRecordPost(cid)) {
        DatabaseService._log('writeCompletedRecord: no resolvable category_id');
        AppSnack.failed();
        return false;
      }
      dynamic notesDelta;
      final nd = notesDeltaJson?.trim() ?? '';
      if (nd.isNotEmpty) {
        try {
          notesDelta = jsonDecode(nd);
        } catch (_) {
          notesDelta = null;
        }
      }
      final newId = await _createRecordPb(<String, dynamic>{
        'user_id': _pidForPbFilter,
        'record_id': DatabaseService._newClientRecordUuid(),
        'status': 'completed',
        'title': parsed.title,
        'start_time': startTime.toUtc().toIso8601String(),
        'end_time': endTime.toUtc().toIso8601String(),
        'category_id': _recordCategoryBusinessPkForApi(cid),
        'type': 'record',
        'parent_id': null,
        'checklist': checklist ?? <Map<String, dynamic>>[],
        if ((note ?? '').trim().isNotEmpty) 'note': note!.trim(),
        if (notesDelta != null) 'notes_delta': notesDelta,
        if (parsed.tags.isNotEmpty) 'tags': parsed.tags.join(','),
      });
      if (newId == null) {
        DatabaseService._log('writeCompletedRecord PocketBase create failed');
        return false;
      }
      await _finalizeRecordCreateHandshake(pocketCreatedRecordId: newId);
      _notifyTimelineAfterRecordCacheMutation();
      return true;
    } catch (e, st) {
      DatabaseService._log('writeCompletedRecord failed: $e');
      DatabaseService._log(st);
      return false;
    } finally {
      _writeRecordMutationInFlight = false;
    }
  }
}
