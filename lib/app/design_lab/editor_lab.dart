import 'dart:async';
import 'dart:math' as math;

import 'package:counter/core/theme.dart';
import 'package:counter/core/widgets/app_button.dart';
import 'package:counter/core/widgets/chip_component.dart';
import 'package:counter/core/widgets/compact_nav_controls.dart';
import 'package:counter/core/widgets/omni_date_time_picker_dialog.dart';
import 'package:counter/data/models.dart';
import 'package:counter/features/notes/note_editor_page.dart';
import 'package:counter/features/notes/notes_figma_tokens.dart';
import 'package:counter/features/shared/edit_sheet/editor_v45_chrome.dart';
import 'package:counter/shared/categories/picker/category_picker_contracts.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

enum LabEditor { all, note, plan }
enum LabMode { creating, existing }

/// v45 B1 review surface. The two editor panes reuse production components.
/// All fixtures, category choices and drafts live in this isolated process.
class EditorDesignLab extends StatefulWidget {
  const EditorDesignLab({super.key});
  @override
  State<EditorDesignLab> createState() => _EditorDesignLabState();
}

class _EditorDesignLabState extends State<EditorDesignLab> {
  LabEditor _editor = LabEditor.all;
  LabMode _mode = LabMode.creating;
  bool _wide = false, _dark = false, _android = false;
  int _revision = 0;
  late final _LabCategories _categories;
  @override
  void initState() {
    super.initState();
    _categories = _LabCategories()..attach();
  }
  @override
  void dispose() { _categories.dispose(); super.dispose(); }

