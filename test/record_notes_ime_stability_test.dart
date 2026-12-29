import 'dart:io';
import 'package:counter/data/models.dart';
import 'package:counter/features/shared/edit_sheet/parallel_record_panels.dart';
import 'package:counter/data/database_service.dart';
import 'package:counter/features/notes/notes_editor_document_controller.dart';
import 'package:counter/features/notes/note_editor_page.dart';
import 'package:counter/features/notes/notes_image_tools.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:counter/features/notes/widgets/note_editor_block_widgets.dart';
import 'package:counter/features/notes/notes_figma_tokens.dart';
import 'package:counter/features/shared/edit_sheet/record_edit_save_policy.dart';
import 'package:counter/features/shared/edit_sheet/sheet_autosave_gate.dart';
import 'package:counter/features/notes/widgets/notes_canonical_components.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  testWidgets('parallel activities track visible Brain changes without polling', (tester) async {
    await initializeDateFormatting();
    final db = DatabaseService.instance;
    const owner = 'testowner000001', parent = 'testparent00001', business = 'parent-biz';
    db.debugActivateRecordBrainTestHarness(userId: owner, categories: []);
    addTearDown(db.debugResetRecordBrainTestHarness);
    final tab = TabController(length: 2, initialIndex: 1, vsync: tester);
    final scroll = ScrollController();
    addTearDown(tab.dispose);
    addTearDown(scroll.dispose);
    db.debugSeedFlatRecordRowForTest({'id': parent, 'record_id': business, 'user_id': owner});
    void seed(String id, String title, String rowOwner, String link, {bool ended = false}) {
      db.debugSeedFlatRecordRowForTest({'id': id, 'record_id': 'biz-$id', 'user_id': rowOwner,
        'parent_id': link, 'title': title, 'status': ended ? 'stopped' : 'running',
        'start_time': '2026-12-24T10:00:00Z', if (ended) 'end_time': '2026-12-24T10:10:00Z'});
    }
    seed('testchild000001', 'Cached child', owner, business);
    seed('testchild000002', 'Other account', 'other-owner', business);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ParallelActivitiesTab(
      parentRecord: TimelineRecord(id: parent, title: 'Parent'),
      scrollController: scroll, categoryId: null, tabController: tab,
    ))));
    expect(find.text('Cached child'), findsOneWidget);
    expect(find.text('Other account'), findsNothing);
    seed('testchild000003', 'New child', owner, parent, ended: true);
    db.debugNotifyTimelineForTest();
    await tester.pump();
    expect(find.text('New child'), findsOneWidget);
    tab.index = 0;
    seed('testchild000004', 'Hidden change', owner, business);
    db.debugNotifyTimelineForTest();
    await tester.pump();
    expect(find.text('Hidden change'), findsNothing);
    tab.index = 1;
    await tester.pump();
    expect(find.text('Hidden change'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('reading media has no empty caption space; captions remain editable', (tester) async {
    final caption = TextEditingController();
    var deletes = 0;
    addTearDown(caption.dispose);
    Widget media(NotesBlockState state) => MaterialApp(
      home: Scaffold(body: NotesMediaBlock(
        kind: NotesMediaKind.image,
        media: const SizedBox(height: 120),
        state: state,
        compactCaption: true,
        captionController: caption,
        onTap: () {},
        onDelete: () => deletes++,
      )),
    );
    await tester.pumpWidget(media(NotesBlockState.defaultState));
    expect(find.byKey(const ValueKey('notes-media-caption')), findsNothing);
    final frame = find.byKey(const ValueKey('notes-media-frame'));
    expect(tester.getSize(frame).height, 120);
    final menu = find.byKey(const ValueKey('notes-media-menu'));
    expect(menu, findsNothing);
    expect(find.byKey(const ValueKey('notes-media-delete')), findsNothing);
    await tester.tap(frame);
    await tester.pumpWidget(media(NotesBlockState.active));
    expect(menu, findsOneWidget);
    expect(tester.getSize(frame).height, 120);
    expect(find.byKey(const ValueKey('notes-media-caption')), findsNothing);
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('notes-media-delete')));
    await tester.pumpAndSettle();
    expect(deletes, 1);
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('notes-media-add-caption')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('notes-media-caption')), findsOneWidget);
    caption.text = 'Photo caption';
    await tester.pumpWidget(media(NotesBlockState.defaultState));
    expect(find.byKey(const ValueKey('notes-media-caption')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('production embedded Android editor supports tapping blank space after photo and deleting photo', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final db = DatabaseService.instance;
    db.debugActivateRecordBrainTestHarness(userId: 'testuserbrain01', categories: []);
    addTearDown(db.debugResetRecordBrainTestHarness);
    const doc = NoteDocument(blocks: [
      NoteBlock(id: 'image', type: NoteBlockType.image),
    ]);
    NoteDocument current = doc;
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(platform: TargetPlatform.android),
      home: Scaffold(body: SizedBox(height: 650, child: NoteEditorPage(
        task: PlanningTask(id: 0, planRowId: 'production-media-test', title: 'Record',
          categoryId: CategoryRule.uncategorizedSyntheticId, dateKey: '2026-11-29'),
        inlineBodyOnly: true, initialDocument: doc,
        onDocumentChanged: (value) => current = value,
      ))),
    ));
    await tester.pump();
    expect(find.byKey(const ValueKey('notes-media-caption')), findsNothing);
    final blank = find.byKey(const ValueKey('notes-continue-after-image'));
    expect(blank, findsOneWidget);
    await tester.tap(blank);
    await tester.pump();
    await tester.pump();
    expect(current.blocks[1].type, NoteBlockType.paragraph);
    final input = find.byType(EditableText);
    expect(input, findsOneWidget);
    await tester.enterText(input, 'After photo');
    await tester.pump();
    expect(current.blocks[1].effectiveText, 'After photo');
    final menu = find.byKey(const ValueKey('notes-media-menu'));
    expect(menu, findsNothing);
    await tester.tap(find.byKey(const ValueKey('notes-media-frame')));
    await tester.pumpAndSettle();
    expect(menu, findsOneWidget);
    expect(find.byKey(const ValueKey('notes-media-delete')), findsNothing);
    await tester.tap(menu);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('notes-media-delete')));
    await tester.pumpAndSettle();
    expect(current.blocks.any((b) => b.id == 'image'), isFalse);
    expect(current.blocks.single.effectiveText, 'After photo');
    await tester.pumpWidget(const SizedBox());
  });

  test('writing after the photo inserts a paragraph at the intended position', () {
    const photo = NoteBlock(id: 'image', type: NoteBlockType.image, imageData: 'lifeos-local-image:v1:example.jpg');
    final editor = NotesEditorDocumentController(const NoteDocument(blocks: [
      NoteBlock(id: 'before', type: NoteBlockType.paragraph, text: 'Before'),
      photo,
      NoteBlock(id: 'another-photo', type: NoteBlockType.image, imageData: 'lifeos-local-image:v1:other.jpg'),
    ]));
    final inserted = editor.insertAfter('image', NoteBlockType.paragraph);
    expect(inserted.changed, isTrue);
    expect(inserted.focusBlockId, isNotNull);
    expect(editor.document.blocks[1].id, 'image');
    expect(editor.document.blocks[2].type, NoteBlockType.paragraph);
    expect(editor.document.blocks[3].id, 'another-photo');
    final id = inserted.focusBlockId!;
    editor.applyTextInput(id, 'After', const TextSelection.collapsed(offset: 5));
    expect(editor.document.blocks[2].effectiveText, 'After');
  });

  test('ordinary text edits never enqueue another local photo journal write', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    const photo = NoteBlock(id: 'image', type: NoteBlockType.image,
      imageData: 'lifeos-local-image:v1:example.jpg');
    final journal = RecordLocalPhotoJournal(prefs, 'typing-photo-test');
    NoteDocument draft(String text) => NoteDocument(blocks: [
      const NoteBlock(id: 'before', type: NoteBlockType.paragraph, text: 'Before'),
      photo,
      NoteBlock(id: 'after', type: NoteBlockType.paragraph, text: text),
    ]);
    journal.save(draft(''));
    await journal.pending;
    final pending = journal.pending;
    for (var i = 0; i < 100; i++) {
      journal.save(draft('typed $i'));
      expect(identical(journal.pending, pending), isTrue);
    }
    journal.save(draft('typed').copyWith(blocks: [photo]));
    expect(identical(journal.pending, pending), isFalse);
    await journal.pending;
    expect(RecordLocalPhotoJournal(prefs, 'typing-photo-test')
        .restore(NoteDocument(blocks: [photo])).blocks.single.id, 'image');
  });

  test('record rich note survives timeline projection, reopen and format-only changes', () {
    final db = DatabaseService.instance;
    const owner = 'testuserbrain01';
    const recordId = '11111111-2222-4333-8444-555555555555';
    const photo = 'lifeos-local-image:v1:12345678-1234-1234-1234-123456789abc.jpg';
    const document = NoteDocument(blocks: [
      NoteBlock(id: 'head', type: NoteBlockType.heading, text: 'Heading', level: 2),
      NoteBlock(id: 'before', type: NoteBlockType.paragraph, text: 'Bold', bold: true),
      NoteBlock(id: 'photo', type: NoteBlockType.image, imageData: photo),
      NoteBlock(id: 'after', type: NoteBlockType.paragraph, text: 'Italic', italic: true),
      NoteBlock(id: 'list', type: NoteBlockType.bulletedList, text: 'Item'),
    ]);
    final raw = <String, dynamic>{
      'id': 'recpbrow0000001',
      'record_id': recordId,
      'user_id': owner,
      'title': 'Rich note',
      'status': 'completed',
      'start_time': '2026-07-08T13:00:00.000Z',
      'end_time': '2026-07-08T14:00:00.000Z',
      'note': document.toPlainText(),
      'notes_delta': document.toJson(),
      'updated': '2026-07-08 14:01:00.000Z',
    };
    db.debugActivateRecordBrainTestHarness(userId: owner, categories: []);
    addTearDown(db.debugResetRecordBrainTestHarness);
    db.debugSeedFlatRecordRowForTest(raw);
    final day = DateTime.utc(2026, 7, 8);
    final projected = db.peekTimelineRecordsForDate(day)
        .singleWhere((r) => r['record_id'] == recordId);
    final reopened = TimelineRecord.fromMap(projected);
    expect(projected['updated'], raw['updated']);
    final restored = NoteDocument.tryParse(
      notesDeltaJson: reopened.notesDeltaJson,
      notesPlain: reopened.note,
    );
    expect(restored.toJson(), document.toJson());
    expect(restored.blocks.map((b) => b.id), ['head', 'before', 'photo', 'after', 'list']);
    expect(restored.blocks[1].effectiveRuns.first.marks.bold, isTrue);
    expect(restored.blocks[3].effectiveRuns.first.marks.italic, isTrue);
    expect(restored.blocks[2].imageData, photo);

    // Optimistic cache strings and PocketBase JSON objects are equivalent.
    expect(RecordServiceExtension.debugFlatTimelineVisuallyEquivalent(
      raw, {...raw, 'notes_delta': document.encode()}), isTrue);
    final changed = document.copyWith(blocks: [
      document.blocks[0],
      document.blocks[1].copyWith(bold: false),
      document.blocks[2],
      document.blocks[3],
      document.blocks[4],
    ]);
    expect(changed.toPlainText(), document.toPlainText());
    expect(RecordServiceExtension.debugFlatTimelineVisuallyEquivalent(
      raw, {...raw, 'notes_delta': changed.toJson()}), isFalse);
    final moved = document.copyWith(blocks: [
      document.blocks[0], document.blocks[1], document.blocks[3],
      document.blocks[4], document.blocks[2],
    ]);
    expect(RecordServiceExtension.debugFlatTimelineVisuallyEquivalent(
      raw, {...raw, 'notes_delta': moved.toJson()}), isFalse);
    expect(RecordServiceExtension.debugFlatTimelineVisuallyEquivalent(
      raw, {...raw, 'notes_delta': null}), isFalse);
  });

  test('record local photo association survives stale remote reopen and deletion', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    const ref = 'lifeos-local-image:v1:12345678-1234-1234-1234-123456789abc.jpg';
    const base = NoteDocument(blocks: [
      NoteBlock(id: 'before', type: NoteBlockType.paragraph, text: 'before'),
      NoteBlock(id: 'after', type: NoteBlockType.paragraph, text: 'after'),
    ]);
    final edited = base.copyWith(blocks: [
      base.blocks.first,
      const NoteBlock(id: 'photo', type: NoteBlockType.image, imageData: ref),
      base.blocks.last,
    ]);
    final first = RecordLocalPhotoJournal(prefs, 'test-record');
    first.save(edited);
    await first.pending;
    final reopened = RecordLocalPhotoJournal(prefs, 'test-record');
    final restored = reopened.restore(base);
    expect(restored.blocks.map((b) => b.id), ['before', 'photo', 'after']);
    expect(restored.blocks[1].imageData, ref);
    reopened.save(base);
    await reopened.pending;
    expect(RecordLocalPhotoJournal(prefs, 'test-record').restore(edited)
        .blocks.map((b) => b.id), ['before', 'after']);
    expect(RecordLocalPhotoJournal(prefs, 'different-record').restore(base).blocks.length, 2);
  });

  TestWidgetsFlutterBinding.ensureInitialized();

  group('Embedded Record Notes Android IME geometry', () {
    test('preserves compact sheet while Gboard still owns the keyboard', () {
      expect(
        recordNotesShouldUseCompactChrome(
          notesFocused: false,
          notesImeSessionActive: true,
          keyboardInset: 370,
        ),
        isTrue,
      );
    });

    test('restores record fields after focus and keyboard are both gone', () {
      expect(
        recordNotesShouldUseCompactChrome(
          notesFocused: false,
          notesImeSessionActive: true,
          keyboardInset: 0,
        ),
        isFalse,
      );
    });

    test('does not hide record fields for an unrelated keyboard', () {
      expect(
        recordNotesShouldUseCompactChrome(
          notesFocused: false,
          notesImeSessionActive: false,
          keyboardInset: 370,
        ),
        isFalse,
      );
    });

    test('editing without a visible keyboard also keeps compact mode', () {
      expect(
        recordNotesShouldUseCompactChrome(
          notesFocused: true,
          notesImeSessionActive: false,
          keyboardInset: 0,
        ),
        isTrue,
      );
    });
  });

  test('three Android Notes lines keep one mounted editing block', () {
    const id = 'active-record-notes-block';
    final editor = NotesEditorDocumentController(
      const NoteDocument(blocks: [
        NoteBlock(id: id, type: NoteBlockType.paragraph),
      ]),
    );
    final lines = <String>[
      'Первая строка',
      'Первая строка\nВторая строка',
      'Первая строка\nВторая строка\nТретья строка',
      'Первая строка\nВторая строка\nТретья строка\nЧетвёртая',
    ];
    for (final text in lines) {
      final mutation = editor.applyTextInput(
        id,
        text,
        TextSelection.collapsed(offset: text.length),
        preserveLineBreaks: true,
      );
      expect(mutation.changed, isTrue);
      expect(mutation.requiresRebuild, isFalse);
      expect(mutation.focusBlockId, isNull);
      expect(editor.visibleBlocks, hasLength(1));
      expect(editor.visibleBlocks.single.id, id);
      expect(editor.visibleBlocks.single.effectiveText, text);
      expect(editor.activeBlockId, id);
    }
  });

  testWidgets('active marker never stretches to the third text line', (tester) async {
    final controller = TextEditingController(text: 'One\nTwo\nThree');
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SizedBox(
            width: 390,
            child: NotesTextBlock(
              controller: controller,
              state: NotesBlockState.active,
            ),
          ),
        ),
      ),
    );
    final marker = find.byKey(const ValueKey('notes-active-indicator'));
    expect(marker, findsOneWidget);
    expect(tester.getSize(marker).height, NotesFigmaTokens.bodySize);
    expect(tester.getSize(find.byType(NotesTextBlock)).height,
        greaterThan(NotesFigmaTokens.bodyLineHeight * 3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('real embedded Notes field survives 4 lines without losing EditableText', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const blockId = 'android-record-ime-field';
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData(platform: TargetPlatform.android),
        home: Scaffold(
          body: SizedBox(
            height: 650,
            child: NoteEditorPage(
              task: PlanningTask(
                id: 0,
                planRowId: 'record-typing-regression',
                title: 'Record',
                categoryId: CategoryRule.uncategorizedSyntheticId,
                dateKey: '2026-11-14',
              ),
              parityPreview: true,
              inlineBodyOnly: true,
              initialDocument: const NoteDocument(blocks: [
                NoteBlock(id: blockId, type: NoteBlockType.paragraph, text: 'Начало'),
              ]),
            ),
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.tap(find.byType(NotesEditorBlockItem).first);
    await tester.pump();

    final field = find.byKey(const ValueKey('notes-block-field-$blockId'));
    expect(field, findsOneWidget);
    final editable = find.descendant(of: field, matching: find.byType(EditableText));
    final originalEditable = tester.state<EditableTextState>(editable);
    for (final text in [
      'Первая строка',
      'Первая строка\nВторая',
      'Первая строка\nВторая\nТретья',
      'Первая строка\nВторая\nТретья\nЧетвёртая',
    ]) {
      await tester.enterText(field, text);
      await tester.pump();
      expect(field, findsOneWidget);
      expect(tester.state<EditableTextState>(editable), same(originalEditable));
      expect(tester.widget<TextField>(field).controller!.text, text);
      expect(tester.takeException(), isNull);
    }
  });

  test('Body Enter and blank line format only the caret paragraph', () {
    const body = 'Первая\nВторая\n\nТретья';
    final editor = NotesEditorDocumentController(const NoteDocument(blocks: [
      NoteBlock(id: 'heading', type: NoteBlockType.heading, level: 1,
          text: 'Название'),
      NoteBlock(id: 'body', type: NoteBlockType.paragraph, text: body),
    ]));
    final result = editor.convertCurrentLine('body',
      TextSelection.collapsed(offset: body.length),
      NotesBlockConversion.bulletedList,
    );
    expect(result.changed, isTrue);
    expect(editor.visibleBlocks, hasLength(3));
    expect(editor.visibleBlocks[0].type, NoteBlockType.heading);
    expect(editor.visibleBlocks[1].id, 'body');
    expect(editor.visibleBlocks[1].effectiveText, 'Первая\nВторая\n');
    expect(editor.visibleBlocks[1].type, NoteBlockType.paragraph);
    expect(editor.visibleBlocks[2].effectiveText, 'Третья');
    expect(editor.visibleBlocks[2].type, NoteBlockType.bulletedList);
    expect(result.focusBlockId, editor.visibleBlocks.last.id);
    // Earlier Body stays one mounted block rather than three padded rows.
    expect(editor.visibleBlocks.where((b) => b.type == NoteBlockType.paragraph), hasLength(1));
  });

  test('two Enter presses then List keeps earlier Body and adds one item', () {
    const text = 'One\nTwo\n\n';
    final editor = NotesEditorDocumentController(const NoteDocument(blocks: [
      NoteBlock(id: 'body', type: NoteBlockType.paragraph, text: text),
    ]));
    final mutation = editor.convertCurrentLine(
      'body',
      const TextSelection.collapsed(offset: text.length),
      NotesBlockConversion.bulletedList,
    );
    expect(mutation.changed, isTrue);
    expect(editor.visibleBlocks, hasLength(2));
    expect(editor.visibleBlocks.first.id, 'body');
    expect(editor.visibleBlocks.first.effectiveText, 'One\nTwo\n');
    expect(editor.visibleBlocks.first.type, NoteBlockType.paragraph);
    expect(editor.visibleBlocks.last.effectiveText, isEmpty);
    expect(editor.visibleBlocks.last.type, NoteBlockType.bulletedList);
    expect(mutation.focusBlockId, editor.visibleBlocks.last.id);
    final repeat = editor.convertCurrentLine(
      editor.visibleBlocks.last.id,
      const TextSelection.collapsed(offset: 0),
      NotesBlockConversion.bulletedList,
    );
    expect(repeat.changed, isFalse);
    expect(editor.visibleBlocks, hasLength(2));
  });

  test('styling a middle line preserves both adjacent paragraphs', () {
    const text = 'Top\nMiddle\nBottom';
    final editor = NotesEditorDocumentController(const NoteDocument(blocks: [
      NoteBlock(id: 'body', type: NoteBlockType.paragraph, text: text),
    ]));
    final change = editor.convertCurrentLine(
      'body',
      const TextSelection.collapsed(offset: 7),
      NotesBlockConversion.numberedList,
    );
    expect(change.changed, isTrue);
    expect(editor.visibleBlocks.map((b) => b.effectiveText).toList(),
        ['Top', 'Middle', 'Bottom']);
    expect(editor.visibleBlocks.map((b) => b.type).toList(), [
      NoteBlockType.paragraph,
      NoteBlockType.numberedList,
      NoteBlockType.paragraph,
    ]);
  });

  test('Android heading and body vertical gap stays compact', () {
    expect(NotesFigmaTokens.nativeParagraphVerticalPadding, lessThan(8));
    expect(NotesFigmaTokens.nativeSectionGap, lessThan(10));
    expect(
      NotesFigmaTokens.bodyLineHeight +
          NotesFigmaTokens.nativeParagraphVerticalPadding * 2,
      lessThanOrEqualTo(40),
    );
  });

  test('heading Enter creates independent Body, preserving H1 formatting', () {
    const headingId = 'heading-before-enter';
    final editor = NotesEditorDocumentController(
      const NoteDocument(blocks: [
        NoteBlock(
          id: headingId,
          type: NoteBlockType.heading,
          level: 1,
          text: 'Заголовок',
        ),
      ]),
    );
    final text = 'Заголовок\n';
    editor.applyTextInput(
      headingId,
      text,
      TextSelection.collapsed(offset: text.length),
      preserveLineBreaks: true,
    );
    final split = editor.splitEmbeddedLineBreak(
      headingId,
      TextSelection.collapsed(offset: text.length),
    );
    expect(split.changed, isTrue);
    expect(split.focusBlockId, isNot(headingId));
    expect(editor.visibleBlocks, hasLength(2));
    expect(editor.visibleBlocks.first.id, headingId);
    expect(editor.visibleBlocks.first.type, NoteBlockType.heading);
    expect(editor.visibleBlocks.first.level, 1);
    expect(editor.visibleBlocks.first.effectiveText, 'Заголовок');
    final body = editor.visibleBlocks.last;
    expect(body.type, NoteBlockType.paragraph);
    expect(body.effectiveText, isEmpty);

    // Styling the new line must never change its preceding heading.
    editor.convertBlock(body.id, NotesBlockConversion.h2);
    expect(editor.visibleBlocks.first.type, NoteBlockType.heading);
    expect(editor.visibleBlocks.first.level, 1);
    editor.convertBlock(body.id, NotesBlockConversion.body);
    expect(editor.visibleBlocks.first.level, 1);
    expect(editor.visibleBlocks.last.type, NoteBlockType.paragraph);
  });

  testWidgets('embedded Android heading Enter focuses Body after IME settles',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const headingId = 'record-heading-single-tap';
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(platform: TargetPlatform.android),
      home: Scaffold(
        body: SizedBox(
          height: 650,
          child: NoteEditorPage(
            task: PlanningTask(
              id: 0,
              planRowId: 'heading-single-tap-test',
              title: 'Record',
              categoryId: CategoryRule.uncategorizedSyntheticId,
              dateKey: '2026-11-15',
            ),
            parityPreview: true,
            inlineBodyOnly: true,
            initialDocument: const NoteDocument(blocks: [
              NoteBlock(
                id: headingId,
                type: NoteBlockType.heading,
                level: 1,
                text: 'Заголовок',
              ),
            ]),
          ),
        ),
      ),
    ));
    await tester.pump();
    final headingField =
        find.byKey(const ValueKey('notes-block-field-$headingId'));
    // Before the first tap the block must ALREADY be a native TextField.
    expect(headingField, findsOneWidget);
    await tester.tap(headingField);
    await tester.pump();
    expect(tester.widget<TextField>(headingField).focusNode!.hasFocus, isTrue);
    await tester.enterText(headingField, 'Заголовок\n');
    await tester.pump();
    // The active Gboard field stays mounted until its transaction settles.
    expect(find.byType(NotesEditorBlockItem), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump();
    final blocks = tester.widgetList<NotesEditorBlockItem>(
      find.byType(NotesEditorBlockItem),
    ).toList();
    expect(blocks, hasLength(2));
    expect(blocks.first.block.type, NoteBlockType.heading);
    expect(blocks.first.block.effectiveText, 'Заголовок');
    expect(blocks.last.block.type, NoteBlockType.paragraph);
    expect(blocks.last.block.id, isNot(headingId));
    final newBodyField =
        find.byKey(ValueKey('notes-block-field-${blocks.last.block.id}'));
    expect(newBodyField, findsOneWidget);
    expect(tester.widget<TextField>(newBodyField).focusNode!.hasFocus, isTrue);
    expect(tester.takeException(), isNull);
  });

  test('Android note line split clamps stale Gboard caret after Enter', () {
    final controller = NotesTextEditingController(text: 'Заголовок\n');
    addTearDown(controller.dispose);
    controller.selection = TextSelection.collapsed(offset: controller.text.length);
    controller.syncDocument(
      text: 'Заголовок',
      runs: const <NoteTextRun>[],
      selection: controller.selection,
    );
    expect(controller.text, 'Заголовок');
    expect(controller.selection.isValid, isTrue);
    expect(controller.selection.extentOffset, controller.text.length);
    expect(controller.value.composing, TextRange.empty);
  });

  test('Enter continues bullet, number and checklist as independent items', () {
    for (final style in [
      NoteBlockType.bulletedList,
      NoteBlockType.numberedList,
      NoteBlockType.checklist,
    ]) {
      final editor = NotesEditorDocumentController(
        NoteDocument(blocks: [
          NoteBlock(id: 'first-item', type: style, text: 'Первый'),
        ]),
      );
      final firstInput = 'Первый\n';
      editor.applyTextInput(
        'first-item',
        firstInput,
        TextSelection.collapsed(offset: firstInput.length),
        preserveLineBreaks: true,
      );
      final split = editor.splitEmbeddedLineBreak(
        'first-item',
        TextSelection.collapsed(offset: firstInput.length),
      );
      expect(split.changed, isTrue, reason: style.name);
      expect(editor.visibleBlocks, hasLength(2), reason: style.name);
      expect(editor.visibleBlocks.first.id, 'first-item');
      expect(editor.visibleBlocks.first.type, style);
      expect(editor.visibleBlocks.first.effectiveText, 'Первый');
      final second = editor.visibleBlocks.last;
      expect(second.type, style, reason: style.name);
      expect(second.id, isNot('first-item'));
      expect(split.focusBlockId, second.id);

      editor.applyTextInput(
        second.id,
        'Второй',
        const TextSelection.collapsed(offset: 6),
        preserveLineBreaks: true,
      );
      expect(editor.visibleBlocks.last.effectiveText, 'Второй');
      // Changing only the second item cannot change the first item.
      editor.convertBlock(second.id, NotesBlockConversion.body);
      expect(editor.visibleBlocks.first.type, style);
      expect(editor.visibleBlocks.last.type, NoteBlockType.paragraph);
    }
  });

  test('Enter on an empty list item ends list and produces Body', () {
    for (final style in [
      NoteBlockType.bulletedList,
      NoteBlockType.numberedList,
      NoteBlockType.checklist,
    ]) {
      final editor = NotesEditorDocumentController(
        NoteDocument(blocks: [
          NoteBlock(id: 'first', type: style, text: 'Первый'),
          NoteBlock(id: 'empty', type: style),
        ]),
      );
      editor.applyTextInput(
        'empty',
        '\n',
        const TextSelection.collapsed(offset: 1),
        preserveLineBreaks: true,
      );
      final mutation = editor.splitEmbeddedLineBreak(
        'empty',
        const TextSelection.collapsed(offset: 1),
      );
      expect(mutation.changed, isTrue, reason: style.name);
      expect(editor.visibleBlocks, hasLength(2));
      expect(editor.visibleBlocks.first.type, style);
      expect(editor.visibleBlocks.last.id, 'empty');
      expect(editor.visibleBlocks.last.type, NoteBlockType.paragraph);
      expect(editor.visibleBlocks.last.effectiveText, isEmpty);
      expect(mutation.focusBlockId, 'empty');
    }
  });

  testWidgets('embedded Android list Enter focuses next item after IME settles',
      (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const listId = 'android-list-enter';
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(platform: TargetPlatform.android),
      home: Scaffold(
        body: SizedBox(
          height: 650,
          child: NoteEditorPage(
            task: PlanningTask(
              id: 0,
              planRowId: 'record-list-enter-regression',
              title: 'Record',
              categoryId: CategoryRule.uncategorizedSyntheticId,
              dateKey: '2026-11-15',
            ),
            parityPreview: true,
            inlineBodyOnly: true,
            initialDocument: const NoteDocument(blocks: [
              NoteBlock(
                id: listId,
                type: NoteBlockType.bulletedList,
                text: 'Первый',
              ),
            ]),
          ),
        ),
      ),
    ));
    await tester.pump();
    final first = find.byKey(const ValueKey('notes-block-field-$listId'));
    expect(first, findsOneWidget);
    await tester.tap(first);
    await tester.pump();
    await tester.enterText(first, 'Первый\n');
    await tester.pump();
    expect(find.byType(NotesEditorBlockItem), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 250));
    await tester.pump();
    final items = tester.widgetList<NotesEditorBlockItem>(
      find.byType(NotesEditorBlockItem),
    ).toList();
    expect(items, hasLength(2));
    expect(items.first.block.type, NoteBlockType.bulletedList);
    expect(items.last.block.type, NoteBlockType.bulletedList);
    expect(items.last.block.id, isNot(listId));
    final nextField = find.byKey(
      ValueKey('notes-block-field-${items.last.block.id}'),
    );
    expect(nextField, findsOneWidget);
    expect(tester.widget<TextField>(nextField).focusNode!.hasFocus, isTrue);
    expect(tester.takeException(), isNull);
  });

  test('Android IME typing keeps composing range without duplicate events', () {
    final controller = NotesTextEditingController(text: 'Привет');
    addTearDown(controller.dispose);
    var notifications = 0;
    controller.addListener(() => notifications++);

    const composing = TextRange(start: 0, end: 7);
    controller.value = const TextEditingValue(
      text: 'Привет!',
      selection: TextSelection.collapsed(offset: 7),
      composing: composing,
    );
    expect(notifications, 1);

    // Updating formatting for the same key event must not notify the IME
    // again or discard the active composing region.
    controller.setRuns(
      const [NoteTextRun(text: 'Привет!')],
      notify: false,
    );
    expect(notifications, 1);
    expect(controller.text, 'Привет!');
    expect(controller.value.composing, composing);
    final editedRuns = applyNoteTextEditToRuns(
      oldText: 'Привет',
      oldRuns: const [NoteTextRun(
        text: 'Привет', marks: NoteInlineMarks(bold: true))],
      newText: controller.text,
    );
    expect(editedRuns, hasLength(1));
    expect(editedRuns.single.text, 'Привет!');
    expect(editedRuns.single.marks.bold, isTrue);

    // Explicit formatting changes still repaint once.
    controller.setRuns(
      const [
        NoteTextRun(
          text: 'Привет!',
          marks: NoteInlineMarks(bold: true),
        ),
      ],
    );
    expect(notifications, 2);
  });

  test('Record notes do not scroll their modal ancestors or chase the IME', () {
    final editor = File(
      'lib/features/notes/note_editor_page.dart',
    ).readAsStringSync() + '\n' + File(
      'lib/features/notes/note_editor_screen_composition.dart',
    ).readAsStringSync();
    final record = File(
      'lib/features/shared/timeline_record_edit_sheet.dart',
    ).readAsStringSync();
    final host = File(
      'lib/features/shared/activity_detail_sheet.dart',
    ).readAsStringSync();

    expect(
      editor,
      contains('_blockScrollController.position.ensureVisible('),
    );
    expect(editor, isNot(contains('\n        Scrollable.ensureVisible(')));
    expect(editor, isNot(contains('Future<void>.delayed(const Duration(milliseconds: 180)')));
    expect(record, contains('_handleNotesEditorFocusChanged'));
    expect(record, contains('_notesScopeFocusNode.hasFocus'));
    // Gboard focus interruptions must not expand/collapse Record chrome while
    // the Notes keyboard is present; keep the native EditableText in charge.
    expect(record, contains('recordNotesShouldUseCompactChrome('));
    expect(record, contains('_notesImeSessionActive'));
    expect(editor, contains('Theme.of(context).platform == TargetPlatform.android'));
    expect(editor, contains('preserveLineBreaks: androidIme,'));
    expect(editor, contains('final androidIme = Theme.of(context).platform == TargetPlatform.android;'));
    expect(editor, contains('return KeyEventResult.ignored;'));
    expect(editor, contains('_ensureBlockVisible(block.id);'));
    expect(record, contains('final notesEditing = recordNotesShouldUseCompactChrome('));
    // Native selection on every Android Notes editor avoids a competing
    // document-wide SelectionArea while typing.
    expect(editor, contains('_blockSelectionMode ||'));
    expect(editor, contains('Theme.of(context).platform == TargetPlatform.android'));
    expect(editor, contains('child: SelectionArea('));
    expect(editor, contains('final androidIme = Theme.of(context).platform == TargetPlatform.android;'));
    expect(editor, contains('if (composing.isValid && !composing.isCollapsed) return;'));
    // The embedded editor hands over an in-memory draft immediately, but
    // the Record only sends it to Brain after 15 s idle, tab exit or pause.
    expect(editor, contains('debounce: const Duration(seconds: 15)'));
    expect(editor, contains('if (widget.onDocumentChanged != null)'));
    expect(editor, contains('_syncToBrain(); // Record host only caches this draft.'));
    expect(editor, contains('_gate.schedule(_syncToBrain);'));
    expect(editor, contains('_gate.flush(_syncToBrain, force: true);'));
    expect(record, contains('delay: const Duration(seconds: 15)'));
    expect(record, contains('_recordAutosaveGate.flush(_commitRecordAutosave);'));
    expect(record, contains('debounce: const Duration(milliseconds: 1500)'));
    final planning = File(
      'lib/features/shared/planning_task_edit_sheet.dart',
    ).readAsStringSync();
    expect(planning, contains('debounce: const Duration(milliseconds: 1500)'));
    expect(planning, contains('_onPlanFieldChanged(fromNotes: true);'));
    expect(planning, contains('delay: fromNotes ? const Duration(seconds: 15) : null'));
    expect(host, contains('return Padding('));
    expect(host, isNot(contains('return AnimatedPadding(')));
  });

  testWidgets('Notes draft sync only after 15 seconds idle or explicit flush',
      (tester) async {
    final gate = EditSheetAutosaveGate(debounce: const Duration(milliseconds: 1500));
    addTearDown(gate.dispose);
    var saves = 0;
    const idle = Duration(seconds: 15);
    for (var i = 0; i < 10; i++) {
      gate.schedule(() => saves++, delay: idle);
      await tester.pump(const Duration(milliseconds: 650));
    }
    expect(saves, 0);
    expect(gate.isDirty, isTrue);
    await tester.pump(const Duration(seconds: 14));
    expect(saves, 0);
    await tester.pump(const Duration(seconds: 1));
    expect(saves, 1);
    expect(gate.isDirty, isFalse);
    gate.flush(() => saves++);
    expect(saves, 1);

    gate.schedule(() => saves++, delay: idle);
    gate.flush(() => saves++);
    expect(saves, 2);
    await tester.pump(idle);
    expect(saves, 2);
  });

  // Notes typing hot-path stability (standalone and embedded Record editors).
  test('Notes keeps one visible-block projection per document revision', () {
    final source = NoteDocument(
      blocks: List<NoteBlock>.generate(
        300,
        (i) => NoteBlock(
          id: 'block-$i',
          type: NoteBlockType.paragraph,
          text: 'Line $i',
        ),
      ),
    );
    final editor = NotesEditorDocumentController(source);
    final initial = editor.visibleBlocks;
    expect(initial, hasLength(300));
    expect(identical(initial, editor.visibleBlocks), isTrue);

    final change = editor.applyTextInput(
      'block-0',
      'Updated',
      const TextSelection.collapsed(offset: 7),
      preserveLineBreaks: true,
    );
    expect(change.changed, isTrue);
    final changed = editor.visibleBlocks;
    expect(identical(changed, initial), isFalse);
    expect(identical(changed, editor.visibleBlocks), isTrue);
    expect(changed.first.effectiveText, 'Updated');

    final undo = editor.undo();
    expect(undo.changed, isTrue);
    expect(editor.visibleBlocks.first.effectiveText, 'Line 0');
    expect(identical(changed, editor.visibleBlocks), isFalse);
    expect(identical(editor.visibleBlocks, editor.visibleBlocks), isTrue);
  });

  test('Embedded Record Notes does not publish the same optimistic edit twice', () {
    final recordSheet =
        File('lib/features/shared/timeline_record_edit_sheet.dart')
            .readAsStringSync();
    final brain = File('lib/data/records/record_crud.dart').readAsStringSync();
    expect(recordSheet, contains('alreadyAppliedOptimistically: true'));
    expect(brain, contains('bool alreadyAppliedOptimistically = false'));
    expect(brain, contains(
        'if (!alreadyAppliedOptimistically) applyOptimisticRecordRowEdit('));
  });

  test('Block-id lookup survives typing, reorder, and Undo', () {
    final editor = NotesEditorDocumentController(const NoteDocument(
      blocks: <NoteBlock>[
        NoteBlock(id: 'a', type: NoteBlockType.paragraph, text: 'A'),
        NoteBlock(id: 'b', type: NoteBlockType.paragraph, text: 'B'),
        NoteBlock(id: 'c', type: NoteBlockType.paragraph, text: 'C'),
      ],
    ));
    expect(editor.blockById('b')?.effectiveText, 'B');
    editor.applyTextInput(
      'b',
      'B2',
      const TextSelection.collapsed(offset: 2),
      preserveLineBreaks: true,
    );
    expect(editor.blockById('b')?.effectiveText, 'B2');

    final moved = editor.reorderVisible(0, 3);
    expect(moved.changed, isTrue);
    expect(editor.blocks.map((block) => block.id).toList(), ['b', 'c', 'a']);
    expect(editor.blockById('a')?.effectiveText, 'A');
    expect(editor.blockById('b')?.effectiveText, 'B2');

    expect(editor.undo().changed, isTrue);
    expect(editor.blocks.map((block) => block.id).toList(), ['a', 'b', 'c']);
    expect(editor.blockById('b')?.effectiveText, 'B2');
  });

  test('Large Notes plain-text projection preserves title and all lines', () {
    final lines = List<String>.generate(400, (i) => 'Line $i');
    final document = NoteDocument(
      blocks: <NoteBlock>[
        for (var i = 0; i < lines.length; i++)
          NoteBlock(
            id: 'line-$i',
            type: NoteBlockType.paragraph,
            text: lines[i],
          ),
      ],
    );

    expect(document.toPlainText(title: 'Capture'),
        'Capture\n${lines.join('\n')}');
    expect(document.toPlainText(), lines.join('\n'));
  });
}
