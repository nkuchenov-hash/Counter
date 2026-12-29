import 'dart:convert';
import 'package:counter/data/database_service.dart';
import 'package:counter/data/models.dart';
import 'package:counter/data/local_sync/plan_mutation_outbox.dart';
import 'package:counter/data/local_sync/sync_manager.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocketbase/pocketbase.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:counter/features/notes/widgets/notes_editor_screen.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('coalescing keeps the earliest shared note merge base', () {
    const key = '_lifeosSharedEditBase';
    final a = {'notes_delta': {'blocks': ['first'], key: {'document': 'original'}}};
    final b = {'notes_delta': {'blocks': ['second'], key: {'document': 'first'}}};
    final merged = mergePlanMutationPayloads(a, b)['notes_delta'] as Map;
    expect(merged['blocks'], ['second']);
    expect((merged[key] as Map)['document'], 'original');
    expect((merged[key] as Map)['alternatives'], [{'document':'first','title':null}]);
    expect(mergePlanMutationPayloads({'title': 'A'}, {'title': 'B'}), {'title': 'B'});
  });
  test('new note shares from the still-open optimistic editor after its row arrives', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final db = DatabaseService.instance;
    const owner = 'testowner000001', row = 'testplan0000001';
    const business = 'b7dd3e75-91ad-499b-8ea0-dd44caa31234';
    const oldId = 'optimistic-$business';
    final doc = NoteDocument(blocks: [
      const NoteBlock(id: 'body', type: NoteBlockType.paragraph, text: ''),
    ]);
    final token = 'fixture.${base64Url.encode(utf8.encode(jsonEncode({
      'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
    })))}.unused';
    PlanningTask note(String id, bool synced) => PlanningTask(
      id: 0, title: 'Продукты', categoryId: 1, isDone: false, dateKey: '', order: 0,
      planRowId: business, pocketRecordId: id, isSynced: synced,
      notesDeltaJson: doc.encode(),
    );
    var gets = 0, posts = 0;
    final server = MockClient((req) async {
      if (req.url.path == '/api/lifeos/notes/share/$row') {
        if (req.method == 'GET') {
          gets++;
          return http.Response('{"active":false}', 200);
        }
        posts++;
        final data = jsonDecode(req.body) as Map;
        expect(data['title'], 'Продукты');
        expect(data['document'], doc.toJson());
        return http.Response(jsonEncode({'active':true,
          'readKey': List.filled(64,'a').join(),
          'editKey': List.filled(64,'b').join()}), 200);
      }
      return http.Response('{}', 503);
    });
    try {
      await http.runWithClient(() async {
        await db.ensurePocketBaseReady(verifyReachability: false);
        db.pocketBase.authStore.save(token, RecordModel.fromJson({'id':owner}));
        db.debugActivateRecordBrainTestHarness(userId: owner, categories: []);
        db.applyOptimisticPlanningTask(note(oldId,false));
        // Merely opening the dialog while this local draft is synchronizing
        // does not show a false HTTP 409, or attempt to publish anything.
        final before = await db.shareNoteLink(noteRowId: oldId);
        expect(before.active, isFalse);
        expect(gets, 0);
        // Keep the old editor ID throughout the transition to the saved row.
        final Future<SharedNoteLinks> enabling = db.shareNoteLink(
          noteRowId: oldId, action: 'enable', title: 'Продукты', document: doc);
        await Future<void>.delayed(const Duration(milliseconds: 150));
        db.applyOptimisticPlanningTask(note(row,true));
        db.clearOptimisticPlanningForPlanRow(oldId);
        final links = await enabling;
        expect(links.active, isTrue);
        expect(posts, 1);
        await db.shareNoteLink(noteRowId: oldId);
        expect(gets, 1);
      }, () => server);
    } finally {
      await SyncManager.instance.dispose();
      db.clearLocalStateOnSignOut();
      db.debugResetRecordBrainTestHarness();
    }
  });

  testWidgets('share is in the existing standalone note more menu', (tester) async {
    tester.view.physicalSize = const Size(360, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final oldLocale = currentLocale.value;
    currentLocale.value = 'ru';
    addTearDown(() => currentLocale.value = oldLocale);
    final title = TextEditingController(text: 'Продукты');
    addTearDown(title.dispose);
    var opened = 0;
    await tester.pumpWidget(MaterialApp(home: NotesEditorScreen(
      titleController: title, onTitleChanged: (_) {},
      onDone: () {}, pinned: false, onTogglePinned: () {},
      onDelete: () {}, onShare: () => opened++,
      content: const SizedBox.shrink(), toolbar: const SizedBox.shrink(),
    )));
    expect(find.text('Поделиться'), findsNothing);
    await tester.tap(find.byTooltip('More'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Поделиться'));
    await tester.pumpAndSettle();
    expect(opened, 1);
    expect(tester.takeException(), isNull);
  });
}