  Widget _group(List<Widget> children) => DecoratedBox(
    decoration: BoxDecoration(color: _dark ? const Color(0xff303642) : const Color(0xffdfe5ee),
      borderRadius: BorderRadius.circular(12)),
    child: Padding(padding: const EdgeInsets.all(4), child: Row(mainAxisSize: MainAxisSize.min, children: children)));
  Widget _choice(String text, bool selected, VoidCallback action, Key key) => Material(
    color: selected ? (_dark ? const Color(0xff424a59) : Colors.white) : Colors.transparent,
    borderRadius: BorderRadius.circular(9),
    child: InkWell(key: key, borderRadius: BorderRadius.circular(9), onTap: action,
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Text(text, style: TextStyle(fontSize: 15, fontWeight: selected ? FontWeight.w600 : FontWeight.w400)))));

  @override
  Widget build(BuildContext context) {
    final theme = (_dark ? appDarkTheme : appLightTheme).copyWith(
      platform: _wide ? TargetPlatform.windows : _android ? TargetPlatform.android : TargetPlatform.iOS);
    return Theme(data: theme, child: Builder(builder: (context) {
      final s = Theme.of(context).colorScheme;
      final size = MediaQuery.sizeOf(context);
      final viewportHeight = size.height;
      final frameHeight = math.min(850.0, math.max(580.0, viewportHeight - 135));
      final desiredWidth = _wide ? 760.0 : 390.0;
      final types = _editor == LabEditor.all ? [LabEditor.note, LabEditor.plan] : [_editor];
      final pad = size.width < 600 ? 10.0 : 28.0;
      return Scaffold(backgroundColor: _dark ? const Color(0xff20242c) : const Color(0xffeef2f7),
        body: SafeArea(child: Column(children: [
          Padding(padding: EdgeInsets.fromLTRB(pad, 16, pad, 12),
            child: Align(alignment: Alignment.center, child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1700),
              child: Wrap(spacing: 10, runSpacing: 10, alignment: WrapAlignment.spaceBetween,
                crossAxisAlignment: WrapCrossAlignment.center, children: [
                  Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                    Text('LIFE OS · редакторы', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w600, color: s.onSurface)),
                    Text('B1 · HTML v45 / Flutter · тестовая версия v3',
                      style: TextStyle(fontSize: 13, color: s.onSurfaceVariant)),
                  ]),
                  Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    _group([for (final (kind, label) in [
                      (LabEditor.all, 'Все редакторы'), (LabEditor.note, 'Заметка'), (LabEditor.plan, 'План')])
                      _choice(label, _editor == kind, () => setState(() => _editor = kind), ValueKey('lab-editor-${kind.name}'))]),
                    _group([for (final (mode, label) in [(LabMode.creating, 'Создание'), (LabMode.existing, 'Редактирование')])
                      _choice(label, _mode == mode, () => setState(() => _mode = mode), ValueKey('lab-mode-${mode.name}'))]),
                    _group([
                      _choice('Мобильный', !_wide, () => setState(() => _wide = false), const ValueKey('lab-device-phone')),
                      _choice('Desktop', _wide, () => setState(() => _wide = true), const ValueKey('lab-device-desktop'))]),
                    _group([_choice(_dark ? 'Светлая тема' : 'Тёмная тема', false,
                      () => setState(() => _dark = !_dark), const ValueKey('lab-theme'))]),
                    if (!_wide) _group([_choice(_android ? 'Android' : 'iOS', false,
                      () => setState(() => _android = !_android), const ValueKey('lab-platform'))]),
                    AppButton.ghost(key: const ValueKey('lab-reset'), label: 'Сбросить', size: AppButtonSize.s,
                      icon: Icons.refresh_rounded, onPressed: () => setState(() => _revision++)),
                  ]),
                ])))),
          Expanded(child: LayoutBuilder(builder: (context, constraints) {
            final width = math.min(desiredWidth, math.max(1.0, constraints.maxWidth - 2*pad));
            return SingleChildScrollView(padding: EdgeInsets.fromLTRB(pad, 0, pad, 18),
              child: Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1700),
                child: Wrap(alignment: WrapAlignment.center, spacing: 22, runSpacing: 22, children: [
                  for (final kind in types)
                    SizedBox(width: width, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Padding(padding: const EdgeInsets.fromLTRB(3, 0, 3, 9), child: Row(children: [
                        Expanded(child: Text(_mode == LabMode.creating
                          ? (kind == LabEditor.note ? 'Новая заметка' : 'Новый план')
                          : (kind == LabEditor.note ? 'Самостоятельная заметка' : 'Редактор плана'),
                          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600))),
                        Text(_mode == LabMode.creating ? 'Создание' : 'B1 · Редактирование',
                          style: TextStyle(fontSize: 13, color: s.onSurfaceVariant)),
                      ])),
                      Container(height: frameHeight, decoration: BoxDecoration(
                        color: NotesFigmaTokens.surfaceCard(context),
                        borderRadius: BorderRadius.circular(_wide ? 18 : 24),
                        border: Border.all(color: _dark ? const Color(0xff373b45) : const Color(0xffdfe4eb)),
                        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: .07), blurRadius: 35, offset: const Offset(0, 8))]),
                        clipBehavior: Clip.antiAlias,
                        child: MediaQuery(data: MediaQuery.of(context).copyWith(
                          size: Size(width-2, frameHeight-2), padding: EdgeInsets.zero, viewPadding: EdgeInsets.zero),
                          child: Material(color: NotesFigmaTokens.surfaceCard(context), child: Column(children: [
                            if (!_wide) const _LabStatusBar(),
                            Expanded(child: Navigator(
                              key: ValueKey('pane-${kind.name}-${_mode.name}-$_revision'),
                              onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => _LabEditorSurface(
                                editor: kind, mode: _mode, wide: _wide)),
                            )),
                            if (!_wide) const _LabHomeBar(),
                          ]))),
                      ),
                    ])),
                ]))));
          })),
          Padding(padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: Text('Только демоданные · нажмите текст плана для набора, прокрутите для компактного чтения · без записи в LIFE OS',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: s.onSurfaceVariant))),
        ])));
    }));
  }
}

