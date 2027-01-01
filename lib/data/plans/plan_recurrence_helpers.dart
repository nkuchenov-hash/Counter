part of '../database_service.dart';

List<String> _parsePlanExceptionDatesForOffline(dynamic raw) {
  if (raw == null) return const [];
  if (raw is! List) return const [];
  return [
    for (final e in raw)
      if (e.toString().trim().length >= 10)
        e.toString().trim().substring(0, 10),
  ];
}

String? _normPlanRecurrenceInstanceKey(dynamic raw) {
  final s = raw?.toString().trim() ?? '';
  if (s.length >= 10) return s.substring(0, 10);
  return null;
}

extension PlanRecurrenceExtension on DatabaseService {
  void _collectMaterializedRecurrenceSuppressionKeys(
    PlanningTask task,
    Set<String> keys,
  ) {
    if (_isJitVirtualPlanningTask(task)) return;
    final inst = task.recurrenceInstanceDateKey?.trim();
    if (inst == null || inst.length < 10) return;
    final instDay = inst.substring(0, 10);

    final seriesPb = task.parentPlanPocketId?.trim();
    if (seriesPb != null &&
        DatabaseService._isLikelyPocketBaseRowId(seriesPb)) {
      keys.add('$seriesPb|$instDay');
    }

    final pocket = task.pocketRecordId?.trim();
    if (pocket != null &&
        DatabaseService._isLikelyPocketBaseRowId(pocket) &&
        (seriesPb == null || seriesPb.isEmpty)) {
      keys.add('$pocket|$instDay');
    }

    final biz = _planBusinessUuidFromTask(task);
    if (biz != null && biz.isNotEmpty) {
      keys.add('biz:$biz|$instDay');
    }
  }

  String _normalizeRruleStringForDecoder(String raw) {
    var s = raw.trim();
    if (s.isEmpty) return s;
    if (!s.toUpperCase().startsWith('RRULE:')) {
      s = 'RRULE:$s';
    }
    return s;
  }

  DateTime? _utcDateOnlyFromPlanDateKey(String dk) {
    if (dk.length < 10) return null;
    final y = int.tryParse(dk.substring(0, 4));
    final m = int.tryParse(dk.substring(5, 7));
    final d = int.tryParse(dk.substring(8, 10));
    if (y == null || m == null || d == null) return null;
    return DateTime.utc(y, m, d);
  }

