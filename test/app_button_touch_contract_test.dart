import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:counter/core/theme.dart';
import 'package:counter/core/app_control_tokens.dart';
import 'package:counter/core/widgets/app_button.dart';

void main(){
 const feedback=ValueKey('app-button-touch-pressed');
 testWidgets('touch down paints immediately, release/cancel/drag reset, disabled/loading no paint',(t)async{
  int count=0;
  for(final theme in [appLightTheme,appDarkTheme])for(final variant in AppButtonVariant.values){
   await t.pumpWidget(MaterialApp(theme:theme,home:Scaffold(body:Center(child:AppButton(label:'Сохранить',variant:variant,onPressed:()=>count++)))));await t.pump();
   final before=t.getSize(find.byType(AppButton));final center=t.getCenter(find.byType(AppButton));final prev=count;final g=await t.startGesture(center,kind:PointerDeviceKind.touch);await t.pump();
   expect(find.byKey(feedback),findsOneWidget,reason:'immediate frame $variant');expect(count,prev);expect(t.getSize(find.byType(AppButton)),before);
   await g.up();await t.pump();expect(find.byKey(feedback),findsNothing);expect(count,prev+1);
   final cancelled=await t.startGesture(center,kind:PointerDeviceKind.touch);await t.pump();expect(find.byKey(feedback),findsOneWidget);await cancelled.cancel();await t.pump();expect(find.byKey(feedback),findsNothing);expect(count,prev+1);
   final scroll=await t.startGesture(center,kind:PointerDeviceKind.touch);await t.pump();expect(find.byKey(feedback),findsOneWidget);await scroll.moveBy(const Offset(0,25));await t.pump();expect(find.byKey(feedback),findsNothing);await scroll.cancel();await t.pump();expect(count,prev+1);
   final mouse=await t.startGesture(center,kind:PointerDeviceKind.mouse);await t.pump();expect(find.byKey(feedback),findsNothing);await mouse.cancel();await t.pump();
  }
  for(final loading in [false,true]){await t.pumpWidget(MaterialApp(theme:appLightTheme,home:Scaffold(body:Center(child:AppButton(label:'Сохранить',loading:loading,onPressed:loading?()=>count++:null)))));await t.pump();final down=await t.startGesture(t.getCenter(find.byType(AppButton)),kind:PointerDeviceKind.touch);await t.pump();expect(find.byKey(feedback),findsNothing);await down.cancel();await t.pump();}
 });
 testWidgets('leading/trailing directional padding, text-only and loading symmetric; sizes unchanged',(t)async{
  for(final size in AppButtonSize.values)for(final dir in TextDirection.values)for(final position in ['none','leading','trailing','both']){
   final lead=position=='leading'||position=='both',trail=position=='trailing'||position=='both';
   await t.pumpWidget(MaterialApp(theme:appLightTheme,home:Directionality(textDirection:dir,child:Scaffold(body:Center(child:AppButton.primary(label:'Сохранить',size:size,icon:lead?Icons.add:null,trailingIcon:trail?Icons.chevron_right:null,onPressed:(){}))))));await t.pump();
   final btn=t.widget<FilledButton>(find.byType(FilledButton));final pad=btn.style!.padding!.resolve({})! as EdgeInsetsDirectional;final base=switch(size){AppButtonSize.s=>12.0,AppButtonSize.m=>14.0,AppButtonSize.l=>20.0};final compensation=((lead?1:0)-(trail?1:0))*AppControlTokens.buttonIconOpticalCompensation;expect(pad.start,base-compensation);expect(pad.end,base+compensation);expect(pad.horizontal,base*2);expect(t.getSize(find.byType(AppButton)).height,switch(size){AppButtonSize.s=>32.0,AppButtonSize.m=>44.0,AppButtonSize.l=>48.0});
  }
 });
 testWidgets('keyboard activation remains independent of touch layer',(t)async{
  int count=0;
  await t.pumpWidget(MaterialApp(theme:appLightTheme,home:Scaffold(body:Center(child:AppButton.primary(label:'Пример',onPressed:()=>count++)))));await t.pump();
  await t.sendKeyEvent(LogicalKeyboardKey.tab);await t.pump();
  await t.sendKeyEvent(LogicalKeyboardKey.enter);await t.pump();expect(count,1);
  await t.sendKeyEvent(LogicalKeyboardKey.space);await t.pump();expect(count,2);expect(find.byKey(feedback),findsNothing);
 });
}