class _LabStatusBar extends StatelessWidget {
  const _LabStatusBar();
  @override
  Widget build(BuildContext context) => const Padding(padding: EdgeInsets.symmetric(horizontal: 22),
    child: SizedBox(height: 27, child: Row(children: [
      Text('10:24', style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600)), Spacer(),
      Icon(Icons.signal_cellular_alt, size: 14), SizedBox(width: 4),
      Icon(Icons.wifi, size: 14), SizedBox(width: 4), Icon(Icons.battery_full, size: 14),
    ])));
}
class _LabHomeBar extends StatelessWidget {
  const _LabHomeBar();
  @override
  Widget build(BuildContext context) => Padding(padding: const EdgeInsets.only(bottom: 7, top: 3),
    child: Container(width: 100, height: 4, decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .85), borderRadius: BorderRadius.circular(5))));
}

/// Explicit in-memory binding for the existing category picker. No Brain/auth.
class _LabCategories {
  final _stream = StreamController<List<CategoryRule>>.broadcast();
  final roots = <CategoryRule>[
    CategoryRule(id: 1, name: 'Работа', colorValue: 0xff286be3, children: [
      CategoryRule(id: 11, name: 'Проекты', colorValue: 0xff286be3),
      CategoryRule(id: 12, name: 'Встречи', colorValue: 0xff286be3)]),
    CategoryRule(id: 2, name: 'Спорт', colorValue: 0xff48a130, children: [
      CategoryRule(id: 21, name: 'Тренировки', colorValue: 0xff48a130),
      CategoryRule(id: 22, name: 'Кардио', colorValue: 0xff48a130)]),
    CategoryRule(id: 3, name: 'Здоровье', colorValue: 0xff008f87, children: [
      CategoryRule(id: 31, name: 'Сон', colorValue: 0xff008f87)]),
    CategoryRule(id: 4, name: 'Личное', colorValue: 0xffff79aa, children: [
      CategoryRule(id: 41, name: 'Дом', colorValue: 0xffff79aa)]),
    CategoryRule(id: 5, name: 'Учёба', colorValue: 0xff725eb5),
    CategoryRule(id: 6, name: 'Путешествия', colorValue: 0xff47bce9),
  ];
  int _next = 100;
  List<CategoryRule> _path(int id, [List<CategoryRule>? list]) {
    for (final node in list ?? roots) {
      if (node.id == id) return [node];
      final path = _path(id, node.children ?? []);
      if (path.isNotEmpty) return [node, ...path];
    }
    return [];
  }
  void attach() {
    CategoryTreeSource.getChildrenOf = (id) => id == null ? roots : _path(id).lastOrNull?.children ?? [];
    CategoryTreeSource.categoryStream = () => _stream.stream;
    CategoryTreeSource.pathFromRootToLocalId = (id) => _path(id).map((x) => x.id).toList();
    CategoryTreeSource.categoryExists = (id) => _path(id).isNotEmpty;
    CategoryTreeSource.getCategoryPath = (id) => _path(id).map((x) => x.name).join(' / ');
    CategoryTreeSource.getParentId = (id) { final p = _path(id); return p.length > 1 ? p[p.length-2].id : null; };
    CategoryTreeSource.newLocalId = () => _next++;
    CategoryPickerActions.isCreateAllowed = () => true;
    CategoryPickerActions.addNestedCategory = (parent, child) async {
      if (parent == null) { roots.add(child); }
      else { final node = _path(parent).lastOrNull; if (node == null) return null; (node.children ??= []).add(child); }
      _stream.add(roots.toList()); return child.id;
    };
    CategoryPickerActions.findCreatedUnderParent = ({required parentLocalId, required displayName}) =>
      CategoryTreeSource.childrenOf(parentLocalId).where((x) => x.name == displayName).firstOrNull?.id;
  }
  void dispose() {
    CategoryTreeSource.getChildrenOf = null; CategoryTreeSource.categoryStream = null;
    CategoryTreeSource.pathFromRootToLocalId = null; CategoryTreeSource.categoryExists = null;
    CategoryTreeSource.getCategoryPath = null; CategoryTreeSource.getParentId = null; CategoryTreeSource.newLocalId = null;
    CategoryPickerActions.isCreateAllowed = null; CategoryPickerActions.addNestedCategory = null;
    CategoryPickerActions.findCreatedUnderParent = null;
    _stream.close();
  }
}
const _tags = <Tag>[
  Tag(tagId: 1, name: 'Urgent', color: '#000000'),
  Tag(tagId: 2, name: 'Силовая', color: '#48A130'),
  Tag(tagId: 3, name: 'Зал', color: '#FF7900'),
  Tag(tagId: 4, name: 'Кардио', color: '#008F87'),
  Tag(tagId: 5, name: 'Личное', color: '#FF79AA'),
];

