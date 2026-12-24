// ignore_for_file: avoid_print
part of 'database_service.dart';
/// Legacy **plans** M2M column key (historical Noco expand / JSON only — unused with PocketBase plans).
const String _plansToTagsLinkColumnSystemId = 'cnmo43ed26h293n';
bool get _isPlansTableConfigured => true;

bool _planMutationOutboxFlushInFlight = false;
bool _planMutationDrainRequested = false;
Completer<void>? _planMutationDrainCompletion;
final Set<(String, String)> _directPlanCreatesInFlight = <(String, String)>{};
final Map<String, int> _pendingPlanMutationRevisionByBusinessId =
    <String, int>{};

final StreamController<List<PlanningTask>> _tasksController =
    StreamController<List<PlanningTask>>.broadcast();

/// In-memory all-user plans (single source for Planning + Lists); refreshed by fetch, PATCH merge, realtime.
List<PlanningTask> _allPlansUserCache = [];
DateTime? _allPlansUserCacheFetchedAt;
const Duration _allPlansUserCacheFreshTtl = Duration(seconds: 30);
Future<void>? _plansRealtimeSubscribeFuture;
Future<void> Function()? _plansRealtimeUnsubscribe;
Timer? _plansRealtimeCatchUpTimer;

/// A REST read started before registration cannot cover the missed SSE gap.
@visibleForTesting
Future<void> lifeOsReadPlansAfterSubscription({
  required Future<Object?>? earlierRead,
  required bool Function() stillCurrent,
  required Future<void> Function() read,
}) async {
  if (earlierRead != null) {
    try {
      await earlierRead;
    } catch (_) {}
  }
  if (stillCurrent()) await read();
}

/// Use the existing HTTP cooldown rather than silently abandoning a bridge.
@visibleForTesting
Duration lifeOsPlansReconnectDelay(
  Duration retry,
  DateTime? httpBackoffUntil,
  DateTime now,
) {
  final remaining = httpBackoffUntil?.difference(now) ?? Duration.zero;
  final afterCooldown = remaining + const Duration(milliseconds: 250);
  return afterCooldown > retry ? afterCooldown : retry;
}

List<PlanningTask> _tasksCache = [];

Timer? _planAlarmRescheduleDebounceTimer;
final Random _random = Random();

extension PlanServiceExtension on DatabaseService {
  /// Resolve Plan/List tag chips from the shared catalog and domain.

  void _notifyTimelineAfterRecordCacheMutation() {
    if (_recordCacheTimelineNotifyBatchDepth > 0) return;
    _refreshTimelineWarmSnapshotsAfterCacheMutation();
    _emitTimelineRefreshRaw();
  }

  bool _wallScheduleMatches(PlanningTask a, PlanningTask b) {
    if (a.startTime != b.startTime) return false;
    return a.endDateTime == b.endDateTime;
  }

  bool _planTagsEqual(List<Tag> a, List<Tag> b) {
    if (a.length != b.length) return false;
    for (var i = 0; i < a.length; i++) {
      if (a[i].pbRecordId != b[i].pbRecordId ||
          a[i].name != b[i].name ||
          a[i].color != b[i].color) {
        return false;
      }
    }
    return true;
  }

  List<Tag> _refreshTaskTagsFromCatalog(List<Tag> tags) {
    if (tags.isEmpty || _userTagsCatalogCache.isEmpty) return tags;
    final byPb = <String, Tag>{
      for (final t in _userTagsCatalogCache)
        if ((t.pbRecordId ?? '').trim().isNotEmpty) t.pbRecordId!: t,
    };
    if (byPb.isEmpty) return tags;
    return [for (final tag in tags) byPb[tag.pbRecordId ?? ''] ?? tag];
  }

  /// After tag catalog PATCH/create/delete, refresh embedded tag chips on cached plans.
  void syncEmbeddedPlanTagsFromCatalog() {
    var changed = false;
    final nextCache = <PlanningTask>[];
    for (final t in _allPlansUserCache) {
      final nt = _refreshTaskTagsFromCatalog(t.tags);
      if (!_planTagsEqual(nt, t.tags)) {
        changed = true;
        nextCache.add(t.copyWith(tags: nt));
      } else {
        nextCache.add(t);
      }
    }
    if (changed) _allPlansUserCache = nextCache;
    for (final m in _planningOptimisticByDateKey.values) {
      for (final e in m.entries.toList()) {
        final nt = _refreshTaskTagsFromCatalog(e.value.tags);
        if (!_planTagsEqual(nt, e.value.tags)) {
          m[e.key] = e.value.copyWith(tags: nt);
          changed = true;
        }
      }
    }
    if (changed) {
      notifyPlanningRefresh(scheduleNetworkRefresh: false);
    }
  }

  Future<void> _ensureAllPlansUserCacheFresh({bool force = false}) async {
    if (!_isPlansTableConfigured) return;
    if (!_isInitialized || !(currentProfileId?.isNotEmpty ?? false)) return;
    if (!force && hasFreshCompletePlanningCatalog(
      currentUser: currentProfileId,
      fetchedOwner: _plansLastCompleteCatalogOwnerId,
      completedAt: _plansLastCompleteCatalogFetchAt,
      now: DateTime.now(),
      ttl: _allPlansUserCacheFreshTtl,
    )) return;
    await singleFlightPlanningCatalogFetch(currentProfileId, _fetchAllPlanningTasksForCurrentUser);
  }

  Stream<List<PlanningTask>> get tasksStream => Stream.multi((c) {
    c.add(List.from(_tasksCache));
    _tasksController.stream.listen(c.add, onError: c.addError);
  });

  /// 0..1 title similarity for plan–record linking heuristics (not category matching).

  /// One row: `plans.plan_id` (UUID) → system `id`.
  Future<String?> _fetchPbPlanSysIdByPlanIdField(String planBizId) async {
    final key = planBizId.trim();
    if (key.isEmpty || key.startsWith('optimistic-')) return null;
    if (DatabaseService._isLikelyPocketBaseRowId(key)) return key;
    try {
      await ensurePocketBaseReady();
      final ownerFilter = _pocketBaseOwnerFilterClauseForRecords();
      if (ownerFilter == null || ownerFilter.isEmpty) return null;
      final esc = _escapeForPbFilter(key);
      final rec = await _pb
          .collection(PbCollections.plans)
          .getFirstListItem('plan_id = "$esc" && $ownerFilter');
      final id = rec.id.trim();
      return id.isEmpty ? null : id;
    } on ClientException catch (_) {
      return null;
    } catch (_) {
      return null;
    }
  }

  /// Resolves planning row REST id when UI holds legacy `plan_id` UUID or mixed keys.
  Future<String> _resolvePlanRestId(
    String planRowIdForBackend, {
    String? planBusinessId,
  }) async {
    final p = planRowIdForBackend.trim();
    if (p.isEmpty) return p;
    if (DatabaseService._isLikelyPocketBaseRowId(p)) return p;
    final tried = <String>{};
    final biz = (planBusinessId ?? '').trim();
    for (final key in <String>[
      if (biz.isNotEmpty && !biz.startsWith('optimistic-')) biz,
      p,
    ]) {
      if (key.isEmpty || !tried.add(key)) continue;
      final sid = await _fetchPbPlanSysIdByPlanIdField(key);
      if (sid != null && sid.isNotEmpty && sid != p) {
        return sid;
      }
      if (sid != null && sid.isNotEmpty) return sid;
    }
    return p;
  }

  Future<void> _loadPlanningTasksForToday() async {
    try {
      final today = getTimelineDeviceLocalToday();
      _tasksCache = await _fetchPlanningTasksForDate(today);
      _tasksController.add(List.from(_tasksCache));
    } catch (_) {
      _tasksCache = [];
    }
  }

