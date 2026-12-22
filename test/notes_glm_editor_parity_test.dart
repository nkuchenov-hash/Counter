import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'notes/fixtures/notes_glm_library_parity_fixture.dart';
import 'notes/fixtures/notes_glm_parity_fixture.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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