class _LabEditorSurface extends StatefulWidget {
  const _LabEditorSurface({required this.editor, required this.mode, required this.wide});
  final LabEditor editor;
  final LabMode mode;
  final bool wide;
  @override
  State<_LabEditorSurface> createState() => _LabEditorSurfaceState();
}
class _LabEditorSurfaceState extends State<_LabEditorSurface> {
  late final TextEditingController _title;
  late NoteDocument _document;
  final _reading = ValueNotifier<double>(0);
  final _keyboard = ValueNotifier<String?>(null);
  bool _closed = false, _bodyFocused = false;
  late bool _creating;
  int _tab = 0;
  int? _categoryId;
  DateTime? _start, _end;
  final _selected = <Tag>[];
  static final _fallback = DateTime(2026, 11, 27);
  bool get _note => widget.editor == LabEditor.note;
  String get _category => _categoryId == null ? (_note ? 'Без категории' : 'Выбрать категорию') : CategoryTreeSource.pathLabel(_categoryId!);
  bool get _writing => _bodyFocused;
  @override
  void initState() {
    super.initState();
    _creating = widget.mode == LabMode.creating;
    _title = TextEditingController(text: _creating ? '' : _note ? 'Поездка в Петербург' : 'Тренировка в зале');
    _categoryId = _creating ? null : _note ? 6 : 21;
    if (!_creating) {
      _start = DateTime(2026, 11, 27, 18, 30);
      _end = DateTime(2026, 11, 27, 19, 45);
    }
    _document = NoteDocument(blocks: _creating
      ? [const NoteBlock(id: 'empty', type: NoteBlockType.paragraph)]
      : _fixture(_note));
  }
  @override
  void dispose() { _title.dispose(); _reading.dispose(); _keyboard.dispose(); super.dispose(); }
  void _close() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() { _closed = true; _bodyFocused = false; });
  }
  Future<void> _confirmClose({bool delete = false}) async {
    if (!_creating && !delete) { _close(); return; }
    final yes = await showDialog<bool>(context: context, useRootNavigator: false, builder: (ctx) => AlertDialog(
      title: Text(delete ? 'Удалить план?' : 'Отменить создание?'),
      content: Text(delete ? 'Это действие нельзя отменить.' : 'Введённые данные черновика будут сброшены.'),
      actions: [AppButton.ghost(label: delete ? 'Отмена' : 'Продолжить', onPressed: () => Navigator.pop(ctx,false)),
        AppButton.destructive(label: delete ? 'Удалить' : 'Отменить создание', onPressed: () => Navigator.pop(ctx,true))]));
    if (yes != true || !mounted) return;
    _title.clear(); _start = null; _end = null; _categoryId = null; _selected.clear();
    _document = const NoteDocument(blocks: [NoteBlock(id:'empty', type: NoteBlockType.paragraph)]);
    _creating = true; _close();
  }
  void _finishCreation() {
    if (_title.text.trim().isEmpty) return;
    setState(() => _creating = false);
    FocusManager.instance.primaryFocus?.unfocus();
  }
  void _focusChanged(bool focused) {
    if (!mounted || _bodyFocused == focused) return;
    setState(() => _bodyFocused = focused);
    if (!focused) _reading.value = 1;
  }
  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical || _writing) return false;
    final value = (n.metrics.pixels / 80).clamp(0.0, 1.0).toDouble();
    if (value != _reading.value) WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_writing) _reading.value = value;
    });
    return false;
  }
  void _key(String key) { _keyboard.value = null; _keyboard.value = key; }
  Widget _realEditor({required bool inline}) => NoteEditorPage(
    key: ValueKey(inline ? 'lab-plan-document' : 'lab-note-document'),
    task: PlanningTask(id: 0, title: _title.text, categoryId: _categoryId ?? 0, dateKey: '2026-11-27',
      tags: !_creating && _note ? const [Tag(tagId: 101, name:'#поездка'), Tag(tagId: 102, name:'#выходные')] : const [],
      updatedAt: _creating ? null : DateTime(2026, 11, 27, 10, 24)),
    parityPreview: true, previewMediaEnabled: true,
    previewClose: _close, previewTitleChanged: inline ? null : (value) => _title.text = value,
    previewCategoryLabel: _category, previewInput: inline ? _keyboard : null,
    inlineBodyOnly: inline, inlineKeyboardActive: inline && _writing,
    initialDocument: _document, onDocumentChanged: (value) => _document = value,
  );
  Future<void> _time(bool start, Rect? anchor) async {
    final initial = (start ? _start : _end) ?? DateTime(2026, 11, 27, start ? 18 : 19, start ? 30 : 45);
    final render = Navigator.of(context).context.findRenderObject();
    final rect = anchor == null || render is! RenderBox ? null : anchor.shift(-render.localToGlobal(Offset.zero));
    final next = await showOmniDateTimePickerDialog(context, initial: initial,
      firstDate: DateTime(2020), lastDate: DateTime(2030, 12, 31),
      heading: start ? 'Начало' : 'Окончание', sourceRect: rect, useRootNavigator: false);
    if (next == null || !mounted) return;
    setState(() { if (start) { _start = next; } else { _end = next; } });
  }
  Widget _tabs() => Row(children: [
    for (final (i, label) in ['Заметки','Повтор','Параллельные планы'].indexed)
      Padding(padding: EdgeInsets.only(right: i == 2 ? 0 : 15), child: InkWell(
        onTap: () { FocusManager.instance.primaryFocus?.unfocus(); setState(() => _tab = i); },
        child: DecoratedBox(decoration: BoxDecoration(border: Border(bottom: BorderSide(width: 2,
          color: _tab == i ? Theme.of(context).colorScheme.primary : Colors.transparent))),
          child: AppCompactTextTab(text: label, fontSize: 15, inheritWeight: true)))),
  ]);
  Widget _details(double p) => Padding(padding: const EdgeInsets.symmetric(horizontal: 24),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 2),
      EditorV45TimeCard(start: _start, end: _end, fallbackDate: _fallback,
        onStart: (r) => _time(true, r), onEnd: (r) => _time(false, r), readingProgress: p),
      SizedBox(height: 18 - 6*p),
      EditorV45CategoryRow(value: _categoryId, display: _category,
        onChanged: (id) => setState(() => _categoryId = id)),
      SizedBox(height: 44, child: TagQuickPickStrip(tags: _tags, selected: _selected,
        variant: CategoryChipVariant.largePicker, editorInteraction: true,
        onToggle: (tag) => setState(() { if (_selected.contains(tag)) { _selected.remove(tag); } else { _selected.add(tag); } }))),
      SizedBox(height: 16 - 4*p),
      SingleChildScrollView(scrollDirection: Axis.horizontal, child: _tabs()),
    ]));
  Widget _plan() {
    final keyboardVisible = _writing && !widget.wide && kIsWeb && MediaQuery.viewInsetsOf(context).bottom == 0;
    return Column(children: [
      EditorV45Title(controller: _title, onChanged: (_) => setState(() {}),
        onClose: () => _confirmClose(), creating: _creating, writing: _writing,
        contextLabel: 'Заметка плана', contextTime: editorV45Range(_start,_end)),
      EditorV45Collapsible(collapsed: _writing,
        child: ValueListenableBuilder<double>(valueListenable: _reading, builder: (_, p, _) => _details(p))),
      Expanded(child: EditorV45ActionOverlay(visible: !_writing,
        content: Stack(children: [
          Offstage(offstage: _tab != 0 && !_writing, child: Focus(onFocusChange: _focusChanged,
            child: NotificationListener<ScrollNotification>(onNotification: _onScroll,
              child: _realEditor(inline: true)))),
          if (_tab != 0 && !_writing) Center(child: Text(_tab == 1 ? 'Повтор · демонстрационный раздел' : 'Параллельные планы · демонстрационный раздел')),
        ]),
        actions: EditorV45Actions(primaryLabel: _creating ? 'Создать план' : 'Закрыть',
          onPrimary: _creating ? (_title.text.trim().isEmpty ? null : _finishCreation) : _close,
          onCancel: _creating ? () => _confirmClose() : null,
          onDelete: _creating ? null : () => _confirmClose(delete: true)))),
      if (keyboardVisible) _LabKeyboard(onKey: _key),
    ]);
  }
  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 320), reverseDuration: const Duration(milliseconds: 240),
    switchInCurve: Curves.easeOutCubic, switchOutCurve: Curves.easeInCubic,
    transitionBuilder: (child, a) => FadeTransition(opacity: a,
      child: SlideTransition(position: Tween(begin: const Offset(0,.045), end: Offset.zero).animate(a), child: child)),
    child: _closed ? Center(key: const ValueKey('lab-closed'), child: Column(mainAxisSize: MainAxisSize.min, children: [
      const Text('Редактор закрыт'), const SizedBox(height: 16),
      AppButton.primary(label: 'Открыть снова', onPressed: () => setState(() { _closed=false; _reading.value=0; })),
    ])) : TweenAnimationBuilder<double>(key: const ValueKey('lab-open'),
      tween: Tween(begin: 0,end: 1), duration: const Duration(milliseconds:320), curve: Curves.easeOutCubic,
      builder: (_, t, child) => Opacity(opacity:t, child:Transform.translate(offset:Offset(0,24*(1-t)),child:child)),
      child: _note ? _realEditor(inline:false) : _plan()));
}

