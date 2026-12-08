import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
Future<void> main() async { WidgetsFlutterBinding.ensureInitialized(); final prefs=await SharedPreferences.getInstance(); runApp(Lab(prefs:prefs)); }
class Lab extends StatefulWidget { const Lab({super.key,required this.prefs}); final SharedPreferences prefs; @override State<Lab> createState()=>_LabState(); }
class _LabState extends State<Lab>{
 final title=TextEditingController(),body=TextEditingController();
 String category='Спорт'; bool done=false; int? start; int elapsed=0; Timer? timer;
 final categories=['Спорт','Работа','Отдых'];
 final rows=List.generate(10000,(i)=>[i%3,15+i%46]);
 int get now=>DateTime.now().millisecondsSinceEpoch;
 int get seconds=>elapsed+(start==null?0:((now-start!)~/1000).clamp(0,2147483647).toInt());
 String get clock=>[seconds~/3600,seconds~/60%60,seconds%60].map((e)=>e.toString().padLeft(2,'0')).join(':');
 @override void initState(){super.initState();final m=jsonDecode(widget.prefs.getString('life-lab-flutter')??'{}') as Map<String,dynamic>;title.text=m['title']??'Тренировка в зале';body.text=m['body']??'Сегодня увеличил рабочий вес.';category=m['category']??'Спорт';done=m['planDone']??false;start=m['startedAt'];elapsed=m['elapsed']??0;timer=Timer.periodic(const Duration(milliseconds:250),(_){if(mounted&&start!=null)setState((){});});}
 Future<void> save()async{await widget.prefs.setString('life-lab-flutter',jsonEncode({'title':title.text,'body':body.text,'category':category,'planDone':done,'startedAt':start,'elapsed':elapsed}));}
 @override void dispose(){timer?.cancel();title.dispose();body.dispose();super.dispose();}
 Widget panel(String heading,List<Widget> children)=>Container(margin:const EdgeInsets.only(bottom:16),padding:const EdgeInsets.all(20),decoration:BoxDecoration(color:Colors.white,border:Border.all(color:const Color(0xffe4e6eb)),borderRadius:BorderRadius.circular(16)),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Text(heading,style:const TextStyle(fontWeight:FontWeight.w600,fontSize:16)),const SizedBox(height:12),...children]));
 Widget action(String label,VoidCallback f,{Key? key})=>FilledButton(key:key,onPressed:f,child:Text(label));
 @override Widget build(BuildContext context)=>MaterialApp(title:'LIFE OS — Flutter',debugShowCheckedModeBanner:false,theme:ThemeData(useMaterial3:true,colorScheme:ColorScheme.fromSeed(seedColor:const Color(0xff32363f)),scaffoldBackgroundColor:const Color(0xfff6f7f9),inputDecorationTheme:const InputDecorationTheme(border:OutlineInputBorder(borderRadius:BorderRadius.all(Radius.circular(9))))),home:Scaffold(body:SafeArea(child:Center(child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:740),child:ListView(padding:const EdgeInsets.all(24),children:[
 const Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text('LIFE OS',style:TextStyle(fontSize:22,fontWeight:FontWeight.w600)),Text('Flutter')]),const SizedBox(height:20),
 panel('Заметка',[TextField(key:const Key('title'),controller:title,decoration:const InputDecoration(labelText:'Название')),const SizedBox(height:12),TextField(key:const Key('body'),controller:body,minLines:4,maxLines:8,decoration:const InputDecoration(labelText:'Текст')),const SizedBox(height:12),DropdownButtonFormField<String>(value:category,items:categories.map((s)=>DropdownMenuItem(value:s,child:Text(s))).toList(),onChanged:(v)=>setState(()=>category=v!),decoration:const InputDecoration(labelText:'Категория')),const SizedBox(height:12),Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[const Text('Локально'),action('Сохранить',()=>unawaited(save()),key:const Key('save'))])]),
 panel('Таймер',[Text(clock,key:const Key('clock'),style:const TextStyle(fontSize:32)),Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[const Chip(label:Text('Спорт')),action(start==null?'Начать':'Остановить',(){setState((){if(start==null){start=now;}else{elapsed=seconds;start=null;}});unawaited(save());},key:const Key('timer'))])]),
 panel('План',[Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[const Text('Тренировка'),action(done?'Выполнено':'Выполнить',(){setState(()=>done=!done);unawaited(save());},key:const Key('plan'))])]),
 panel('Хронология · 10 000 записей',[SizedBox(height:300,child:ListView.builder(itemCount:100,itemExtent:40,itemBuilder:(context,i)=>DecoratedBox(decoration:const BoxDecoration(border:Border(bottom:BorderSide(color:Color(0xffe4e6eb)))),child:Row(mainAxisAlignment:MainAxisAlignment.spaceBetween,children:[Text(categories[rows[i][0]]),Text('${rows[i][1]} мин')]))))])
 ])))))));
}
