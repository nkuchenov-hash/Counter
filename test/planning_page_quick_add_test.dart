import 'package:counter/core/app_ui_icons.dart';
import 'dart:async';
import 'dart:convert';

import 'package:counter/core/shell_layout_state.dart';
import 'package:counter/core/widgets/plan_time_task_card/plan_card_controls.dart';
import 'package:counter/data/database_service.dart';
import 'package:counter/data/local_sync/plan_mutation_outbox.dart';
import 'package:counter/data/local_sync/sync_manager.dart';
import 'package:counter/data/models.dart';
import 'package:counter/features/planning/planning_view.dart';
import 'package:counter/features/planning/widgets/planning_empty_states.dart';
import 'package:counter/features/planning/widgets/planning_quick_add_strip.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocketbase/pocketbase.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _dayKey = '2026-06-18';
final _harnessDay = DateTime(2026, 6, 18);

Future<void> _pumpPlanningPageHarness(
  WidgetTester tester, {
  required ShellLayoutController shellLayout,
}) async {
  shellLayout.applyShellFrame(1);
  await tester.pumpWidget(
    MaterialApp(
      home: ShellLayoutScope(
        controller: shellLayout,
        child: PlanningPage(
          selectedDateString: _dayKey,
          selectedDate: _harnessDay,
          isActivePlanningDay: true,
          shellTabActive: true,
          selectedCategoryId: null,
          onCategoryChanged: (_) {},
          onStartRecordFromTask:
              (_, __, ___, {String? sourcePlanPocketRecordId}) async {},
          onEditTask: (_) {},
        ),
      ),
    ),
  );
  await tester.pump();
  // Allow quick-add tag reload (SharedPreferences + fetchTags no-op without Brain).
  await tester.pump(const Duration(milliseconds: 200));
}

PlanningTask _quickAddHarnessTask({String title = 'Quick add harness task'}) {
  final start = DateTime(2026, 6, 18, 11, 0);
  final end = DateTime(2026, 6, 18, 12, 0);
  return PlanningTask(
    id: 11,
    title: title,
    categoryId: 1,
    isDone: false,
    dateKey: _dayKey,
    order: 0,
    startTime: start,
    endDateTime: end,
    planRowId: 'quick-add-harness-plan',
    pocketRecordId: 'quickaddabcdefg',
  );
}

Finder get _quickAddField => find.byWidgetPredicate(
      (w) => w is TextField && w.decoration?.hintText == 'Add a new plan',
    );