/// Simulated OS keyboard is part of the preview device, not an app control.
/// It is hidden on real keyboard insets and never creates another editor.
class _LabKeyboard extends StatefulWidget {
  const _LabKeyboard({required this.onKey});
  final ValueChanged<String> onKey;
  @override
  State<_LabKeyboard> createState()=>_LabKeyboardState();
}
class _LabKeyboardState extends State<_LabKeyboard> {
  bool _english=false, _numbers=false, _shift=false;
  Widget _key(String label, VoidCallback action, {int flex=1, bool modifier=false}) => Expanded(flex:flex,
    child: Padding(padding: const EdgeInsets.symmetric(horizontal:2), child: Material(
      color: modifier ? const Color(0xffb0b6c1) : const Color(0xfff9fafb), borderRadius: BorderRadius.circular(5),
      child: InkWell(canRequestFocus:false,onTap:action,borderRadius: BorderRadius.circular(5),
        child: Center(child: Text(label,style:TextStyle(fontSize:label.length>2?14:20,color:const Color(0xff172033))))))));
  Widget _letters(String row) => Row(children: [
    for (final rune in row.runes) _key(_shift ? String.fromCharCode(rune).toUpperCase() : String.fromCharCode(rune), () {
      widget.onKey(_shift ? String.fromCharCode(rune).toUpperCase() : String.fromCharCode(rune));
      if (_shift) setState(()=>_shift=false);
    }),
  ]);
  @override
  Widget build(BuildContext context) {
    final rows = _numbers ? ['1234567890','-/:;()₽&@','.,?!'] : _english ? ['qwertyuiop','asdfghjkl','zxcvbnm'] : ['йцукенгшщзх','фывапролджэ','ячсмитьбю'];
    return ExcludeFocus(child: Container(key:const ValueKey('lab-keyboard'), height: 270,
      color: Theme.of(context).brightness == Brightness.dark ? const Color(0xff373b45) : const Color(0xffd1d5dc),
      padding: const EdgeInsets.fromLTRB(4,4,4,8), child: Column(children:[
        const SizedBox(height:22, child:Center(child:Text('Демонстрационная клавиатура',style:TextStyle(fontSize:11)))),
        Expanded(child:_letters(rows[0])), const SizedBox(height:7),
        Expanded(child:_letters(rows[1])), const SizedBox(height:7),
        Expanded(child:Row(children:[
          _key('⇧',()=>setState(()=>_shift=!_shift),modifier:true),
          Expanded(flex:8,child:_letters(rows[2])),
          _key('⌫',()=>widget.onKey('\b'),modifier:true),
        ])), const SizedBox(height:7),
        Expanded(child:Row(children:[
          _key(_numbers?'АБВ':'123',()=>setState(()=>_numbers=!_numbers),flex:2,modifier:true),
          _key(_english?'EN':'РУ',()=>setState(()=>_english=!_english),flex:2,modifier:true),
          _key('пробел',()=>widget.onKey(' '),flex:6),
          _key('↵',()=>widget.onKey('\n'),flex:2,modifier:true),
        ])),
      ])));
  }
}