  /// JIT: expand [PlanningTask.rrule] into virtual rows between [viewStart] and [viewEnd] (wall dates).
  List<PlanningTask> expandRecurringPlans(
    List<PlanningTask> allPlans,
    DateTime viewStart,
    DateTime viewEnd,
  ) {
    final out = <PlanningTask>[];
    final templates = allPlans
        .where((p) => (p.rrule?.trim().isNotEmpty ?? false))
        .toList();
    if (templates.isEmpty) return out;

    final materializedOccurrenceKeys = <String>{};
    for (final p in allPlans) {
      _collectMaterializedRecurrenceSuppressionKeys(
        p,
        materializedOccurrenceKeys,
      );
    }
    final emittedVirtKeys = <String>{};

    DateTime wallOnly(DateTime d) => DateTime(d.year, d.month, d.day);
    final startWall = wallOnly(viewStart);
    final endWall = wallOnly(viewEnd);
    if (endWall.isBefore(startWall)) return out;

    final windowStartUtc = wall_clock
        .utcWallClockDayBoundsUtc(
          startWall,
          _settings.timezoneOffsetHours,
          _settings.preferredTimeZone,
        )
        .$1;
    final windowEndUtc = wall_clock
        .utcWallClockDayBoundsUtc(
          endWall,
          _settings.timezoneOffsetHours,
          _settings.preferredTimeZone,
        )
        .$2;

    for (final template in templates) {
      if (template.isDone) continue;
      final pr = template.pocketRecordId?.trim() ?? '';
      if (pr.isEmpty) continue;
      RecurrenceRule rule;
      try {
        rule = RecurrenceRule.fromString(
          _normalizeRruleStringForDecoder(template.rrule!.trim()),
          options: const RecurrenceRuleFromStringOptions.lenient(),
        );
      } catch (_) {
        if (kDebugMode) {
          debugPrint(
            '[RRULE] skip plan $pr: parse failed for "${template.rrule}"',
          );
        }
        continue;
      }

      final instants = _planUtcInstants(template);
      if (instants == null) continue;
      final baseStartUtc = instants.startUtc;
      final dur = instants.endUtc != null
          ? instants.endUtc!.difference(baseStartUtc)
          : Duration.zero;
      final durClamped = dur.isNegative ? Duration.zero : dur;

      final ex = <String>{
        for (final e in template.exceptionDates)
          if (e.trim().length >= 10) e.trim().substring(0, 10),
      };

      final List<DateTime> instances;
      try {
        instances = rule.getAllInstances(
          start: baseStartUtc.toUtc(),
          after: windowStartUtc,
          includeAfter: true,
          before: windowEndUtc,
          includeBefore: true,
        );
      } catch (_) {
        if (kDebugMode) {
          debugPrint('[RRULE] skip plan $pr: iteration failed');
        }
        continue;
      }

      for (final instanceUtc in instances) {
        final wall = _profileWallFromUtc(instanceUtc);
        final wallDay = wallOnly(wall);
        if (wallDay.isBefore(startWall) || wallDay.isAfter(endWall)) {
          continue;
        }
        final dk = '${wall.year}-${_two(wall.month)}-${_two(wall.day)}';
        if (ex.contains(dk)) continue;

        final virtKey = 'virt-$pr-$dk';
        if (materializedOccurrenceKeys.contains('$pr|$dk') ||
            materializedOccurrenceKeys.contains('biz:$pr|$dk') ||
            emittedVirtKeys.contains(virtKey)) {
          continue;
        }
        emittedVirtKeys.add(virtKey);

        final startWallInstance = _profileWallFromUtc(instanceUtc);
        DateTime? endWallInstance;
        if (durClamped.inSeconds > 0) {
          endWallInstance = _profileWallFromUtc(instanceUtc.add(durClamped));
        }

        out.add(
          template.copyWith(
            planRowId: 'virt-$pr-$dk',
            dateKey: dk,
            startTime: startWallInstance,
            date: _utcDateOnlyFromPlanDateKey(dk),
            endDateTime: endWallInstance,
            recurrenceInstanceDateKey: dk,
            clearRrule: true,
            exceptionDates: const [],
            startUtcInstant: instanceUtc.toUtc(),
            endUtcInstant: durClamped.inSeconds > 0
                ? instanceUtc.add(durClamped).toUtc()
                : null,
          ),
        );
      }
    }
    return out;
  }

  bool _isJitVirtualPlanningTask(PlanningTask task) {
    final row = task.planRowId?.trim() ?? '';
    if (row.startsWith('virt-')) return true;
    return task.planRowIdForBackend.startsWith('virt-');
  }

  bool _isMaterializedRecurrenceException(PlanningTask task) {
    if (_isJitVirtualPlanningTask(task)) return false;
    final inst = task.recurrenceInstanceDateKey?.trim();
    if (inst == null || inst.length < 10) return false;
    final series = task.parentPlanPocketId?.trim();
    return series != null && DatabaseService._isLikelyPocketBaseRowId(series);
  }

  bool _hasRecurringParentInCache(PlanningTask task) {
    final parent = task.parentPlanPocketId?.trim() ?? '';
    if (!DatabaseService._isLikelyPocketBaseRowId(parent)) return false;
    final series = _findCachedPlanningTaskForEdit(parent);
    return series?.rrule?.trim().isNotEmpty == true;
  }

  /// UI + Brain: recurring occurrence, virtual JIT row, or materialized exception.
  /// The parent-series fallback preserves scope behavior for legacy/materialized
  /// rows whose recurrence instance key was not rehydrated by older clients.
  bool planningTaskIsRecurringForScope(PlanningTask task) {
    if (_isJitVirtualPlanningTask(task)) return true;
    if (task.rrule?.trim().isNotEmpty == true) return true;
    if (_isMaterializedRecurrenceException(task)) return true;
    return _hasRecurringParentInCache(task);
  }