Finder get _quickAddButton => find.widgetWithIcon(FilledButton, AppUiIcons.add);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('PlanningPage quick-add contract', () {
    testWidgets('a new plan can be checked while its create request is held', (tester) async {
      const owner = 'testowner000001', cat = 'testcategory001';
      final db = DatabaseService.instance;
      final prefs = await SharedPreferences.getInstance();
      final held = Completer<http.Response>();
      final posted = Completer<Map<String, dynamic>>();
      final patched = Completer<Map<String, dynamic>>();
      Map<String, dynamic>? stored;
      final token = 'fixture.${base64Url.encode(utf8.encode(jsonEncode({
        'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
      })))}.unused';
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final shell = ShellLayoutController();
      addTearDown(() async {
        if (!held.isCompleted) held.complete(http.Response('{}', 503));
        await SyncManager.instance.dispose();
        db.clearLocalStateOnSignOut();
        db.debugResetRecordBrainTestHarness();
        debugDefaultTargetPlatformOverride = null;
        shell.dispose();
      });
      await http.runWithClient(() async {
        await db.ensurePocketBaseReady(verifyReachability: false);
        db.pocketBase.authStore.save(token, RecordModel.fromJson({'id': owner}));
        db.debugActivateRecordBrainTestHarness(userId: owner, categories: [
          CategoryRule(id: 1, name: 'Work', backendRowId: cat, normalizedId: 'work'),
        ]);
        await _pumpPlanningPageHarness(tester, shellLayout: shell);
        await tester.enterText(_quickAddField, '10:00 Fast test plan');
        await tester.tap(_quickAddButton);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 100));
        final check = find.byType(PlanCardCheckbox);
        expect(check, findsOneWidget);
        expect(tester.widget<PlanCardCheckbox>(check).toggleDoneEnabled, isTrue);
        await tester.tap(check);
        await tester.pump();
        expect(tester.widget<PlanCardCheckbox>(check).displayIsDone, isTrue);
        await tester.pump(const Duration(milliseconds: 100));
        final queue = await PlanMutationOutbox.load(prefs);
        expect(queue.any((e) => e['kind'] == PlanMutationOutbox.kindPlanUpdate &&
            (e['payload'] as Map)['is_done'] == true), isTrue);
        await tester.tap(check);
        await tester.pump();
        expect(tester.widget<PlanCardCheckbox>(check).displayIsDone, isFalse);
        await tester.pump(const Duration(milliseconds: 100));
        final latest = await PlanMutationOutbox.load(prefs);
        expect(latest.where((e) => e['kind'] == PlanMutationOutbox.kindPlanUpdate)
            .single['payload'], containsPair('is_done', false));
        expect(held.isCompleted, isFalse);
        expect(posted.isCompleted, isTrue);
        final createBody = await posted.future;
        stored = {...createBody, 'id': 'testplan0000001'};
        held.complete(http.Response(jsonEncode(stored), 200));
        for (var i = 0; i < 30 && !patched.isCompleted; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(patched.isCompleted, isTrue);
        expect(await patched.future, containsPair('is_done', false));
        for (var i = 0; i < 30 && (await PlanMutationOutbox.load(prefs)).isNotEmpty; i++) {
          await tester.pump(const Duration(milliseconds: 100));
        }
        expect(await PlanMutationOutbox.load(prefs), isEmpty);
        expect(stored, containsPair('is_done', false));
        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump(const Duration(seconds: 3));
        debugDefaultTargetPlatformOverride = null;
      }, () => MockClient((req) async {
        if (req.url.path == '/api/health') {
          return http.Response('{"code":200,"message":"ok"}', 200);
        }
        if (req.method == 'POST' && req.url.path.endsWith('/plans/records')) {
          if (!posted.isCompleted) {
            posted.complete(Map<String, dynamic>.from(jsonDecode(req.body) as Map));
          }
          return held.future;
        }
        if (req.method == 'PATCH' && req.url.path.endsWith('/plans/records/testplan0000001')) {
          final fields = Map<String, dynamic>.from(jsonDecode(req.body) as Map);
          stored = {...?stored, ...fields};
          if (!patched.isCompleted) patched.complete(fields);
          return http.Response(jsonEncode(stored), 200);
        }
        if (req.url.path.endsWith('/plans/records/testplan0000001') && stored != null) {
          return http.Response(jsonEncode(stored), 200);
        }
        if (req.url.path.endsWith('/plans/records')) {
          final items = stored == null ? [] : [stored];
          return http.Response(jsonEncode({'items': items, 'page': 1,
            'perPage': 200, 'totalItems': items.length, 'totalPages': 1}), 200);
        }
        if (req.url.path.contains('/records')) {
          return http.Response('{"items":[],"page":1,"perPage":200,"totalItems":0,"totalPages":0}', 200);
        }
        return http.Response('{}', 404);
      }));
    });
    testWidgets('quick-add chrome renders on active planning day', (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final shellLayout = ShellLayoutController();
      addTearDown(shellLayout.dispose);

      await _pumpPlanningPageHarness(tester, shellLayout: shellLayout);

      expect(tester.takeException(), isNull);
      expect(find.byType(PlanningQuickAddTagStrip), findsOneWidget);
      expect(_quickAddField, findsOneWidget);
      expect(_quickAddButton, findsOneWidget);
    });

    testWidgets('empty quick-add submit is a no-op on empty day', (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final shellLayout = ShellLayoutController();
      addTearDown(shellLayout.dispose);

      await _pumpPlanningPageHarness(tester, shellLayout: shellLayout);

      expect(find.byType(PlanningDayEmptyState), findsOneWidget);
      await tester.tap(_quickAddButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));

      expect(tester.takeException(), isNull);
      expect(find.byType(PlanningDayEmptyState), findsOneWidget);
    });

    testWidgets('typed quick-add submit does not throw without PocketBase',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final shellLayout = ShellLayoutController();
      addTearDown(shellLayout.dispose);

      await _pumpPlanningPageHarness(tester, shellLayout: shellLayout);

      await tester.enterText(_quickAddField, 'Write release notes');
      await tester.tap(_quickAddButton);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(tester.takeException(), isNull);
      expect(find.byType(PlanningPage), findsOneWidget);
      // Brain not initialized in harness — field may retain text; no network required.
      expect(find.text('Write release notes'), findsOneWidget);
    });

    testWidgets('keyboard done on quick-add field does not throw', (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final shellLayout = ShellLayoutController();
      addTearDown(shellLayout.dispose);

      await _pumpPlanningPageHarness(tester, shellLayout: shellLayout);

      await tester.enterText(_quickAddField, 'Plan from keyboard');
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(tester.takeException(), isNull);
    });

    test('new Planning subscriber gets optimistic cache as its first event', () async {
      final task = _quickAddHarnessTask(title: 'Immediate planning snapshot')
          .copyWith(
            planRowId: 'p0-immediate-snapshot',
            pocketRecordId: 'optimistic-p0-immediate-snapshot',
            isSynced: false,
          );
      DatabaseService.instance.applyOptimisticPlanningTask(task);
      addTearDown(() => DatabaseService.instance
          .clearOptimisticPlanningForPlanRow(task.planRowIdForBackend));

      // The stream must not wait for its PocketBase network pump to finish.
      final first = await DatabaseService.instance
          .planningStream(_harnessDay, listenToGlobalPlanningRefresh: false)
          .first
          .timeout(const Duration(milliseconds: 300));
      expect(first.any((t) => t.title == task.title), isTrue);
    });

    testWidgets('optimistic quick-add task renders in day list shell',
        (tester) async {
      tester.view.physicalSize = const Size(900, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      DatabaseService.instance.applyOptimisticPlanningTask(
        _quickAddHarnessTask(),
      );
      addTearDown(
        () => DatabaseService.instance.clearOptimisticPlanningForPlanRow(
          'quick-add-harness-plan',
        ),
      );

      final shellLayout = ShellLayoutController();
      addTearDown(shellLayout.dispose);

      await _pumpPlanningPageHarness(tester, shellLayout: shellLayout);

      expect(tester.takeException(), isNull);
      expect(find.byType(PlanningDayEmptyState), findsNothing);
      expect(find.text('Quick add harness task'), findsWidgets);
      expect(find.byType(PlanningQuickAddTagStrip), findsOneWidget);
    });
  });
}
