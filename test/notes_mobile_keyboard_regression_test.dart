import 'dart:convert';
import 'package:counter/data/database_service.dart';
import 'package:counter/data/models.dart';
import 'package:counter/data/local_sync/plan_mutation_outbox.dart';
import 'package:counter/data/local_sync/sync_manager.dart';
import 'package:counter/features/notes/note_editor_page.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocketbase/pocketbase.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:counter/features/notes/widgets/notes_canonical_components.dart';
import 'package:counter/features/notes/widgets/notes_editor_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Notes Done keeps the editable draft when the journal fails', (tester) async {
    tester.view.physicalSize = const Size(1200, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    SharedPreferences.setMockInitialValues({'plan_mutation_outbox_v1': '{invalid'});
    final db = DatabaseService.instance;
    const owner = 'testowner000001', row = 'testplan0000001', cat = 'testcategory001';
    final token = 'fixture.${base64Url.encode(utf8.encode(jsonEncode({
      'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
    })))}.unused';
    final task = PlanningTask(id: 1, title: 'Saved title', categoryId: 1,
      isDone: false, dateKey: '', order: 0, planRowId: 'business-note',
      pocketRecordId: row, notesDeltaJson: NoteDocument(blocks: [
        const NoteBlock(id: 'body', type: NoteBlockType.paragraph, text: 'Body'),
      ]).encode());
    await http.runWithClient(() async {
      await tester.runAsync(() async {
        await db.ensurePocketBaseReady(verifyReachability: false);
        db.pocketBase.authStore.save(token, RecordModel.fromJson({'id': owner}));
        db.debugActivateRecordBrainTestHarness(userId: owner, categories: [
          CategoryRule(id: 1, name: 'Notes', backendRowId: cat, normalizedId: 'notes'),
        ]);
        db.applyOptimisticPlanningTask(task);
        db.clearOptimisticPlanningForPlanRow(row);
      });
      await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(
        builder: (context) => TextButton(
          onPressed: () => showNoteEditorPage(context: context, task: task),
          child: const Text('Open note'),
        ),
      ))));
      await tester.tap(find.text('Open note'));
      await tester.pumpAndSettle();
      expect(find.byType(NoteEditorPage), findsOneWidget);
      final title = find.byKey(const ValueKey('notes-editor-title'));
      await tester.enterText(title, 'Unsaved revision');
      await tester.pump();
      await tester.tap(find.byTooltip('Done'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.byType(NoteEditorPage), findsOneWidget);
      expect(tester.widget<TextField>(title).controller?.text, 'Unsaved revision');
      expect(db.getCachedPlanningTaskForEdit(row)?.title, 'Saved title');
      // Recover the mock store and retry the same draft, without retyping.
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('plan_mutation_outbox_v1', '[]');
      await tester.tap(find.byTooltip('Done'));
      await tester.pump();
      for (var frame = 0; frame < 5 && find.byType(NoteEditorPage).evaluate().isNotEmpty; frame++) {
        await tester.pump(const Duration(milliseconds: 300));
      }
      expect(find.byType(NoteEditorPage), findsNothing);
      final pending = await PlanMutationOutbox.load(prefs);
      expect(pending.single['payload'], containsPair('title', 'Unsaved revision'));
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.runAsync(() async {
        await SyncManager.instance.dispose();
        db.clearLocalStateOnSignOut();
        db.debugResetRecordBrainTestHarness();
      });
    }, () => MockClient((req) async => http.Response('{}', 503)));
  });

  Widget editor({
    required TextEditingController title,
    required TextEditingController body,
    required FocusNode bodyFocus,
  }) {
    return MaterialApp(
      theme: ThemeData.dark(),
      home: NotesEditorScreen(
        titleController: title,
        onTitleChanged: (_) {},
        onDone: () {},
        pinned: false,
        onTogglePinned: () {},
        onDelete: () {},
        content: SelectionArea(
          child: ReorderableListView(
            key: const ValueKey('notes-test-content'),
            padding: EdgeInsets.zero,
            buildDefaultDragHandles: false,
            onReorder: (_, __) {},
            children: [
              for (var index = 0; index < 3; index++)
                SizedBox(
                  key: ValueKey('spacer-$index'),
                  height: 72,
                ),
              NotesTextBlock(
                key: const ValueKey('body-item'),
                controller: body,
                focusNode: bodyFocus,
                state: NotesBlockState.active,
                textFieldKey: const ValueKey('body-field'),
              ),
            ],
          ),
        ),
        toolbar: const SizedBox(
          key: ValueKey('notes-test-toolbar'),
          height: 48,
        ),
      ),
    );
  }

  void simulateTyping(TextEditingController body, String text) {
    body.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  }

  testWidgets('short mobile web viewport keeps Notes typing visible', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final title = TextEditingController(text: 'Title');
    final body = TextEditingController(text: 'Body');
    final bodyFocus = FocusNode();
    addTearDown(title.dispose);
    addTearDown(body.dispose);
    addTearDown(bodyFocus.dispose);

    await tester.pumpWidget(
      editor(title: title, body: body, bodyFocus: bodyFocus),
    );
    expect(find.byKey(const ValueKey('body-field')), findsOneWidget);
    bodyFocus.requestFocus();
    await tester.pumpAndSettle();

    tester.view.physicalSize = const Size(390, 430);
    await tester.pumpAndSettle();
    simulateTyping(
      body,
      'Body typing after keyboard resize\nsecond line\nthird line\nfourth line',
    );
    await tester.pumpAndSettle();

    // With a fixed title the body may initially be below the visible area
    // in a short viewport. The block must stay reachable by scrolling; do
    // not animate/collapse the entire editor whenever the keyboard opens.
    await tester.ensureVisible(find.byKey(const ValueKey('body-field')));
    await tester.pumpAndSettle();
    final contentRect = tester.getRect(
      find.byKey(const ValueKey('notes-test-content')),
    );
    final fieldRect = tester.getRect(find.byKey(const ValueKey('body-field')));
    expect(contentRect.height, greaterThan(0));
    // A short keyboard viewport is a one-way transition to the compact
    // title header. Typing in the body must retain enough visible space.
    expect(
      find.byKey(const ValueKey('notes-editor-title-collapsed-for-keyboard')),
      findsOneWidget,
    );
    expect(fieldRect.top, lessThan(430));
    expect(fieldRect.bottom, lessThanOrEqualTo(430));
    expect(find.byKey(const ValueKey('notes-test-toolbar')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('large native keyboard keeps Notes typing visible', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);

    final title = TextEditingController(text: 'Title');
    final body = TextEditingController(text: 'Body');
    final bodyFocus = FocusNode();
    addTearDown(title.dispose);
    addTearDown(body.dispose);
    addTearDown(bodyFocus.dispose);

    await tester.pumpWidget(
      editor(title: title, body: body, bodyFocus: bodyFocus),
    );
    expect(find.byKey(const ValueKey('body-field')), findsOneWidget);
    bodyFocus.requestFocus();
    await tester.pumpAndSettle();

    tester.view.viewInsets = const FakeViewPadding(bottom: 380);
    await tester.pumpAndSettle();
    simulateTyping(
      body,
      'Body typing with native keyboard\nsecond line\nthird line\nfourth line',
    );
    await tester.pumpAndSettle();

    // With a fixed title the body may initially be below the visible area
    // in a short viewport. The block must stay reachable by scrolling; do
    // not animate/collapse the entire editor whenever the keyboard opens.
    await tester.ensureVisible(find.byKey(const ValueKey('body-field')));
    await tester.pumpAndSettle();
    final contentRect = tester.getRect(
      find.byKey(const ValueKey('notes-test-content')),
    );
    final fieldRect = tester.getRect(find.byKey(const ValueKey('body-field')));
    const visibleBottom = 844.0 - 380.0;
    expect(contentRect.height, greaterThan(0));
    // A short keyboard viewport is a one-way transition to the compact
    // title header. Typing in the body must retain enough visible space.
    expect(
      find.byKey(const ValueKey('notes-editor-title-collapsed-for-keyboard')),
      findsOneWidget,
    );
    expect(fieldRect.top, lessThan(visibleBottom));
    expect(fieldRect.bottom, lessThanOrEqualTo(visibleBottom));
    expect(find.byKey(const ValueKey('notes-test-toolbar')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
