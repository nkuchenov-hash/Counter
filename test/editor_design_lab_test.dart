import 'package:counter/app/design_lab/main.dart';
import 'package:counter/core/widgets/app_icon_button.dart';
import 'package:counter/data/models.dart';
import 'package:counter/features/notes/note_editor_page.dart';
import 'package:counter/features/notes/widgets/notes_editor_screen.dart';
import 'package:counter/features/shared/edit_sheet/editor_v45_chrome.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru');
    currentLocale.value = 'ru';
  });

  setUp(() {
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final name in ['xyz.luan/audioplayers.global', 'xyz.luan/audioplayers.global/events']) {
      messenger.setMockMethodCallHandler(MethodChannel(name), (_) async => null);
    }
    messenger.setMockMethodCallHandler(const MethodChannel('xyz.luan/audioplayers'), (call) async {
      if (call.method == 'create') {
        final id = (call.arguments as Map)['playerId'];
        messenger.setMockMethodCallHandler(MethodChannel('xyz.luan/audioplayers/events/$id'), (_) async => null);
      }
      return null;
    });
  });

  testWidgets('real Android Notes keeps same editable and caret during incremental multiline input', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetViewInsets);
    const doc = NoteDocument(blocks: [
      NoteBlock(id:'p',type:NoteBlockType.paragraph,text:''),
    ]);
    var latest = doc;
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData(platform: TargetPlatform.android),
      home: NoteEditorPage(task: PlanningTask(id:1,title:'Проверка',categoryId:1,dateKey:''),
        parityPreview:true, previewAutofocus:true, initialDocument:doc,
        onDocumentChanged:(value) => latest=value),
    ));
    await tester.pumpAndSettle();
    final finder = find.byKey(const ValueKey('notes-block-field-p'));
    await tester.showKeyboard(finder);
    tester.view.viewInsets = const FakeViewPadding(bottom: 380);
    await tester.pumpAndSettle();
    final field = find.descendant(of:finder,matching:find.byType(EditableText));
    final controller = tester.widget<EditableText>(field).controller;
    var typed = '';
    for (final character in 'Первая строка\nВторая строка\nТретья строка\nЧетвёртая строка'.split('')) {
      typed += character;
      tester.testTextInput.updateEditingValue(TextEditingValue(
        text:typed,selection:TextSelection.collapsed(offset:typed.length),
      ));
      await tester.pump(const Duration(milliseconds: 16));
      expect(tester.widget<EditableText>(field).controller, same(controller));
      expect(controller.selection.extentOffset, typed.length);
      expect(controller.text, typed);
      expect(latest.blocks.single.effectiveText, typed);
    }
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('review opens real Notes route, previews plan actions and themes', (tester) async {
    tester.view.physicalSize = const Size(1200, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const EditorDesignLabApp());
    await tester.pumpAndSettle();
    expect(find.byType(NoteEditorPage), findsOneWidget);
    final close = find.byKey(const ValueKey('notes-close'));
    expect(tester.getSize(close), const Size(48,48));
    expect(tester.widget<AppIconButton>(close).variant, AppIconButtonVariant.frosted);
    final scroll = find.byKey(const ValueKey('notes-editor-content'));
    final topBefore = tester.getTopLeft(scroll).dy;
    await tester.drag(scroll, const Offset(0,-180));
    await tester.pumpAndSettle();
    expect(tester.getTopLeft(scroll).dy, lessThan(topBefore - 35));
    await tester.tap(close);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Открыть заметку'));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byType(SlideTransition), findsWidgets);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('lab-editor-plan')));
    await tester.pumpAndSettle();
    expect(find.byType(EditorV45TimeCard), findsOneWidget);
    expect(find.byType(NoteEditorPage), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('lab-mode-writing')));
    await tester.pumpAndSettle();
    final done=find.byKey(const ValueKey('editor-finish-writing'));
    expect(tester.widget<AppIconButton>(done).icon,Icons.check_rounded);
    expect(tester.getSize(done),const Size(48,48));
    await tester.tap(done);
    await tester.pumpAndSettle();
    expect(find.byType(EditorV45TimeCard), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('lab-theme')));
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(find.byType(EditorV45TimeCard))).brightness,Brightness.dark);
    expect(tester.takeException(),isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
