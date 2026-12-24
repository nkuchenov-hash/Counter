import 'package:counter/data/database_service.dart';
import 'package:counter/data/models.dart';
import 'package:counter/data/smart_input_parser.dart';
import 'package:counter/shared/time/wall_clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest.dart' as tz_data;

void main() {
  final db = DatabaseService.instance;
  final parent = CategoryRule(
    id: 1, name: 'Price Reporter', defaultPlanTime: '09:00',
    defaultPlanTimezone: 'America/New_York',
  );
  final child = CategoryRule(id: 2, name: 'LS Screening');

  setUpAll(tz_data.initializeTimeZones);

  test('untimed quick-add respects today in the profile clock and category anchors', () {
    db.debugActivateRecordBrainTestHarness(userId: 'clock-test-owner', categories: [
      CategoryRule(id: 1, name: 'Life', defaultPlanTime: '07:00'),
      CategoryRule(id: 2, name: 'Later', defaultPlanTime: '14:00'),
    ]);
    addTearDown(db.debugResetRecordBrainTestHarness);
    final day = DateTime(2026, 12, 24);
    final now = DateTime(2026, 12, 24, 12, 3, 21);
    final earlier = db.resolveAutoPlanScheduleWithRollover(
      wallDay: day, categoryId: 1, tags: const [], existingDayPlans: const [],
      currentWall: now, timelineDayStartHour: 7,
    )!;
    final later = db.resolveAutoPlanScheduleWithRollover(
      wallDay: day, categoryId: 2, tags: const [], existingDayPlans: const [],
      currentWall: now, timelineDayStartHour: 7,
    )!;
    expect(earlier.startWall, DateTime(2026, 12, 24, 12, 5));
    expect(earlier.endWall, DateTime(2026, 12, 24, 12, 35));
    expect(earlier.startUtcInstant, db.displayTimeToUtc(earlier.startWall).toUtc());
    expect(earlier.endUtcInstant!.difference(earlier.startUtcInstant!),
        const Duration(minutes: 30));
    expect(later.startWall, DateTime(2026, 12, 24, 14));
    final explicit = db.resolveAutoPlanScheduleWithRollover(
      wallDay: day, categoryId: 1, tags: const [], existingDayPlans: const [],
      currentWall: now, explicitStartWall: DateTime(2026, 12, 24, 9, 2),
      exactExplicitInput: true,
    )!;
    expect(explicit.startWall, DateTime(2026, 12, 24, 9, 2));
  });

  test('fixed source clock inherits from category independently of default hour', () {
    expect(db.textPlanInputTimezoneForPath([child, parent]), 'America/New_York');
    expect(db.textPlanInputTimezoneForPath([
      child, CategoryRule(id: 1, name: 'Price Reporter'),
    ]), isNull, reason: 'Names cannot configure a timezone');
    expect(db.textPlanInputTimezoneForPath([
      CategoryRule(id: 3, name: 'Override', defaultPlanTimezone: 'profile'),
      parent,
    ]), isNull);
    expect(db.textPlanInputTimezoneForPath([child]), isNull);
    expect(db.textPlanInputTimezoneForPath([
      CategoryRule(id: 3, name: 'Other', defaultPlanTimezone: 'Europe/London'),
      parent,
    ]), 'Europe/London');
  });

  test('Nov 30 range 13:00-14 is New York 13:00, Moscow 21:00', () {
    const raw = '13:00-14 SM&ME Call Price Reporter kick off';
    final range = SmartInputParser.parseTitleForTimeRange(raw)!;
    final day = DateTime(2026, 11, 30);
    final schedule = db.resolveAutoPlanScheduleWithRollover(
      wallDay: day, categoryId: 1, tags: const [], existingDayPlans: const [],
      explicitStartWall: range.startWallOn(day),
      explicitEndWall: range.endWallOn(day),
      hasExplicitTimeRange: true,
      explicitInputTimezoneIana: db.textPlanInputTimezoneForPath([parent]),
      exactExplicitInput: true,
    )!;
    expect(schedule.startUtcInstant, DateTime.utc(2026, 11, 30, 18));
    expect(schedule.endUtcInstant, DateTime.utc(2026, 11, 30, 19));
    expect(toWallClockForLabel(schedule.startUtcInstant!, 3, 'Moscow').hour, 21);
    expect(toWallClockForLabel(schedule.startUtcInstant!, -5, 'New York').hour, 13);
    expect(SmartInputParser.titleForScheduledInput(raw, range: range),
        'SM&ME Call Price Reporter kick off');
    final task = db.planningTaskWithAutoSchedule(
      PlanningTask(id: 0, title: 'Meeting', categoryId: 1, dateKey: '2026-11-30'),
      schedule,
    );
    expect(task.startTime, schedule.startWall);
    expect(task.startUtcInstant, schedule.startUtcInstant);
    final resolved = db.resolvePlanningCreateCollision(
      task: task,
      wallDay: DateTime(schedule.startWall.year, schedule.startWall.month,
          schedule.startWall.day),
      existingDayPlans: const [],
    );
    expect(resolved.task.startUtcInstant, schedule.startUtcInstant);
    expect(resolved.task.endUtcInstant, schedule.endUtcInstant);
  });

  test('11:00 child meeting keeps 30 minutes and honors winter/summer DST', () {
    const raw = '11:00 LS Screening call';
    final parsed = SmartInputParser.parseTitleForScheduledTime(raw)!;
    for (final sample in [
      (DateTime(2026, 11, 30), 16, 19),
      (DateTime(2026, 7, 1), 15, 18),
    ]) {
      final day = sample.$1;
      final schedule = db.resolveAutoPlanScheduleWithRollover(
        wallDay: day, categoryId: 2, tags: const [], existingDayPlans: const [],
        explicitStartWall: parsed.wallDateTimeOn(day),
        explicitInputTimezoneIana: db.textPlanInputTimezoneForPath([child, parent]),
        exactExplicitInput: true,
      )!;
      expect(schedule.startUtcInstant,
          DateTime.utc(day.year, day.month, day.day, sample.$2));
      expect(schedule.endUtcInstant!.difference(schedule.startUtcInstant!),
          const Duration(minutes: 30));
      expect(toWallClockForLabel(schedule.startUtcInstant!, 3, 'Moscow').hour,
          sample.$3);
    }
    expect(SmartInputParser.titleForScheduledInput(raw, single: parsed),
        'LS Screening call');
  });

  test('late NY input projects to next UTC and Moscow date', () {
    final day = DateTime(2026, 11, 30);
    final schedule = db.resolveAutoPlanScheduleWithRollover(
      wallDay: day, categoryId: 1, tags: const [], existingDayPlans: const [],
      explicitStartWall: DateTime(2026, 11, 30, 20),
      explicitInputTimezoneIana: 'America/New_York',
      exactExplicitInput: true,
    )!;
    expect(schedule.startUtcInstant, DateTime.utc(2026, 12, 1, 1));
    expect(toWallClockForLabel(schedule.startUtcInstant!, 3, 'Moscow').day, 1);
  });

  test('explicit MSK overrides category and exact conflicts do not shift', () {
    final input = SmartInputParser.extractExplicitClockZone(
      '11:00 MSK LS Screening call',
    );
    expect(input.timezoneIana, 'Europe/Moscow');
    final parsed = SmartInputParser.parseTitleForScheduledTime(input.text)!;
    final day = DateTime(2026, 11, 30);
    final args = db.resolveAutoPlanScheduleWithRollover(
      wallDay: day, categoryId: 2, tags: const [], existingDayPlans: const [],
      explicitStartWall: parsed.wallDateTimeOn(day),
      explicitInputTimezoneIana: input.timezoneIana, exactExplicitInput: true,
    )!;
    expect(args.startUtcInstant, DateTime.utc(2026, 11, 30, 8));
    expect(SmartInputParser.titleForScheduledInput(input.text, single: parsed),
        'LS Screening call');
    expect(db.resolveAutoPlanScheduleWithRollover(
      wallDay: day, categoryId: 2, tags: const [],
      existingDayPlans: [
        PlanningTask(id: 1, title: 'Occupied', categoryId: 2, dateKey: '2026-11-30',
          startUtcInstant: DateTime.utc(2026, 11, 30, 8),
          endUtcInstant: DateTime.utc(2026, 11, 30, 9)),
      ],
      explicitStartWall: parsed.wallDateTimeOn(day),
      explicitInputTimezoneIana: input.timezoneIana, exactExplicitInput: true,
    ), isNull);
    final range = SmartInputParser.extractExplicitClockZone(
      '13:00–14:00 NY Meeting',
    );
    expect(range.timezoneIana, 'America/New_York');
    expect(SmartInputParser.parseTitleForTimeRange(range.text)?.endHour, 14);
  });

  test('profile-clock callers and ambiguous title numbers retain existing behavior', () {
    final day = DateTime(2026, 11, 30);
    final schedule = db.resolveAutoPlanScheduleWithRollover(
      wallDay: day, categoryId: 1, tags: const [], existingDayPlans: const [],
      explicitStartWall: DateTime(2026, 11, 30, 13),
    )!;
    expect(schedule.startWall, DateTime(2026, 11, 30, 13));
    expect(schedule.startUtcInstant, isNull);
    expect(SmartInputParser.titleForScheduledInput('Phase 2',
      single: SmartInputParser.parseTitleForScheduledTime('Phase 2')), 'Phase 2');
  });
}
