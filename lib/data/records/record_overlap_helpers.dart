part of '../database_service.dart';

/// Render the single row that actually blocked an edit, without another read.
@visibleForTesting
String formatRecordTimeConflict(
  Map<String, dynamic>? conflict, {
  required String locale,
  required DateTime Function(DateTime) toDisplay,
}) {
  if (conflict == null) return t(locale, 'time_conflict');
  final title = (conflict['title'] ?? '').toString().trim();
  final label = t(locale, 'time_conflict_with_title').replaceFirst(
    '%s',
    title.isEmpty ? t(locale, 'untitled') : title,
  );
  final start = CategoryServiceExtension.startTimeFromRecord(conflict);
  if (start == null) return label;
  final startLocal = toDisplay(start);
  final time = DateFormat.Hm(locale);
  final date = DateFormat.yMMMd(locale);
  final startText = '${date.format(startLocal)} ${time.format(startLocal)}';
  final end = CategoryServiceExtension.endTimeFromRecord(conflict);
  if (end == null) {
    return CategoryServiceExtension.isRecordMapActuallyRunning(conflict)
        ? '$label $startText · ${t(locale, 'ongoing')}'
        : '$label $startText';
  }
  final endLocal = toDisplay(end);
  final endTime = time.format(endLocal);
  final endText = DateUtils.isSameDay(startLocal, endLocal)
      ? endTime
      : '${date.format(endLocal)} $endTime';
  return '$label $startText–$endText';
}

extension RecordOverlapExtension on DatabaseService {
  Map<int, Map<String, dynamic>> _snapshotRunningRowsForHighlanderRollback() {
    final m = <int, Map<String, dynamic>>{};
    for (var i = 0; i < _cachedFlatRecords.length; i++) {
      final r = _cachedFlatRecords[i];
      if (CategoryServiceExtension._isNocoRowSacredStopTarget(r)) {
        m[i] = Map<String, dynamic>.from(r);
      }
    }
    return m;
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

  /// Verification: at most one `running` row should exist after local Highlander apply.
  void _printAtomicCheckRunningCount() {}

  /// Use the actual new start instant, not the current phone clock. Only
  /// its immediate predecessor may close; leave unrelated rows untouched.
  bool _startAtomicTaskSequenceApplyLocalPrimary({
    required Map<String, dynamic> createBody,
    required Map<String, String> predecessorStop,
  }) {
    final next = List<Map<String, dynamic>>.of(_cachedFlatRecords);
    final pending = Map<String, dynamic>.from(createBody);
    final bizId = (pending['record_id'] ?? '').toString().trim();
    if (bizId.isEmpty) {
      DatabaseService._log(
        'HIGHLANDER: createBody missing record_id — aborting local append',
      );
      return false;
    }
    pending['id'] = bizId;
    pending['_pb_record_id'] = '';
    pending['status'] = 'running';
    pending['end_time'] = null;
    pending['_highlanderPendingPost'] = true;
    next.add(pending);
    if (!_projectCachedPrimaryHandoff(next, next.length - 1)) return false;
    for (var i = 0; i < _cachedFlatRecords.length; i++) {
      if (identical(_cachedFlatRecords[i], next[i])) continue;
      final previous = _cachedFlatRecords[i];
      final businessId = (previous['record_id'] ?? '').toString().trim();
      final pbId = CategoryServiceExtension.recordsTablePk(previous);
      if (businessId.isEmpty && !DatabaseService._isLikelyPocketBaseRowId(pbId)) {
        return false;
      }
      predecessorStop.addAll({
        'businessId': businessId,
        if (DatabaseService._isLikelyPocketBaseRowId(pbId)) 'pocketBaseId': pbId,
        'end_time': next[i]['end_time'].toString(),
      });
      break;
    }
    createBody['end_time'] = next.last['end_time'];
    createBody['status'] = next.last['status'];
    _cachedFlatRecords = next;
    return true;
  }
  bool _projectCachedPrimaryHandoff(
    List<Map<String, dynamic>> rows,
    int incomingIndex,
  ) {
    return projectPrimaryHandoff(
      rows,
      incomingIndex,
      isPrimary: (row) => !_rowHasNonEmptyParent(row['parent_id']),
      isOpen: CategoryServiceExtension._isNocoRowSacredStopTarget,
    );
  }

  Map<String, dynamic>? _canonicalPrimaryRunningFlatRow() {
    final pend = _optimisticPendingStartRecordMap;
    if (pend != null) {
      final merged = _mergeOptimisticIntoRecordMap(pend);
      if (CategoryServiceExtension.isRecordMapActuallyRunning(merged)) {
        return Map<String, dynamic>.from(merged);
      }
    }
    Map<String, dynamic>? winner;
    DateTime? bestStart;
    for (final r in _cachedFlatRecords) {
      if (_rowHasNonEmptyParent(r['parent_id'])) continue;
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
    _canonicalRunningBusinessIdCacheDirty = true;
    _cachedCanonicalRunningBusinessId = null;
  }

  /// Recompute running business id once (outside per-row VM loop).
  void _syncCanonicalRunningBusinessIdCache(String reason) {
    _cachedCanonicalRunningBusinessId =
        _businessIdFromCanonicalRunningRow(_canonicalPrimaryRunningFlatRow());
    _canonicalRunningBusinessIdCacheDirty = false;
  }

  /// Refresh must not retroactively close historical rows at today's time.
  /// The server serializes starts; a pending local start projects the same
  /// single-predecessor handoff before the server acknowledgement.
  Future<void> _reconcileDuplicatePrimaryRunningRecords() async {
    _resetCanonicalRunningBusinessIdCache();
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
      final openEnd = DateTime.utc(9999);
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
        final otherEnd = CategoryServiceExtension.endTimeFromRecord(data) ??
            (CategoryServiceExtension.isRecordMapActuallyRunning(data) ? openEnd : null);
        if (otherEnd == null) continue;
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
      final openEnd = DateTime.utc(9999);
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
        final otherEnd = CategoryServiceExtension.endTimeFromRecord(data) ??
            (CategoryServiceExtension.isRecordMapActuallyRunning(data) ? openEnd : null);
        if (otherEnd == null) continue;
        if (_rangesOverlap(start, end, otherStart, otherEnd)) return data;
      }
      return null;
    } catch (_) {
      return null;
    }
  }