  String? _resolveRecurrenceInstanceDateKey({
    required String planRowId,
    String? recurrenceInstanceDateKey,
    PlanningTask? cached,
  }) {
    final hint = recurrenceInstanceDateKey?.trim() ?? '';
    if (hint.length >= 10) return hint.substring(0, 10);
    final virt = _parseVirtualPlanRowId(planRowId);
    if (virt != null) return virt.instanceDateKey;
    final fromTask = cached?.recurrenceInstanceDateKey?.trim() ?? '';
    if (fromTask.length >= 10) return fromTask.substring(0, 10);
    return null;
  }

  String? _resolveRecurrenceSeriesPocketId({
    required String planRowId,
    String? planBusinessId,
    PlanningTask? cached,
  }) {
    final virt = _parseVirtualPlanRowId(planRowId);
    if (virt != null) return virt.parentPocketId;
    final task =
        cached ??
        _findCachedPlanningTaskForEdit(
          planRowId,
          planBusinessId: planBusinessId,
        );
    if (task == null) return null;
    if (task.rrule?.trim().isNotEmpty == true) {
      final pb = task.pocketRecordId?.trim();
      if (pb != null && DatabaseService._isLikelyPocketBaseRowId(pb)) {
        return pb;
      }
    }
    final parent = task.parentPlanPocketId?.trim();
    if (parent != null && DatabaseService._isLikelyPocketBaseRowId(parent)) {
      return parent;
    }
    final pb = task.pocketRecordId?.trim();
    if (pb != null && DatabaseService._isLikelyPocketBaseRowId(pb)) return pb;
    return null;
  }

  /// Stable list identity: PB system id → business plan_id → virt occurrence id.

  String? _virtParentPbFromJitRow(PlanningTask task) {
    final row = task.planRowId?.trim() ?? '';
    if (!row.startsWith('virt-')) return null;
    final m = RegExp(r'^virt-(.+)-(\d{4}-\d{2}-\d{2})$').firstMatch(row);
    return m?.group(1)?.trim();
  }

  /// JIT expanded row id: `virt-<parentPocketId>-YYYY-MM-DD`. Never pass [virt-] IDs to PocketBase REST.
  ({String parentPocketId, String instanceDateKey})? _parseVirtualPlanRowId(
    String raw,
  ) {
    final s = raw.trim();
    final m = RegExp(r'^virt-(.+)-(\d{4}-\d{2}-\d{2})$').firstMatch(s);
    if (m == null) return null;
    final pid = m.group(1)!.trim();
    final dk = m.group(2)!.trim();
    if (!DatabaseService._isLikelyPocketBaseRowId(pid)) return null;
    final y = int.tryParse(dk.substring(0, 4));
    final mo = int.tryParse(dk.substring(5, 7));
    final d = int.tryParse(dk.substring(8, 10));
    if (y == null || mo == null || d == null) return null;
    final dt = DateTime(y, mo, d);
    if (dt.year != y || dt.month != mo || dt.day != d) return null;
    return (parentPocketId: pid, instanceDateKey: dk);
  }

  /// Wall times for [day] using parent template’s clock (same as JIT [expandRecurringPlans] instance shape).
  (DateTime?, DateTime?) _materializedWallStartEndForDay(
    PlanningTask parent,
    DateTime wallDay,
  ) {
    final pst = parent.startTime;
    if (pst == null) {
      return (null, null);
    }
    final start = DateTime(
      wallDay.year,
      wallDay.month,
      wallDay.day,
      pst.hour,
      pst.minute,
      pst.second,
      pst.millisecond,
      pst.microsecond,
    );
    final pend = parent.endDateTime;
    if (pend == null) {
      return (start, null);
    }
    final dur = pend.difference(pst);
    final end = dur.isNegative ? start : start.add(dur);
    return (start, end);
  }

  List<Map<String, dynamic>> _copyChecklistForMaterialize(
    List<Map<String, dynamic>> src,
  ) {
    return [for (final m in src) Map<String, dynamic>.from(m)];
  }

