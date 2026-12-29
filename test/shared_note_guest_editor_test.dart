import 'dart:convert';

import 'package:counter/data/models.dart';
import 'package:counter/data/plans/shared_note_guest_session.dart';
import 'package:counter/features/notes/note_editor_page.dart';
import 'package:counter/features/notes/shared_note_guest_app.dart';
import 'package:counter/features/notes/widgets/note_editor_block_widgets.dart';
import 'package:counter/features/notes/widgets/notes_editor_screen.dart';
import 'package:counter/features/notes/widgets/notes_editor_tools.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

final read = List.filled(64, 'a').join();
final edit = List.filled(64, 'b').join();

Map<String, dynamic> response() => {
  'title': 'Shopping list',
  'document': NoteDocument(
    meta: const NoteDocumentMeta(shared: true),
    blocks: const [
      NoteBlock(
        id: 'heading-one',
        type: NoteBlockType.heading,
        level: 1,
        text: 'Heading one',
      ),
      NoteBlock(
        id: 'heading-two',
        type: NoteBlockType.heading,
        level: 2,
        text: 'Heading two',
      ),
      NoteBlock(
        id: 'heading-three',
        type: NoteBlockType.heading,
        level: 3,
        text: 'Heading three',
      ),
      NoteBlock(
        id: 'shopping-item',
        type: NoteBlockType.checklist,
        text: 'Milk',
      ),
    ],
  ).toJson(),
};

class Fixture {
  Fixture({required bool editable}) {
    session = SharedNoteGuestSession(
      SharedNoteGuestAccess(read, editable ? edit : null),
      apiRoot: Uri.parse('https://fixture.invalid'),
      client: MockClient((req) async {
        expect(req.url.path, '/api/lifeos/shared-note/$read/document');
        expect(req.url.query, isEmpty);
        expect(
          req.headers.keys.map((k) => k.toLowerCase()),
          isNot(contains('authorization')),
        );
        expect(req.url.toString(), isNot(contains(edit)));
        if (revoked) return http.Response('{}', 404);
        if (req.method == 'POST') {
          final body = jsonDecode(req.body) as Map<String, dynamic>;
          expect(body['editKey'], edit);
          if (body['action'] == 'save') {
            saves.add(body);
            if (conflict) return http.Response('{}', 409);
            state = {'title': body['title'], 'document': body['document']};
          } else {
            expect(body['action'], 'access');
          }
        }
        return http.Response(jsonEncode(state), 200);
      }),
    );
  }
  late SharedNoteGuestSession session;
  Map<String, dynamic> state = response();
  final saves = <Map<String, dynamic>>[];
  bool conflict = false;
  bool revoked = false;
}

Finder block(String id) => find.byWidgetPredicate(
  (widget) => widget is NotesEditorBlockItem && widget.block.id == id,
);

void main() {
  test('guest URI is isolated and edit capability is fragment-only', () {
    final uri = Uri.parse(
      'https://app.example/Counter/shared-editor.html#shared-note=$read&edit=$edit',
    );
    expect(SharedNoteGuestAccess.isGuestUri(uri), isTrue);
    expect(SharedNoteGuestAccess.parse(uri)?.readKey, read);
    expect(SharedNoteGuestAccess.parse(uri)?.editKey, edit);
    final emptyGuest = Uri.parse('https://app.example/Counter/shared-editor.html');
    expect(SharedNoteGuestAccess.isGuestUri(emptyGuest), isTrue);
    expect(SharedNoteGuestAccess.parse(emptyGuest), isNull);
    expect(
      SharedNoteGuestAccess.parse(
        Uri.parse('https://app.example/#shared-note=bad'),
      ),
      isNull,
    );
    expect(
      SharedNoteGuestAccess.isGuestUri(
        Uri.parse('https://app.example/#/notes'),
      ),
      isFalse,
    );
  });
  test(
    'save preserves raw untouched blocks, structure and inline marks',
    () async {
      final fixture = Fixture(editable: true);
      final loaded = await fixture.session.open();
      final raw = loaded.rawDocument['blocks'] as List;
      (raw.first as Map).remove('runs');
      final base = SharedNoteGuestSnapshot(
        title: loaded.title,
        rawDocument: loaded.rawDocument,
      );
      final next = base.document.copyWith(
        blocks: [
          ...base.document.blocks.take(3),
          base.document.blocks.last.copyWith(checked: true),
        ],
      );
      await fixture.session.save(base, base.title, next);
      final saved = fixture.saves.single['document'] as Map;
      expect((saved['blocks'] as List).first, raw.first);
      expect((saved['blocks'] as List).last['checked'], true);
      fixture.session.close();
    },
  );

  for (final editable in [false, true]) {
    testWidgets(
      'canonical guest editor renders H1 H2 H3 and ' +
          (editable ? 'edits' : 'read-only view'),
      (tester) async {
        tester.view.physicalSize = const Size(390, 844);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        currentLocale.value = 'en';
        final fixture = Fixture(editable: editable);
        await tester.pumpWidget(
          SharedNoteGuestApp(
            access: fixture.session.access,
            session: fixture.session,
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byType(NoteEditorPage), findsOneWidget);
        expect(find.byType(NotesEditorScreen), findsOneWidget);
        for (final i in [1, 2, 3]) {
          final id = ['heading-one', 'heading-two', 'heading-three'][i - 1];
          expect(tester.widget<NotesEditorBlockItem>(block(id)).block.level, i);
        }
        final title = tester.widget<TextField>(
          find.byKey(const ValueKey('notes-editor-title')),
        );
        expect(title.readOnly, !editable);
        final item = tester.widget<NotesEditorBlockItem>(
          block('shopping-item'),
        );
        expect(item.readOnly, !editable);
        expect(
          find.byKey(const ValueKey('notes-header-action-capsule')),
          findsNothing,
        );
        if (editable) {
          expect(find.byType(NotesEditorToolbarHost), findsOneWidget);
          expect(find.byTooltip('Heading styles'), findsOneWidget);
          expect(item.onCheckedChanged, isNotNull);
          final checkbox = find
              .descendant(
                of: block('shopping-item'),
                matching: find.byType(InkWell),
              )
              .first;
          await tester.tap(checkbox);
          await tester.pump(const Duration(milliseconds: 450));
          await tester.pumpAndSettle();
          expect(fixture.saves, hasLength(1));
          expect(
            ((fixture.saves.single['document'] as Map)['blocks'] as List)
                .last['checked'],
            true,
          );
          expect(find.text('Saved'), findsOneWidget);
        } else {
          expect(find.byTooltip('Heading styles'), findsNothing);
          expect(item.onCheckedChanged, isNull);
          expect(fixture.saves, isEmpty);
        }
        fixture.revoked = true;
        await tester.pump(const Duration(seconds: 4));
        await tester.pumpAndSettle();
        expect(find.text('Note unavailable'), findsOneWidget);
        expect(find.byType(NoteEditorPage), findsNothing);
        await tester.pumpWidget(const SizedBox.shrink());
        expect(tester.takeException(), isNull);
      },
    );
  }
}