List<NoteBlock> _fixture(bool note) => note ? [
  const NoteBlock(id:'h1',type:NoteBlockType.heading,level:1,text:'Подготовка'),
  const NoteBlock(id:'p1',type:NoteBlockType.paragraph,runs:[
    NoteTextRun(text:'В первую очередь нужно '),
    NoteTextRun(text:'купить билеты и забронировать жильё',marks:NoteInlineMarks(bold:true)),
    NoteTextRun(text:'. Это будет наша '),
    NoteTextRun(text:'первая поездка в этом году',marks:NoteInlineMarks(italic:true)),NoteTextRun(text:'.')]),
  const NoteBlock(id:'p2',type:NoteBlockType.paragraph,runs:[
    NoteTextRun(text:'Проверить срок действия паспорта',marks:NoteInlineMarks(underline:true)),
    NoteTextRun(text:', '),NoteTextRun(text:'распечатать билеты',marks:NoteInlineMarks(strike:true)),
    NoteTextRun(text:' и '),NoteTextRun(text:'сохранить всё в телефоне',marks:NoteInlineMarks(highlightColor:'#ffe58a')),
    NoteTextRun(text:'. Подробнее на '),NoteTextRun(text:'сайте РЖД',marks:NoteInlineMarks(link:'https://www.rzd.ru/')),NoteTextRun(text:'.')]),
  const NoteBlock(id:'h2',type:NoteBlockType.heading,level:2,text:'Что взять с собой'),
  for(final (i,t) in ['Удобную обувь для прогулок','Тёплую одежду и зонт на случай дождя','Зарядку и пауэрбанк'].indexed)
    NoteBlock(id:'l$i',type:NoteBlockType.bulletedList,text:t),
  const NoteBlock(id:'h3',type:NoteBlockType.heading,level:3,text:'Документы'),
  for(final (i,t) in ['Паспорт','Билеты туда и обратно','Подтверждение брони'].indexed)
    NoteBlock(id:'n$i',type:NoteBlockType.numberedList,text:t),
  const NoteBlock(id:'h4',type:NoteBlockType.heading,level:2,text:'Список дел'),
  for(final (i,t) in ['Купить билеты на поезд','Забронировать отель','Составить маршрут','Скачать офлайн-карты'].indexed)
    NoteBlock(id:'c$i',type:NoteBlockType.checklist,text:t,checked:i<2),
  const NoteBlock(id:'q',type:NoteBlockType.quote,text:'«Петербург — город, в который всегда хочется возвращаться».'),
  const NoteBlock(id:'div',type:NoteBlockType.divider),
  const NoteBlock(id:'h5',type:NoteBlockType.heading,level:2,text:'Бюджет поездки'),
  const NoteBlock(id:'table',type:NoteBlockType.table,table:NoteTableData(hasHeader:true,cells:[
    ['Расход','Сумма'],['Билеты','5 480 ₽'],['Отель (2 ночи)','7 200 ₽'],['Музеи','2 000 ₽'],['Итого','14 680 ₽']])),
  const NoteBlock(id:'h6',type:NoteBlockType.heading,level:2,text:'Маршрут'),
  const NoteBlock(id:'photo',type:NoteBlockType.image,imageData:_referencePhoto,caption:'Исаакиевский собор · Санкт-Петербург'),
  
  const NoteBlock(id:'last',type:NoteBlockType.paragraph,text:'Дополнить список после бронирования.'),
] : [
  const NoteBlock(id:'h1',type:NoteBlockType.heading,level:1,text:'Программа тренировки'),
  const NoteBlock(id:'p1',type:NoteBlockType.paragraph,runs:[
    NoteTextRun(text:'Силовая тренировка на верх тела. Основная цель — техника и постепенное увеличение рабочих весов. '),
    NoteTextRun(text:'Не работать до отказа.',marks:NoteInlineMarks(bold:true))]),
  const NoteBlock(id:'h2',type:NoteBlockType.heading,level:2,text:'Разминка'),
  for(final (i,t) in ['Дорожка — 7 минут','Разминка плеч и локтей','Два лёгких подхода жима'].indexed)
    NoteBlock(id:'l$i',type:NoteBlockType.bulletedList,text:t),
  const NoteBlock(id:'h3',type:NoteBlockType.heading,level:2,text:'Основная часть'),
  const NoteBlock(id:'table',type:NoteBlockType.table,table:NoteTableData(hasHeader:true,cells:[
    ['Упражнение','Подходы','Вес'],['Жим лёжа','3 × 10','50 кг'],['Тяга блока','3 × 12','45 кг'],
    ['Жим гантелей','3 × 10','12 кг'],['Планка','3 × 45 с','—']])),
  const NoteBlock(id:'h4',type:NoteBlockType.heading,level:3,text:'Техника'),
  for(final (i,t) in ['Контролировать движение вниз.','Отдыхать 90 секунд между подходами.','Следить за дыханием.'].indexed)
    NoteBlock(id:'n$i',type:NoteBlockType.numberedList,text:t),
  const NoteBlock(id:'p2',type:NoteBlockType.paragraph,runs:[
    NoteTextRun(text:'Важное:',marks:NoteInlineMarks(italic:true)),NoteTextRun(text:' '),
    NoteTextRun(text:'не торопиться',marks:NoteInlineMarks(highlightColor:'#ffe58a')),NoteTextRun(text:', '),
    NoteTextRun(text:'фиксировать рабочий вес',marks:NoteInlineMarks(underline:true)),NoteTextRun(text:', '),
    NoteTextRun(text:'увеличивать нагрузку на каждом подходе',marks:NoteInlineMarks(strike:true)),NoteTextRun(text:'.')]),
  for(final (i,t) in ['Выпить воды','Выполнить разминку','Основные упражнения','Растяжка'].indexed)
    NoteBlock(id:'c$i',type:NoteBlockType.checklist,text:t),
  const NoteBlock(id:'q',type:NoteBlockType.quote,text:'Сначала техника, потом вес.'),
  const NoteBlock(id:'div',type:NoteBlockType.divider),
  const NoteBlock(id:'h5',type:NoteBlockType.heading,level:2,text:'Заметки'),
  const NoteBlock(id:'p3',type:NoteBlockType.paragraph,runs:[
    NoteTextRun(text:'Проверить самочувствие после тренировки. '),
    NoteTextRun(text:'Справочник упражнений',marks:NoteInlineMarks(link:'https://exrx.net/')),NoteTextRun(text:'.')]),
  const NoteBlock(id:'last',type:NoteBlockType.paragraph,text:'Фото техники и голосовую заметку можно добавить через панель инструментов.'),
];

// Exact image fixture extracted from approved HTML v45, not a new illustration.
const _referencePhoto = 'data:image/jpeg;base64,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';

