import 'dart:io';

import 'package:counter/data/database_service.dart';
import 'package:counter/data/models.dart';
import 'package:counter/data/plan_time_sequential_cascade.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

PlanningTask _plan(String id, DateTime start, DateTime end) => PlanningTask(
  id: 0,
  planRowId: id,
  title: id,
  categoryId: 1,
  isDone: false,
  dateKey: '2026-07-24',
  order: 0,
  startTime: start,
  endDateTime: end,
);

PlanningTask _workPlan(String id, DateTime start, DateTime end) =>
    PlanningTask(
      id: 0,
      planRowId: id,
      title: id,
      categoryId: 1,
      isDone: false,
      dateKey:
          '${start.year}-${start.month.toString().padLeft(2, '0')}-'
          '${start.day.toString().padLeft(2, '0')}',
      order: 0,
      startTime: start,
      endDateTime: end,
    );

void main() {
  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    await DatabaseService.instance.setPlanAutoPlacementMode(
      PlanAutoPlacementMode.nearestFreeSlot,
    );
  });

  test(
    'defaults to nearest fitting free slot when no placement preference exists',
    () async {
      SharedPreferences.setMockInitialValues({});
      await DatabaseService.instance.loadPlanAutoPlacementMode();

      expect(
        DatabaseService.instance.planAutoPlacementMode,
        PlanAutoPlacementMode.nearestFreeSlot,
      );

      final schedule = DatabaseService.instance.resolveAutoPlanSchedule(
        wallDay: DateTime(2026, 7, 24),
        categoryId: 1,
        tags: const [],
        existingDayPlans: [
          _plan('a', DateTime(2026, 7, 24, 9), DateTime(2026, 7, 24, 10)),
          _plan('b', DateTime(2026, 7, 24, 14), DateTime(2026, 7, 24, 15)),
        ],
        timelineDayStartHour: 8,
        currentWall: DateTime(2026, 7, 24, 10, 5),
      );

      expect(schedule.startWall, DateTime(2026, 7, 24, 10, 5));
      expect(schedule.endWall, DateTime(2026, 7, 24, 10, 35));
    },
  );

  test('today ignores earlier free gaps and starts at current time', () {
    final schedule = DatabaseService.instance.resolveAutoPlanSchedule(
      wallDay: DateTime(2026, 7, 24),
      categoryId: 1,
      tags: const [],
      existingDayPlans: [
        _plan('a', DateTime(2026, 7, 24, 9), DateTime(2026, 7, 24, 10)),
        _plan('b', DateTime(2026, 7, 24, 11), DateTime(2026, 7, 24, 12)),
      ],
      timelineDayStartHour: 8,
      currentWall: DateTime(2026, 7, 24, 10, 5),
    );
    expect(schedule.startWall, DateTime(2026, 7, 24, 10, 5));
    expect(schedule.endWall, DateTime(2026, 7, 24, 10, 35));
  });

  test('quick-add today starts after now and consecutive plans retain duration', () {
    final db = DatabaseService.instance;
    final day = DateTime(2026, 12, 24);
    final now = DateTime(2026, 12, 24, 12, 3, 21);
    final morning = _workPlan('morning', DateTime(2026, 12, 24, 7),
        DateTime(2026, 12, 24, 7, 30));
    final future = _workPlan('future', DateTime(2026, 12, 24, 13),
        DateTime(2026, 12, 24, 14));
    final first = db.resolveAutoPlanScheduleWithRollover(
      wallDay: day, categoryId: 1, tags: const [],
      existingDayPlans: [morning, future], timelineDayStartHour: 7,
      currentWall: now,
    )!;
    expect(first.startWall, DateTime(2026, 12, 24, 12, 5));
    expect(first.endWall, DateTime(2026, 12, 24, 12, 35));
    final second = db.resolveAutoPlanScheduleWithRollover(
      wallDay: day, categoryId: 1, tags: const [],
      existingDayPlans: [morning, future,
        _workPlan('first', first.startWall, first.endWall)],
      timelineDayStartHour: 7, currentWall: now,
    )!;
    expect(second.startWall, DateTime(2026, 12, 24, 14));
    expect(second.endWall, DateTime(2026, 12, 24, 14, 30));
    expect(morning.startTime, DateTime(2026, 12, 24, 7));
    expect(future.startTime, DateTime(2026, 12, 24, 13));
  });

  test('today after-last mode cannot append in elapsed time', () async {
    final db = DatabaseService.instance;
    await db.setPlanAutoPlacementMode(PlanAutoPlacementMode.afterLastPlan);
    final schedule = db.resolveAutoPlanScheduleWithRollover(
      wallDay: DateTime(2026, 12, 24), categoryId: 1, tags: const [],
      existingDayPlans: [
        _workPlan('morning', DateTime(2026, 12, 24, 7),
            DateTime(2026, 12, 24, 9)),
      ],
      timelineDayStartHour: 7,
      currentWall: DateTime(2026, 12, 24, 12, 5, 1),
    )!;
    expect(schedule.startWall, DateTime(2026, 12, 24, 12, 10));
    expect(schedule.endWall, DateTime(2026, 12, 24, 12, 40));
  });

  test('explicit past time today remains exact and other days keep old rules', () {
    final db = DatabaseService.instance;
    final now = DateTime(2026, 12, 24, 12, 3);
    final explicit = db.resolveAutoPlanScheduleWithRollover(
      wallDay: DateTime(2026, 12, 24), categoryId: 1, tags: const [],
      existingDayPlans: const [], explicitStartWall: DateTime(2026, 12, 24, 9, 2),
      explicitEndWall: DateTime(2026, 12, 24, 9, 32),
      exactExplicitInput: true, hasExplicitTimeRange: true, currentWall: now,
      timelineDayStartHour: 7,
    )!;
    expect(explicit.startWall, DateTime(2026, 12, 24, 9, 2));
    expect(explicit.endWall, DateTime(2026, 12, 24, 9, 32));
    for (final day in [DateTime(2026, 12, 23), DateTime(2026, 12, 25)]) {
      final result = db.resolveAutoPlanScheduleWithRollover(
        wallDay: day, categoryId: 1, tags: const [],
        existingDayPlans: const [], timelineDayStartHour: 7, currentWall: now,
      )!;
      expect(result.startWall, DateTime(day.year, day.month, day.day, 7));
    }
  });

  test('today with no full fitting slot rolls forward, not into the morning', () {
    final schedule = DatabaseService.instance.resolveAutoPlanScheduleWithRollover(
      wallDay: DateTime(2026, 12, 24), categoryId: 1, tags: const [],
      existingDayPlans: const [], timelineDayStartHour: 7, timelineDayEndHour: 17,
      currentWall: DateTime(2026, 12, 24, 16, 45),
    )!;
    expect(schedule.startWall, DateTime(2026, 12, 25, 7));
    expect(schedule.endWall, DateTime(2026, 12, 25, 7, 30));
  });

  test('profile clock floor is applied by default by production quick add', () {
    final db = DatabaseService.instance;
    final before = db.applyUserOffset(DatabaseService.getPlanetaryNow());
    final day = DateTime(before.year, before.month, before.day);
    final schedule = db.resolveAutoPlanScheduleWithRollover(
      wallDay: day, categoryId: 1, tags: const [],
      existingDayPlans: const [], timelineDayStartHour: 0,
    )!;
    expect(schedule.startWall.isBefore(before), isFalse);
    expect(schedule.startWall.difference(before), lessThanOrEqualTo(const Duration(days: 1)));
  });

  test('skips a gap that is too short', () {
    final schedule = DatabaseService.instance.resolveAutoPlanSchedule(
      wallDay: DateTime(2026, 7, 24),
      categoryId: 1,
      tags: const [],
      existingDayPlans: [
        _plan('early', DateTime(2026, 7, 24, 8), DateTime(2026, 7, 24, 10, 45)),
        _plan('a', DateTime(2026, 7, 24, 11), DateTime(2026, 7, 24, 12)),
      ],
      timelineDayStartHour: 8,
      currentWall: DateTime(2026, 7, 24, 10, 45),
    );
    expect(schedule.startWall, DateTime(2026, 7, 24, 12));
    expect(schedule.endWall, DateTime(2026, 7, 24, 12, 30));
  });

  test('collision bump rounds forward and never back into occupied time', () {
    final schedule = DatabaseService.instance.resolveAutoPlanSchedule(
      wallDay: DateTime(2026, 7, 24),
      categoryId: 1,
      tags: const [],
      existingDayPlans: [
        _plan('a', DateTime(2026, 7, 24, 9), DateTime(2026, 7, 24, 10, 2)),
      ],
      explicitStartWall: DateTime(2026, 7, 24, 10),
      explicitDurationMinutes: 30,
      timelineDayStartHour: 8,
    );

    expect(schedule.startWall, DateTime(2026, 7, 24, 10, 5));
    expect(schedule.endWall, DateTime(2026, 7, 24, 10, 35));
  });

  test(
    'recovers stale placement state once, then respects explicit choice',
    () async {
      SharedPreferences.setMockInitialValues({
        'plan_auto_placement_mode': 'afterLastPlan',
        'plan_auto_placement_explicit_choice_v1': true,
      });

      await DatabaseService.instance.loadPlanAutoPlacementMode();
      expect(
        DatabaseService.instance.planAutoPlacementMode,
        PlanAutoPlacementMode.nearestFreeSlot,
      );

      final prefs = await SharedPreferences.getInstance();
      expect(
        prefs.getString('plan_auto_placement_mode'),
        PlanAutoPlacementMode.nearestFreeSlot.name,
      );
      expect(
        prefs.getBool('plan_auto_placement_no_squeeze_v3_recovered'),
        isTrue,
      );

      await DatabaseService.instance.setPlanAutoPlacementMode(
        PlanAutoPlacementMode.afterLastPlan,
      );
      await DatabaseService.instance.loadPlanAutoPlacementMode();
      expect(
        DatabaseService.instance.planAutoPlacementMode,
        PlanAutoPlacementMode.afterLastPlan,
      );
    },
  );

  test('after-last mode preserves the previous rule', () async {
    await DatabaseService.instance.setPlanAutoPlacementMode(
      PlanAutoPlacementMode.afterLastPlan,
    );
    final schedule = DatabaseService.instance.resolveAutoPlanSchedule(
      wallDay: DateTime(2026, 7, 24),
      categoryId: 1,
      tags: const [],
      existingDayPlans: [
        _plan('a', DateTime(2026, 7, 24, 9), DateTime(2026, 7, 24, 10)),
        _plan('b', DateTime(2026, 7, 24, 14), DateTime(2026, 7, 24, 15)),
      ],
      timelineDayStartHour: 8,
      currentWall: DateTime(2026, 7, 24, 10, 5),
    );
    expect(schedule.startWall, DateTime(2026, 7, 24, 15));
    expect(schedule.endWall, DateTime(2026, 7, 24, 15, 30));
  });

  test('after-last mode still honors explicit user time', () async {
    await DatabaseService.instance.setPlanAutoPlacementMode(
      PlanAutoPlacementMode.afterLastPlan,
    );
    final schedule = DatabaseService.instance.resolveAutoPlanSchedule(
      wallDay: DateTime(2026, 7, 24),
      categoryId: 1,
      tags: const [],
      existingDayPlans: [
        _plan('a', DateTime(2026, 7, 24, 9), DateTime(2026, 7, 24, 10)),
        _plan('b', DateTime(2026, 7, 24, 14), DateTime(2026, 7, 24, 15)),
      ],
      explicitStartWall: DateTime(2026, 7, 24, 10, 15),
      explicitDurationMinutes: 30,
      timelineDayStartHour: 8,
    );
    expect(schedule.startWall, DateTime(2026, 7, 24, 10, 15));
    expect(schedule.endWall, DateTime(2026, 7, 24, 10, 45));
  });

  test('after-last placement wins over a free gap earlier in the day', () async {
    await DatabaseService.instance.setPlanAutoPlacementMode(
      PlanAutoPlacementMode.afterLastPlan,
    );
    final schedule = DatabaseService.instance.resolveAutoPlanSchedule(
      wallDay: DateTime(2026, 7, 24),
      categoryId: 1,
      tags: const [],
      existingDayPlans: [
        _plan('morning', DateTime(2026, 7, 24, 9),
            DateTime(2026, 7, 24, 10)),
        _plan('afternoon', DateTime(2026, 7, 24, 14),
            DateTime(2026, 7, 24, 15)),
      ],
      timelineDayStartHour: 8,
    );
    expect(schedule.startWall, DateTime(2026, 7, 24, 15));
    expect(schedule.endWall, DateTime(2026, 7, 24, 15, 30));
  });

  test('explicit plan stays in a gap when its full duration fits', () {
    final first = _plan(
      'a',
      DateTime(2026, 7, 24, 9),
      DateTime(2026, 7, 24, 10),
    );
    final second = _plan(
      'b',
      DateTime(2026, 7, 24, 10, 20),
      DateTime(2026, 7, 24, 11),
    );

    final schedule = DatabaseService.instance.resolveAutoPlanSchedule(
      wallDay: DateTime(2026, 7, 24),
      categoryId: 1,
      tags: const [],
      existingDayPlans: [first, second],
      explicitStartWall: DateTime(2026, 7, 24, 10),
      explicitEndWall: DateTime(2026, 7, 24, 10, 20),
      hasExplicitTimeRange: true,
    );

    expect(schedule.startWall, DateTime(2026, 7, 24, 10));
    expect(schedule.endWall, DateTime(2026, 7, 24, 10, 20));
  });

  test('explicit plan skips a too-small gap without squeezing plans', () {
    final first = _plan(
      'a',
      DateTime(2026, 7, 24, 9),
      DateTime(2026, 7, 24, 10),
    );
    final second = _plan(
      'b',
      DateTime(2026, 7, 24, 10, 20),
      DateTime(2026, 7, 24, 11),
    );
    final secondStartBefore = second.startTime;
    final secondEndBefore = second.endDateTime;

    final schedule = DatabaseService.instance.resolveAutoPlanSchedule(
      wallDay: DateTime(2026, 7, 24),
      categoryId: 1,
      tags: const [],
      existingDayPlans: [first, second],
      explicitStartWall: DateTime(2026, 7, 24, 10),
      explicitEndWall: DateTime(2026, 7, 24, 10, 30),
      hasExplicitTimeRange: true,
    );

    expect(schedule.startWall, DateTime(2026, 7, 24, 11));
    expect(schedule.endWall, DateTime(2026, 7, 24, 11, 30));
    expect(second.startTime, secondStartBefore);
    expect(second.endDateTime, secondEndBefore);
  });

  test('ignores polluted scheduled plans owned by another day', () {
    final foreign = PlanningTask(
      id: 0,
      planRowId: 'foreign',
      title: 'foreign',
      categoryId: 1,
      isDone: false,
      dateKey: '2026-07-25',
      order: 0,
      startTime: DateTime(2026, 7, 24, 8),
      endDateTime: DateTime(2026, 7, 24, 22),
    );

    final schedule = DatabaseService.instance.resolveAutoPlanSchedule(
      wallDay: DateTime(2026, 7, 24),
      categoryId: 1,
      tags: const [],
      existingDayPlans: [foreign],
      timelineDayStartHour: 8,
    );

    expect(schedule.startWall, DateTime(2026, 7, 24, 8));
    expect(schedule.endWall, DateTime(2026, 7, 24, 8, 30));
  });

  test('no fitting earlier gap appends after the final plan', () {
    final schedule = DatabaseService.instance.resolveAutoPlanSchedule(
      wallDay: DateTime(2026, 7, 24),
      categoryId: 1,
      tags: const [],
      existingDayPlans: [
        _plan('a', DateTime(2026, 7, 24, 8), DateTime(2026, 7, 24, 9)),
        _plan('b', DateTime(2026, 7, 24, 9), DateTime(2026, 7, 24, 10)),
        _plan('c', DateTime(2026, 7, 24, 10), DateTime(2026, 7, 24, 11)),
      ],
      timelineDayStartHour: 8,
      explicitDurationMinutes: 30,
    );
    expect(schedule.startWall, DateTime(2026, 7, 24, 11));
    expect(schedule.endWall, DateTime(2026, 7, 24, 11, 30));
  });

  test(
    'creation and Time View rendering never invoke hidden neighbor cascade',
    () {
      final service = File('lib/data/plan_service.dart').readAsStringSync();
      final createStart = service.indexOf(
        'Future<bool> _addPlanningTaskPocket(',
      );
      final createEnd = service.indexOf(
        'Future<bool> addPlanningTask(',
        createStart,
      );
      expect(createStart, greaterThanOrEqualTo(0));
      expect(createEnd, greaterThan(createStart));
      final createBlock = service.substring(createStart, createEnd);
      expect(createBlock, contains('resolvePlanningCreateCollision('));
      expect(
        createBlock,
        isNot(contains('applySequentialTimeViewCascadeIfNeeded(')),
      );

      final grid = File(
        'lib/features/planning/time_view/time_view_hour_grid.dart',
      ).readAsStringSync();
      expect(grid, isNot(contains('maybeNormalizeTimeViewOverlapsOnce(')));
    },
  );

  test('target-card drop after is exactly adjacent in scheduled time', () {
    final targetEnd = DateTime(2026, 7, 24, 10, 30);
    final result = computeTimeViewTargetDropSchedule(
      targetStartWall: DateTime(2026, 7, 24, 10),
      targetEndWall: targetEnd,
      draggedDurationMinutes: 45,
      insertBefore: false,
      draggedHadEnd: true,
    );

    expect(result.startWall, targetEnd);
    expect(result.endWall, DateTime(2026, 7, 24, 11, 15));
  });

  test('copyWith can invalidate stale UTC when wall schedule changes', () {
    final task = PlanningTask(
      id: 0,
      planRowId: 'plan-utc-move',
      title: 'Plan',
      categoryId: 1,
      dateKey: '2026-09-29',
      startTime: DateTime(2026, 9, 29, 10),
      endDateTime: DateTime(2026, 9, 29, 10, 30),
      startUtcInstant: DateTime.utc(2026, 9, 29, 14),
      endUtcInstant: DateTime.utc(2026, 9, 29, 14, 30),
    );

    final moved = task.copyWith(
      startTime: DateTime(2026, 9, 29, 12),
      endDateTime: DateTime(2026, 9, 29, 12, 30),
      clearStartUtc: true,
      clearEndUtc: true,
    );

    expect(moved.startTime, DateTime(2026, 9, 29, 12));
    expect(moved.startUtcInstant, isNull);
    expect(moved.endUtcInstant, isNull);
  });

  test(
    'collision-resolved create does not retain pre-collision UTC instant',
    () {
      final incoming = PlanningTask(
        id: 0,
        planRowId: 'incoming-utc',
        title: 'Incoming',
        categoryId: 1,
        dateKey: '2026-09-29',
        startTime: DateTime(2026, 9, 29, 10),
        endDateTime: DateTime(2026, 9, 29, 10, 30),
        startUtcInstant: DateTime.utc(2026, 9, 29, 14),
        endUtcInstant: DateTime.utc(2026, 9, 29, 14, 30),
      );
      final occupied = PlanningTask(
        id: 0,
        planRowId: 'occupied-utc',
        title: 'Occupied',
        categoryId: 1,
        dateKey: '2026-09-29',
        startTime: DateTime(2026, 9, 29, 10),
        endDateTime: DateTime(2026, 9, 29, 11),
      );

      final resolved = DatabaseService.instance
          .resolvePlanningCreateCollision(
            task: incoming,
            wallDay: DateTime(2026, 9, 29),
            existingDayPlans: [occupied],
          )
          .task;

      expect(resolved.startTime, DateTime(2026, 9, 29, 11));
      expect(resolved.startUtcInstant, isNull);
      expect(resolved.endUtcInstant, isNull);
    },
  );

  test('Planning dates swipe only the content and never prewarm whole pages', () {
    final shell = File(
      'lib/features/planning/planning_page_shell.dart',
    ).readAsStringSync();
    expect(shell, contains("planning-single-persistent-page"));
    expect(shell, contains('onAdjacentDayRequested: _stepDay'));
    expect(shell, isNot(contains('PageView.builder(')));
    expect(shell, isNot(contains('ensurePlansWarmWindow(')));

    final page = File(
      'lib/features/planning/planning_page.dart',
    ).readAsStringSync();
    expect(page, contains('PlanningQuickAddChrome('));
    expect(page, contains('PlanningDaySwipeRegion('));
    expect(
      page.indexOf('PlanningQuickAddChrome('),
      lessThan(page.indexOf('PlanningDaySwipeRegion(')),
    );
    expect(page, isNot(contains('_buildDayContentForPageIndex(')));
    expect(page, contains('snapshot.connectionState != ConnectionState.waiting'));

    final swipe = File(
      'lib/features/planning/widgets/planning_day_swipe_region.dart',
    ).readAsStringSync();
    expect(swipe, contains('onNotification: _onPagerNotification'));
    // Finger-following native pager, with only one live day canvas.
    expect(swipe, contains('PageView.builder('));
    expect(swipe, contains('FeatherDateSwipePhysics('));
    expect(swipe, contains('adjacentDayBuilder'));
    expect(swipe, contains('ScrollEndNotification'));
    expect(swipe, isNot(contains('AnimatedBuilder(')));
    expect(swipe, isNot(contains('FractionalTranslation(')));
    expect(swipe, isNot(contains('keepOutgoingContent')));
  });

  group('workday rollover', () {
    final day = DateTime(2026, 10, 15);

    test('a full 09:00–17:00 day rolls to Friday 09:00', () {
      final schedule = DatabaseService.instance.resolveAutoPlanScheduleWithRollover(
        wallDay: day,
        categoryId: 1,
        tags: const [],
        existingDayPlans: [
          _workPlan('today-full', DateTime(2026, 10, 15, 9),
              DateTime(2026, 10, 15, 17)),
        ],
        timelineDayStartHour: 9,
        timelineDayEndHour: 17,
      );
      expect(schedule, isNotNull);
      expect(schedule!.startWall, DateTime(2026, 10, 16, 9));
      expect(schedule.endWall, DateTime(2026, 10, 16, 9, 30));
    });

    test('does not squeeze a 30-minute plan into the last 15 minutes', () {
      final schedule = DatabaseService.instance.resolveAutoPlanScheduleWithRollover(
        wallDay: day,
        categoryId: 1,
        tags: const [],
        existingDayPlans: [
          _workPlan('today-until-1645', DateTime(2026, 10, 15, 9),
              DateTime(2026, 10, 15, 16, 45)),
        ],
        timelineDayStartHour: 9,
        timelineDayEndHour: 17,
      );
      expect(schedule, isNotNull);
      expect(schedule!.startWall, DateTime(2026, 10, 16, 9));
      expect(schedule.endWall, DateTime(2026, 10, 16, 9, 30));
    });

    test('the next day preserves already scheduled future work', () {
      final schedule = DatabaseService.instance.resolveAutoPlanScheduleWithRollover(
        wallDay: day,
        categoryId: 1,
        tags: const [],
        existingDayPlans: [
          _workPlan('today-full', DateTime(2026, 10, 15, 9),
              DateTime(2026, 10, 15, 17)),
          _workPlan('tomorrow-busy', DateTime(2026, 10, 16, 9),
              DateTime(2026, 10, 16, 10)),
        ],
        timelineDayStartHour: 9,
        timelineDayEndHour: 17,
      );
      expect(schedule, isNotNull);
      expect(schedule!.startWall, DateTime(2026, 10, 16, 10));
      expect(schedule.endWall, DateTime(2026, 10, 16, 10, 30));
    });

    test('the explicit time is not silently rolled to tomorrow', () {
      final schedule = DatabaseService.instance.resolveAutoPlanScheduleWithRollover(
        wallDay: day,
        categoryId: 1,
        tags: const [],
        existingDayPlans: const [],
        explicitStartWall: DateTime(2026, 10, 15, 17, 30),
        explicitDurationMinutes: 30,
        timelineDayStartHour: 9,
        timelineDayEndHour: 17,
      );
      expect(schedule, isNotNull);
      expect(schedule!.startWall, DateTime(2026, 10, 15, 17, 30));
    });

    test('after-last mode starts an empty rolled day at workday start', () async {
      await DatabaseService.instance.setPlanAutoPlacementMode(
        PlanAutoPlacementMode.afterLastPlan,
      );
      final schedule = DatabaseService.instance.resolveAutoPlanScheduleWithRollover(
        wallDay: day,
        categoryId: 1,
        tags: const [],
        existingDayPlans: [
          _workPlan('today-full', DateTime(2026, 10, 15, 9),
              DateTime(2026, 10, 15, 17)),
        ],
        timelineDayStartHour: 9,
        timelineDayEndHour: 17,
      );
      expect(schedule, isNotNull);
      expect(schedule!.startWall, DateTime(2026, 10, 16, 9));
    });
  });

}
