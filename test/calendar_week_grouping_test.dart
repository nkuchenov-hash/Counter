import 'dart:io';

import 'package:counter/data/models.dart';
import 'package:counter/data/database_service.dart';
import 'package:counter/features/calendar/calendar_helpers.dart';
import 'package:counter/features/calendar/calendar_week_grouping.dart';
import 'package:counter/features/calendar/calendar_month_grid.dart';
import 'package:counter/features/calendar/calendar_view.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

PlanningTask makeTask(String title, int category, int hour, int minute,
    {int length = 30}) {
  final start = DateTime(2026, 10, 19, hour, minute);
  return PlanningTask(
    id: 0,
    title: title,
    categoryId: category,
    dateKey: '2026-10-19',
    startTime: start,
    endDateTime: start.add(Duration(minutes: length)),
  );
}

void main() {
  testWidgets('hidden calendar stays idle and refreshes on reactivation', (tester) async {
    await initializeDateFormatting('ru');
    await initializeDateFormatting('en');
    final active = ValueNotifier<int>(2);
    addTearDown(active.dispose);
    final day = DateTime(2026, 10, 19);
    await tester.pumpWidget(MaterialApp(home: CalendarView(
      selectedDate: day, focusedDay: day, activeTab: active,
      onSelectDate: (_, __) async {}, onEditTask: (_) {},
      onStartRecordFromTask: (_, __, ___, {sourcePlanPocketRecordId}) async {},
    )));
    await tester.pump();
    active.value = 1;
    await tester.pump();
    final hiddenGrid = tester.widget<CalendarMonthGrid>(find.byType(CalendarMonthGrid));
    final db = DatabaseService.instance;
    db.applyOptimisticPlanningTask(makeTask('Calendar test', 1, 10, 0).copyWith(
      planRowId: 'calendar-visibility-test',
    ));
    db.notifyPlanningRefresh(scheduleNetworkRefresh: false, immediateLocal: true);
    await tester.pump();
    expect(tester.widget<CalendarMonthGrid>(find.byType(CalendarMonthGrid)), same(hiddenGrid));
    active.value = 2;
    await tester.pump();
    await tester.pump();
    expect(tester.widget<CalendarMonthGrid>(find.byType(CalendarMonthGrid)), isNot(same(hiddenGrid)));
    expect(tester.widget<CalendarMonthGrid>(find.byType(CalendarMonthGrid))
        .tasksByDay['2026-10-19']?.map((t) => t.title), contains('Calendar test'));
    await tester.pumpWidget(const SizedBox.shrink());
    db.clearLocalStateOnSignOut();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 3));
  });
  test('nearby tasks in same parent category create one visual block', () {
    final tasks = [
      makeTask('A', 11, 9, 0),
      makeTask('B', 12, 9, 35),
      makeTask('C', 13, 10, 10),
    ];
    final blocks = buildCalendarWeekBlocks(tasks, (_) => 1);
    expect(blocks, hasLength(1));
    expect(blocks.single.tasks, hasLength(3));
    expect(blocks.single.start, DateTime(2026, 10, 19, 9));
    expect(blocks.single.end, DateTime(2026, 10, 19, 10, 40));
  });
  test('different parent branches remain independent', () {
    final blocks = buildCalendarWeekBlocks(
      [makeTask('A', 11, 9, 0), makeTask('B', 12, 9, 15)],
      (id) => id,
    );
    expect(blocks, hasLength(2));
    final lanes = layoutCalendarWeekBlocks(blocks);
    expect(lanes.map((p) => p.lane).toSet(), {0, 1});
    expect(lanes.map((p) => p.laneCount).toSet(), {2});
  });
  test('large temporal gaps never become one giant group', () {
    final blocks = buildCalendarWeekBlocks(
      [makeTask('A', 11, 9, 0), makeTask('B', 11, 15, 0)],
      (_) => 1,
    );
    expect(blocks, hasLength(2));
    expect(layoutCalendarWeekBlocks(blocks).map((p) => p.laneCount), [1, 1]);
  });
  test('November 2026 month grid never duplicates November 1 at DST rollback', () {
    final month = DateTime(2026, 11, 1);
    expect(calendarMonthWeekCount(month), 6);
    expect(calendarMonthGridStart(month), DateTime(2026, 10, 26));
    expect(calendarMonthGridDay(month, 0, 6), DateTime(2026, 11, 1));
    expect(calendarMonthGridDay(month, 1, 0), DateTime(2026, 11, 2));
    expect(calendarMonthGridDay(month, 2, 0), DateTime(2026, 11, 9));
    expect(calendarMonthGridDay(month, 5, 0), DateTime(2026, 11, 30));
    expect(calendarMonthGridDay(month, 5, 6), DateTime(2026, 12, 6));
  });

  test('civil-day helpers preserve weekday placement across spring DST', () {
    expect(calendarAddDays(DateTime(2027, 3, 8), 6),
        DateTime(2027, 3, 14));
    expect(calendarAddDays(DateTime(2027, 3, 8), 7),
        DateTime(2027, 3, 15));
    expect(calendarWeekStartMonday(DateTime(2027, 3, 14)),
        DateTime(2027, 3, 8));
    expect(calendarWeekStartMonday(DateTime(2027, 3, 15)),
        DateTime(2027, 3, 15));
  });

  test('month calendar has uniform transparent day cells without gray shading', () {
    final source = File('lib/features/calendar/calendar_month_grid.dart')
        .readAsStringSync();
    expect(source, contains('color: scheme.surface.withValues(alpha: 0)'));
    expect(source, isNot(contains('day.weekday >= DateTime.saturday')));
    expect(source, isNot(contains('scheme.onSurface.withValues(alpha: 0.045)')));
    expect(source, isNot(contains('scheme.onSurface.withValues(alpha: 0.022)')));
    expect(source, contains('scheme.outlineVariant.withValues(alpha: 0.55)'));
  });

  test('calendar day taps open the Plans tab, without implicit plan creation', () {
    final calendar = File('lib/features/calendar/calendar_view.dart')
        .readAsStringSync();
    final shell = File('lib/app/shell/shared/shell_tab_host.dart')
        .readAsStringSync();
    final monthGrid = File('lib/features/calendar/calendar_month_grid.dart')
        .readAsStringSync();
    final weekGrid = File('lib/features/calendar/calendar_week_grid.dart')
        .readAsStringSync();

    expect(calendar, contains('unawaited(widget.onSelectDate(d, d));'));
    expect(calendar, isNot(contains('bool createPlan = true')));
    expect(calendar, contains('onSlotTap: _onDayTapped'));
    expect(shell, contains('setShellPageIndex(1);'));
    expect(monthGrid, contains('calendarMonthGridDay('));
    expect(weekGrid, contains('calendarAddDays(weekStart, i)'));
    expect(weekGrid, isNot(contains('weekStart.add(Duration(days:')));
  });


  testWidgets('phone month grid fills viewport with inset day content and no outer right rule', (tester) async {
    await initializeDateFormatting(currentLocale.value);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Widget month() => MaterialApp(
      home: Scaffold(
        body: CalendarMonthGrid(
          focusedMonth: DateTime(2026, 11),
          highlightDay: DateTime(2026, 11, 19),
          today: DateTime(2026, 11, 19),
          tasksByDay: const {},
          loading: false,
          showEventPills: false,
          browsing: true,
          currentMonthOnly: true,
          onDayTap: (_) {},
          onTaskTap: (_) {},
          onPlanDrop: (_, __) async {},
        ),
      ),
    );

    await tester.pumpWidget(month());
    expect(tester.getSize(find.byType(CalendarMonthGrid)).width, 390);
    final cells = find.byType(CalendarMonthDayCell);
    expect(cells, findsNWidgets(42));
    final monday = tester.widget<CalendarMonthDayCell>(cells.at(0));
    final sunday = tester.widget<CalendarMonthDayCell>(cells.at(6));
    expect(monday.horizontalContentPadding, 10);
    expect(monday.showTrailingBorder, isTrue);
    expect(sunday.showTrailingBorder, isFalse);
    final decoration = tester.widget<DecoratedBox>(
      find.descendant(of: cells.at(6), matching: find.byType(DecoratedBox)).first,
    ).decoration as BoxDecoration;
    expect((decoration.border! as Border).right.style, BorderStyle.none);
    expect(tester.takeException(), isNull);

    // Narrow screens keep usable date-number and time-label space.
    tester.view.physicalSize = const Size(320, 760);
    await tester.pumpWidget(month());
    final compact = tester.widget<CalendarMonthDayCell>(
      find.byType(CalendarMonthDayCell).first,
    );
    expect(compact.horizontalContentPadding, inInclusiveRange(6.0, 10.0));
    expect(compact.horizontalContentPadding, lessThan(10));
    expect(tester.takeException(), isNull);
  });
}