  /// Wall-day plans used by Planning and source-plan linking.
  Future<List<PlanningTask>> getPlanningTasksForWallDate(DateTime wallDay) =>
      _fetchPlanningTasksForDate(wallDay);

  /// Warm plans cache for Calendar month indicators (no per-day network fan-out).
  Future<void> warmPlanningCacheForCalendar() =>
      _ensureAllPlansUserCacheFresh();

  /// Group scheduled plans by wall `YYYY-MM-DD` for [startWall]…[endWall] from Brain cache.
  Map<String, List<PlanningTask>> planningTasksGroupedByWallDayForRange(
    DateTime startWall,
    DateTime endWall,
  ) {
    final collected = _collectPlanningTasksForWallRange(
      _allPlansUserCache,
      startWall,
      endWall,
    );
    final map = <String, List<PlanningTask>>{};
    for (final t in collected) {
      if (t.startTime == null) continue;
      final dk = planningWallScheduleDateKey(t);
      if (dk.length < 10) continue;
      map.putIfAbsent(dk, () => <PlanningTask>[]).add(t);
    }
    for (final list in map.values) {
      list.sort((a, b) {
        final as = a.startTime;
        final bs = b.startTime;
        if (as == null || bs == null) return 0;
        return as.compareTo(bs);
      });
    }
    return map;
  }

  /// Wall-clock estimate from plan start/end (profile wall [PlanningTask] times). Null if unknown.

  Future<int> nextPlanningOrderForDate(DateTime selectedDate) async {
    final list = await _fetchPlanningTasksForDate(selectedDate);
    if (list.isEmpty) return 0;
    var m = 0;
    for (final t in list) {
      if (t.order > m) m = t.order;
    }
    return m + 1;
  }

  /// Next [PlanningTask.order] for undated backlog plans (Lists tab). Not tied to calendar day.
  Future<int> nextBacklogPlanningOrder() async {
    final list = await fetchBacklogPlans(categoryId: null);
    if (list.isEmpty) return 0;
    var m = 0;
    for (final t in list) {
      if (t.order > m) m = t.order;
    }
    return m + 1;
  }

  Future<List<PlanningTask>> _fetchPlanningTasksForDate(
    DateTime selectedDate, {bool allowDayScopedFallback = true}
  ) async {
    return RebuildMetrics.instance.perfBlockAsync(
      'Planning._fetchPlanningTasksForDate',
      () async {
        try {
          if (!_isPlansTableConfigured) {
            DatabaseService._log('TABLE_GUARD: plans fetch disabled.');
            return [];
          }
          if (!_isInitialized || !(currentProfileId?.isNotEmpty ?? false)) {
            return [];
          }
          final targetDayStr =
              '${selectedDate.year}-${_two(selectedDate.month)}-${_two(selectedDate.day)}';
          try {
            await _ensureAllPlansUserCacheFresh();
            var plans = _filterPlansForWallDay(
              _allPlansUserCache,
              selectedDate,
            );
            if (plans.isEmpty && allowDayScopedFallback) {
              // Explicit/day-aware calls retain the legacy untimed fallback.
              await _fetchOwnedUntimedPlansForDay(targetDayStr);
              plans = _filterPlansForWallDay(
                _allPlansUserCache, selectedDate);
            }
            final merged = _mergePlanningOptimistic(targetDayStr, plans);
            if (!kIsWeb || merged.isNotEmpty || _plansLastCompleteCatalogOwnerId == currentProfileId && _plansLastCompleteCatalogFetchAt != null) await _persistPlanningTasksDayCache(targetDayStr, merged);
            return merged;
          } catch (_) {
            final cached = await _loadPlanningTasksDayCache(targetDayStr);
            return _mergePlanningOptimistic(targetDayStr, cached);
          }
        } catch (_) {
          return [];
        }
      },
      meta: {
        'date':
            '${selectedDate.year}-${_two(selectedDate.month)}-${_two(selectedDate.day)}',
      },
    );
  }

  /// Audit anchor: [PlanningTask.initialDateKey] or, for legacy rows, current schedule key.
  String planningAuditAnchorDateKey(PlanningTask t) {
    final i = t.initialDateKey?.trim() ?? '';
    if (i.length >= 10) return i.substring(0, 10);
    return planningWallScheduleDateKey(t);
  }

  /// True when [newScheduleKey] is strictly after [anchorKey] (lexicographic `YYYY-MM-DD`).
  bool planningShouldMarkPostponed({
    required String anchorKey,
    required String newScheduleKey,
  }) {
    if (anchorKey.length < 10 || newScheduleKey.length < 10) return false;
    return newScheduleKey.compareTo(anchorKey) > 0;
  }

  /// Backlog rows for Lists; optionally excludes completed/optimistic rows.
  Future<List<PlanningTask>> fetchBacklogPlans({
    int? categoryId,
    bool includeCompleted = false,
  }) async {
    try {
      await _ensureAllPlansUserCacheFresh();
      final filtered = _filterBacklogFromAll(
        _allPlansUserCache,
        categoryId: categoryId,
        includeCompleted: includeCompleted,
      );
      return _mergeBacklogOptimistic(filtered);
    } catch (_) {
      return getBacklogPlansSnapshot(
        categoryId: categoryId,
        includeCompleted: includeCompleted,
      );
    }
  }

  PlanningTask _planningTaskFromPocketRecord(
    RecordModel r, {
    required List<Tag> pocketTagCatalog,
  }) {
    final d = r.data;
    final startUtc = CategoryServiceExtension._parseDateTimeUtc(
      d['start_time'],
    );
    final startDisplay = startUtc != null
        ? _profileWallFromUtc(startUtc.toUtc())
        : null;
    final endUtc = CategoryServiceExtension._parseDateTimeUtc(d['end_time']);
    final endDisplay = endUtc != null
        ? _profileWallFromUtc(endUtc.toUtc())
        : null;
    // Untimed day uses its audit anchor, except postponed rows.
    final anchor = (d['initial_date_key'] ?? '').toString().trim();
    final dateOnlyKey = d['is_postponed'] != true && anchor.length >= 10
        ? anchor.substring(0, 10)
        : '';
    final derivedDateKey = startDisplay != null
        ? _dateKeyFromDate(startDisplay)
        : (endDisplay != null ? _dateKeyFromDate(endDisplay) : dateOnlyKey);
    final derivedEndDateKey = endDisplay != null
        ? _dateKeyFromDate(endDisplay)
        : derivedDateKey;
    dynamic expandTagsPayload;
    final exp = r.get<dynamic>('expand.tags_link');
    if (exp is List) {
      expandTagsPayload = <dynamic>[
        for (final item in exp)
          if (item is RecordModel)
            <String, dynamic>{...item.data, 'id': item.id}
          else if (item is Map)
            Map<String, dynamic>.from(item),
      ];
    } else if (exp is RecordModel) {
      expandTagsPayload = <String, dynamic>{...exp.data, 'id': exp.id};
    } else if (exp is Map) {
      expandTagsPayload = Map<String, dynamic>.from(exp);
    }
    Map<String, dynamic>? expandJson;
    if (expandTagsPayload != null) {
      if (expandTagsPayload is List) {
        if (expandTagsPayload.isNotEmpty) {
          expandJson = <String, dynamic>{'tags_link': expandTagsPayload};
        }
      } else {
        expandJson = <String, dynamic>{'tags_link': expandTagsPayload};
      }
    }
    final catId =
        categoryIdFromRecordRow(<String, dynamic>{
          'category_id': d['category_id'],
        }) ??
        0;
    return PlanningTask.fromJson(<String, dynamic>{
      'pocketRecordId': r.id,
      'plan_row_id': d['plan_id']?.toString(),
      'id': 0,
      'title': d['title']?.toString() ?? '',
      'categoryId': catId,
      'category_id': d['category_id'],
      'isDone': d['is_done'],
      'is_done': d['is_done'],
      'dateKey': derivedDateKey,
      'endDateKey': derivedEndDateKey,
      'order': d['order'] is num ? (d['order'] as num).toInt() : 0,
      'startTime': startDisplay,
      'endDateTime': endDisplay,
      'checklist': d['checklist'],
      'notes_plain': d['notes_plain'] ?? d['note'],
      'notes_delta': d['notes_delta'],
      'parent_plan_id': d['parent_plan_id'],
      'initial_date_key': d['initial_date_key'],
      'is_postponed': d['is_postponed'], 'rrule': d['rrule'],
      'recurrence_instance_date_key': d['recurrence_instance_date_key'],
      'exception_dates': d['exception_dates'], 'reminder_offset': d['reminder_offset'],
      'expand': ?expandJson,
      'tags_link': d['tags_link'],
      'created': r.created, 'updated': r.updated,
    }, pocketTagCatalog: pocketTagCatalog).copyWith(
      startUtcInstant: startUtc?.toUtc(),
      endUtcInstant: endUtc?.toUtc(),
    );
  }