  /// A completed occurrence is the same durable materialization as an edit.
  Future<bool> _completeVirtualRecurringInstance({
    required String parentPlanPocketId,
    required String instanceDateKey,
    bool suppressAppSnack = false,
  }) => _materializeRecurringInstanceFromVirtualPatch(
    planRowId: 'virt-$parentPlanPocketId-$instanceDateKey',
    parentPlanPocketId: parentPlanPocketId,
    instanceDateKey: instanceDateKey,
    isDone: true,
    suppressAppSnack: suppressAppSnack,
  );

  bool _virtualPlanPatchIsDoneOnly({
    bool? isDone,
    String? title,
    int? categoryId,
    String? notesPlain,
    String? notesDeltaJson,
    List<Map<String, dynamic>>? checklist,
    int? parentPlanId,
    int? order,
    DateTime? startTime,
    DateTime? startTimeDisplay,
    DateTime? endDateTime,
    DateTime? endDateTimeDisplay,
    bool clearEnd = false,
    List<Tag>? tags,
    String? planInitialDateKey,
    bool? planIsPostponed,
    bool patchPlanAlarmRecurrence = false,
    String? planRrule,
    int? planReminderOffset,
    List<String>? planExceptionDates,
  }) {
    if (isDone == null) return false;
    return title == null &&
        categoryId == null &&
        notesPlain == null &&
        notesDeltaJson == null &&
        checklist == null &&
        parentPlanId == null &&
        order == null &&
        startTime == null &&
        startTimeDisplay == null &&
        endDateTime == null &&
        endDateTimeDisplay == null &&
        !clearEnd &&
        tags == null &&
        planInitialDateKey == null &&
        planIsPostponed == null &&
        !patchPlanAlarmRecurrence &&
        planRrule == null &&
        planReminderOffset == null &&
        planExceptionDates == null;
  }

