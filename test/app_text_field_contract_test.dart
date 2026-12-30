import 'package:counter/core/theme.dart';
import 'package:counter/core/app_control_tokens.dart';
import 'package:counter/core/app_icon_sizes.dart';
import 'package:counter/core/widgets/app_text_field.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const surfaceKey=ValueKey('app-text-field-painted-surface');
  Finder getSurface()=>find.byKey(surfaceKey);
  BoxDecoration decor(WidgetTester t)=>t.widget<DecoratedBox>(getSurface()).decoration as BoxDecoration;
  BorderSide border(WidgetTester t)=>(decor(t).border as Border).top;

  testWidgets('all painted state borders, text and label semantics share 44dp', (t) async {
    final c=TextEditingController(text:'Пример'), focus=FocusNode();
    addTearDown(c.dispose);addTearDown(focus.dispose);
    for(final theme in [appLightTheme,appDarkTheme]){
      Future<void> put({bool enabled=true,bool readOnly=false,String? error}) async {
        await t.pumpWidget(MaterialApp(theme:theme,themeAnimationDuration:Duration.zero,home:Scaffold(body:Center(child:SizedBox(width:320,child:AppTextField(controller:c,focusNode:focus,labelText:'Название',hintText:'Пример',enabled:enabled,readOnly:readOnly,errorText:error))))));
        await t.pump();
      }
      await put();
      final normalFill=decor(t).color,normalStroke=border(t);
      expect(t.getSize(getSurface()).height,44);
      expect(t.widget<Text>(find.text('Название')).style!.fontSize,16);
      final inner=t.widget<TextField>(find.byType(TextField));
      expect(inner.style!.fontSize,16);
      expect(inner.decoration!.hintStyle!.fontSize,16);
      focus.requestFocus();await t.pump();await t.pump(const Duration(milliseconds:100));
      expect(border(t).color,theme.colorScheme.primary);
      expect(border(t).width,2);
      expect(t.getSize(getSurface()).height,44);
      focus.unfocus();await t.pump();await t.pump(const Duration(milliseconds:100));
      expect(border(t),normalStroke);
      await put(error:'Ошибка');
      expect(border(t).color,theme.colorScheme.error);
      expect(t.widget<Text>(find.text('Ошибка')).style!.fontSize,16);
      focus.requestFocus();await t.pump();await t.pump(const Duration(milliseconds:100));
      expect(border(t).color,theme.colorScheme.error);
      expect(border(t).width,2);
      focus.unfocus();await t.pump();await t.pump(const Duration(milliseconds:100));
      await put(enabled:false);
      expect(decor(t).color,isNot(normalFill));
      expect(border(t),isNot(normalStroke));
      expect(t.widget<TextField>(find.byType(TextField)).style!.color,
        theme.colorScheme.onSurface.withValues(alpha:.38));
      await put(readOnly:true);
      expect(decor(t).color,isNot(normalFill));
      expect(t.widget<TextField>(find.byType(TextField)).readOnly,true);
      expect(t.widget<TextField>(find.byType(TextField)).style!.color,theme.colorScheme.onSurface);
      expect(t.takeException(),isNull);
    }
  });

  testWidgets('desktop hover and instant touch press reset on up/cancel/drag; no sticky touch', (t) async {
    final c=TextEditingController(),f=FocusNode();
    addTearDown(c.dispose);addTearDown(f.dispose);
    final theme=appLightTheme;
    await t.pumpWidget(MaterialApp(theme:theme,themeAnimationDuration:Duration.zero,home:Scaffold(body:Center(child:SizedBox(width:320,child:AppTextField(controller:c,focusNode:f))))));
    final r=t.getRect(getSurface());
    final normal=border(t);
    final mouse=await t.createGesture(kind:PointerDeviceKind.mouse);
    await mouse.addPointer(location:const Offset(5,5));
    await mouse.moveTo(r.center);await t.pump();
    expect(border(t).color,theme.colorScheme.onSurfaceVariant);
    await mouse.moveTo(const Offset(5,5));await t.pump();
    expect(border(t),normal);
    await mouse.removePointer();
    final press=await t.startGesture(r.center,kind:PointerDeviceKind.touch);
    await t.pump();
    expect(border(t).width,2);
    expect(f.hasFocus,false,reason:'immediate press before tap completion');
    await press.cancel();await t.pump();
    expect(border(t),normal);
    final drag=await t.startGesture(r.center,kind:PointerDeviceKind.touch);await t.pump();
    expect(border(t).width,2);
    await drag.moveBy(const Offset(0,30));await t.pump();
    expect(border(t),normal);
    await drag.cancel();await t.pump();
    expect(border(t),normal);
    final hit=await t.startGesture(Offset(r.left+6,r.top+3),kind:PointerDeviceKind.touch);
    await hit.up();await t.pump();
    expect(f.hasFocus,true);
    f.unfocus();await t.pump();
    expect(border(t),normal);
  });

  testWidgets('whole capsule works without feature focus wrapper, interactive suffix owns its tap, readOnly selector and disabled', (t) async {
    final c=TextEditingController(text:'Пример'),f=FocusNode();
    addTearDown(c.dispose);addTearDown(f.dispose);
    var taps=0,suffixTaps=0;
    Widget make({bool enabled=true,bool readOnly=false,FocusNode? focus}) => MaterialApp(theme:appLightTheme,home:Scaffold(body:Center(child:SizedBox(width:320,child:AppTextField(
      controller:c,focusNode:focus,enabled:enabled,readOnly:readOnly,variant:AppTextFieldVariant.search,
      onTap:()=>taps++,
      suffixIcon:IconButton(key:const ValueKey('suffix'),icon:const Icon(Icons.clear,size:20),onPressed:()=>suffixTaps++),
    )))));
    await t.pumpWidget(make());
    final r=t.getRect(getSurface());
    await t.tapAt(Offset(r.left+10,r.top+3));await t.pump();
    final actual=t.widget<TextField>(find.byType(TextField));
    expect(actual.focusNode!.hasFocus,true);
    expect(taps,1);
    actual.focusNode!.unfocus();await t.pump();
    await t.tap(find.byKey(const ValueKey('suffix')));await t.pump();
    expect(suffixTaps,1);expect(taps,1);
    expect(actual.focusNode!.hasFocus,false);
    await t.pumpWidget(make(readOnly:true,focus:f));await t.pump();
    await t.tapAt(Offset(r.left+12,r.top+3));await t.pump();
    expect(taps,2);expect(f.hasFocus,true);
    final value=c.text;
    await t.sendKeyEvent(LogicalKeyboardKey.keyA);await t.pump();
    expect(c.text,value);
    f.unfocus();await t.pump();
    await t.pumpWidget(make(enabled:false,focus:f));await t.pump();
    await t.tapAt(Offset(r.left+12,r.top+3));await t.pump();
    expect(f.hasFocus,false);expect(taps,2);
    await t.tap(find.byKey(const ValueKey('suffix')),warnIfMissed:false);await t.pump();
    expect(suffixTaps,1);
    expect(t.widget<Icon>(find.byIcon(Icons.search_rounded)).size,AppIconSizes.minimum);
    expect(t.takeException(),isNull);
  });

  testWidgets('real Form validation/controller changes/reset use same capsule and message outside', (t)async {
    final c=TextEditingController(text:'seed'),f=FocusNode(),form=GlobalKey<FormState>();
    final replacement=TextEditingController(text:'replacement');
    addTearDown(c.dispose);addTearDown(replacement.dispose);addTearDown(f.dispose);
    final changed=<String>[];
    Widget make(TextEditingController controller)=>MaterialApp(theme:appLightTheme,home:Scaffold(body:Center(child:SizedBox(width:320,child:Form(key:form,child:AppTextField(
      controller:controller,focusNode:f,labelText:'Название',hintText:'Пример',validator:(v)=>(v??'').isEmpty?'Введите значение':null,onChanged:changed.add
    ))))));
    await t.pumpWidget(make(c));await t.pump();
    expect(form.currentState!.validate(),true);
    expect(t.getSize(getSurface()).height,AppControlTokens.height);
    c.clear();await t.pump();
    expect(form.currentState!.validate(),false);await t.pump();
    expect(find.text('Введите значение'),findsOneWidget);
    expect(border(t).color,appLightTheme.colorScheme.error);
    expect(t.getSize(getSurface()).height,AppControlTokens.height);
    await t.enterText(find.byType(TextField),'now');await t.pump();
    expect(changed.last,'now');
    expect(form.currentState!.validate(),true);await t.pump();
    expect(find.text('Введите значение'),findsNothing);
    form.currentState!.reset();await t.pump();
    expect(c.text,'seed');expect(changed.last,'seed');
    await t.pumpWidget(make(replacement));await t.pump();
    c.clear();await t.pump();
    expect(form.currentState!.validate(),true);
    replacement.clear();await t.pump();
    expect(form.currentState!.validate(),false);
    expect(t.takeException(),isNull);
  });

  testWidgets('keyboard focus and multiline remain native editor variants', (t) async {
    final c=TextEditingController(),m=TextEditingController();
    final f=FocusNode();
    addTearDown(c.dispose);addTearDown(m.dispose);addTearDown(f.dispose);
    await t.pumpWidget(MaterialApp(theme:appLightTheme,home:Scaffold(body:Column(children:[
      AppTextField(controller:c,focusNode:f,variant:AppTextFieldVariant.email),
      AppTextField(controller:m,variant:AppTextFieldVariant.multiline),
    ]))));
    await t.sendKeyEvent(LogicalKeyboardKey.tab);await t.pump();
    expect(f.hasFocus,true);expect(border(t).width,2);
    final fields=t.widgetList<TextField>(find.byType(TextField)).toList();
    expect(fields.first.keyboardType,TextInputType.emailAddress);
    expect(fields.last.maxLines,6);
    expect(t.getSize(find.byType(TextField).last).height,greaterThan(44));
    expect(t.takeException(),isNull);
  });
}