  bool _rangesOverlap(DateTime a1, DateTime a2, DateTime b1, DateTime b2) =>
      a1.isBefore(a2) && b1.isBefore(b2) && a1.isBefore(b2) && b1.isBefore(a2);

  Map<String, dynamic>? _findRecordIntervalExpansionConflict({
    required Map<String, dynamic> row,
    required String id,
    required DateTime? oldStart,
    required DateTime? oldEnd,
    required DateTime? newStart,
    required DateTime? newEnd,
  }) {
    if (_rowHasNonEmptyParent(row['parent_id']) || newStart == null) return null;
    final maxEnd = DateTime.utc(9999);
    final end = newEnd ?? maxEnd;
    // Shortening an existing interval is still allowed to repair legacy data.
    if (oldStart != null && !newStart.isBefore(oldStart) &&
        !end.isAfter(oldEnd ?? maxEnd)) return null;
    return findFirstOverlappingRecordInCache(newStart, end, excludeRecordId: id);
  }

  /// Use an adjacent activity's exact boundary when an edit displays the
  /// intervals as touching but hidden seconds make them overlap. Only the
  /// edited stopped primary record can move, and only inward. On a cold
  /// cache, keep the ordinary guarded edit path; never guess a boundary.
  (DateTime, DateTime)? resolveWebStoppedRecordEditInterval(
    String id, DateTime start, DateTime end,
  ) {
    final resolved = _tryResolveRecordIdFromCacheOnly(id) ?? id;
    final index = _indexOfCachedRecordRow(resolved, id);
    if (index < 0 || _rowHasNonEmptyParent(_cachedFlatRecords[index]['parent_id'])) {
      return (start, end);
    }
    final ownerIds = _recordRowOwnerIdMatchSet();
    bool owned(Map<String, dynamic> row) =>
        ownerIds.contains((row['user_id'] ?? '').toString().trim().toLowerCase());
    if (!_hasAuthenticatedUserId || !owned(_cachedFlatRecords[index])) {
      AppSnack.failed();
      return null;
    }
    final editedRow = _rowToRecordMap(_cachedFlatRecords[index]);
    final exclude = {
      id,
      (editedRow['id'] ?? '').toString().trim(),
      (editedRow['record_id'] ?? '').toString().trim(),
      (editedRow['backendNumericId'] ?? '').toString().trim(),
    }..remove('');
    final openEnd = DateTime.utc(9999);
    Map<String, dynamic>? conflict;
    (DateTime, DateTime)? fitted;
    bool sameMinute(DateTime a, DateTime b) =>
        a.difference(b).abs() < const Duration(minutes: 1) &&
        wall_clock.sameWallClockMinute(applyUserOffset(a), applyUserOffset(b));

    for (final row in _cachedFlatRecords) {
      if (_rowHasNonEmptyParent(row['parent_id']) ||
          _optimisticRowDeletedRaw(row) || !owned(row)) continue;
      // Inspect only raw interval fields until a row might block this edit.
      // Avoid parsing checklists/categories and projecting dates for history.
      final otherStart = CategoryServiceExtension._parseDateTimeUtc(row['start_time']);
      if (otherStart == null || !otherStart.isBefore(end)) continue;
      final rawEnd = CategoryServiceExtension._parseDateTimeUtc(row['end_time']);
      if (rawEnd != null && !start.isBefore(rawEnd)) continue;
      final data = _rowToRecordMap(row);
      if (_recordMapOverlapsExcludeKeys(data, exclude)) continue;
      final otherEnd = rawEnd ??
          (CategoryServiceExtension.isRecordMapActuallyRunning(data) ? openEnd : null);
      if (otherEnd == null ||
          !_rangesOverlap(start, end, otherStart, otherEnd)) continue;

      if (conflict != null) {
        _reportRecordTimeConflict(conflict);
        return null;
      }
      conflict = data;
      if (otherStart.isBefore(start) && otherEnd.isBefore(end) &&
          sameMinute(start, otherEnd)) {
        fitted = (otherEnd, end);
      } else if (start.isBefore(otherStart) && end.isBefore(otherEnd) &&
          sameMinute(end, otherStart)) {
        fitted = (start, otherStart);
      }
    }
    if (conflict == null) return (start, end);
    if (fitted != null) return fitted;
    _reportRecordTimeConflict(conflict);
    return null;
  }