  /// Materialize a JIT virtual occurrence as a concrete one-off plan (time/metadata edit).
  Future<bool> _materializeRecurringInstanceFromVirtualPatch({
    required String planRowId,
    required String parentPlanPocketId,
    required String instanceDateKey,
    String? planBusinessId,
    String? title,
    int? categoryId,
    bool? isDone,
    String? notesPlain,
    String? notesDeltaJson,
    List<Map<String, dynamic>>? checklist,
    int? order,
    DateTime? startTime,
    DateTime? startTimeDisplay,
    DateTime? endDateTime,
    DateTime? endDateTimeDisplay,
    bool clearEnd = false,
    List<Tag>? tags,
    String? planInitialDateKey,
    bool? planIsPostponed,
    int? planReminderOffset,
    bool suppressAppSnack = false,
  }) async {
    final pid = parentPlanPocketId.trim();
    final parsed = _parseVirtualPlanRowId('virt-$pid-$instanceDateKey');
    final owner = _userIdForWhere;
    final session = _recordsSessionGeneration;
    bool active() => _isCurrentPlanOwner(owner) && session == _recordsSessionGeneration;
    if (parsed == null || !active()) return false;
    final day = parsed.instanceDateKey;
    final wallDay = DateTime.parse(day);
    final existing = _cachedMaterializedOccurrence(pid, day);
    if (existing != null) {
      // A repeated gesture after local capture is an update, not another
      // coalesced create that might overwrite an already committed operation.
      if (_isOptimisticPlanDeleted(existing) || !canMutateLocallyCreatedPlan(existing)) return false;
      return updatePlanningTask(existing.planRowIdForBackend, planBusinessId: existing.planRowId,
        title: title, categoryId: categoryId, isDone: isDone, notesPlain: notesPlain,
        notesDeltaJson: notesDeltaJson, checklist: checklist, order: order,
        startTime: startTime, startTimeDisplay: startTimeDisplay, endDateTime: endDateTime,
        endDateTimeDisplay: endDateTimeDisplay, clearEnd: clearEnd, tags: tags,
        planInitialDateKey: planInitialDateKey, planIsPostponed: planIsPostponed,
        suppressAppSnack: suppressAppSnack);
    }
    if (_optimisticDeletedPlanKeys.contains('virt-$pid-$day')) return false;
    // The operation ID is allocated once and persisted in the journal. A
    // different device gets a different ID: same occurrence alone is not
    // evidence that its different intended edit was applied.
    final businessId = DatabaseService._newClientRecordUuid();
    final optimisticId = 'optimistic-$businessId';
    // A real virtual occurrence comes from the current cached parent. Derive
    // its original wall clock via the exact JIT recurrence engine (DST-safe).
    final parent = _findCachedPlanningTaskForEdit(pid);
    final cached = _findCachedPlanningTaskForEdit(planRowId);
    final projected = parent?.rrule?.trim().isNotEmpty == true
        ? expandRecurringPlans([parent!], wallDay, wallDay).firstOrNull : null;
    final source = cached != null && _isJitVirtualPlanningTask(cached) &&
        cached.recurrenceInstanceDateKey == day ? cached : projected;
    if (source == null) {
      if (!suppressAppSnack) AppSnack.failed();
      return false;
    }
    final start = startTimeDisplay ?? startTime ?? source.startTime;
    final explicitStart = startTimeDisplay ?? startTime;
    final explicitEnd = endDateTimeDisplay ?? endDateTime;
    final duration = source.startTime != null && source.endDateTime != null
        ? source.endDateTime!.difference(source.startTime!) : null;
    final end = clearEnd ? null : explicitEnd ??
        (explicitStart != null && duration != null ? explicitStart.add(duration) : source.endDateTime);
    final dateKey = start == null ? day : _dateKeyFromDate(start);
    final category = getCategoryRuleById(categoryId ?? source.categoryId);
    final titleTrimmed = (title ?? source.title).trim();
    if (category == null || titleTrimmed.isEmpty || !active()) return false;
    final categoryKey = _categoryBackendRowIdStrict(category) ??
        _categoryStringPkForApi(category) ?? category.id.toString();
    final material = PlanningTask(
      id: 0, planRowId: businessId, pocketRecordId: optimisticId, isSynced: false,
      title: titleTrimmed, categoryId: category.id, isDone: isDone ?? source.isDone,
      dateKey: dateKey, order: order ?? source.order,
      startTime: start, endDateTime: end,
      startUtcInstant: explicitStart == null ? source.startUtcInstant : null,
      endUtcInstant: !clearEnd && explicitStart == null && explicitEnd == null
          ? source.endUtcInstant : null,
      checklist: _copyChecklistForMaterialize(checklist ?? source.checklist),
      notesPlain: notesPlain ?? source.notesPlain, notesDeltaJson: notesDeltaJson ?? source.notesDeltaJson,
      tags: List<Tag>.from(tags ?? source.tags), initialDateKey: planInitialDateKey ?? day,
      isPostponed: planIsPostponed ?? false,
      reminderOffset: planReminderOffset ?? source.reminderOffset,
      parentPlanPocketId: pid, recurrenceInstanceDateKey: day,
    );
    applyOptimisticPlanningTask(material);
    clearOptimisticPlanningForPlanRow(planRowId);
    notifyPlanningRefresh(scheduleNetworkRefresh: false, immediateLocal: true);
    try {
      final body = await _buildPocketPlanCreateBody(material, titleTrimmed: titleTrimmed,
        clientPlanId: businessId, categoryFieldForPlan: categoryKey);
      body[_planCreateRecurringOccurrenceKey] = true;
      if (!active()) return false;
      final receipt = await _enqueuePlanCreateMutation(body, businessId: businessId, tags: material.tags);
      if (!active()) return receipt != null;
      if (receipt == null) return _rejectUnstagedPlanCreate(optimisticId);
      _requestPlanMutationDrain();
      return true;
    } catch (_) {
      if (active()) _rejectUnstagedPlanCreate(optimisticId);
      if (!suppressAppSnack && active()) AppSnack.failed();
      return false;
    }
  }

  PlanningTask? _cachedMaterializedOccurrence(String parentId, String day) {
    bool matches(PlanningTask task) => _isMaterializedRecurrenceException(task) &&
        task.parentPlanPocketId == parentId && task.recurrenceInstanceDateKey == day;
    for (final map in _planningOptimisticByDateKey.values) {
      for (final task in map.values) {
        if (matches(task)) return task;
      }
    }
    for (final task in _allPlansUserCache) {
      if (matches(task)) return task;
    }
    return null;
  }

