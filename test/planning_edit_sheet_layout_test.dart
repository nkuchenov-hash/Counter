import 'package:counter/data/database_service.dart';
import 'package:counter/core/widgets/chip_component.dart';
import 'package:counter/data/models.dart';
import 'package:counter/features/shared/planning_task_edit_sheet.dart';
import 'package:counter/features/shared/edit_sheet/editor_v45_chrome.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:flutter/foundation.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:counter/shared/categories/picker/category_picker_contracts.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  for (final size in [const Size(1050, 1000), const Size(390, 844)]) {
    testWidgets(
      'dated plan keeps time and tags above the three content tabs at $size',
      (tester) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final db = DatabaseService.instance;
        db.debugActivateRecordBrainTestHarness(
          userId: 'planeditlayout01',
          categories: [CategoryRule(id: 1, name: 'Work')],
        );
        addTearDown(db.debugResetRecordBrainTestHarness);
        CategoryTreeSource.categoryExists =
            (categoryId) => db.getCategoryRuleById(categoryId) != null;
        CategoryTreeSource.getCategoryPath = (categoryId) =>
            'Work > Price Reporter > GLOBAL SOLUTIONS GROUP';
        addTearDown(() {
          CategoryTreeSource.categoryExists = null;
          CategoryTreeSource.getCategoryPath = null;
        });

        final scrollController = ScrollController();
        addTearDown(scrollController.dispose);
        final task = PlanningTask(
          id: 1,
          title: 'GSG Adjust the FCP file',
          categoryId: 1,
          isDone: false,
          dateKey: '2026-10-15',
          order: 0,
          tags: const [Tag(tagId: 99, name: 'Existing assigned tag', pbRecordId: 'tagrow000000001')],
          startTime: DateTime(2026, 10, 15, 21, 50),
          endDateTime: DateTime(2026, 10, 15, 22, 5),
        );

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: PlanningTaskEditSheet(
                task: task,
                dateKey: task.dateKey,
                scrollController: scrollController,
              ),
            ),
          ),
        );
        await tester.pump();

        final strip = tester.widget<TagQuickPickStrip>(find.byType(TagQuickPickStrip));
        expect(strip.tags.any((tag) => tag.tagId == 99), isTrue);
        expect(strip.selected.any((tag) => tag.tagId == 99), isTrue);

        final times = find.byKey(const ValueKey('planning-edit-time-row'));
        final tags = find.byKey(const ValueKey('planning-edit-tag-strip'));
        final tabs = find.byKey(const ValueKey('planning-edit-primary-tabs'));
        final notes = find.byKey(const ValueKey('planning-edit-notes-pane'));
        final content = find.byKey(const ValueKey('planning-edit-tab-content'));
        final actions = find.byKey(const ValueKey('planning-edit-action-bar'));
        for (final element in [times, tags, tabs, notes, content, actions]) {
          expect(element, findsOneWidget);
        }
        expect(tester.getTopLeft(tags).dy, greaterThan(tester.getBottomLeft(times).dy - 1));
        expect(tester.getTopLeft(tabs).dy, greaterThan(tester.getBottomLeft(tags).dy - 1));
        expect(tester.getTopLeft(content).dy, greaterThanOrEqualTo(tester.getBottomLeft(tabs).dy - 1));
        // Approved floating footer overlays the scrollable notes viewport.
        final contentRect = tester.getRect(content);
        final actionRect = tester.getRect(actions);
        expect(actionRect.top, greaterThan(contentRect.top));
        expect(actionRect.bottom, lessThanOrEqualTo(contentRect.bottom + 1));
        final noteList = tester.widget(find.byKey(const ValueKey('notes-editor-content')));
        final listPadding = noteList is ReorderableListView ? noteList.padding : (noteList as ListView).padding;
        expect(listPadding!.resolve(TextDirection.ltr).bottom, greaterThanOrEqualTo(contentRect.bottom - actionRect.top));
        expect(tester.getSize(notes).height, greaterThan(100));

        final tab = tester.widget<TabBar>(
          find.descendant(of: tabs, matching: find.byType(TabBar)),
        );
        expect(tab.tabs.length, 3);
        await tester.tap(find.byWidget(tab.tabs[1]));
        // Tag catalog may still be loading; its progress indicator is an
        // intentional perpetual animation until the backend resolves.
        await tester.pump(const Duration(milliseconds: 400));
        expect(tester.takeException(), isNull);
      },
    );
  }

  for (final overnight in [false, true]) {
    testWidgets('plan date picker moves both endpoints, preserves clock and saved draft (overnight=$overnight)',
        (tester) async {
      await initializeDateFormatting('en');
      final oldLocale = currentLocale.value;
      currentLocale.value = 'en';
      addTearDown(() => currentLocale.value = oldLocale);
      debugDefaultTargetPlatformOverride =
          kIsWeb ? TargetPlatform.linux : TargetPlatform.android;
      addTearDown(() => debugDefaultTargetPlatformOverride = null);
      tester.view.physicalSize = kIsWeb
          ? const Size(1250, 1000) : const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      // Draft-only fixture: save callback exercises the real sheet without
      // issuing writes against a live account.
      final db = DatabaseService.instance;
      db.debugResetRecordBrainTestHarness();
      addTearDown(db.debugResetRecordBrainTestHarness);
      // Wire the same category presentation seam used by the layout fixtures.
      CategoryTreeSource.categoryExists = (id) => id == 1;
      CategoryTreeSource.getCategoryPath = (_) => 'Work';
      addTearDown(() {
        CategoryTreeSource.categoryExists = null;
        CategoryTreeSource.getCategoryPath = null;
      });
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final navigator = GlobalKey<NavigatorState>();
      final start = DateTime(2026, 12, 24, overnight ? 23 : 10, 30, 12);
      final end = DateTime(2026, 12, overnight ? 25 : 24,
          overnight ? 0 : 11, 30, 12);
      final task = PlanningTask(id: 0, title: 'GSG TDR Report',
        categoryId: 1, dateKey: '2026-12-24', startTime: start,
        endDateTime: end, startUtcInstant: start.toUtc(),
        endUtcInstant: end.toUtc());
      PlanningTask? saved;
      await tester.pumpWidget(MaterialApp(navigatorKey: navigator,
        // Match the existing Chrome minute-boundary editor fixture: a bounded
        // dialog avoids the intrinsic-width probe of the Cupertino wheel.
        theme: kIsWeb ? ThemeData(dialogTheme: const DialogThemeData(
          constraints: BoxConstraints.tightFor(width: 650))) : null,
        home: Scaffold(body: PlanningTaskEditSheet(task: task,
          dateKey: task.dateKey, scrollController: scroll,
          onSaved: (draft) => saved = draft as PlanningTask,
        )),
      ));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      EditorV45TimeCard card() =>
          tester.widget<EditorV45TimeCard>(find.byType(EditorV45TimeCard));

      Future<void> pick(String label, DateTime picked) async {
        await tester.tap(find.descendant(
          of: find.byType(EditorV45TimeCard), matching: find.text(label)));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
        expect(navigator.currentState!.canPop(), isTrue);
        final dateField = find.descendant(of: find.byKey(const ValueKey('omni-date-input')),
          matching: find.byType(EditableText));
        final timeField = find.descendant(of: find.byKey(const ValueKey('omni-time-input')),
          matching: find.byType(EditableText));
        await tester.enterText(dateField, '${picked.month.toString().padLeft(2, '0')}/${picked.day.toString().padLeft(2, '0')}/${picked.year}');
        await tester.enterText(timeField, '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}');
        await tester.pump();
        await tester.tap(find.byKey(const ValueKey('omni-picker-submit')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 400));
      }

      await pick('Start', DateTime(2026, 12, 28, start.hour, 30));
      final expectedStart1 = DateTime(2026, 12, 28, start.hour, 30, 12);
      final expectedEnd1 = DateTime(2026, 12, overnight ? 29 : 28,
          end.hour, 30, 12);
      expect(card().start, expectedStart1);
      expect(card().end, expectedEnd1);
      expect(card().end!.difference(card().start!), end.difference(start));

      // Move backwards via the other control, preserving the overnight offset.
      await pick('End', DateTime(2026, 12, overnight ? 27 : 26, end.hour, 30));
      final expectedStart = DateTime(2026, 12, 26, start.hour, 30, 12);
      final expectedEnd = DateTime(2026, 12, overnight ? 27 : 26, end.hour, 30, 12);
      expect(card().start, expectedStart);
      expect(card().end, expectedEnd);
      expect(card().end!.difference(card().start!), end.difference(start));

      await tester.tap(find.descendant(
        of: find.byKey(const ValueKey('planning-edit-action-bar')),
        matching: find.text('Close')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 350));
      expect(saved, isNotNull);
      expect(saved!.startTime, expectedStart);
      expect(saved!.endDateTime, expectedEnd);
      expect(saved!.dateKey, '2026-12-26');
      expect(saved!.endDateKey, overnight ? '2026-12-27' : '2026-12-26');
      expect(saved!.startUtcInstant, isNull);
      expect(saved!.endUtcInstant, isNull);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      // Drain the 50 ms deferred Notes refresh, 400 ms plan-refresh debounce,
      // and the 2 s alarm-reschedule debounce created by the Notes callback.
      await tester.pump(const Duration(seconds: 5));
      await tester.pump();
      // Flutter checks foundation debug invariants before addTearDown runs.
      debugDefaultTargetPlatformOverride = null;
    });
  }

}
