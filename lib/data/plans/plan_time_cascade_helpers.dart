part of '../database_service.dart';

/// Default plan block minutes when no tag duration applies.
const int kDefaultPlanDurationMinutes = 30;

/// Keep in sync with [PlanningSheetTimelinePrefs.timelineSnapMinutes].
const int kPlanScheduleSnapMinutes = 5;

enum PlanAutoPlacementMode { nearestFreeSlot, afterLastPlan }

const String _keyPlanAutoPlacementMode = 'plan_auto_placement_mode';
const String _keyPlanAutoPlacementRecoveryV3 =
    'plan_auto_placement_no_squeeze_v3_recovered';
const String _keyPlanAutoPlacementExplicitChoice =
    'plan_auto_placement_explicit_choice_v1';
PlanAutoPlacementMode _planAutoPlacementMode =
    PlanAutoPlacementMode.nearestFreeSlot;

const int kPlanDayOverloadTotalMinutes = 12 * 60;

const int kPlanCategoryOverloadMinutes = 8 * 60;

int? planningWallEstimateSeconds(PlanningTask task) {
  final a = task.startTime;
  final b = task.endDateTime;
  if (a == null || b == null) return null;
  final sec = b.difference(a).inSeconds;
  if (sec <= 0) return null;
  return sec;
}

extension PlanTimeCascadeExtension on DatabaseService {
  /// The Brain's profile-wall conversion used by Viktor atomic commits.
  /// Never infer UTC with the device timezone in AI adapters.
  DateTime viktorProfileWallToUtc(DateTime wall) =>
      _profileUtcFromWall(wall);

  /// Refresh canonical planning cache after a server transaction, then
  /// notify existing Time View/Calendar subscribers on all platforms.
  Future<void> viktorRefreshPlansAfterCommit() async {
    await _fetchAllPlanningTasksForCurrentUser();
    notifyPlanningRefresh(scheduleNetworkRefresh: false);
  }

  // Dated direct-create placement uses the same workday rollover contract.
  Future<void> addPlan({
    required String title,
    required int categoryId,
    required String dateKey,
  }) async {
    if (!_isInitialized || !_hasAuthenticatedUserId) return;
    if (!_isPlansTableConfigured) {
      DatabaseService._log(
        'TABLE_GUARD: blocked addPlan because plans table id equals records table id.',
      );
      return;
    }
    unawaited(() async {
      try {
        final d = dateKey.trim();
        if (d.length >= 10) {
          final y = int.tryParse(d.substring(0, 4));
          final m = int.tryParse(d.substring(5, 7));
          final day = int.tryParse(d.substring(8, 10));
          if (y != null && m != null && day != null) {
            final wallDay = DateTime(y, m, day);
            final existingDay = planningDayTasksSnapshot(wallDay);
            final schedule = resolveAutoPlanScheduleWithRollover(
              wallDay: wallDay,
              categoryId: categoryId,
              tags: const [],
              existingDayPlans: existingDay,
              timelineDayStartHour: 0,
            );
            if (schedule == null) {
              AppSnack.warning(t(currentLocale.value, 'plan_auto_schedule_no_work_slot'));
              return;
            }
            final scheduledWall = profileDisplayWallsFromAutoSchedule(schedule).startWall;
            final scheduledKey =
                '${scheduledWall.year}-${_two(scheduledWall.month)}-${_two(scheduledWall.day)}';
            await addPlanningTask(
              planningTaskWithAutoSchedule(
                PlanningTask(
                  id: 0,
                  title: title,
                  categoryId: categoryId,
                  dateKey: scheduledKey,
                  initialDateKey: dateKey,
                  isPostponed: scheduledKey.compareTo(dateKey) > 0,
                  order: 0,
                ),
                schedule,
              ),
            );
          }
        }
      } catch (_) {}
    }());
  }

  PlanAutoPlacementMode get planAutoPlacementMode => _planAutoPlacementMode;

