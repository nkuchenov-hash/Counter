import 'dart:io';

import 'package:counter/core/shell_layout_state.dart';
import 'package:counter/data/database_service.dart';
import 'package:counter/data/models.dart';
import 'package:counter/features/lists/lists_view.dart';
import 'package:counter/features/notes/widgets/notes_library_body.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'notes/fixtures/notes_glm_library_parity_fixture.dart';
import 'notes/fixtures/notes_glm_parity_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('hidden Notes ignores plan refresh and catches up on return', (tester) async {
    SharedPreferences.setMockInitialValues({});
    final db = DatabaseService.instance;
    db.clearLocalStateOnSignOut();
    final shell = ShellLayoutController()..applyShellFrame(3);
    final active = ValueNotifier<int>(3);
    addTearDown(shell.dispose);
    addTearDown(active.dispose);
    PlanningTask note(String id) => PlanningTask(id: 0, title: id, categoryId: 1,
      dateKey: '', planRowId: id);
    db.applyOptimisticPlanningTask(note('First note'));
    await tester.pumpWidget(MaterialApp(home: ShellLayoutScope(controller: shell,
      child: ListsPage(activeTab: active))));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(NotesLibraryBody), findsOneWidget);
    active.value = 1;
    await tester.pump();
    final before = tester.widget<NotesLibraryBody>(find.byType(NotesLibraryBody));
    db.applyOptimisticPlanningTask(note('Second note'));
    db.notifyPlanningRefresh(scheduleNetworkRefresh: false, immediateLocal: true);
    await tester.pump();
    expect(tester.widget<NotesLibraryBody>(find.byType(NotesLibraryBody)), same(before));
    active.value = 3;
    await tester.pump();
    await tester.pump();
    expect(tester.widget<NotesLibraryBody>(find.byType(NotesLibraryBody))
        .tasks.map((task) => task.title), contains('Second note'));
    await tester.pumpWidget(const SizedBox.shrink());
    db.clearLocalStateOnSignOut();
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pump(const Duration(seconds: 3));
  });

  test('Notes sort never decodes documents inside its comparator', () {
    final source = File('lib/features/lists/lists_view.dart').readAsStringSync();
    final start = source.indexOf('void _notesLibrarySort(');
    final end = source.indexOf('void _openNoteEditor(', start);
    expect(start, greaterThanOrEqualTo(0));
    expect(end, greaterThan(start));
    final sort = source.substring(start, end);
    final comparator = sort.substring(sort.indexOf('list.sort('));
    expect(sort.substring(0, sort.indexOf('list.sort(')), contains('isNotePinned(task)'));
    expect(comparator, isNot(contains('isNotePinned(')));
    expect(comparator, isNot(contains('parseNoteDocument(')));
    final build = source.substring(source.indexOf('Widget build(BuildContext context) {'));
    expect(build, isNot(contains('_groupByCategoryPath(forGrouping)')));
  });

  group('Notes GLM visual parity fixtures', () {
    testWidgets('editor fixture renders at 1156x821', (tester) async {
      tester.view.physicalSize = kNotesGlmParityViewport;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(home: NotesGlmParityFixture()),
      );
      await tester.pump();
      expect(find.byKey(kNotesGlmParityCaptureKey), findsOneWidget);
      expect(find.text('Weekly intentions'), findsOneWidget);
    });

    testWidgets('library fixture renders at 1156x821', (tester) async {
      tester.view.physicalSize = kNotesGlmParityViewport;
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        const MaterialApp(home: NotesGlmLibraryParityFixture()),
      );
      await tester.pump();
      expect(find.byKey(kNotesGlmLibraryParityCaptureKey), findsOneWidget);
      expect(find.text('Broken links on the website'), findsOneWidget);
    });

    test('production PNG artifacts exist (run capture_notes_glm_main.dart)', () {
      expect(
        File('test/fixtures/notes_glm_production_editor_capture.png').existsSync(),
        isTrue,
        reason:
            'Run: flutter run -d windows -t scripts/manual/capture_notes_glm_main.dart',
      );
      expect(
        File('test/fixtures/notes_glm_production_library_capture.png')
            .existsSync(),
        isTrue,
        reason:
            'Run: flutter run -d windows -t scripts/manual/capture_notes_glm_main.dart',
      );
    });
  });
}
