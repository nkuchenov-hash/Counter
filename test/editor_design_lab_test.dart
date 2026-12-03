import 'package:counter/app/design_lab/main.dart';
import 'package:counter/features/notes/note_editor_page.dart';
import 'package:counter/features/shared/edit_sheet/editor_v45_chrome.dart';
import 'package:counter/core/widgets/app_icon_button.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru');
    currentLocale.value = 'ru';
  });

  testWidgets('Lab uses actual note editor and retains multiline Android text and caret', (tester) async {
    tester.view.physicalSize = const Size(1200, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const EditorDesignLabApp());
    await tester.pumpAndSettle();
    expect(find.byType(NoteEditorPage), findsOneWidget);
    final close = find.widgetWithIcon(AppIconButton, Icons.close_rounded);
    expect(close, findsOneWidget);
    expect(tester.getSize(close), const Size(48, 48));
    await tester.tap(find.byKey(const ValueKey('lab-mode-creating')));
    await tester.pumpAndSettle();
    final body = find.byType(EditableText).last;
    await tester.tap(body);
    await tester.pump();
    for (final text in ['Первая строка', 'Первая строка\nВторая строка',
      'Первая строка\nВторая строка\nТретья строка',
      'Первая строка\nВторая строка\nТретья строка\nЧетвёртая строка']) {
      await tester.enterText(body, text);
      await tester.pump(const Duration(milliseconds: 80));
      final editable = tester.widget<EditableText>(body);
      expect(editable.controller.text, text);
      expect(editable.controller.selection.extentOffset, text.length);
      expect(editable.focusNode.hasFocus, isTrue);
      expect(tester.takeException(), isNull);
    }
    await tester.tap(find.byKey(const ValueKey('lab-editor-plan')));
    await tester.tap(find.byKey(const ValueKey('lab-mode-existing')));
    await tester.pumpAndSettle();
    expect(find.byType(EditorV45TimeCard), findsOneWidget);
    expect(find.byType(NoteEditorPage), findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('lab-theme')));
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(find.byType(EditorV45TimeCard))).brightness, Brightness.dark);
    expect(tester.takeException(), isNull);
  });
}