  /// All **plans** for the current user (raw maps; includes `tags_link` expand when present).
  Future<List<Map<String, dynamic>>> fetchPlans() async {
    if (!(currentProfileId?.isNotEmpty ?? false)) return [];
    try {
      await ensurePocketBaseReady();
      if (_pbHttpBackoffActive) {
        return [];
      }
      final ownerFilter = _pocketBaseOwnerFilterClauseForRecords();
      if (ownerFilter == null || ownerFilter.isEmpty) return [];
      final list = await _pb
          .collection(PbCollections.plans)
          .getFullList(filter: ownerFilter, expand: kPbPlanTagsExpand);
      final out = list.map((r) {
        final m = Map<String, dynamic>.from(r.data);
        m['id'] = r.id;
        m['_pb_record_id'] = r.id;
        return m;
      }).toList();
      if (kDebugMode) {
        debugPrint('[PB] fetchPlans: ${out.length} rows @ $kPocketBaseUrl');
      }
      return out;
    } catch (e) {
      _maybeOpenPbCircuitFromListFailure(e, 'fetchPlans');
      return [];
    }
  }

  /// Business key for plan rows: prefer **plan_id** (UUID); bulk PATCH outer `id` is [recordsTablePk] / [PlanningTask.id].
  static String planRowBusinessIdFromRow(Map<String, dynamic> row) {
    for (final key in <String>['plan_id', 'Plan_id']) {
      final v = row[key];
      if (v == null) continue;
      final s = DatabaseService._sanitizePkString(v.toString());
      if (s != null && s.isNotEmpty) return s;
    }
    final env = DatabaseService._sanitizePkString(
      row[DatabaseService._nocoEnvelopePkKey]?.toString(),
    );
    if (env != null && env.isNotEmpty) return env;
    for (final key in <String>['id', 'Id', 'ID']) {
      final v = row[key];
      if (v == null) continue;
      final s = DatabaseService._sanitizePkString(v.toString());
      if (s != null && s.isNotEmpty) return s;
    }
    return '';
  }

  int newId() => -DateTime.now().millisecondsSinceEpoch - _random.nextInt(9999);

  String _tasksKeyForDate(DateTime date) {
    final d = DateTime(date.year, date.month, date.day);
    return 'tasks_${d.year}_${_two(d.month)}_${_two(d.day)}';
  }

  /// Planning [SegmentedButton] sort segment: 0=category, 1=time, 2=tags, 3=custom (my order).
  static const String kPrefsPlanActiveTab = 'prefs_plan_active_tab';

  /// Sync read for [PlanningPage.initState] — no flicker when [_prefs] is already loaded.
  int? getPlanActiveTabIndexOrNull() {
    final prefs = _prefs;
    if (prefs == null) return null;
    final raw = prefs.getInt(kPrefsPlanActiveTab);
    if (raw == null) return null;
    if (raw < 0 || raw > 3) return null;
    return raw;
  }

