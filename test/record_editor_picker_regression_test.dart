import 'package:counter/core/category_icon_system.dart';
import 'package:counter/core/widgets/chip_component.dart';
import 'package:counter/core/widgets/omni_date_time_picker_dialog.dart';
import 'package:counter/data/database_service.dart';
import 'package:counter/data/models.dart';
import 'package:counter/features/shared/activity_detail_sheet.dart';
import 'package:counter/features/shared/edit_sheet/editor_v45_chrome.dart';
import 'package:counter/features/shared/timeline_record_edit_sheet.dart';
import 'package:counter/features/timeline/timeline_record_card.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:counter/shared/categories/picker/category_picker_contracts.dart';
import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async => initializeDateFormatting());
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  void viewport(WidgetTester tester, Size size) {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    final old = currentLocale.value;
    currentLocale.value = 'ru';
    addTearDown(() => currentLocale.value = old);
  }

  void useBrain() {
    final db = DatabaseService.instance;
    db.debugActivateRecordBrainTestHarness(
      userId: 'recordpicker001',
      categories: [
        CategoryRule(
          id: 1,
          name: 'Life',
          iconCodePoint: Icons.directions_walk.codePoint,
        ),
      ],
    );
    CategoryTreeSource.categoryExists = (id) =>
        db.getCategoryRuleById(id) != null;
    CategoryTreeSource.getCategoryPath = (_) => 'Life';
    addTearDown(() {
      CategoryTreeSource.categoryExists = null;
      CategoryTreeSource.getCategoryPath = null;
      db.debugResetRecordBrainTestHarness();
    });
  }

  TimelineRecord draft(String title) => TimelineRecord(
    id: '',
    title: title,
    categoryId: 1,
    status: 'completed',
    startTime: DatabaseService.instance.displayTimeToUtc(
      DateTime(2026, 12, 25, 9),
    ),
    endTime: DatabaseService.instance.displayTimeToUtc(
      DateTime(2026, 12, 25, 10),
    ),
  );
  Finder field(String key) => find.descendant(
    of: find.byKey(ValueKey(key)),
    matching: find.byType(EditableText),
  );

  testWidgets(
    'past record title parses exact dot range on opening and on edit',
    (tester) async {
      viewport(tester, const Size(390, 844));
      useBrain();
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: TimelineRecordSheetContent(
              record: draft('19.12-19.44 прогулка до дома'),
              scrollController: scroll,
              onSaved: (_) {},
              onDelete: () {},
              onStop: () {},
            ),
          ),
        ),
      );
      await tester.pump();
      EditorV45TimeCard card() =>
          tester.widget<EditorV45TimeCard>(find.byType(EditorV45TimeCard));
      final title = tester.widget<EditorV45Title>(find.byType(EditorV45Title));
      expect(title.controller.text, 'прогулка до дома');
      expect(card().start, DateTime(2026, 12, 25, 19, 12));
      expect(card().end, DateTime(2026, 12, 25, 19, 44));
      expect(find.text('32 мин'), findsOneWidget);
      final titleField = find.descendant(
        of: find.byType(EditorV45Title),
        matching: find.byType(EditableText),
      );
      await tester.enterText(titleField, '18:03–18:27 мойка автомобиля');
      await tester.pump();
      expect(card().start, DateTime(2026, 12, 25, 18, 3));
      expect(card().end, DateTime(2026, 12, 25, 18, 27));
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(title.controller.text, 'мойка автомобиля');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('record editor title IME reserves footer beneath tabs and body', (
    tester,
  ) async {
    viewport(tester, const Size(390, 844));
    useBrain();
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => showAppEditSheet<void>(
                context: context,
                builder: (_, scroll, ctx) => TimelineRecordSheetContent(
                  record: draft('Мойка автомобиля'),
                  scrollController: scroll,
                  onSaved: (_) {},
                  onDelete: () {},
                  onStop: () {},
                ),
              ),
              child: const Text('Open record'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open record'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    final titleField = find.descendant(
      of: find.byType(EditorV45Title),
      matching: find.byType(EditableText),
    );
    await tester.tap(titleField);
    tester.view.viewInsets = const FakeViewPadding(bottom: 370);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    final header = find.byKey(const ValueKey('record-editor-header-scroll'));
    final pill = find.byKey(const ValueKey('v45-action-pill'));
    expect(
      tester.getRect(header).bottom,
      lessThanOrEqualTo(tester.getRect(pill).top),
    );
    expect(
      tester.getRect(find.byType(TabBarView)).bottom,
      lessThanOrEqualTo(tester.getRect(pill).top),
    );
    expect(tester.getRect(pill).bottom, lessThanOrEqualTo(844 - 370));
    expect(tester.takeException(), isNull);
    tester.view.resetViewInsets();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  for (final size in [
    const Size(390, 844),
    const Size(390, 680),
    const Size(1100, 900),
  ]) {
    testWidgets(
      'combined picker manual date and time synchronize, validate and save at $size',
      (tester) async {
        viewport(tester, size);
        DateTime? result;
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Builder(
                builder: (context) => TextButton(
                  onPressed: () async {
                    result = await showOmniDateTimePickerDialog(
                      context,
                      initial: DateTime(2026, 12, 25, 17, 30),
                      firstDate: DateTime(2020),
                      lastDate: DateTime(2030),
                      heading: 'Окончание',
                    );
                  },
                  child: const Text('Open picker'),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.text('Open picker'));
        await tester.pumpAndSettle();
        expect(find.byType(AlertDialog), findsNothing);
        expect(
          find.byKey(const ValueKey('omni-picker-surface')),
          findsOneWidget,
        );
        final date = field('omni-date-input');
        final time = field('omni-time-input');
        await tester.enterText(date, '31.02.2026');
        await tester.enterText(time, '25:70');
        await tester.tap(find.byKey(const ValueKey('omni-picker-submit')));
        await tester.pump();
        expect(result, isNull);
        expect(
          find.byKey(const ValueKey('omni-picker-surface')),
          findsOneWidget,
        );
        await tester.enterText(date, '26.12.2026');
        await tester.enterText(time, '19:44');
        await tester.pumpAndSettle();
        expect(
          tester
              .widget<CalendarDatePicker>(find.byType(CalendarDatePicker))
              .initialDate,
          DateTime(2026, 12, 26),
        );
        final wheel = tester.widget<CupertinoDatePicker>(
          find.byType(CupertinoDatePicker),
        );
        expect(wheel.initialDateTime.hour, 19);
        expect(wheel.initialDateTime.minute, 44);
        await tester.tap(find.byKey(const ValueKey('omni-picker-submit')));
        await tester.pumpAndSettle();
        expect(result, DateTime(2026, 12, 26, 19, 44));
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets(
    'date-only and time-only pickers expose only the relevant controls',
    (tester) async {
      viewport(tester, const Size(390, 844));
      DateTime? pickedDate;
      TimeOfDay? pickedTime;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  TextButton(
                    onPressed: () async {
                      pickedDate = await showAppDateOnlyPicker(
                        context: context,
                        initialDate: DateTime(2026, 12, 25),
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2030),
                      );
                    },
                    child: const Text('Date'),
                  ),
                  TextButton(
                    onPressed: () async {
                      pickedTime = await showAppTimeOnlyPicker(
                        context: context,
                        initialTime: const TimeOfDay(hour: 9, minute: 0),
                      );
                    },
                    child: const Text('Time'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.text('Date'));
      await tester.pumpAndSettle();
      expect(field('omni-time-input'), findsNothing);
      expect(find.byType(CalendarDatePicker), findsOneWidget);
      await tester.enterText(field('omni-date-input'), '27.12.2026');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('omni-picker-submit')));
      await tester.pumpAndSettle();
      expect(pickedDate, DateTime(2026, 12, 27));
      await tester.tap(find.text('Time'));
      await tester.pumpAndSettle();
      expect(field('omni-date-input'), findsNothing);
      expect(find.byType(CupertinoDatePicker), findsOneWidget);
      await tester.enterText(field('omni-time-input'), '07:15');
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('omni-picker-submit')));
      await tester.pumpAndSettle();
      expect(pickedTime, const TimeOfDay(hour: 7, minute: 15));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('record card shows the actual category glyph without pill', (
    tester,
  ) async {
    viewport(tester, const Size(390, 844));
    useBrain();
    const vm = TimelineRecordRowVm(
      systemRowId: 'record001',
      businessRecordId: 'rec-1',
      rawData: {'categoryId': 1},
      title: 'Прогулка',
      subtitle: '19:12 — 19:44',
      categoryPath: 'Life',
      categoryColorArgb: 0xff478a63,
      isPlanned: false,
      isCanonicalRunning: false,
      showNotesIcon: false,
      showChecklistIcon: false,
      showParentIcon: false,
      showLinkedSubsIcon: false,
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: TimelineRecordCard(
            vm: vm,
            onStop: (_) async {},
            onDelete: (_) async {},
            onEdit: () {},
          ),
        ),
      ),
    );
    await tester.pump();
    final chip = tester.widget<CategoryBreadcrumb>(
      find.byType(CategoryBreadcrumb),
    );
    expect(chip.showPlate, isFalse);
    expect(
      tester.widget<CategoryGlyph>(find.byType(CategoryGlyph)).category.id,
      1,
    );
    expect(find.text('Прогулка'), findsOneWidget);
    expect(find.text('19:12 — 19:44'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
