import 'package:counter/app/design_lab/main.dart';
import 'package:counter/features/notes/note_editor_page.dart';
import 'package:counter/features/shared/edit_sheet/editor_v45_chrome.dart';
import 'package:counter/core/widgets/app_icon_button.dart';
import 'package:counter/core/widgets/chip_component.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:flutter/material.dart';
import 'dart:ui' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru');
    currentLocale.value = 'ru';
  });

  testWidgets('HTML B1 defaults: both editors, empty times, tags, canonical close', (tester) async {
    tester.view.physicalSize = const Size(1440, 1100);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const EditorDesignLabApp());
    await tester.pumpAndSettle();
    expect(find.byType(NoteEditorPage), findsNWidgets(3));
    expect(find.text('—:—'), findsNWidgets(4));
    expect(find.byKey(const ValueKey('lab-editor-record')),findsOneWidget);
    expect(find.text('Связь с планом'),findsOneWidget);
    expect(find.byType(TagQuickPickStrip), findsOneWidget);
    expect(find.text('Выбрать категорию'), findsNWidgets(2));
    await tester.tap(find.byKey(const ValueKey('lab-editor-note')));
    await tester.pumpAndSettle();
    final close = find.widgetWithIcon(AppIconButton, Icons.close_rounded);
    expect(close, findsOneWidget);
    expect(tester.getSize(close), const Size(48,48));
    await tester.tap(find.byKey(const ValueKey('lab-platform')));
    await tester.pumpAndSettle();
    final field = find.byKey(const ValueKey('notes-block-field-empty'));
    await tester.tap(field);
    await tester.pump();
    for (final text in ['Первая строка', 'Первая строка\nВторая строка',
      'Первая строка\nВторая строка\nТретья строка',
      'Первая строка\nВторая строка\nТретья строка\nЧетвёртая строка']) {
      await tester.enterText(field, text);
      await tester.pump(const Duration(milliseconds:80));
      final editable = tester.widget<EditableText>(find.descendant(of:field, matching:find.byType(EditableText)));
      expect(editable.controller.text,text);
      expect(editable.controller.selection.extentOffset,text.length);
      expect(editable.focusNode.hasFocus,isTrue);
      expect(tester.takeException(),isNull);
    }
    await tester.tap(find.byKey(const ValueKey('lab-editor-record')));
    await tester.tap(find.byKey(const ValueKey('lab-mode-existing')));
    await tester.pumpAndSettle();
    expect(find.text('18:34'),findsOneWidget);
    expect(find.text('19:42'),findsOneWidget);
    expect(find.text('Параллельные активности'),findsOneWidget);
    await tester.tap(find.byKey(const ValueKey('lab-editor-plan')));
    await tester.tap(find.byKey(const ValueKey('lab-mode-existing')));
    await tester.pumpAndSettle();
    expect(find.text('18:30'),findsOneWidget);
    expect(find.byType(EditorV45TimeCard),findsOneWidget);
    expect(find.byType(TagQuickPickStrip),findsOneWidget);
    final label=find.text('Силовая');
    expect(label,findsOneWidget);
    final offset=find.ancestor(of:label,matching:find.byWidgetPredicate((w)=>w is Transform && w.transform.getTranslation().y == -2.5));
    expect(offset,findsOneWidget);
    final card=find.byType(EditorV45TimeCard);
    final originalSize=tester.getSize(card);
    final mouse=await tester.createGesture(kind:PointerDeviceKind.mouse);
    await mouse.addPointer(location:tester.getCenter(find.text('18:30')));
    await tester.pump(const Duration(milliseconds:160));
    expect(tester.getSize(card),originalSize);
    await mouse.removePointer();
    await tester.pumpAndSettle();
    final list=find.byKey(const ValueKey('notes-editor-content'));
    await tester.drag(list,const Offset(0,-120));
    await tester.pumpAndSettle();
    expect(find.byType(EditorV45TimeCard),findsOneWidget);
    expect(find.text('18:30'),findsOneWidget);
    expect(find.byType(TagQuickPickStrip),findsOneWidget);
    expect(tester.getSize(card).height,lessThan(originalSize.height));
    await tester.tap(find.byKey(const ValueKey('lab-theme')));
    await tester.pumpAndSettle();
    expect(Theme.of(tester.element(find.byType(EditorV45TimeCard))).brightness,Brightness.dark);
    expect(tester.takeException(),isNull);
  });
}
