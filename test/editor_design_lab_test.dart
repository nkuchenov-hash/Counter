import 'package:counter/app/design_lab/main.dart';
import 'package:counter/features/notes/widgets/notes_canonical_components.dart';
import 'package:counter/features/notes/note_editor_page.dart';
import 'package:counter/features/shared/edit_sheet/editor_v45_chrome.dart';
import 'package:counter/core/widgets/app_icon_button.dart';
import 'package:counter/core/widgets/chip_component.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:flutter/material.dart';
import 'package:counter/core/widgets/editor_pointer_feedback.dart';
import 'package:counter/core/widgets/editor_wheel_scroll_controller.dart';
import 'package:flutter/services.dart';
import 'package:counter/features/notes/widgets/note_editor_block_widgets.dart';
import 'dart:ui' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('ru');
    currentLocale.value = 'ru';
  });

  testWidgets('Comparison stage stays fixed and fits a shorter browser window', (tester) async {
    tester.view.physicalSize = const Size(1440, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const EditorDesignLabApp());
    await tester.pumpAndSettle();
    final stage = find.byKey(const ValueKey('lab-fixed-stage'));
    expect(stage, findsOneWidget);
    expect(find.ancestor(of: stage, matching: find.byType(Scrollable)), findsNothing);
    final panes = find.descendant(of: stage, matching: find.byType(Navigator));
    expect(panes, findsNWidgets(3));
    final bounds = tester.getRect(stage);
    for (final pane in [panes.at(0), panes.at(1), panes.at(2)]) {
      expect(tester.getRect(pane).top, greaterThanOrEqualTo(bounds.top));
      expect(tester.getRect(pane).bottom, lessThanOrEqualTo(bounds.bottom));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('Desktop comparison uses real pane widths and fills the stage without shrinking text', (tester) async {
    tester.view.physicalSize = const Size(1600, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const EditorDesignLabApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('lab-device-desktop')));
    await tester.pumpAndSettle();
    final stage = find.byKey(const ValueKey('lab-fixed-stage'));
    final panes = find.descendant(of: stage, matching: find.byType(Navigator));
    expect(panes, findsNWidgets(3));
    final bounds = tester.getRect(stage);
    for (var index = 0; index < 3; index++) {
      final pane = panes.at(index);
      final rect = tester.getRect(pane);
      final render = tester.renderObject<RenderBox>(pane);
      // A fitted row used to shrink desktop text and leave hundreds of px empty.
      expect(rect.width, closeTo(render.size.width, .5));
      expect(rect.height, closeTo(render.size.height, .5));
      expect(rect.height, greaterThan(bounds.height - 70));
      expect(rect.bottom, lessThanOrEqualTo(bounds.bottom));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('Coarse mouse wheel moves through intermediate offsets; trackpad stays direct', (tester) async {
    final controller = EditorWheelScrollController(smoothWheel: () => true);
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: ListView.builder(
      controller: controller, itemCount: 100, itemExtent: 50,
      itemBuilder: (_, i) => Text('Row $i'),
    ))));
    controller.position.pointerScroll(120);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 32));
    expect(controller.offset, greaterThan(0));
    expect(controller.offset, lessThan(120));
    controller.position.pointerScroll(120);
    await tester.pumpAndSettle();
    expect(controller.offset, closeTo(240, .1));
    controller.position.pointerScroll(8);
    expect(controller.offset, closeTo(248, .1));
    await tester.pumpWidget(const SizedBox.shrink());
    controller.dispose();
  });

  testWidgets('Editor hover has no depression; touch presses and releases', (tester) async {
    var taps=0;
    await tester.pumpWidget(MaterialApp(home:Scaffold(body:Center(
      child:EditorPressFeedback(pressedScale:.93, child:TextButton(
        key:const ValueKey('press-feedback-test'),onPressed:()=>taps++,child:const Text('Button')))))));
    final button=find.byKey(const ValueKey('press-feedback-test'));
    final transform=find.ancestor(of:button,matching:find.byWidgetPredicate((w)=>w is Transform && !w.transformHitTests)).first;
    double scale()=>tester.widget<Transform>(transform).transform.storage[0];
    final mouse=await tester.createGesture(kind:PointerDeviceKind.mouse);
    await mouse.addPointer(location:tester.getCenter(button));
    await tester.pumpAndSettle();
    expect(scale(),closeTo(1,.001));
    await mouse.removePointer();
    final touch=await tester.startGesture(tester.getCenter(button),kind:PointerDeviceKind.touch);
    await tester.pump(); await tester.pump(const Duration(milliseconds:130));
    expect(scale(),closeTo(.93,.001));
    await touch.up(); await tester.pumpAndSettle();
    expect(scale(),closeTo(1,.001));
    expect(taps,1);
  });

  testWidgets('Select tags match HTML hover and press on desktop, no hover on phone', (tester) async {
    tester.view.physicalSize=const Size(1440,1100);
    tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const EditorDesignLabApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('lab-editor-plan')));
    await tester.pumpAndSettle();
    for(final device in ['phone','desktop']) {
      await tester.tap(find.byKey(ValueKey('lab-device-$device')));
      await tester.pumpAndSettle();
      final tag=find.byKey(const ValueKey('editor-tag-visual-Силовая'));
      final scale=find.ancestor(of:tag,matching:find.byType(AnimatedScale)).first;
      final mouse=await tester.createGesture(kind:PointerDeviceKind.mouse);
      await mouse.addPointer(location:tester.getCenter(tag));
      await tester.pumpAndSettle();
      expect(tester.widget<AnimatedScale>(scale).scale,device == 'desktop' ? 0.96 : 1.0);
      await mouse.removePointer();
      await tester.pumpAndSettle();
      final touch=await tester.startGesture(tester.getCenter(tag),kind:PointerDeviceKind.touch);
      await tester.pump();
      await tester.pump(const Duration(milliseconds:140));
      expect(tester.widget<AnimatedScale>(scale).scale,.92);
      await touch.up();
      await tester.pumpAndSettle();
      expect(tester.widget<AnimatedScale>(scale).scale,1);
    }
    expect(tester.takeException(),isNull);
  });

  testWidgets('Active line indicator appears only on a focused text block in all three editors', (tester) async {
    tester.view.physicalSize=const Size(1440,1100);
    tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const EditorDesignLabApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('lab-mode-creating')));
    await tester.pumpAndSettle();
    for(final kind in ['note','record','plan']) {
      await tester.tap(find.byKey(ValueKey('lab-editor-$kind')));
      await tester.pumpAndSettle();
      final indicator=find.byKey(const ValueKey('notes-active-indicator'));
      final field=find.byKey(const ValueKey('notes-block-field-empty'));
      expect(indicator,findsNothing);
      await tester.tap(field);
      await tester.pumpAndSettle();
      expect(indicator,findsOneWidget);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      expect(indicator,findsNothing);
      await tester.tap(field);
      await tester.pumpAndSettle();
      expect(indicator,findsOneWidget);
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
    }
    expect(tester.takeException(),isNull);
  });

  testWidgets('New note, record and plan use the same title placeholder color', (tester) async {
    tester.view.physicalSize=const Size(1440,1100);
    tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const EditorDesignLabApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('lab-mode-creating')));
    await tester.pumpAndSettle();
    for(final dark in [false,true]) {
      if(dark) {await tester.tap(find.byKey(const ValueKey('lab-theme')));await tester.pumpAndSettle();}
      Color? expected;
      for(final entry in [('note','Название заметки'),('record','Название записи'),('plan','Название плана')]) {
        await tester.tap(find.byKey(ValueKey('lab-editor-${entry.$1}')));
        await tester.pumpAndSettle();
        final field=find.byWidgetPredicate((w)=>w is TextField && w.decoration?.hintText==entry.$2);
        expect(field,findsOneWidget);
        final color=tester.widget<TextField>(field).decoration!.hintStyle!.color;
        expect(color,isNotNull);
        expected??=color;
        expect(color,expected);
      }
    }
  });

  testWidgets('Linked plan menu is anchored and non-modal, with current choice marked', (tester) async {
    tester.view.physicalSize=const Size(1440,1100);
    tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const EditorDesignLabApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('lab-editor-record')));
    await tester.tap(find.byKey(const ValueKey('lab-mode-existing')));
    await tester.pumpAndSettle();
    final trigger=find.byType(EditorV45ChoiceRow);
    final rect=tester.getRect(trigger);
    await tester.tap(trigger);
    await tester.pumpAndSettle();
    expect(find.byType(SimpleDialog),findsNothing);
    final choice=find.byKey(const ValueKey('editor-choice-Тренировка в зале'));
    expect(choice,findsOneWidget);
    expect(find.byKey(const ValueKey('editor-choice-selected')),findsOneWidget);
    expect(tester.getRect(choice).top,greaterThanOrEqualTo(rect.bottom));
    await tester.tap(find.byKey(const ValueKey('editor-choice-Без связи')));
    await tester.pumpAndSettle();
    expect(choice,findsNothing);
    expect(tester.widget<EditorV45ChoiceRow>(trigger).value,'Без связи');
    expect(tester.takeException(),isNull);
  });

  testWidgets('B1 record metadata geometry matches HTML normal state', (tester) async {
    tester.view.physicalSize=const Size(1440,1100);
    tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const EditorDesignLabApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('lab-editor-record')));
    await tester.tap(find.byKey(const ValueKey('lab-mode-existing')));
    await tester.pumpAndSettle();
    // Preview fitting is an outer paint transform, not editor geometry.
    // Compare in the simulated device's own logical coordinate space.
    final pane = tester.renderObject<RenderBox>(find.byKey(
      const ValueKey('pane-record-existing-0')));
    Rect localRect(Finder finder) {
      final box = tester.renderObject<RenderBox>(finder);
      return box.localToGlobal(Offset.zero, ancestor: pane) & box.size;
    }
    final card=localRect(find.byType(EditorV45TimeCard));
    final rows=find.byType(EditorV45MetadataRow);
    expect(rows,findsNWidgets(2));
    final category=localRect(rows.at(0)), link=localRect(rows.at(1));
    expect(category.top-card.bottom,closeTo(18,.2));
    expect(category.height,closeTo(48,.2));
    expect(link.top-category.bottom,closeTo(0,.2));
    expect(link.height,closeTo(48,.2));
    final tab=localRect(find.byKey(const ValueKey('editor-tab-label-Заметки')));
    expect(tab.left,closeTo(card.left,.2));
    expect(tab.top-link.bottom,closeTo(27,1));
    expect(tester.takeException(),isNull);
  });

  testWidgets('Focused record paragraph scrolls clear of the formatting dock', (tester) async {
    tester.view.physicalSize=const Size(1440,1100);
    tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const EditorDesignLabApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('lab-editor-record')));
    await tester.tap(find.byKey(const ValueKey('lab-mode-existing')));
    await tester.pumpAndSettle();
    final list=find.byKey(const ValueKey('notes-editor-content'));
    final field=find.byKey(const ValueKey('notes-block-field-p2'));
    final scrollable=find.descendant(of:list,matching:find.byType(Scrollable)).first;
    final position=tester.state<ScrollableState>(scrollable).position;
    position.jumpTo(position.maxScrollExtent);
    await tester.pumpAndSettle();
    await tester.tap(field);
    await tester.pumpAndSettle();
    final editable=find.descendant(of:field,matching:find.byType(EditableText));
    expect(tester.widget<EditableText>(editable).focusNode.hasFocus,isTrue);
    final state=tester.state<EditableTextState>(editable);
    final render=state.renderEditable;
    final caret=render.getLocalRectForCaret(state.widget.controller.selection.extent);
    final caretBottom=render.localToGlobal(caret.bottomLeft).dy;
    expect(caretBottom,lessThanOrEqualTo(tester.getRect(list).bottom-78));
    expect(tester.takeException(),isNull);
  });

  testWidgets('Every editor tab has a readable label and remains selectable', (tester) async {
    tester.view.physicalSize=const Size(1440,1100);
    tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const EditorDesignLabApp());
    await tester.pumpAndSettle();
    for(final device in ['phone','desktop']) {
      await tester.tap(find.byKey(ValueKey('lab-device-$device')));
      await tester.pumpAndSettle();
      for(final mode in ['creating','existing']) {
        await tester.tap(find.byKey(ValueKey('lab-mode-$mode')));
        await tester.pumpAndSettle();
        for(final kind in ['record','plan']) {
          await tester.tap(find.byKey(ValueKey('lab-editor-$kind')));
          await tester.pumpAndSettle();
          final labels=kind=='record'
            ? ['Заметки','Параллельные активности']
            : ['Заметки','Повтор','Параллельные планы'];
          for(final label in labels) {
            final tab=find.byKey(ValueKey('editor-tab-label-$label'));
            expect(tab,findsOneWidget);
            await tester.ensureVisible(tab);
            await tester.pumpAndSettle();
            final text=tester.widget<Text>(tab);
            expect(text.data,label);
            expect(text.style?.fontSize,15);
            expect(text.style?.color?.a,greaterThan(.9));
            expect(tester.getSize(tab).height,greaterThan(10));
            expect(tester.getSize(tab).width,greaterThan(20));
            expect(tab.hitTestable(),findsOneWidget);
            await tester.tap(tab);
            await tester.pumpAndSettle();
            if(label!='Заметки') {
              expect(find.byKey(const ValueKey('lab-extra-heading')),findsOneWidget);
              expect(find.descendant(of:find.byKey(const ValueKey('lab-extra-heading')),matching:find.text(label=='Повтор'?'Повтор и напоминания':label)),findsNothing);
              if(label=='Повтор') { expect(find.text('Не повторять'),findsOneWidget); expect(find.text('Напоминание'),findsOneWidget); }
              else { expect(find.text('Нет связанных элементов.'),findsOneWidget); }
            }
            expect(tester.takeException(),isNull);
          }
        }
      }
    }
  });

  testWidgets('Record editor uses one header action: close until changed, then save', (tester) async {
    tester.view.physicalSize=const Size(1440,1100);
    tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const EditorDesignLabApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('lab-editor-record')));
    await tester.tap(find.byKey(const ValueKey('lab-mode-existing')));
    await tester.pumpAndSettle();
    final action=find.byKey(const ValueKey('v45-single-header-action'));
    expect(action,findsOneWidget);
    expect(tester.widget<AppIconButton>(action).icon,Icons.close_rounded);
    await tester.tap(find.text('Тренировка в зале').first);
    await tester.pumpAndSettle();
    final titleField=find.descendant(of:find.byType(EditorV45Title),matching:find.byType(TextField));
    expect(titleField,findsOneWidget);
    expect(tester.widget<AppIconButton>(action).icon,Icons.close_rounded);
    await tester.enterText(titleField,'Тренировка вечером');
    await tester.pumpAndSettle();
    expect(tester.widget<AppIconButton>(action).icon,Icons.check_rounded);
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(find.text('Редактор закрыт'),findsOneWidget);
  });

  testWidgets('Active list line indicator aligns with bullet and checkbox', (tester) async {
    final controller = TextEditingController(text: 'First line\nWrapped continuation');
    addTearDown(controller.dispose);
    for (final platform in [TargetPlatform.iOS, TargetPlatform.android, TargetPlatform.windows]) {
      for (final kind in ['bullet', 'number', 'check']) {
        final Widget block = kind == 'check'
          ? NotesChecklistBlock(controller:controller, checked:false, onCheckedChanged: (_) {},
              state:NotesBlockState.active, textFieldKey:const ValueKey('active-list-field'))
          : NotesListBlock(controller:controller, listStyle:kind == 'bullet' ? NotesListStyle.bulleted : NotesListStyle.numbered,
              state:NotesBlockState.active, textFieldKey:const ValueKey('active-list-field'));
        await tester.pumpWidget(MaterialApp(theme:ThemeData(platform:platform),
          home:Scaffold(body:Align(alignment:Alignment.topLeft,child:SizedBox(width:320,child:block)))));
        final indicator = find.byKey(const ValueKey('notes-active-indicator'));
        final field = find.byKey(const ValueKey('active-list-field'));
        expect(tester.getCenter(indicator).dy, closeTo(tester.getTopLeft(field).dy + 12, .5));
        expect(tester.takeException(), isNull);
      }
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Video regression: blank paragraphs, localized menu and actual date picker', (tester) async {
    tester.view.physicalSize=const Size(1440,1100);
    tester.view.devicePixelRatio=1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const EditorDesignLabApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const ValueKey('lab-editor-note')));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Ещё'),findsNothing);
    await tester.tap(find.byKey(const ValueKey('lab-mode-existing')));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Ещё'),findsOneWidget);
    await tester.tap(find.byTooltip('Ещё'));
    await tester.pumpAndSettle();
    expect(find.text('Отменить'),findsOneWidget);
    expect(find.text('Удалить'),findsOneWidget);
    // Close the nested Navigator's menu via its own modal barrier.
    final noteNav=find.ancestor(of:find.byType(NoteEditorPage),matching:find.byType(Navigator)).first;
    tester.state<NavigatorState>(noteNav).pop();
    await tester.pumpAndSettle();
    expect(find.text('Отменить'),findsNothing);
    await tester.tap(find.byKey(const ValueKey('lab-mode-creating')));
    await tester.pumpAndSettle();
    final hint=find.text('Начните писать…',findRichText:true);
    await tester.tap(hint);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('notes-block-field-empty')),findsOneWidget);
    for(var i=0;i<3;i++){
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
    }
    final rows=tester.widgetList<NotesEditorBlockItem>(find.byType(NotesEditorBlockItem)).toList();
    expect(rows.length,greaterThan(1));
    expect(rows.where((w)=>w.paragraphHint!=null && w.paragraphHint!.isNotEmpty),isEmpty);
    expect(tester.takeException(),isNull);
    await tester.tap(find.byKey(const ValueKey('lab-editor-record')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('—:—').first);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('html-omni-calendar')),findsOneWidget);
    expect(find.text('Дата и время'),findsOneWidget);
    expect(find.byKey(const ValueKey('html-omni-compact')),findsOneWidget);
    expect(find.text('Выберите дату'),findsNothing);
    expect(find.text('Введите время'),findsNothing);
    final wheels = find.byType(ListWheelScrollView);
    expect(wheels,findsNWidgets(2));
    final save = find.widgetWithText(FilledButton,'Сохранить');
    for (final wheel in [wheels.first,wheels.last]) {
      expect(tester.getRect(wheel).height,140);
      expect(tester.getRect(wheel).bottom,lessThan(tester.getRect(save).top));
    }
    expect(tester.takeException(),isNull);
    await tester.tap(find.widgetWithText(FilledButton,'Сохранить'));
    await tester.pumpAndSettle();
    expect(find.descendant(of:find.byType(EditorV45TimeCard),matching:find.text('18:30')),findsOneWidget);
    expect(find.byKey(const ValueKey('html-omni-calendar')),findsNothing);
    await tester.tap(find.byKey(const ValueKey('lab-editor-plan')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('—:—').last);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('html-omni-calendar')),findsOneWidget);
    expect(tester.takeException(),isNull);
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
    final tagVisual=find.byKey(const ValueKey('editor-tag-visual-Силовая'));
    expect(tagVisual,findsOneWidget);
    expect(tester.getCenter(label).dy,closeTo(tester.getCenter(tagVisual).dy,.5));
    final urgent=find.byKey(const ValueKey('editor-tag-visual-Urgent'));
    expect(tester.getRect(tagVisual).left-tester.getRect(urgent).right,closeTo(8,.5));
    final before=tester.getRect(tagVisual);
    await tester.tap(label);await tester.pumpAndSettle();
    expect(tester.getRect(tagVisual),before);
    expect(tester.widget<Container>(tagVisual).foregroundDecoration,isNull);
    expect(find.byKey(const ValueKey('editor-tag-outline-Силовая')),findsOneWidget);
    final touchHover=await tester.createGesture(kind:PointerDeviceKind.mouse);
    await touchHover.addPointer(location:tester.getCenter(label));
    await tester.pumpAndSettle();
    expect(tester.getRect(tagVisual),before);
    await touchHover.removePointer();
    await tester.pumpAndSettle();
    final card=find.byType(EditorV45TimeCard);
    final originalSize=tester.getSize(card);
    final mouse=await tester.createGesture(kind:PointerDeviceKind.mouse);
    await mouse.addPointer(location:tester.getCenter(find.text('18:30')));
    await tester.pump(); // Start the implicit color transition.
    await tester.pump(const Duration(milliseconds:160));
    expect(tester.getSize(card),originalSize);
    // HTML: hovering the time control changes ink, not its geometry.
    final hoveredTime = find.text('18:30');
    expect(tester.widget<Text>(hoveredTime).style?.color,
        Theme.of(tester.element(hoveredTime)).colorScheme.primary);
    final timeScales = find.ancestor(of:hoveredTime, matching:find.byWidgetPredicate((w) => w is Transform && w.transformHitTests == false));
    expect(tester.widgetList<Transform>(timeScales).every((w) => (w.transform.storage[0] - 1).abs() < .001), isTrue);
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