  Future<void> loadPlanAutoPlacementMode() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_keyPlanAutoPlacementMode);
    final recovered = prefs.getBool(_keyPlanAutoPlacementRecoveryV3) ?? false;

    // Recovery from the September placement regressions. The canonical automatic
    // behavior is: use the earliest already-free fitting gap; when none exists,
    // append after the final plan. Force that once even if a broken build persisted
    // afterLastPlan as the current preference. A later explicit user choice still
    // works normally after this one-time recovery.
    if (!recovered) {
      _planAutoPlacementMode = PlanAutoPlacementMode.nearestFreeSlot;
      await prefs.setString(
        _keyPlanAutoPlacementMode,
        PlanAutoPlacementMode.nearestFreeSlot.name,
      );
      await prefs.setBool(_keyPlanAutoPlacementRecoveryV3, true);
      return;
    }

    _planAutoPlacementMode = PlanAutoPlacementMode.values.firstWhere(
      (mode) => mode.name == raw,
      orElse: () => PlanAutoPlacementMode.nearestFreeSlot,
    );
  }

  Future<void> setPlanAutoPlacementMode(PlanAutoPlacementMode mode) async {
    _planAutoPlacementMode = mode;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyPlanAutoPlacementMode, mode.name);
    await prefs.setBool(_keyPlanAutoPlacementExplicitChoice, true);
  }

  int? sanitizeTagDefaultPlanDurationMinutes(dynamic raw) {
    if (raw == null) return null;
    if (raw is int) {
      if (raw < 1) return null;
      return raw.clamp(1, 24 * 60);
    }
    if (raw is double) {
      if (!raw.isFinite || raw < 1) return null;
      return raw.round().clamp(1, 24 * 60);
    }
    if (raw is num) {
      final n = raw.round();
      if (n < 1) return null;
      return n.clamp(1, 24 * 60);
    }
    final n = int.tryParse(raw.toString().trim());
    if (n == null || n < 1) return null;
    return n.clamp(1, 24 * 60);
  }

  /// First tag in [tags] list order with a configured duration wins.
  int? resolveExplicitPlanDurationMinutesFromTags(List<Tag> tags) {
    for (final tag in tags) {
      final d = tagDefaultPlanDurationMinutesOrNull(tag);
      if (d != null) return d;
    }
    return null;
  }

  int? tagDefaultPlanDurationMinutesOrNull(Tag tag) {
    final own = sanitizeTagDefaultPlanDurationMinutes(
      tag.defaultPlanDurationMinutes,
    );
    if (own != null) return own;
    final pid = tag.pbRecordId?.trim() ?? '';
    if (pid.isNotEmpty) {
      for (final t in _userTagsCatalogCache) {
        if (t.pbRecordId == pid) {
          return sanitizeTagDefaultPlanDurationMinutes(
            t.defaultPlanDurationMinutes,
          );
        }
      }
    }
    if (tag.tagId != 0) {
      for (final t in _userTagsCatalogCache) {
        if (t.tagId == tag.tagId && TagCatalogScope.plan.matchesTag(t)) {
          return sanitizeTagDefaultPlanDurationMinutes(
            t.defaultPlanDurationMinutes,
          );
        }
      }
    }
    return null;
  }

  int resolvePlanDurationMinutesFromTags(List<Tag> tags) {
    return resolveExplicitPlanDurationMinutesFromTags(tags) ??
        kDefaultPlanDurationMinutes;
  }

  DateTime _snapPlanWallDateTime(DateTime wall) {
    final snap = kPlanScheduleSnapMinutes;
    final totalMin = wall.hour * 60 + wall.minute;
    final snapped = ((totalMin / snap).round() * snap).clamp(0, 24 * 60 - 1);
    return DateTime(
      wall.year,
      wall.month,
      wall.day,
      snapped ~/ 60,
      snapped % 60,
    );
  }

  DateTime _ceilPlanWallDateTime(DateTime wall) {
    final dayStart = DateTime(wall.year, wall.month, wall.day);
    final elapsed = wall.difference(dayStart);
    var wholeMinutes = elapsed.inMinutes;
    if (elapsed > Duration(minutes: wholeMinutes)) wholeMinutes++;
    final snap = kPlanScheduleSnapMinutes;
    final snapped = ((wholeMinutes + snap - 1) ~/ snap) * snap;
    return dayStart.add(Duration(minutes: snapped));
  }

  DateTime _firstAvailablePlanWallStart({
    required DateTime earliestStartWall,
    required int durationMin,
    required List<PlanningTask> existingDayPlans,
  }) {
    final intervals = <({DateTime start, DateTime end})>[];
    for (final plan in existingDayPlans) {
      final start = plan.startTime;
      final end = _resolvedPlanWallEnd(plan);
      if (start == null || end == null || !end.isAfter(start)) continue;
      intervals.add((start: start, end: end));
    }
    intervals.sort((a, b) => a.start.compareTo(b.start));

    var candidate = _ceilPlanWallDateTime(earliestStartWall);
    for (final interval in intervals) {
      if (!interval.end.isAfter(candidate)) continue;
      final candidateEnd = candidate.add(Duration(minutes: durationMin));
      if (!interval.start.isBefore(candidateEnd)) return candidate;
      if (interval.start.isBefore(candidateEnd) &&
          interval.end.isAfter(candidate)) {
        candidate = _ceilPlanWallDateTime(interval.end);
      }
    }
    return candidate;
  }

  DateTime? _resolvedPlanWallEnd(PlanningTask task) {
    final st = task.startTime;
    if (st == null) return null;
    final en = task.endDateTime;
    if (en != null && !en.isBefore(st)) return en;
    return st.add(
      Duration(minutes: resolvePlanDurationMinutesFromTags(task.tags)),
    );
  }

  DateTime _afterLastPlanWallStart({
    required DateTime wallDay,
    required int timelineDayStartHour,
    required List<PlanningTask> existingDayPlans,
  }) {
    DateTime? latestEnd;
    for (final p in existingDayPlans) {
      if (p.startTime == null) continue;
      final end = _resolvedPlanWallEnd(p);
      if (end == null) continue;
      if (latestEnd == null || end.isAfter(latestEnd)) latestEnd = end;
    }
    return latestEnd != null
        ? _ceilPlanWallDateTime(latestEnd)
        : _snapPlanWallDateTime(
            PlanTimeVisibleWindow.windowStartWall(
              wallDay,
              timelineDayStartHour,
            ),
          );
  }

  /// Nudge [startWall] forward when it overlaps an existing scheduled task.
  DateTime _avoidPlanWallScheduleCollisions({
    required DateTime startWall,
    required int durationMin,
    required List<PlanningTask> existingDayPlans,
  }) {
    var start = _snapPlanWallDateTime(startWall);
    for (var pass = 0; pass < existingDayPlans.length + 2; pass++) {
      final end = start.add(Duration(minutes: durationMin));
      DateTime? bumpTo;
      for (final p in existingDayPlans) {
        final pStart = p.startTime;
        if (pStart == null) continue;
        final pEnd = _resolvedPlanWallEnd(p);
        if (pEnd == null) continue;
        if (start.isBefore(pEnd) && pStart.isBefore(end)) {
          if (bumpTo == null || pEnd.isAfter(bumpTo)) bumpTo = pEnd;
        }
      }
      if (bumpTo == null) return start;
      start = _ceilPlanWallDateTime(bumpTo);
    }
    return start;
  }

  /// Pure sequential Time View cascade (wall times, duration preserved).
  List<PlanningTask> normalizeSequentialPlanTimesForDay(
    List<PlanningTask> tasks,
  ) {
    return plan_time_seq.cascadeScheduledPlansForTimeViewDay(
      tasks,
      resolveDurationMinutes: resolvePlanDurationMinutesFromTags,
    );
  }

  /// Explicit-order target drop cascade (no start-time sort).
  plan_time_seq.TimeViewTargetInsertionResult applyTimeViewTargetInsertion(
    List<PlanningTask> scheduled,
    plan_time_seq.TimeViewInsertionIntent intent,
  ) {
    return plan_time_seq.applyTimeViewTargetInsertion(
      scheduled: scheduled,
      intent: intent,
      resolveDurationMinutes: resolvePlanDurationMinutesFromTags,
    );
  }

  /// Optimistic + background PATCH for any overlap on a day's scheduled plans.
  bool applySequentialTimeViewCascadeIfNeeded({
    required DateTime wallDay,
    List<PlanningTask>? scheduledSubset,
  }) {
    final dayKey =
        '${wallDay.year}-${_two(wallDay.month)}-${_two(wallDay.day)}';
    final dayTasks =
        scheduledSubset ??
        planningDayTasksSnapshot(
          wallDay,
        ).where((t) => t.startTime != null).toList();
    if (dayTasks.isEmpty) return false;
    final cascaded = normalizeSequentialPlanTimesForDay(dayTasks);
    final patches = plan_time_seq.diffSequentialCascadePatches(
      dayTasks,
      cascaded,
    );
    if (patches.isEmpty) return false;
    final appliedPatches = <plan_time_seq.PlanTimeSequentialCascadePatch>[];
    for (final p in patches) {
      final overlay =
          _planningOptimisticByDateKey[dayKey]?[p.task.planRowIdForBackend];
      final cached = _findCachedPlanningTaskForEdit(
        p.task.planRowIdForBackend,
        planBusinessId: p.task.planRowId,
      );
      final baseline = overlay ?? cached ?? p.task;
      if (_wallScheduleMatches(baseline, p.task)) continue;
      if (baseline.startTime != p.beforeStart || baseline.endDateTime != p.beforeEnd) return false;
      appliedPatches.add(p);
    }
    if (appliedPatches.isEmpty) return false;
    if (appliedPatches.every((p) => !_isJitVirtualPlanningTask(p.task))) {
      unawaited(persistMaterializedTimeViewCascade(appliedPatches.map((p) => p.task).toList()));
      return true;
    }
    for (final p in appliedPatches) { applyOptimisticPlanningTask(p.task); }
    notifyPlanningRefresh(scheduleNetworkRefresh: false);
    for (final p in appliedPatches) {
      if (!_isJitVirtualPlanningTask(p.task)) {
        unawaited(_persistSequentialCascadePatch(p));
      }
    }
    _scrubJitVirtualRowsFromUserCache();
    return true;
  }

  Future<void> _persistSequentialCascadePatch(
    plan_time_seq.PlanTimeSequentialCascadePatch patch,
  ) async {
    await updatePlanningTask(
      patch.task.planRowIdForBackend,
      planBusinessId: patch.task.planRowId,
      startTimeDisplay: patch.afterStart,
      endDateTimeDisplay: patch.afterEnd,
      clearEnd: false,
      suppressAppSnack: true,
      recurrenceInstanceDateKey: patch.task.recurrenceInstanceDateKey,
    );
  }

  bool _planBelongsToWallDay(PlanningTask plan, DateTime wallDay) {
    final targetKey =
        '${wallDay.year}-${_two(wallDay.month)}-${_two(wallDay.day)}';
    final key = plan.dateKey.trim();
    if (key.length >= 10) return key.substring(0, 10) == targetKey;
    final start = plan.startTime;
    if (start == null) return false;
    return start.year == wallDay.year &&
        start.month == wallDay.month &&
        start.day == wallDay.day;
  }

  /// Find a full-duration slot inside the working window, rolling to the
  /// next wall day instead of saving an invisible beyond-hours task.
  /// Explicitly entered times remain under the existing collision contract.
  /// The category's inherited default start is the workday anchor; its
  /// 8-hour limit is the existing category overload threshold. The visible
  /// Time View end may narrow the window, never extend that limit.
  /// This only reads existing Brain cache and optimistic overlays (no I/O).
  ({
    DateTime startWall,
    DateTime endWall,
    DateTime? startUtcInstant,
    DateTime? endUtcInstant,
  })? resolveAutoPlanScheduleWithRollover({
    required DateTime wallDay,
    required int categoryId,
    required List<Tag> tags,
    required List<PlanningTask> existingDayPlans,
    DateTime? explicitStartWall,
    DateTime? explicitEndWall,
    bool hasExplicitTimeRange = false,
    int timelineDayStartHour = 0,
    int timelineDayEndHour = PlanTimeVisibleWindow.defaultEndExtended,
    int? explicitDurationMinutes,
    // Only natural-language plan creation supplies a category source clock.
    // Grid gestures and edit controls already use the profile display clock.
    String? explicitInputTimezoneIana,
    bool exactExplicitInput = false,
    DateTime? currentWall,
  }) {
    if (exactExplicitInput && explicitStartWall != null) {
      return resolveExactTextPlanSchedule(
        start: explicitStartWall, end: explicitEndWall,
        timezoneIana: explicitInputTimezoneIana,
        tags: tags, existingDayPlans: existingDayPlans,
        explicitDurationMinutes: explicitDurationMinutes,
        selectedWallDay: wallDay,
      );
    }
    if (explicitStartWall != null || hasExplicitTimeRange) {
      final sourceZone = sanitizeDefaultPlanTimezone(explicitInputTimezoneIana);
      if (sourceZone != null && explicitStartWall != null) {
        final sourceStartUtc = wall_clock.wallClockToUtcForIanaId(
          explicitStartWall, sourceZone,
        );
        final sourceEndUtc = explicitEndWall == null
            ? null
            : wall_clock.wallClockToUtcForIanaId(explicitEndWall, sourceZone);
        final projectedStart = _profileWallFromUtc(sourceStartUtc);
        final projectedEnd = sourceEndUtc == null
            ? null : _profileWallFromUtc(sourceEndUtc);
        final targetDay = DateTime(
          projectedStart.year, projectedStart.month, projectedStart.day,
        );
        // A category-local date may be a different profile date. Check that
        // actual destination day, using only existing in-memory snapshots.
        final targetPlans = <String, PlanningTask>{
          if (_dateKeyFromDate(targetDay) != _dateKeyFromDate(wallDay))
            for (final t in planningDayTasksSnapshot(targetDay))
              t.planRowIdForBackend: t,
          for (final t in existingDayPlans) t.planRowIdForBackend: t,
        };
        final schedule = resolveAutoPlanSchedule(
          wallDay: targetDay,
          categoryId: categoryId,
          tags: tags,
          existingDayPlans: targetPlans.values.toList(growable: false),
          explicitStartWall: projectedStart,
          explicitEndWall: projectedEnd,
          hasExplicitTimeRange: hasExplicitTimeRange,
          timelineDayStartHour: timelineDayStartHour,
          explicitDurationMinutes: explicitDurationMinutes,
        );
        final unchanged = schedule.startWall == projectedStart;
        final startUtc = unchanged
            ? sourceStartUtc : _profileUtcFromWall(schedule.startWall).toUtc();
        final endUtc = unchanged && schedule.endWall == projectedEnd &&
                sourceEndUtc != null
            ? sourceEndUtc
            : unchanged && sourceEndUtc == null
                ? startUtc.add(schedule.endWall.difference(schedule.startWall))
                : _profileUtcFromWall(schedule.endWall).toUtc();
        return (
          startWall: _profileWallFromUtc(startUtc),
          endWall: _profileWallFromUtc(endUtc),
          startUtcInstant: startUtc,
          endUtcInstant: endUtc,
        );
      }
      return resolveAutoPlanSchedule(
        wallDay: wallDay,
        categoryId: categoryId,
        tags: tags,
        existingDayPlans: existingDayPlans,
        explicitStartWall: explicitStartWall,
        explicitEndWall: explicitEndWall,
        hasExplicitTimeRange: hasExplicitTimeRange,
        timelineDayStartHour: timelineDayStartHour,
        explicitDurationMinutes: explicitDurationMinutes,
      );
    }

    final duration = explicitDurationMinutes != null && explicitDurationMinutes > 0
        ? explicitDurationMinutes.clamp(1, 24 * 60)
        : resolvePlanDurationMinutesFromTags(tags);
    final categorySchedule = effectiveDefaultPlanScheduleForCategory(categoryId);
    final categoryStart = categoryDefaultStartProfileWallForDay(categoryId, wallDay);
    // Search and compare in PROFILE wall time; 09:00 New York is 17:00
    // Moscow in winter and 16:00 in summer, never 09:00 Moscow.
    final categoryStartMinutes = categoryStart == null
        ? null
        : categoryStart.hour * 60 + categoryStart.minute;
    final fixedCategoryClock = categoryStartMinutes != null &&
        categorySchedule?.timezoneIana != null;
    final startMinutes = fixedCategoryClock
        ? categoryStartMinutes!
        : max(
            timelineDayStartHour * 60,
            categoryStartMinutes ?? timelineDayStartHour * 60,
          );
    // A fixed-zone 8-hour workday may cross midnight in the profile zone.
    // Do not truncate it at profile midnight or the visual grid's end.
    final endMinutes = fixedCategoryClock
        ? categoryStartMinutes! + kPlanCategoryOverloadMinutes
        : min(
            min(timelineDayEndHour * 60, 24 * 60),
            categoryStartMinutes != null
                ? categoryStartMinutes + kPlanCategoryOverloadMinutes
                : 24 * 60,
          );
    // An impossible work window must not silently create an invisible card.
    if (duration > endMinutes - startMinutes) return null;

    final nowWall = currentWall ?? _profileWallFromUtc(DatabaseService.getPlanetaryNow());
    // Bounded, synchronous cache-only search: no network or full-history fetch.
    for (var dayOffset = 0; dayOffset <= 14; dayOffset++) {
      final day = DateTime(wallDay.year, wallDay.month, wallDay.day + dayOffset);
      final dayStart = DateTime(day.year, day.month, day.day,
          startMinutes ~/ 60, startMinutes % 60);
      final dayEnd = DateTime(day.year, day.month, day.day,
          endMinutes ~/ 60, endMinutes % 60);
      final byId = <String, PlanningTask>{};
      if (dayOffset > 0) {
        for (final t in planningDayTasksSnapshot(day)) {
          byId[t.planRowIdForBackend] = t;
        }
      }
      for (final t in existingDayPlans) {
        if (_planBelongsToWallDay(t, day)) {
          byId[t.planRowIdForBackend] = t;
        }
      }
      final dayTasks = byId.values.toList(growable: false);
      final occupiedMinutes = dayTasks.fold<int>(0, (sum, t) {
        final start = t.startTime;
        final end = _resolvedPlanWallEnd(t);
        if (start == null || end == null || !end.isAfter(start)) return sum;
        return sum + end.difference(start).inMinutes;
      });
      if (occupiedMinutes + duration > kPlanDayOverloadTotalMinutes) continue;

      final schedule = resolveAutoPlanSchedule(
        wallDay: day,
        categoryId: categoryId,
        tags: tags,
        existingDayPlans: dayTasks,
        timelineDayStartHour: timelineDayStartHour,
        explicitDurationMinutes: explicitDurationMinutes,
        currentWall: nowWall,
      );
      if (!schedule.startWall.isBefore(dayStart) &&
          !schedule.endWall.isAfter(dayEnd)) {
        return schedule;
      }
    }
    return null;
  }

  /// Exact typed times are commitments, not earliest-free-slot hints.
  /// Compare UTC intervals and never move the user's requested clock silently.
  bool exactPlanIntervalConflicts(
    DateTime startUtc, DateTime endUtc, List<PlanningTask> existing, {
    String? excludedBusinessId,
  }) {
    for (final plan in existing) {
      if (excludedBusinessId != null &&
          (plan.planRowId == excludedBusinessId ||
              plan.planRowIdForBackend == excludedBusinessId)) continue;
      final instants = _planUtcInstants(plan);
      if (instants == null) continue;
      final otherEnd = instants.endUtc ?? instants.startUtc.add(
        Duration(minutes: resolvePlanDurationMinutesFromTags(plan.tags)),
      );
      if (startUtc.isBefore(otherEnd) && instants.startUtc.isBefore(endUtc)) {
        return true;
      }
    }
    return false;
  }

  ({
    DateTime startWall, DateTime endWall,
    DateTime? startUtcInstant, DateTime? endUtcInstant,
  })? resolveExactTextPlanSchedule({
    required DateTime start,
    required DateTime? end,
    required String? timezoneIana,
    required List<Tag> tags,
    required List<PlanningTask> existingDayPlans,
    required DateTime selectedWallDay,
    int? explicitDurationMinutes,
  }) {
    final zone = sanitizeDefaultPlanTimezone(timezoneIana);
    if (timezoneIana != null && zone == null) return null;
    DateTime? convert(DateTime wall) {
      final utc = zone == null
          ? _profileUtcFromWall(wall).toUtc()
          : wall_clock.wallClockToUtcForIanaId(wall, zone);
      final projected = zone == null
          ? _profileWallFromUtc(utc)
          : tz.TZDateTime.from(utc, tz.getLocation(zone));
      // Do not silently normalize a nonexistent DST wall hour.
      if (projected.year != wall.year || projected.month != wall.month ||
          projected.day != wall.day || projected.hour != wall.hour ||
          projected.minute != wall.minute) return null;
      return utc;
    }
    final startUtc = convert(start);
    if (startUtc == null) return null;
    final endUtc = end == null
        ? startUtc.add(Duration(minutes: explicitDurationMinutes != null &&
            explicitDurationMinutes > 0
            ? explicitDurationMinutes.clamp(1, 24 * 60)
            : resolvePlanDurationMinutesFromTags(tags)))
        : convert(end);
    if (endUtc == null || !endUtc.isAfter(startUtc)) return null;
    final sw = _profileWallFromUtc(startUtc);
    final ew = _profileWallFromUtc(endUtc);
    final days = <String, DateTime>{
      _dateKeyFromDate(sw): sw,
      _dateKeyFromDate(ew): ew,
    };
    final relevant = <PlanningTask>[...existingDayPlans];
    for (final day in days.values) {
      if (_dateKeyFromDate(day) != _dateKeyFromDate(selectedWallDay)) {
        relevant.addAll(planningDayTasksSnapshot(day));
      }
    }
    if (exactPlanIntervalConflicts(startUtc, endUtc, relevant)) {
      return null;
    }
    return (startWall: sw, endWall: ew,
        startUtcInstant: startUtc, endUtcInstant: endUtc);
  }

  /// Auto start/end for a new plan on a day. Explicit parsed range always wins.
  /// Today caps automatic placement at the current profile-wall time.
  /// Default automatic placement uses the earliest free slot where the full
  /// plan duration fits; when no fitting gap remains it naturally appends after
  /// the last scheduled plan. `afterLastPlan` remains an explicit user option.
  /// When [startUtcInstant] is non-null, category default used a fixed/profile TZ
  /// for wall→UTC; callers should pass UTC to [PlanningTask] and let coalesce
  /// reproject display walls.
  ({
    DateTime startWall,
    DateTime endWall,
    DateTime? startUtcInstant,
    DateTime? endUtcInstant,
  })
  resolveAutoPlanSchedule({
    required DateTime wallDay,
    required int categoryId,
    required List<Tag> tags,
    required List<PlanningTask> existingDayPlans,
    DateTime? explicitStartWall,
    DateTime? explicitEndWall,
    bool hasExplicitTimeRange = false,
    int timelineDayStartHour = 0,
    int? explicitDurationMinutes,
    DateTime? currentWall,
  }) {
    final relevantDayPlans = existingDayPlans
        .where((plan) => _planBelongsToWallDay(plan, wallDay))
        .toList(growable: false);
    if (hasExplicitTimeRange &&
        explicitStartWall != null &&
        explicitEndWall != null) {
      final requestedDurationMin = max(
        1,
        explicitEndWall.difference(explicitStartWall).inMinutes,
      );
      var overlapsExisting = false;
      for (final plan in relevantDayPlans) {
        final existingStart = plan.startTime;
        final existingEnd = _resolvedPlanWallEnd(plan);
        if (existingStart == null ||
            existingEnd == null ||
            !existingEnd.isAfter(existingStart)) {
          continue;
        }
        if (explicitStartWall.isBefore(existingEnd) &&
            existingStart.isBefore(explicitEndWall)) {
          overlapsExisting = true;
          break;
        }
      }

      final resolvedStart = overlapsExisting
          ? _firstAvailablePlanWallStart(
              earliestStartWall: explicitStartWall,
              durationMin: requestedDurationMin,
              existingDayPlans: relevantDayPlans,
            )
          : explicitStartWall;
      return (
        startWall: resolvedStart,
        endWall: overlapsExisting
            ? resolvedStart.add(Duration(minutes: requestedDurationMin))
            : explicitEndWall,
        startUtcInstant: null,
        endUtcInstant: null,
      );
    }

    final durationMin =
        explicitDurationMinutes != null && explicitDurationMinutes > 0
        ? explicitDurationMinutes.clamp(1, 24 * 60)
        : resolvePlanDurationMinutesFromTags(tags);

    // Today's untimed plans must never fill elapsed time. Compare profile-wall
    // dates, and ceil to the existing five-minute snap rather than rounding back.
    final nowWall = currentWall ?? _profileWallFromUtc(DatabaseService.getPlanetaryNow());
    final todayFloor = _dateKeyFromDate(wallDay) == _dateKeyFromDate(nowWall)
        ? _ceilPlanWallDateTime(nowWall) : null;
    DateTime notBeforeNow(DateTime candidate) =>
        todayFloor != null && candidate.isBefore(todayFloor) ? todayFloor : candidate;

    var usedCategoryDefault = false;
    late final DateTime startWall;
    if (explicitStartWall != null) {
      startWall = explicitStartWall;
    } else if (_planAutoPlacementMode == PlanAutoPlacementMode.afterLastPlan) {
      final afterLast = _afterLastPlanWallStart(
        wallDay: wallDay,
        timelineDayStartHour: timelineDayStartHour,
        existingDayPlans: relevantDayPlans,
      );
      // The after-last preference cannot override a category's 09:00 (or
      // other configured) default start when a new workday is empty.
      final categoryStart = categoryDefaultStartProfileWallForDay(
        categoryId, wallDay,
      );
      if (categoryStart != null) {
        usedCategoryDefault = true;
        startWall = notBeforeNow(afterLast.isBefore(categoryStart) ? categoryStart : afterLast);
      } else {
        startWall = notBeforeNow(afterLast);
      }
    } else {
      final categoryStart = categoryDefaultStartProfileWallForDay(
        categoryId, wallDay,
      );
      if (categoryStart != null) {
        usedCategoryDefault = true;
        startWall = _firstAvailablePlanWallStart(
          earliestStartWall: notBeforeNow(_snapPlanWallDateTime(categoryStart)),
          durationMin: durationMin,
          existingDayPlans: relevantDayPlans,
        );
      } else {
        final windowStart = PlanTimeVisibleWindow.windowStartWall(
          wallDay,
          timelineDayStartHour,
        );
        startWall = _firstAvailablePlanWallStart(
          earliestStartWall: notBeforeNow(windowStart),
          durationMin: durationMin,
          existingDayPlans: relevantDayPlans,
        );
      }
    }

    var resolvedStart = _avoidPlanWallScheduleCollisions(
      startWall: startWall,
      durationMin: durationMin,
      existingDayPlans: relevantDayPlans,
    );

    var endWall =
        explicitEndWall != null &&
            explicitEndWall.isAfter(resolvedStart) &&
            hasExplicitTimeRange
        ? explicitEndWall
        : resolvedStart.add(Duration(minutes: durationMin));

    final dayKey =
        '${wallDay.year}-${_two(wallDay.month)}-${_two(wallDay.day)}';
    const probePlanId = '__auto_schedule_probe__';
    final probe = PlanningTask(
      id: 0,
      title: '',
      categoryId: categoryId,
      isDone: false,
      dateKey: dayKey,
      order: 999999,
      startTime: resolvedStart,
      endDateTime: endWall,
      tags: tags,
      planRowId: probePlanId,
    );
    final cascadedProbe = normalizeSequentialPlanTimesForDay([
      ...relevantDayPlans,
      probe,
    ]).firstWhere((t) => t.planRowId == probePlanId);
    if (explicitStartWall != null || todayFloor == null ||
        cascadedProbe.startTime == null || !cascadedProbe.startTime!.isBefore(todayFloor)) {
      resolvedStart = cascadedProbe.startTime ?? resolvedStart;
      endWall = cascadedProbe.endDateTime ?? endWall;
    }

    if (usedCategoryDefault) {
      // Collision/cascade already ran in profile wall time. Converting that
      // wall time again AS the category timezone double-applies the zone.
      final startUtc = _profileUtcFromWall(resolvedStart).toUtc();
      final endUtc = startUtc.add(Duration(minutes: durationMin));
      return (
        startWall: resolvedStart,
        endWall: endWall,
        startUtcInstant: startUtc,
        endUtcInstant: endUtc,
      );
    }

    return (
      startWall: resolvedStart,
      endWall: endWall,
      startUtcInstant: null,
      endUtcInstant: null,
    );
  }

  ({DateTime startWall, DateTime endWall}) profileDisplayWallsFromAutoSchedule(
    ({
      DateTime startWall,
      DateTime endWall,
      DateTime? startUtcInstant,
      DateTime? endUtcInstant,
    })
    schedule,
  ) {
    if (schedule.startUtcInstant != null) {
      final sw = _profileWallFromUtc(schedule.startUtcInstant!);
      final ew = schedule.endUtcInstant != null
          ? _profileWallFromUtc(schedule.endUtcInstant!)
          : schedule.endWall;
      return (startWall: sw, endWall: ew);
    }
    return (startWall: schedule.startWall, endWall: schedule.endWall);
  }

  PlanningTask planningTaskWithAutoSchedule(
    PlanningTask task,
    ({
      DateTime startWall,
      DateTime endWall,
      DateTime? startUtcInstant,
      DateTime? endUtcInstant,
    })
    schedule,
  ) {
    if (schedule.startUtcInstant != null) {
      return task.copyWith(
        startUtcInstant: schedule.startUtcInstant,
        endUtcInstant: schedule.endUtcInstant,
        startTime: schedule.startWall,
        endDateTime: schedule.endWall,
      );
    }
    return task.copyWith(
      startTime: schedule.startWall,
      endDateTime: schedule.endWall,
    );
  }

  /// Resolves a newly created scheduled task into the first valid free slot.
  /// Existing plans are never moved; the new task keeps its requested duration.
  ({PlanningTask task, bool adjusted}) resolvePlanningCreateCollision({
    required PlanningTask task,
    required DateTime wallDay,
    required List<PlanningTask> existingDayPlans,
  }) {
    final requestedStart = task.startTime;
    if (requestedStart == null) {
      return (task: task, adjusted: false);
    }

    final requestedEnd = task.endDateTime;
    final explicitDurationMinutes =
        requestedEnd != null && requestedEnd.isAfter(requestedStart)
        ? requestedEnd.difference(requestedStart).inMinutes
        : resolvePlanDurationMinutesFromTags(task.tags);
    final schedule = resolveAutoPlanSchedule(
      wallDay: DateTime(wallDay.year, wallDay.month, wallDay.day),
      categoryId: task.categoryId,
      tags: task.tags,
      existingDayPlans: existingDayPlans,
      explicitStartWall: requestedStart,
      explicitEndWall: requestedEnd,
      hasExplicitTimeRange:
          requestedEnd != null && requestedEnd.isAfter(requestedStart),
      explicitDurationMinutes: explicitDurationMinutes,
    );
    final walls = profileDisplayWallsFromAutoSchedule(schedule);
    final dayKey = _dateKeyFromDate(walls.startWall);
    final adjusted = walls.startWall != requestedStart;
    final scheduleChanged = adjusted || walls.endWall != requestedEnd;

    return (
      task: task.copyWith(
        dateKey: dayKey,
        date: DateTime.utc(
          walls.startWall.year, walls.startWall.month, walls.startWall.day,
        ),
        startTime: walls.startWall,
        endDateTime: walls.endWall,
        endDateKey: _dateKeyFromDate(walls.endWall),
        clearEnd: false,
        // A genuine collision changes the instant. Otherwise keep the
        // source-zone UTC instant, including a DST-fold occurrence.
        clearStartUtc: scheduleChanged,
        clearEndUtc: scheduleChanged,
      ),
      adjusted: adjusted,
    );
  }

  /// Non-blocking overload hints after scheduling plans on a day.
  PlanDayOverloadReport evaluatePlanDayScheduleOverload({
    required List<PlanningTask> dayPlans,
    required int timelineStartHour,
    required int timelineEndHour,
  }) {
    var totalMinutes = 0;
    final byCategory = <int, int>{};
    DateTime? latestEnd;

    for (final p in dayPlans) {
      final st = p.startTime;
      if (st == null) continue;
      final end = _resolvedPlanWallEnd(p);
      if (end == null) continue;
      final dur = end.difference(st).inMinutes.clamp(1, 24 * 60);
      totalMinutes += dur;
      byCategory[p.categoryId] = (byCategory[p.categoryId] ?? 0) + dur;
      if (latestEnd == null || end.isAfter(latestEnd)) latestEnd = end;
    }

    var exceedsVisibleDay = false;
    if (latestEnd != null) {
      DateTime? wallDay;
      for (final p in dayPlans) {
        final dk = p.dateKey.trim();
        if (dk.length >= 10) {
          final parts = dk.split('-');
          if (parts.length >= 3) {
            final y = int.tryParse(parts[0]);
            final m = int.tryParse(parts[1]);
            final d = int.tryParse(parts[2]);
            if (y != null && m != null && d != null) {
              wallDay = DateTime(y, m, d);
              break;
            }
          }
        }
      }
      wallDay ??= DateTime(latestEnd.year, latestEnd.month, latestEnd.day);
      final windowStart = PlanTimeVisibleWindow.windowStartWall(
        wallDay,
        timelineStartHour,
      );
      final windowEnd = PlanTimeVisibleWindow.windowEndWall(
        wallDay,
        timelineEndHour,
      );
      exceedsVisibleDay =
          latestEnd.isAfter(windowEnd) || latestEnd.isBefore(windowStart);
    }

    final exceedsDailyTotal = totalMinutes > kPlanDayOverloadTotalMinutes;
    final hasCategoryOverload = byCategory.values.any(
      (m) => m > kPlanCategoryOverloadMinutes,
    );

    return PlanDayOverloadReport(
      exceedsVisibleDay: exceedsVisibleDay,
      exceedsDailyTotal: exceedsDailyTotal,
      hasCategoryOverload: hasCategoryOverload,
    );
  }
}