  /// Use the same profile clock as the Timeline editor.
  String describeRecordTimeConflict(Map<String, dynamic>? conflict) =>
      formatRecordTimeConflict(
        conflict,
        locale: currentLocale.value,
        toDisplay: applyUserOffset,
      );

  void _reportRecordTimeConflict(Map<String, dynamic>? conflict) {
    _brainSnackError(kIsWeb
        ? describeRecordTimeConflict(conflict)
        : t(currentLocale.value, 'time_conflict'));
  }

  Future<bool> stopAllRunningRecords() async {
    if (!_isInitialized || !_hasAuthenticatedUserId) return false;
    try {
      final nowIso = DatabaseService.getPlanetaryNow()
          .toUtc()
          .toIso8601String();
      final byPk = <String, Map<String, dynamic>>{};
      var serverOk = false;

      try {
        final serverRows = await _fetchRunningRecordsFromNoco();
        serverOk = true;
        for (final r in serverRows) {
          if (_rowHasNonEmptyParent(r['parent_id'])) continue;
          if (!CategoryServiceExtension._isNocoRowSacredStopTarget(r)) continue;
          if (!_rowStartWallDayIsProjectedToday(r)) continue;
          final id = CategoryServiceExtension.recordsTablePk(r);
          if (id.isEmpty) continue;
          byPk[id] = r;
        }
        final todayOnly = byPk.length;
        _mergeSacredStaleOpenCandidates(serverRows, byPk);
        if (serverRows.isNotEmpty) {
          DatabaseService._log(
            'SACRED_LAW: server running=${serverRows.length} -> today=$todayOnly total_stop_candidates=${byPk.length}',
          );
        }
      } catch (e) {
        DatabaseService._log(
          'SACRED_LAW: server running-query failed ($e); using cache merge',
        );
      }

      if (!serverOk) {
        try {
          await _fetchRecordsIntoCache(forceNetwork: true);
          final local = _cachedFlatRecords;
          for (final r in local) {
            if (_rowHasNonEmptyParent(r['parent_id'])) continue;
            if (!CategoryServiceExtension._isNocoRowSacredStopTarget(r)) {
              continue;
            }
            if (!_rowStartWallDayIsProjectedToday(r)) continue;
            final id = CategoryServiceExtension.recordsTablePk(r);
            if (id.isEmpty) continue;
            byPk[id] = r;
          }
          _mergeSacredStaleOpenCandidates(local, byPk);
        } catch (e) {
          DatabaseService._log('SACRED_LAW: cache merge failed ($e)');
        }
      }

      DatabaseService._log(
        'SACRED_LAW: PocketBase per-row stop ${byPk.length} record(s)',
      );
      for (final id in byPk.keys) {
        final row = byPk[id];
        if (row == null) continue;
        DatabaseService._log('PATCH_ID_TRACE: stopAllRunningRecords pb id=$id');
        final fields = _nocoFieldsForPatch(<String, dynamic>{
          'end_time': nowIso,
          'status': 'stopped',
        });
        final biz = (row['record_id'] ?? '').toString().trim();
        final originalOid = biz.isNotEmpty ? biz : id;
        final code = await _patchRecordsRowWith404Recovery(
          originalQueryId: originalOid,
          restId: id,
          fields: fields,
        );
        if (code == 404) {
          _purgeGhostRecordById(id);
          continue;
        }
        if (code < 200 || code >= 300) {
          DatabaseService._log(
            'STOP_SWITCH_ABORT: failed to stop record id=$id status=$code',
          );
          return false;
        }
      }
      _notifyTimelineAfterRecordCacheMutation();
      return true;
    } catch (_) {
      return false;
    }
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
    final owner = _pidForPbFilter;
    final validInterval = startTime.isBefore(endTime);
    final conflict = validInterval
        ? findFirstOverlappingRecordInCache(startTime, endTime)
        : null;
    if (!validInterval || conflict != null) {
      _reportRecordTimeConflict(conflict);
      return false;
    }
    _writeRecordMutationInFlight = true;
    try {
      final parsed = getCleanTitleAndTags(title);
      var cid = categoryId ?? defaultCategoryId;
      cid = identifyCategory(parsed.title)?.id ?? cid;
      cid = _resolveRecordCategoryIdWithSmartLink(parsed.title, cid);
      // Category hydration is a replay dependency, not a reason to discard
      // an explicitly selected category or the user's completed interval.
      cid = _categoryIdResolvableForPbRecordPost(cid)
          ? cid : (cid ?? _resolveColdStartRecordCategoryId(null));
      dynamic notesDelta;
      final nd = notesDeltaJson?.trim() ?? '';
      if (nd.isNotEmpty) {
        try {
          notesDelta = jsonDecode(nd);
        } catch (_) {
          notesDelta = null;
        }
      }
      final completedFields = _nocoFieldsForPatch(<String, dynamic>{
        'user_id': owner,
        'record_id': DatabaseService._newClientRecordUuid(),
        'status': 'completed',
        'title': parsed.title,
        'start_time': startTime.toUtc().toIso8601String(),
        'end_time': endTime.toUtc().toIso8601String(),
        'category_id': _recordCategoryKeyForDurableCreate(cid),
        'type': 'record',
        'parent_id': null,
        'checklist': checklist ?? <Map<String, dynamic>>[],
        if ((note ?? '').trim().isNotEmpty) 'note': note!.trim(),
        if (notesDelta != null) 'notes_delta': notesDelta,
        if (parsed.tags.isNotEmpty) 'tags': parsed.tags.join(','),
      });
      // The detail sheet may close as soon as the local receipt is durable.
      // Let the same idempotent create replay used by Quick Capture submit it.
      _appendPendingRecordCreateShadow(completedFields);
      if (!await _enqueueRecordCreateMutation(completedFields)) {
        if (_userIdForWhere == owner) {
          final businessId = completedFields['record_id'];
          _cachedFlatRecords = [
            for (final row in _cachedFlatRecords)
              if (row['record_id'] != businessId) row,
          ];
          _notifyTimelineAfterRecordCacheMutation();
        }
        return false;
      }
      if (_userIdForWhere == owner) unawaited(flushPendingRecordMutations());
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