  Future<void> persistPlanActiveTabIndex(int index) async {
    final clamped = index < 0 ? 0 : (index > 3 ? 3 : index);
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      await prefs.setInt(kPrefsPlanActiveTab, clamped);
    } catch (_) {}
  }

  Future<void> addPlannedTask(
    String dateKey,
    String taskText, {
    int? categoryId,
    bool isManual = false,
    List<Tag>? tags,
  }) async {
    if (!_isInitialized || !_hasAuthenticatedUserId) return;
    if (!_isPlansTableConfigured) {
      DatabaseService._log(
        'TABLE_GUARD: blocked addPlannedTask because plans table id equals records table id.',
      );
      return;
    }
    try {
      final parsed = getCleanTitleAndTags(taskText);
      int cid = categoryId ?? defaultCategoryId ?? 0;
      if (!isManual) {
        cid = identifyCategory(parsed.title)?.id ?? (defaultCategoryId ?? 0);
      }
      await addPlanningTask(
        PlanningTask(
          id: 0,
          title: parsed.title,
          categoryId: cid,
          dateKey: dateKey,
          order: 0,
          tags: tags ?? const [],
        ),
      );
    } catch (_) {}
  }

  /// Planning-only voice / quick-add delegates to the input parsing layer.
  Future<bool> addPlanningTaskFromVoiceText({
    required String rawText,
    required DateTime wallDay,
    int? categoryIdHint,
    bool isBacklog = false,
  }) => addPlanningTaskFromVoiceTextImpl(
    rawText: rawText, wallDay: wallDay,
    categoryIdHint: categoryIdHint, isBacklog: isBacklog,
  );

  Future<Map<String, dynamic>> _buildPocketPlanCreateBody(
    PlanningTask task, {
    required String titleTrimmed,
    required String clientPlanId,
    required Object categoryFieldForPlan,
  }) async {
    final body = <String, dynamic>{
      'plan_id': clientPlanId,
      'user_id': _pidForPbFilter,
      'category_id': categoryFieldForPlan.toString(),
      'title': titleTrimmed,
      'is_done': task.isDone,
      'checklist': task.checklist.isNotEmpty
          ? List<dynamic>.from(task.checklist)
          : <dynamic>[],
      'order': task.order,
    };
    // Untimed plans keep their wall day in initial_date_key, not midnight.
    final instants = _planUtcInstants(task);
    if (instants != null) {
      body['start_time'] = instants.startUtc.toIso8601String();
      if (instants.endUtc != null) {
        body['end_time'] = instants.endUtc!.toIso8601String();
      }
    }
    if (task.parentPlanPocketId != null &&
        task.parentPlanPocketId!.trim().isNotEmpty) {
      body['parent_plan_id'] = task.parentPlanPocketId!.trim();
    } else if (task.parentPlanId != null) {
      body['parent_plan_id'] = task.parentPlanId.toString();
    }
    _writePlanCreateNoteFields(body, task);
    final idk = task.initialDateKey?.trim() ?? '';
    if (idk.length >= 10) {
      body['initial_date_key'] = idk.substring(0, 10);
    } else {
      final dk = task.dateKey.trim();
      if (dk.length >= 10) {
        body['initial_date_key'] = dk.substring(0, 10);
      }
    }
    body['is_postponed'] = task.isPostponed;
    final rruleTrim = task.rrule?.trim() ?? '';
    if (rruleTrim.isNotEmpty) {
      body['rrule'] = rruleTrim;
      body['exception_dates'] = List<String>.from(task.exceptionDates);
    }
    if (task.reminderOffset != null) {
      body['reminder_offset'] = task.reminderOffset;
    }
    final instKey = task.recurrenceInstanceDateKey?.trim() ?? '';
    if (instKey.length >= 10) {
      body['recurrence_instance_date_key'] = instKey.substring(0, 10);
    }
    return body;
  }

  Future<bool> _addPlanningTaskPocket(
    PlanningTask task, {
    required String titleTrimmed,
    required String clientPlanId,
    required Object categoryFieldForPlan,
    required bool categoryRelationReady,
    required bool preserveExplicitSchedule,
    required bool returnAfterStaging,
    void Function()? onCreateStaged,
    String? draftOwner,
  }) async {
    final owner = _userIdForWhere;
    final sessionToken = _pocketBase?.authStore.token;
    bool sameOwner() => _isCurrentPlanOwner(owner) && sessionToken == _pocketBase?.authStore.token;
    if (!sameOwner()) return false;
    var createTask = task;
    final requestedStart = task.startTime;
    if (requestedStart != null) {
      final wallDay = DateTime(
        requestedStart.year,
        requestedStart.month,
        requestedStart.day,
      );
      final freshestDayPlans = planningDayTasksSnapshot(wallDay)
          .where(
            (existing) =>
                existing.planRowIdForBackend != task.planRowIdForBackend,
          )
          .toList(growable: false);
      if (preserveExplicitSchedule) {
        final instants = _planUtcInstants(task);
        if (instants == null || instants.endUtc == null ||
            exactPlanIntervalConflicts(
              instants.startUtc, instants.endUtc!, freshestDayPlans,
              excludedBusinessId: clientPlanId,
            )) {
          return false;
        }
      } else {
        createTask = resolvePlanningCreateCollision(
          task: task,
          wallDay: wallDay,
          existingDayPlans: freshestDayPlans,
        ).task;
      }
    }
    final optimisticId = 'optimistic-$clientPlanId';
    if (!_planningOptimisticByDateKey.values.any((day) => day.containsKey(optimisticId))) {
      applyOptimisticPlanningTask(createTask.copyWith(
        pocketRecordId: optimisticId, planRowId: clientPlanId, isSynced: false,
      ));
    }
    notifyPlanningRefresh(scheduleNetworkRefresh: false, immediateLocal: true);
    late final Map<String, dynamic> body;
    try {
      body = await _buildPocketPlanCreateBody(
        createTask,
        titleTrimmed: titleTrimmed,
        clientPlanId: clientPlanId,
        categoryFieldForPlan: categoryFieldForPlan,
      );
    } catch (e, st) {
      if (!sameOwner()) return false;
      DatabaseService._log('ADD_PLAN_BUILD_BODY: $e');
      DatabaseService._log(st.toString());
      clearOptimisticPlanningForPlanRow(optimisticId);
      notifyPlanningRefresh(scheduleNetworkRefresh: false);
      return false;
    }
    if (!sameOwner()) return false;
    final inFlightKey = (owner!, clientPlanId);
    _directPlanCreatesInFlight.add(inFlightKey);
    try {
    final writeAheadReceipt = await _enqueuePlanCreateMutation(
      body, businessId: clientPlanId, tags: task.tags,
      draftOwner: draftOwner,
    );
    if (!sameOwner()) return writeAheadReceipt != null;
    if (writeAheadReceipt == null) return _rejectUnstagedPlanCreate(optimisticId);
    onCreateStaged?.call();
    if (draftOwner != null || returnAfterStaging) {
      notifyPlanningRefresh(scheduleNetworkRefresh: false, immediateLocal: true);
      return true;
    }
    await offlineSync.refreshPendingCount();
    if (!sameOwner() || !(_pocketBase?.authStore.isValid ?? false)) return true;
    if (!categoryRelationReady) return true; // queued for relation repair
    try {
      if (task.tags.isNotEmpty) body[kPbPlanTagsExpand] = await _pbTagRecordIdsFromTags(task.tags);
      if (!sameOwner()) return true;
      final record = await _pb
          .collection(PbCollections.plans)
          .create(body: body);
      if (!sameOwner()) return true;
      final tagCatalog = await _fetchPlanAndListTagCatalog();
      if (!sameOwner()) return true;
      final merged = task.tags.isNotEmpty
          ? await _pb
                .collection(PbCollections.plans)
                .getOne(record.id, expand: kPbPlanTagsExpand)
          : record;
      final fromServer = _planningTaskFromPocketRecord(
        merged,
        pocketTagCatalog: tagCatalog,
      );
      if (!sameOwner()) return true;
      _upsertPlanInUserCache(fromServer);
      _rememberVerifiedPlanUntilListed(fromServer);
      _allPlansUserCacheFetchedAt = DateTime.now();
      await _acknowledgePlanMutation(writeAheadReceipt);
      if (!sameOwner()) return true;
      if (!_hasPendingPlanMutationForBusinessId(clientPlanId)) {
        clearOptimisticPlanningForPlanRow(clientPlanId);
        _purgeOptimisticPlanRowsFromUserCache(clientPlanId);
      }
      notifyPlanningRefresh(scheduleNetworkRefresh: false);
      return true;
    } on ClientException catch (e, st) {
      if (!sameOwner()) return true;
      DatabaseService._log('ADD_PLAN_PB: $e');
      DatabaseService._log(st.toString());
      final code = e.statusCode;
      if (code == 401 || code == 403) {
        offlineSync.setAuthPaused(true, message: 'HTTP $code');
        return true;
      }
      if (_planMutationRetriableHttpCode(code) || _pbHttpBackoffActive) {
        offlineSync.setConnectivityOffline(true);
        return true;
      }
      // Keep the durable pending intent on HTTP 400 for background recovery.
      offlineSync.setLastError('План пока не сохранён. Повторю автоматически.');
      _debugPrintPocketBaseClientException(
        operation: 'plan create', e: e, payload: body);
      return false;
    } catch (e, st) {
      if (!sameOwner()) return true;
      DatabaseService._log('ADD_PLAN_PB: $e');
      DatabaseService._log(st.toString());
      offlineSync.setConnectivityOffline(true);
      return true;
    }
    } finally {
      _directPlanCreatesInFlight.remove(inFlightKey);
      if (sameOwner() && _hasPendingPlanMutationForBusinessId(clientPlanId)) {
        _requestPlanMutationDrain();
      }
    }
  }
  Future<bool> addPlanningTask(
    PlanningTask task, {
    String? clientPlanId,
    bool allowDeferredCategoryRelation = false,
    bool preserveExplicitSchedule = false,
    bool returnAfterStaging = false,
    void Function()? onCreateStaged,
    String? draftOwner,
  }) async {
    if (!_isInitialized || !(currentProfileId?.isNotEmpty ?? false)) {
      return false;
    }
    if (!_isPlansTableConfigured) {
      DatabaseService._log(
        'TABLE_GUARD: blocked addPlanningTask because plans table id equals records table id.',
      );
      AppSnack.failed();
      return false;
    }
    final caller = _userIdForWhere;
    final token = _pocketBase?.authStore.token;
    bool sameOwner() => _isCurrentPlanOwner(caller) && token == _pocketBase?.authStore.token;
    if (!sameOwner()) return false;
    try {
      final catRule = getCategoryRuleById(task.categoryId);
      if (catRule == null) {
        DatabaseService._log(
          'ADD_PLAN: blocked — unknown category local id ${task.categoryId}',
        );
        AppSnack.failed();
        return false;
      }
      final deferRelation = allowDeferredCategoryRelation || returnAfterStaging;
      final categoryRelation = deferRelation
          ? categoryRelationIdForPlanCreate(catRule.id)
          : await resolvePlanCategoryRelationForCreate(catRule);
      if (!sameOwner() || (categoryRelation == null && !deferRelation)) return false;
      final businessKey = _categoryStringPkForApi(catRule)?.trim();
      final categoryFieldForPlan = categoryRelation ??
          ((businessKey?.isNotEmpty ?? false) ? businessKey! : catRule.id.toString());
      final titleTrimmed = task.title.trim();
      if (titleTrimmed.isEmpty) {
        DatabaseService._log('ADD_PLAN: blocked — empty title');
        AppSnack.failed();
        return false;
      }
      final cid = (clientPlanId != null && clientPlanId.trim().isNotEmpty)
          ? clientPlanId.trim()
          : DatabaseService._newClientRecordUuid();
      final normalized = _coalescePlanningTaskWallUtcFields(
        task,
        logCreate: task.startTime != null || task.startUtcInstant != null,
        titleForLog: titleTrimmed,
      );
      return _addPlanningTaskPocket(
        normalized,
        titleTrimmed: titleTrimmed,
        clientPlanId: cid,
        categoryFieldForPlan: categoryFieldForPlan,
        categoryRelationReady: categoryRelation != null,
        preserveExplicitSchedule: preserveExplicitSchedule,
        returnAfterStaging: returnAfterStaging,
        onCreateStaged: onCreateStaged,
        draftOwner: draftOwner,
      );
    } catch (e, st) {
      DatabaseService._log('[ADD_PLAN][FAIL] exception: $e\n$st');
      return false;
    }
  }
  /// Flat `plans` scalar PATCH map (no `user_id` key). Shared by [updatePlanningTask] and [bulkUpdatePlans].
  Map<String, dynamic> _scalarPatchBodyForPlanningRow({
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
    String? planInitialDateKey,
    bool? planIsPostponed,
    bool patchPlanAlarmRecurrence = false,
    String? planRrule,
    int? planReminderOffset,
    List<String>? planExceptionDates,
  }) {
    final fields = <String, dynamic>{'user_id': _pidForPbFilter};
    if (title != null) fields['title'] = title;
    if (categoryId != null) {
      final cs = _categoryRelationIdForPlanPatch(categoryId);
      if (cs != null && cs.isNotEmpty) {
        fields['category_id'] = cs;
      }
    }
    if (isDone != null) fields['is_done'] = isDone;
    if (notesPlain != null) {
      final nt = notesPlain.trim();
      fields['notes_plain'] = nt.isEmpty ? null : nt;
    }
    if (notesDeltaJson != null) {
      final nd = notesDeltaJson.trim();
      if (nd.isEmpty) {
        fields['notes_delta'] = null;
      } else {
        try {
          fields['notes_delta'] = jsonDecode(nd);
        } catch (_) {
          fields['notes_delta'] = null;
        }
      }
    }
    if (checklist != null) fields['checklist'] = checklist;
    if (parentPlanId != null) {
      fields['parent_plan_id'] = parentPlanId.toString();
    }
    if (order != null) fields['order'] = order;
    if (startTimeDisplay != null) {
      fields['start_time'] = _profileUtcFromWall(
        startTimeDisplay,
      ).toIso8601String();
    } else if (startTime != null) {
      fields['start_time'] = _profileUtcFromWall(startTime).toIso8601String();
    }
    if (clearEnd) {
      fields['end_time'] = null;
    } else if (endDateTimeDisplay != null) {
      fields['end_time'] = _profileUtcFromWall(
        endDateTimeDisplay,
      ).toIso8601String();
    } else if (endDateTime != null) {
      fields['end_time'] = _profileUtcFromWall(endDateTime).toIso8601String();
    }
    final bizPid = planBusinessId?.trim() ?? '';
    if (bizPid.isNotEmpty && !bizPid.startsWith('optimistic-')) {
      fields['plan_id'] = bizPid;
    }
    final initK = planInitialDateKey?.trim() ?? '';
    if (initK.length >= 10) {
      fields['initial_date_key'] = initK.substring(0, 10);
    }
    if (planIsPostponed != null) {
      fields['is_postponed'] = planIsPostponed;
    }
    if (patchPlanAlarmRecurrence) {
      final rt = (planRrule ?? '').trim();
      if (rt.isNotEmpty) {
        fields['rrule'] = rt;
        fields['exception_dates'] = List<String>.from(
          planExceptionDates ?? const <String>[],
        );
      } else {
        fields['rrule'] = null;
        fields['exception_dates'] = const <String>[];
      }
      fields['reminder_offset'] = planReminderOffset;
    }
    final patchBody = <String, dynamic>{};
    for (final e in fields.entries) {
      if (e.key == 'user_id') continue;
      patchBody[e.key] = e.value;
    }
    return patchBody;
  }

  Future<bool> updatePlanningTask(
    String planRowId, {

    /// @DATA_MAP `plan_id` (UUID) — send inside `fields` only; outer bulk `id` must be Integer Id.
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

    /// When true, `AppSnack` success/failure toasts are omitted (caller handles UX).
    bool suppressAppSnack = false,

    /// When non-null, replaces **tags_link** on PocketBase after successful scalar PATCH.
    List<Tag>? tags,
    String? planInitialDateKey,
    bool? planIsPostponed,
    bool patchPlanAlarmRecurrence = false,
    String? planRrule,
    int? planReminderOffset,
    List<String>? planExceptionDates,

    /// When [planRowId] is `virt-…`, prefer this wall `YYYY-MM-DD` over the id suffix (Phase 1 JIT rows).
    String? recurrenceInstanceDateKey,
  }) async {
    if (!_isInitialized || !(currentProfileId?.isNotEmpty ?? false)) {
      return false;
    }
    if (!_isPlansTableConfigured) {
      DatabaseService._log(
        'TABLE_GUARD: blocked updatePlanningTask because plans table id equals records table id.',
      );
      return false;
    }
    final editOwner = _userIdForWhere;
    final editToken = _pocketBase?.authStore.token;
    bool sameEditOwner() => _isCurrentPlanOwner(editOwner) && editToken == _pocketBase?.authStore.token;
    if (!sameEditOwner()) return false;
    final rid = planRowId.trim();
    if (rid.isEmpty) return false;

    final virt = _parseVirtualPlanRowId(rid);
    if (virt != null) {
      final hint = recurrenceInstanceDateKey?.trim() ?? '';
      final effectiveDay = hint.length >= 10
          ? hint.substring(0, 10)
          : virt.instanceDateKey;

      if (_virtualPlanPatchIsDoneOnly(
        isDone: isDone,
        title: title,
        categoryId: categoryId,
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
        tags: tags,
        planInitialDateKey: planInitialDateKey,
        planIsPostponed: planIsPostponed,
        patchPlanAlarmRecurrence: patchPlanAlarmRecurrence,
        planRrule: planRrule,
        planReminderOffset: planReminderOffset,
        planExceptionDates: planExceptionDates,
      )) {
        if (isDone!) {
          return _completeVirtualRecurringInstance(
            parentPlanPocketId: virt.parentPocketId,
            instanceDateKey: effectiveDay,
            suppressAppSnack: suppressAppSnack,
          );
        }
        return _patchRecurringTemplateExceptionDates(
          parentPlanPocketId: virt.parentPocketId,
          instanceDateKey: effectiveDay,
          addException: false,
          suppressAppSnack: suppressAppSnack,
        );
      }

      return _materializeRecurringInstanceFromVirtualPatch(
        planRowId: rid,
        parentPlanPocketId: virt.parentPocketId,
        instanceDateKey: effectiveDay,
        planBusinessId: planBusinessId,
        title: title,
        categoryId: categoryId,
        isDone: isDone,
        notesPlain: notesPlain,
        notesDeltaJson: notesDeltaJson,
        checklist: checklist,
        order: order,
        startTime: startTime,
        startTimeDisplay: startTimeDisplay,
        endDateTime: endDateTime,
        endDateTimeDisplay: endDateTimeDisplay,
        clearEnd: clearEnd,
        tags: tags,
        planInitialDateKey: planInitialDateKey,
        planIsPostponed: planIsPostponed,
        planReminderOffset: planReminderOffset,
        suppressAppSnack: suppressAppSnack,
      );
    }

    final businessId = _outboxBusinessPlanId(
      rid,
      planBusinessId: planBusinessId,
    );
    final existingTask = _findCachedPlanningTaskForEdit(
      rid,
      planBusinessId: planBusinessId,
    );
    if (existingTask?.rrule?.trim().isNotEmpty == true &&
        (startTime != null ||
            startTimeDisplay != null ||
            endDateTime != null ||
            endDateTimeDisplay != null ||
            clearEnd)) {
      if (kDebugMode) {
        debugPrint(
          'RECURRENCE_INSTANCE_EDIT_SERIES_ROW planId=${planBusinessId ?? rid} '
          'pocketId=${existingTask?.pocketRecordId ?? '-'}',
        );
      }
    }
    final oldCategoryId = existingTask?.categoryId;
    final autoCategoryId = _resolveCategoryIdForEditedTitle(
      newTitle: title,
      oldTitle: existingTask?.title,
      currentCategoryId: oldCategoryId,
      manualCategoryChanged: categoryId != null,
    );
    final effectiveCategoryId = categoryId ?? autoCategoryId;
    final patchBody = _scalarPatchBodyForPlanningRow(
      planBusinessId: planBusinessId,
      title: title,
      categoryId: effectiveCategoryId,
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
      planInitialDateKey: planInitialDateKey,
      planIsPostponed: planIsPostponed,
      patchPlanAlarmRecurrence: patchPlanAlarmRecurrence,
      planRrule: planRrule,
      planReminderOffset: planReminderOffset,
      planExceptionDates: planExceptionDates,
    );
    if (patchBody.isEmpty && tags == null) return false;

    _applyOptimisticPlanningTaskPatch(
      planRowId: rid,
      planBusinessId: planBusinessId,
      title: title,
      categoryId: effectiveCategoryId,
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
      tags: tags,
      planInitialDateKey: planInitialDateKey,
      planIsPostponed: planIsPostponed,
      patchPlanAlarmRecurrence: patchPlanAlarmRecurrence,
      planRrule: planRrule,
      planReminderOffset: planReminderOffset,
      planExceptionDates: planExceptionDates,
    );

    final shadowPb = _tryResolvePlanPbIdFromCacheOnly(
      rid,
      planBusinessId: planBusinessId,
    );
    final writeAheadReceipt = await _stagePlanUpdateWriteAhead(
      originalInput: rid,
      businessId: businessId,
      patchBody: patchBody,
      pocketBaseId: shadowPb,
      tags: tags,
    );
    if (!sameEditOwner()) return writeAheadReceipt != null;
    if (writeAheadReceipt == null) {
      // The previous draft is still available to the caller. Restore the
      // previous visible task rather than pretending the edit was stored.
      if (existingTask != null) {
        applyOptimisticPlanningTask(existingTask);
        notifyPlanningRefresh(scheduleNetworkRefresh: false);
      }
      if (!suppressAppSnack) AppSnack.failed();
      return false;
    }
    if (autoCategoryId != null &&
        oldCategoryId != null &&
        oldCategoryId != autoCategoryId &&
        shadowPb != null) {
      _propagatePlanAutoCategoryToLoadedLinkedRecords(
        planPocketId: shadowPb,
        oldCategoryId: oldCategoryId,
        newCategoryId: autoCategoryId,
      );
    }
    _requestPlanMutationDrain();
    return true; // durable local acceptance; the worker owns remote ordering
  }

  /// Stage the entire scalar batch in one device transaction; no partial
  /// journal on storage/ownership failure. Remote propagation is replayed by
  /// the single plan worker. Agent paths may additionally require server ACK.
  Future<bool> bulkUpdatePlans(
    List<PlanningBulkPatch> patches, {
    bool suppressAppSnack = false,
    bool requireServerAck = false,
  }) async {
    if (!_isInitialized || !_hasAuthenticatedUserId || !_isPlansTableConfigured ||
        patches.isEmpty) return false;
    final changes = <({PlanningTask before, PlanningTask after, Map<String, dynamic> fields})>[];
    for (final p in patches) {
      final id = p.planRowId.trim();
      final task = _findCachedPlanningTaskForEdit(id, planBusinessId: p.planBusinessId);
      if (id.isEmpty || id.startsWith('virt-') || task == null ||
          _isOptimisticPlanDeleted(task)) return false;
      final fields = _scalarPatchBodyForPlanningRow(
        startTimeDisplay: p.startTimeDisplay,
        endDateTimeDisplay: p.endDateTimeDisplay,
        clearEnd: p.clearEnd,
        planInitialDateKey: p.initialDateKey,
        planIsPostponed: p.isPostponed,
      );
      if (fields.isEmpty) continue;
      final next = _coalescePlanningTaskWallUtcFields(task.copyWith(
        startTime: p.startTimeDisplay,
        endDateTime: p.endDateTimeDisplay,
        clearEnd: p.clearEnd,
        startUtcInstant: p.startTimeDisplay == null ? task.startUtcInstant :
            _profileUtcFromWall(p.startTimeDisplay!).toUtc(),
        endUtcInstant: p.clearEnd ? null : p.endDateTimeDisplay == null ?
            task.endUtcInstant : _profileUtcFromWall(p.endDateTimeDisplay!).toUtc(),
        clearEndUtc: p.clearEnd,
        initialDateKey: p.initialDateKey,
        isPostponed: p.isPostponed,
        updatedAt: DateTime.now(),
        isSynced: false,
      ));
      changes.add((before: task, after: next, fields: fields));
    }
    final ok = await _stagePlanScalarBatch(changes, requireServerAck: requireServerAck);
    if (!suppressAppSnack) {
      if (ok) { AppSnack.updated(); } else { AppSnack.failed(); }
    }
    return ok;
  }

  Future<bool> _stagePlanScalarBatch(
    List<({PlanningTask before, PlanningTask after, Map<String, dynamic> fields})> changes,
    {bool requireServerAck = false}
  ) async {
    if (changes.isEmpty) return false;
    final owner = _userIdForWhere;
    final token = _pocketBase?.authStore.token;
    bool sameOwner() => _isCurrentPlanOwner(owner) && token == _pocketBase?.authStore.token;
    if (owner == null || !sameOwner()) return false;
    final items = <Map<String, dynamic>>[];
    final keys = <String>{};
    for (final change in changes) {
      final id = change.before.planRowIdForBackend;
      final biz = _outboxBusinessPlanId(id, planBusinessId: change.before.planRowId);
      if (biz.isEmpty || !keys.add(biz) || _isOptimisticPlanDeleted(change.before)) return false;
      items.add(PlanMutationOutbox.newPlanUpdateItem(
        businessId: biz, owner: owner, originalQueryId: id,
        pocketBaseId: _tryResolvePlanPbIdFromCacheOnly(id, planBusinessId: biz),
        patchFields: change.fields,
      ));
    }
    final optimistic = <String, PlanningTask?>{};
    for (final change in changes) {
      applyOptimisticPlanningTask(change.after);
      final id = change.before.planRowIdForBackend;
      optimistic[id] = _findCachedPlanningTaskForEdit(id, planBusinessId: change.before.planRowId);
    }
    notifyPlanningRefresh(scheduleNetworkRefresh: false, immediateLocal: true);
    late final SharedPreferences prefs;
    try {
      prefs = _prefs ?? await SharedPreferences.getInstance();
      final receipts = await PlanMutationOutbox.enqueueUpdatesAtomically(
        prefs, items, owner: owner,
        canMutateDraft: (id) => id == owner && sameOwner(),
        legacyDraftOwner: _verifiedPlanDraftAlias,
      );
      if (!sameOwner()) return false;
      for (final receipt in receipts) {
        _rememberPendingPlanMutation(receipt);
      }
    } catch (e) {
      if (!sameOwner()) return false;
      offlineSync.markPlanJournalUnavailable();
      for (final change in changes) {
        final id = change.before.planRowIdForBackend;
        final current = _findCachedPlanningTaskForEdit(id, planBusinessId: change.before.planRowId);
        if (identical(current, optimistic[id])) applyOptimisticPlanningTask(change.before);
      }
      notifyPlanningRefresh(scheduleNetworkRefresh: false);
      DatabaseService._log('PLAN_BULK_STAGE_FAILED: ${e.runtimeType}');
      return false;
    }
    unawaited(offlineSync.refreshPendingCount());
    _requestPlanMutationDrain();
    if (!requireServerAck) return true;
    // Viktor's dependent operation must not mistake local acceptance for
    // confirmation of all preceding moves. Await the active pass and at most
    // one requested successor, then consult the durable queue.
    try {
      for (var pass = 0; pass < 2; pass++) {
        final completion = _planMutationDrainCompletion;
        if (completion == null) break;
        await completion.future.timeout(const Duration(seconds: 45));
      }
      if (!sameOwner()) return false;
      final remaining = await PlanMutationOutbox.load(prefs);
      return sameOwner() && !remaining.any((item) =>
          PlanMutationOutbox.visibleToOwner(item, owner, legacyDraftOwner: _verifiedPlanDraftAlias) &&
          keys.contains(item['businessId']));
    } catch (_) {
      return false;
    }
  }

  /// PocketBase [plans] rows: each id is a **record id** string.
  Future<bool> deletePlanningTasksBulk(Iterable<String> planBackendIds) async {
    if (!_isInitialized || !_hasAuthenticatedUserId) return false;
    if (!_isPlansTableConfigured) {
      DatabaseService._log('TABLE_GUARD: blocked deletePlanningTasksBulk.');
      return false;
    }
    final raw = planBackendIds
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList();
    if (raw.isEmpty) return false;

    final deleteOwner = _userIdForWhere;
    final deleteToken = _pocketBase?.authStore.token;
    bool sameDeleteOwner() => _isCurrentPlanOwner(deleteOwner) && deleteToken == _pocketBase?.authStore.token;
    if (!sameDeleteOwner()) return false;
    // Hide every non-virtual row immediately, but do not modify its cache or
    // remove a pending create until an owner-scoped delete intent is staged.
    _beginOptimisticPlanBulkDeletion(raw);
    final remaining = raw.toSet();
    var queued = false;
    for (final id in raw) {
      if (!sameDeleteOwner()) return false;
      final virt = _parseVirtualPlanRowId(id);
      if (virt != null) {
        final ok = await _patchRecurringTemplateExceptionDates(
          parentPlanPocketId: virt.parentPocketId,
          instanceDateKey: virt.instanceDateKey,
          addException: true,
          suppressAppSnack: true,
          deferPlanningNotify: true,
        );
        if (!sameDeleteOwner()) return false;
        if (!ok) {
          _rollbackOptimisticPlanBulkDeletion(remaining);
          if (queued) _requestPlanMutationDrain();
          return false;
        }
      } else {
        final receipt = await _enqueuePlanDeleteMutation(
          originalInput: id,
          businessId: _outboxBusinessPlanId(id),
          pocketBaseId: _tryResolvePlanPbIdFromCacheOnly(id),
        );
        if (!sameDeleteOwner()) return false;
        if (receipt == null) {
          _rollbackOptimisticPlanBulkDeletion(remaining);
          if (queued) _requestPlanMutationDrain();
          return false;
        }
        queued = true;
      }
      remaining.remove(id);
    }
    notifyPlanningRefresh(scheduleNetworkRefresh: false);
    _notifyTimelineAfterRecordCacheMutation();
    if (queued) _requestPlanMutationDrain();
    AppSnack.deleted(); // local acceptance, not confirmation of server DELETE
    return true;
  }

  /// Bulk `is_done` — Noco: integer wrapper PK string; PocketBase: record id string.
  Future<bool> markPlanningTasksCompletedBulk(
    Iterable<String> planBackendIds, {
    required bool completed,
  }) async {
    if (!_isInitialized || !_hasAuthenticatedUserId) return false;
    if (!_isPlansTableConfigured) return false;
    final raw = planBackendIds
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toSet()
        .toList();
    if (raw.isEmpty) return false;

    final owner = _userIdForWhere;
    final token = _pocketBase?.authStore.token;
    bool sameOwner() => _isCurrentPlanOwner(owner) && token == _pocketBase?.authStore.token;
    if (!sameOwner()) return false;
    var allOk = true;
    final changes = <({PlanningTask before, PlanningTask after, Map<String, dynamic> fields})>[];
    final virtual = <String>[];
    for (final id in raw) {
      if (id.startsWith('virt-')) {
        virtual.add(id);
        continue;
      }
      final task = _findCachedPlanningTaskForEdit(id);
      if (task == null || _isOptimisticPlanDeleted(task)) return false;
      changes.add((before: task, after: task.copyWith(
        isDone: completed, isSynced: false, updatedAt: DateTime.now(),
      ), fields: {'is_done': completed}));
    }
    if (changes.isNotEmpty && !await _stagePlanScalarBatch(changes)) return false;
    for (final id in virtual) {
      if (!sameOwner()) return false;
      final accepted = await updatePlanningTask(id, isDone: completed, suppressAppSnack: true);
      if (!sameOwner()) return false;
      if (!accepted) allOk = false;
    }
    if (allOk) {
      AppSnack.updated();
    } else {
      AppSnack.failed();
    }
    return allOk;
  }

  /// Deletes one plan row via [deletePlanningTasksBulk].
  Future<void> deletePlanningTask(String planRowId) async {
    if (!_isInitialized || !_hasAuthenticatedUserId) return;
    if (!_isPlansTableConfigured) {
      DatabaseService._log(
        'TABLE_GUARD: blocked deletePlanningTask because plans table id equals records table id.',
      );
      return;
    }
    final id = planRowId.trim();
    if (id.isEmpty) return;
    unawaited(deletePlanningTasksBulk([id]));
  }

  /// Undated child rows for a backlog parent ([PlanningTask.parentPlanPocketId]).
  List<PlanningTask> backlogChildPlansForParent(String parentPocketPlanId) {
    final want = parentPocketPlanId.trim();
    if (want.isEmpty) return const [];
    final out = <PlanningTask>[];
    for (final t in _allPlansUserCache) {
      if (t.startTime != null) continue;
      if ((t.parentPlanPocketId ?? '').trim() != want) continue;
      out.add(t);
    }
    for (final m in _planningOptimisticByDateKey.values) {
      for (final t in m.values) {
        if (t.startTime != null) continue;
        if ((t.parentPlanPocketId ?? '').trim() != want) continue;
        if (!out.any((x) => x.planRowIdForBackend == t.planRowIdForBackend)) {
          out.add(t);
        }
      }
    }
    out.sort((a, b) {
      final o = a.order.compareTo(b.order);
      if (o != 0) return o;
      return a.title.compareTo(b.title);
    });
    return out;
  }

  /// Creates a child backlog plan linked via [parent_plan_id] → parent pocket id.
  Future<bool> addBacklogChildPlan({
    required String parentPocketPlanId,
    required String title,
    required int categoryId,
  }) async {
    final parent = parentPocketPlanId.trim();
    final titleTrimmed = title.trim();
    if (parent.isEmpty || titleTrimmed.isEmpty) return false;
    final ord = await nextBacklogPlanningOrder();
    return addPlanningTask(
      PlanningTask(
        id: 0,
        title: titleTrimmed,
        categoryId: categoryId,
        dateKey: '',
        order: ord,
        startTime: null,
        endDateTime: null,
        parentPlanPocketId: parent,
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Plans realtime (web + mobile multi-device sync)
  // ---------------------------------------------------------------------------

  String? _pocketBaseOwnerFilterClauseForPlans() {
    return _pocketBaseOwnerFilterClauseForRecords();
  }

  Future<void> _cancelPlansRealtimeSubscription() async {
    _plansRealtimeCatchUpTimer?.cancel();
    _plansRealtimeCatchUpTimer = null;
    final unsub = _plansRealtimeUnsubscribe;
    _plansRealtimeUnsubscribe = null;
    if (unsub != null) {
      try {
        await unsub();
      } catch (_) {}
    }
    try {
      await _pb.collection(PbCollections.plans).unsubscribe();
    } catch (_) {}
  }

  Future<void> _startPlansRealtimeSubscriptionBody() async {
    final owner = _userIdForWhere;
    final generation = _recordsSessionGeneration;
    bool sameSession() => owner != null &&
        owner.isNotEmpty &&
        _userIdForWhere == owner &&
        _recordsSessionGeneration == generation;
    await _cancelPlansRealtimeSubscription();
    if (!sameSession()) return;
    if (isPbRealtimeUnavailable) {
      _logPlansRealtimeSubscribeQuiet('realtime_endpoint_unavailable');
      return;
    }
    planStreamLifecycleLog('realtimeSubscribe status=start collection=plans');
    try {
      await ensurePocketBaseReady();
      if (!sameSession()) return;
      if (_pbHttpBackoffActive) {
        _schedulePlansRealtimeReconnectAfterFailure();
        return;
      }
      final filter = _pocketBaseOwnerFilterClauseForPlans();
      if (filter == null || filter.isEmpty) return;
      void onEvent(RecordSubscriptionEvent event) {
        if (sameSession() && _pb.authStore.isValid) {
          _onPbPlansSubscriptionEvent(event);
        }
      }
      Future<void> Function() unsub;
      try {
        unsub = await _pb
            .collection(PbCollections.plans)
            .subscribe(
              '*',
              onEvent,
              filter: filter,
              expand: kPbPlanTagsExpand,
            );
      } catch (_) {
        if (!sameSession()) return;
        unsub = await _pb
            .collection(PbCollections.plans)
            .subscribe('*', onEvent, filter: filter);
      }
      if (!sameSession() || isPbRealtimeUnavailable) {
        await unsub();
        return;
      }
      _plansRealtimeUnsubscribe = unsub;
      _plansRealtimeFailureStreak = 0;
      _plansRealtimeReconnectTimer?.cancel();
      _plansRealtimeReconnectTimer = null;
      planStreamLifecycleLog(
        'realtimeSubscribe status=success collection=plans',
      );
      // A late or retried Plans registration needs its own authoritative
      // catch-up, even if the Records bridge never disconnected.
      if (_isInitialized && (currentProfileId?.isNotEmpty ?? false)) {
        final profile = currentProfileId;
        bool stillCurrent() => sameSession() &&
            _isInitialized && currentProfileId == profile &&
            _pb.authStore.isValid &&
            identical(_plansRealtimeUnsubscribe, unsub);
        unawaited(_catchUpPlansAfterSubscription(stillCurrent));
      }
    } catch (e) {
      if (!sameSession()) return;
      _logPlansRealtimeSubscribeQuiet(e);
      _handleRealtimeSubscribeFailure(e, source: 'plans');
      _schedulePlansRealtimeReconnectAfterFailure();
    }
  }

  Future<void> _catchUpPlansAfterSubscription(
    bool Function() stillCurrent,
  ) async {
    if (!stillCurrent()) return;
    // Never overwrite unknown local Web plan mutations while restoring them.
    if (kIsWeb && WebRecordJournal.planStartupRecoveryPending) return;
    final earlierRead = _plansCatalogFetchOwner == currentProfileId
        ? _plansCatalogFetchInFlight
        : null;
    try {
      await lifeOsReadPlansAfterSubscription(
        earlierRead: earlierRead,
        stillCurrent: stillCurrent,
        read: () async {
          if (_pbHttpBackoffActive) throw StateError('plans_read_backoff');
          final previousSequence = _plansLastAppliedFetchSequence;
          await _ensureAllPlansUserCacheFresh(force: true);
          if (!stillCurrent()) return;
          // The existing fetch preserves the cache on errors. Require an
          // authoritative success, not merely a completed Future.
          if (_plansLastAppliedFetchSequence == previousSequence) {
            throw StateError('plans_catch_up_not_confirmed');
          }
          notifyPlanningRefresh(scheduleNetworkRefresh: false, immediateLocal: true);
          persistPlansWarmSnapshotsToDisk();
          await _loadPlanningTasksForToday();
        },
      );
    } catch (_) {
      if (!stillCurrent()) return;
      _plansRealtimeCatchUpTimer?.cancel();
      _plansRealtimeCatchUpTimer = Timer(
        lifeOsPlansReconnectDelay(
          const Duration(seconds: 5), _pbReadBackoffUntil, DateTime.now(),
        ),
        () {
          _plansRealtimeCatchUpTimer = null;
          if (stillCurrent()) {
            unawaited(_catchUpPlansAfterSubscription(stillCurrent));
          }
        },
      );
    }
  }

  void _logPlansRealtimeSubscribeQuiet(Object e) {
    final now = DateTime.now();
    if (_lastPlansRealtimeSubscribeErrorLogAt != null &&
        now.difference(_lastPlansRealtimeSubscribeErrorLogAt!) <
            const Duration(seconds: 5)) {
      return;
    }
    _lastPlansRealtimeSubscribeErrorLogAt = now;
    if (kDebugMode) {
      debugPrint(
        'plans realtime subscribe failed (next backoff '
        '${_plansRealtimeDelayForCurrentFailureStreak().inSeconds}s): $e',
      );
    }
  }

  Duration _plansRealtimeDelayForCurrentFailureStreak() {
    final idx = _plansRealtimeFailureStreak.clamp(
      0,
      DatabaseService._kRealtimeBackoffSeconds.length - 1,
    );
    return Duration(seconds: DatabaseService._kRealtimeBackoffSeconds[idx]);
  }

  void _schedulePlansRealtimeReconnectAfterFailure() {
    if (!_hasAuthenticatedUserId) return;
    if (isPbRealtimeUnavailable) return;
    _plansRealtimeReconnectTimer?.cancel();
    final owner = _userIdForWhere;
    final generation = _recordsSessionGeneration;
    final delay = lifeOsPlansReconnectDelay(
      _plansRealtimeDelayForCurrentFailureStreak(),
      _pbReadBackoffUntil,
      DateTime.now(),
    );
    if (_plansRealtimeFailureStreak <
        DatabaseService._kRealtimeBackoffSeconds.length) {
      _plansRealtimeFailureStreak++;
    }
    _plansRealtimeReconnectTimer = Timer(delay, () {
      _plansRealtimeReconnectTimer = null;
      if (_recordsSessionGeneration != generation || _userIdForWhere != owner) return;
      unawaited(
        _startPlansRealtimeSubscription().catchError((Object e, StackTrace _) {
          _handleRealtimeSubscribeFailure(e, source: 'plans-reconnect');
        }),
      );
    });
  }

  Future<void> _startPlansRealtimeSubscription() async {
    final existing = _plansRealtimeSubscribeFuture;
    if (existing != null) return existing;
    final f = _startPlansRealtimeSubscriptionBody();
    _plansRealtimeSubscribeFuture = f;
    try {
      await f;
    } finally {
      _plansRealtimeSubscribeFuture = null;
    }
  }

  /// Re-subscribe to `plans` realtime after auth when init ran without a session.
  Future<void> ensurePlansRealtimeBridge() async {
    if (isPbRealtimeUnavailable) return;
    _plansRealtimeReconnectTimer?.cancel();
    _plansRealtimeReconnectTimer = null;
    _plansRealtimeFailureStreak = 0;
    unawaited(
      _startPlansRealtimeSubscription().catchError((Object e, StackTrace _) {
        _handleRealtimeSubscribeFailure(e, source: 'plans-bridge');
      }),
    );
  }
}