  Future<bool> _undoVisibleVirtualCompletion(String parentId, String day, bool suppressAppSnack) {
    final child = _cachedMaterializedOccurrence(parentId, day);
    if (child == null) return Future.value(true);
    return updatePlanningTask(child.planRowIdForBackend, planBusinessId: child.planRowId,
      isDone: false, suppressAppSnack: suppressAppSnack);
  }

  Future<bool>? _stageSkipIfVirtualOrPending(String rowId) {
    final virtual = _parseVirtualPlanRowId(rowId);
    if (virtual != null) return _stageRecurringSkip(virtual.parentPocketId, virtual.instanceDateKey);
    final cached = _findCachedPlanningTaskForEdit(rowId);
    if (cached == null || !rowId.startsWith('optimistic-') ||
        !_isMaterializedRecurrenceException(cached)) return null;
    final businessId = _planBusinessUuidFromTask(cached);
    if (businessId == null) return Future.value(false);
    return _stageRecurringSkip(cached.parentPlanPocketId!, cached.recurrenceInstanceDateKey!,
      cancelBusinessId: businessId);
  }

  Future<bool> _stageRecurringSkip(String parentId, String day, {
    String? cancelBusinessId,
  }) async {
    final owner = _userIdForWhere;
    final generation = _recordsSessionGeneration;
    final virtual = 'virt-$parentId-$day';
    bool active() => _isCurrentPlanOwner(owner) && generation == _recordsSessionGeneration;
    if (!active() || _parseVirtualPlanRowId(virtual) == null) return false;
    final businessId = cancelBusinessId ?? const Uuid().v5(Uuid.NAMESPACE_URL, 'lifeos:skip:$owner:$parentId:$day');
    final keys = {virtual, businessId, 'optimistic-$businessId'};
    final added = keys.difference(_optimisticDeletedPlanKeys);
    _optimisticDeletedPlanKeys.addAll(keys);
    notifyPlanningRefresh(scheduleNetworkRefresh: false, immediateLocal: true);
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      if (!active()) return false;
      final receipt = await PlanMutationOutbox.enqueue(prefs,
        PlanMutationOutbox.newRecurringSkipItem(owner: owner!, businessId: businessId,
          virtualId: virtual, payload: {
            'user_id': owner, 'parent_plan_id': parentId,
            'recurrence_instance_date_key': day, 'plan_id': businessId,
            'cancel_materialization': cancelBusinessId != null,
          }),
        canMutateDraft: (id) => id == owner && active(),
        legacyDraftOwner: _verifiedPlanDraftAlias,
      );
      if (!active()) return receipt != null;
      if (receipt == null) throw StateError('skip journal unavailable');
      _rememberPendingPlanMutation(receipt);
      unawaited(offlineSync.refreshPendingCount());
      _requestPlanMutationDrain();
      return true;
    } catch (_) {
      if (active()) {
        _optimisticDeletedPlanKeys.removeAll(added);
        notifyPlanningRefresh(scheduleNetworkRefresh: false, immediateLocal: true);
        offlineSync.markPlanJournalUnavailable();
      }
      return false;
    }
  }

  Future<bool> _replayRecurringSkip(Map<String, dynamic> body, {
    required String owner, required String businessId, required String token,
    required bool Function() active,
  }) async {
    final parentId = body['parent_plan_id'], day = body['recurrence_instance_date_key'];
    if (parentId is! String || day is! String ||
        _parseVirtualPlanRowId('virt-$parentId-$day') == null ||
        body['plan_id'] != businessId || body['user_id'] != owner) {
      throw ClientException(statusCode: 409);
    }
    final reply = await _pb.send<Map<String, dynamic>>(PbAppApiRoutes.planSkipOccurrence,
      method: 'POST', body: body, headers: {'Authorization': token})
      .timeout(const Duration(seconds: 12));
    if (!active()) return false;
    final parentJson = reply['parent'];
    if (parentJson is! Map || reply['plan_id'] != businessId ||
        reply['recurrence_instance_date_key'] != day) throw ClientException(statusCode: 503);
    final parent = RecordModel.fromJson(Map<String, dynamic>.from(parentJson));
    if (parent.id != parentId || parent.getStringValue('user_id') != owner ||
        !_parsePlanExceptionDatesForOffline(parent.data['exception_dates']).contains(day)) {
      throw ClientException(statusCode: 503);
    }
    _upsertPlanInUserCache(_planningTaskFromPocketRecord(parent, pocketTagCatalog: cachedUserTagsCatalog));
    _allPlansUserCache = [for (final task in _allPlansUserCache)
      if (_planBusinessUuidFromTask(task) != businessId) task];
    _plansVerifiedAwaitingList.remove(businessId);
    _plansLocalCommitsDuringFullFetch.remove(businessId);
    return true;
  }

  /// Never fall back to ordinary POST or independent parent PATCH after
  /// ambiguous transport. Only the atomic endpoint can acknowledge both rows.
  Future<bool> _replayRecurringMaterialization(Map<String, dynamic> body, {
    required String owner, required String businessId, required String token,
    required dynamic tagsSnapshot, required bool Function() active,
  }) async {
    final parentId = body['parent_plan_id'];
    final day = body['recurrence_instance_date_key'];
    if (parentId is! String || day is! String ||
        _parseVirtualPlanRowId('virt-$parentId-$day') == null) {
      throw ClientException(statusCode: 409);
    }
    final category = await resolveQueuedPlanCreateCategory(body['category_id'])
        .timeout(const Duration(seconds: 12));
    if (!active()) return false;
    if (category == null) throw ClientException(statusCode: 503);
    body['category_id'] = category;
    if (tagsSnapshot is List) {
      body[kPbPlanTagsExpand] = await _pbTagRecordIdsFromTags(_planTagsFromSnapshot(tagsSnapshot))
          .timeout(const Duration(seconds: 12));
    }
    if (!active()) return false;
    final reply = await _pb.send<Map<String, dynamic>>(PbAppApiRoutes.planMaterialize,
      method: 'POST', body: body, headers: {'Authorization': token})
      .timeout(const Duration(seconds: 12));
    if (!active()) return false;
    final childJson = reply['record'], parentJson = reply['parent'];
    if (childJson is! Map || parentJson is! Map) throw ClientException(statusCode: 503);
    final child = RecordModel.fromJson(Map<String, dynamic>.from(childJson));
    final parent = RecordModel.fromJson(Map<String, dynamic>.from(parentJson));
    if (!_isExactPlanCreateReceipt(child, owner, businessId) ||
        child.getStringValue('parent_plan_id') != parentId ||
        child.getStringValue('recurrence_instance_date_key') != day ||
        parent.id != parentId || parent.getStringValue('user_id') != owner ||
        !_parsePlanExceptionDatesForOffline(parent.data['exception_dates']).contains(day)) {
      throw ClientException(statusCode: 503);
    }
    final catalog = cachedUserTagsCatalog;
    final parentTask = _planningTaskFromPocketRecord(parent, pocketTagCatalog: catalog);
    final childTask = _planningTaskFromPocketRecord(child, pocketTagCatalog: catalog);
    _upsertPlanInUserCache(parentTask);
    _upsertPlanInUserCache(childTask);
    _rememberVerifiedPlanUntilListed(childTask);
    return true;
  }

  /// Applies [scope] for recurring plan edits (virtual, materialized, or series row).
  Future<bool> updatePlanningTaskWithRecurrenceScope(
    String planRowId, {
    required RecurrenceEditScope scope,
    String? planBusinessId,
    String? title,
    int? categoryId,
    bool? isDone,
    String? notesPlain,
    String? notesDeltaJson,
    List<Map<String, dynamic>>? checklist,
    int? parentPlanId,
    int? order,
    DateTime? startTime,
    DateTime? startTimeDisplay,
    DateTime? endDateTime,
    DateTime? endDateTimeDisplay,
    bool clearEnd = false,
    bool suppressAppSnack = false,
    List<Tag>? tags,
    String? planInitialDateKey,
    bool? planIsPostponed,
    bool patchPlanAlarmRecurrence = false,
    String? planRrule,
    int? planReminderOffset,
    List<String>? planExceptionDates,
    String? recurrenceInstanceDateKey,
  }) async {
    final effectiveScope = canonicalRecurrenceEditScope(scope);
    if (effectiveScope == RecurrenceEditScope.thisAndFuture) {
      return _updateRecurringThisAndFuture(
        planRowId,
        planBusinessId: planBusinessId,
        title: title,
        categoryId: categoryId,
        isDone: isDone,
        notesPlain: notesPlain,
        notesDeltaJson: notesDeltaJson,
        checklist: checklist,
        parentPlanId: parentPlanId,
        order: order,
        startTime: startTime,
        startTimeDisplay: startTimeDisplay,
        endDateTime: endDateTime,
        endDateTimeDisplay: endDateTimeDisplay,
        clearEnd: clearEnd,
        suppressAppSnack: suppressAppSnack,
        tags: tags,
        planInitialDateKey: planInitialDateKey,
        planIsPostponed: planIsPostponed,
        patchPlanAlarmRecurrence: patchPlanAlarmRecurrence,
        planRrule: planRrule,
        planReminderOffset: planReminderOffset,
        recurrenceInstanceDateKey: recurrenceInstanceDateKey,
      );
    }

    final rid = planRowId.trim();
    final cached = _findCachedPlanningTaskForEdit(
      rid,
      planBusinessId: planBusinessId,
    );
    final materialized = cached != null && _isMaterializedRecurrenceException(cached);
    return updatePlanningTask(
      planRowId,
      planBusinessId: planBusinessId,
      title: title,
      categoryId: categoryId,
      isDone: isDone,
      notesPlain: notesPlain,
      notesDeltaJson: notesDeltaJson,
      checklist: checklist,
      parentPlanId: parentPlanId,
      order: order,
      startTime: startTime,
      startTimeDisplay: startTimeDisplay,
      endDateTime: endDateTime,
      endDateTimeDisplay: endDateTimeDisplay,
      clearEnd: clearEnd,
      suppressAppSnack: suppressAppSnack,
      tags: tags,
      planInitialDateKey: planInitialDateKey,
      planIsPostponed: planIsPostponed,
      patchPlanAlarmRecurrence: !materialized && patchPlanAlarmRecurrence,
      planRrule: planRrule,
      planReminderOffset: planReminderOffset,
      planExceptionDates: planExceptionDates,
      recurrenceInstanceDateKey: recurrenceInstanceDateKey,
    );
  }

  /// Applies [scope] for recurring plan deletes.
  Future<bool> deletePlanningTaskWithRecurrenceScope(
    String planRowId, {
    required RecurrenceEditScope scope,
    String? planBusinessId,
    String? recurrenceInstanceDateKey,
    bool suppressAppSnack = false,
  }) async {
    if (!_isInitialized || !_hasAuthenticatedUserId) return false;
    if (!_isPlansTableConfigured) return false;
    final rid = planRowId.trim();
    if (rid.isEmpty) return false;
    final effectiveScope = canonicalRecurrenceEditScope(scope);
    if (effectiveScope == RecurrenceEditScope.thisAndFuture) {
      return _deleteRecurringThisAndFuture(
        rid,
        planBusinessId: planBusinessId,
        recurrenceInstanceDateKey: recurrenceInstanceDateKey,
        suppressAppSnack: suppressAppSnack,
      );
    }
    final cached = _findCachedPlanningTaskForEdit(
      rid,
      planBusinessId: planBusinessId,
    );
    final virt = _parseVirtualPlanRowId(rid);
    if (virt != null) return deletePlanningTasksBulk([rid]);
    if (_isMaterializedRecurrenceException(
      cached ??
          PlanningTask(
            id: 0,
            title: '',
            categoryId: 0,
            isDone: false,
            dateKey: '',
            order: 0,
          ),
    )) {
      return deletePlanningTasksBulk([rid]);
    }
    final instDay = _resolveRecurrenceInstanceDateKey(
      planRowId: rid,
      recurrenceInstanceDateKey: recurrenceInstanceDateKey,
      cached: cached,
    );
    if (instDay != null && cached?.rrule?.trim().isNotEmpty == true) {
      final seriesPb = cached?.pocketRecordId?.trim();
      if (seriesPb != null &&
          DatabaseService._isLikelyPocketBaseRowId(seriesPb)) {
        return _stageRecurringSkip(seriesPb, instDay);
      }
    }
    return deletePlanningTasksBulk([rid]);
  }
}
