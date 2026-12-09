import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show FrameTiming;
import 'package:flutter/scheduler.dart';

import 'package:counter/core/theme.dart';
import 'package:counter/core/widgets/app_menu_icons.dart';
import 'package:counter/core/widgets/app_button.dart';
import 'package:counter/core/widgets/chip_component.dart';
import 'package:counter/core/widgets/omni_date_time_picker_dialog.dart';
import 'package:counter/data/models.dart';
import 'package:counter/features/notes/note_editor_page.dart';
import 'package:counter/features/notes/notes_figma_tokens.dart';
import 'package:counter/features/shared/edit_sheet/editor_v45_chrome.dart';
import 'package:counter/shared/categories/picker/category_picker_contracts.dart';
import 'package:counter/shared/categories/picker/category_tree_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'dom_note_surface_stub.dart'
    if (dart.library.js_interop) 'dom_note_surface_web.dart';
import 'package:counter/core/widgets/editor_pointer_feedback.dart';

enum LabEditor { all, note, record, plan }
enum LabMode { creating, existing }

/// v45 B1 review surface. The two editor panes reuse production components.
/// All fixtures, category choices and drafts live in this isolated process.
class EditorDesignLab extends StatefulWidget {
  const EditorDesignLab({super.key});
  @override
  State<EditorDesignLab> createState() => _EditorDesignLabState();
}

class _EditorDesignLabState extends State<EditorDesignLab> {
  final String? _perfMode = Uri.base.queryParameters['perf'];
  bool get _benchmark => _perfMode == '1' || _perfMode == 'note' || _perfMode == 'all';
  late LabEditor _editor = _perfMode == 'note' ? LabEditor.note :
      _perfMode == '1' ? LabEditor.plan : LabEditor.all;
  late LabMode _mode = _benchmark ? LabMode.existing : LabMode.creating;
  final Stopwatch _motionClock = Stopwatch();
  final List<List<num>> _motionSamples = [];
  Timer? _motionIdle;
  bool _observeMotion(ScrollNotification n) {
    if (!_benchmark || n.metrics.axis != Axis.vertical ||
        n is! ScrollUpdateNotification || n.scrollDelta == 0) return false;
    if (!_motionClock.isRunning) _motionClock.start();
    _motionSamples.add([_motionClock.elapsedMicroseconds / 1000, n.metrics.pixels]);
    _motionIdle?.cancel();
    _motionIdle = Timer(const Duration(milliseconds: 350), () {
      // Print once per burst, never once per frame.
      debugPrint('LAB_SCROLL_METRICS ${jsonEncode(_motionSamples)}', wrapWidth: 100000);
      _motionSamples.clear();
      _motionClock..stop()..reset();
    });
    return false;
  }
  bool _wide = false, _dark = false, _android = false;
  int _revision = 0;
  late final _LabCategories _categories;
  @override
  void initState() {
    super.initState();
    _categories = _LabCategories()..attach();
  }
  @override
  void dispose() { _motionIdle?.cancel(); _categories.dispose(); super.dispose(); }

  Widget _group(List<Widget> children) => DecoratedBox(
    decoration: BoxDecoration(color: _dark ? const Color(0xff303642) : const Color(0xffdfe5ee),
      borderRadius: BorderRadius.circular(12)),
    child: Padding(padding: const EdgeInsets.all(4), child: Row(mainAxisSize: MainAxisSize.min, children: children)));
  Widget _choice(String text, bool selected, VoidCallback action, Key key) => Semantics(
    button: true, selected: selected, label: text, child: Material(
    color: selected ? (_dark ? const Color(0xff424a59) : Colors.white) : Colors.transparent,
    borderRadius: BorderRadius.circular(9),
    child: InkWell(key: key, borderRadius: BorderRadius.circular(9), onTap: action,
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Text(text, style: TextStyle(fontSize: 15, fontWeight: selected ? FontWeight.w600 : FontWeight.w400))))));

  @override
  Widget build(BuildContext context) {
    final theme = (_dark ? appDarkTheme : appLightTheme).copyWith(
      platform: _wide ? TargetPlatform.windows : _android ? TargetPlatform.android : TargetPlatform.iOS);
    return EditorInteractionScope(child: Theme(data: theme, child: Builder(builder: (context) {
      final s = Theme.of(context).colorScheme;
      final size = MediaQuery.sizeOf(context);
      final desiredWidth = _wide ? 760.0 : 390.0;
      final types = _editor == LabEditor.all ? [LabEditor.note, LabEditor.record, LabEditor.plan] : [_editor];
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
                    Text('B1 · HTML v45 / Flutter · тестовая версия v3.30',
                      style: TextStyle(fontSize: 13, color: s.onSurfaceVariant)),
                  ]),
                  Wrap(spacing: 8, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
                    _group([for (final (kind, label) in [
                      (LabEditor.all, 'Все редакторы'), (LabEditor.note, 'Заметка'), (LabEditor.record, 'Запись'), (LabEditor.plan, 'План')])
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
            final available = math.max(1.0, constraints.maxWidth - 2*pad);
            // Desktop windows resize their layout, not their typography.
            // Three full 760px windows cannot fit a 1600px viewport; use
            // actual responsive pane widths rather than scaling their paint.
            final desktopColumnWidth = (available - 22 * (types.length - 1)) / types.length;
            final width = _wide
                ? math.min(desiredWidth, math.max(340.0, desktopColumnWidth))
                : math.min(desiredWidth, available);
            // Keep the stage fixed and use its available height independently
            // of width. Only exceptionally small comparison windows need a
            // whole-stage fit fallback.
            final frameHeight = _wide
                ? math.max(400.0, constraints.maxHeight - 52)
                : math.min(850.0, math.max(580.0, constraints.maxHeight - 72));
            return Padding(
              key: const ValueKey('lab-fixed-stage'),
              padding: EdgeInsets.fromLTRB(pad, 0, pad, 12),
              child: Align(alignment: Alignment.topCenter,
                child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.topCenter,
                  child: Row(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
                  for (final kind in types) ...[
                    if (kind != types.first) const SizedBox(width: 22),
                    SizedBox(width: width, child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                      Padding(padding: const EdgeInsets.fromLTRB(3, 0, 3, 9), child: Row(children: [
                        Expanded(child: Text(_mode == LabMode.creating
                          ? (kind == LabEditor.note ? 'Новая заметка' : kind == LabEditor.record ? 'Новая запись' : 'Новый план')
                          : (kind == LabEditor.note ? 'Самостоятельная заметка' : kind == LabEditor.record ? 'Редактор записи' : 'Редактор плана'),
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
                          child: RepaintBoundary(child: NotificationListener<ScrollNotification>(
                          onNotification: _observeMotion,
                          child: Material(color: NotesFigmaTokens.surfaceCard(context), child: Navigator(
                            key: ValueKey('pane-${kind.name}-${_mode.name}-$_revision'),
                            onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => Column(children: [
                              if (!_wide) const _LabStatusBar(),
                              Expanded(child: _LabEditorSurface(
                                editor: kind, mode: _mode, wide: _wide)),
                              if (!_wide) const _LabHomeBar(),
                            ])),
                          ))))),
                      ),
                    ])),
                  ],
                ]))));
          })),
          Padding(padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
            child: Text('Только демоданные · нажмите текст плана для набора, прокрутите для компактного чтения · без записи в LIFE OS',
              textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: s.onSurfaceVariant))),
        ])));
    })));
  }
}

/// Physical-device test: no fake phone frame, no fake keyboard, no scaling,
/// no production account, and no per-frame instrumentation UI updates.
class NativeEditorMotionLab extends StatefulWidget {
  const NativeEditorMotionLab({super.key});
  @override
  State<NativeEditorMotionLab> createState() => _NativeEditorMotionLabState();
}

class _NativeEditorMotionLabState extends State<NativeEditorMotionLab> {
  late final _LabCategories _categories;
  LabEditor _kind = LabEditor.plan;
  LabMode _mode = LabMode.existing;
  bool _measuring = false;
  final List<FrameTiming> _frames = [];
  int _revision = 0;
  @override
  void initState() {
    super.initState();
    _categories = _LabCategories()..attach();
    SchedulerBinding.instance.addTimingsCallback(_onFrames);
  }

  void _onFrames(List<FrameTiming> timings) {
    if (_measuring) _frames.addAll(timings);
  }

  @override
  void dispose() {
    SchedulerBinding.instance.removeTimingsCallback(_onFrames);
    _categories.dispose();
    super.dispose();
  }

  void _toggleMeasurement() {
    if (!_measuring) {
      _frames.clear();
      setState(() => _measuring = true);
      return;
    }
    setState(() => _measuring = false);
    final frames = List<FrameTiming>.of(_frames);
    double p95(Iterable<Duration> values) {
      final sorted = values.map((v) => v.inMicroseconds / 1000).toList()..sort();
      return sorted.isEmpty ? 0 : sorted[((sorted.length - 1) * .95).ceil()];
    }
    final build = p95(frames.map((f) => f.buildDuration));
    final raster = p95(frames.map((f) => f.rasterDuration));
    int over(double budget) => frames.where((f) =>
      f.buildDuration.inMicroseconds / 1000 > budget ||
      f.rasterDuration.inMicroseconds / 1000 > budget).length;
    final report = 'Кадров: ${frames.length}\n'
        'Build p95: ${build.toStringAsFixed(2)} мс\n'
        'Raster p95: ${raster.toStringAsFixed(2)} мс\n'
        'Build или raster > 16,7 мс: ${over(16.7)}\n'
        'Build или raster > 8,3 мс: ${over(8.3)}\n\n'
        'Это измерение работы движка, не точное число кадров на дисплее.';
    debugPrint('NATIVE_EDITOR_MOTION $report');
    showDialog<void>(context: context, builder: (ctx) => AlertDialog(
      title: const Text('Производительность редактора'),
      content: SelectableText(report),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Закрыть'))],
    ));
  }

  @override
  Widget build(BuildContext context) => EditorInteractionScope(
    child: Scaffold(
      body: SafeArea(child: Column(children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Row(children: [
            Expanded(child: DropdownButton<LabEditor>(
              value: _kind, isExpanded: true,
              items: const [
                DropdownMenuItem(value: LabEditor.note, child: Text('Заметка')),
                DropdownMenuItem(value: LabEditor.record, child: Text('Запись')),
                DropdownMenuItem(value: LabEditor.plan, child: Text('План')),
              ],
              onChanged: _measuring ? null : (kind) {
                if (kind != null) setState(() => _kind = kind);
              },
            )),
            IconButton(
              tooltip: _mode == LabMode.existing ? 'Создать' : 'Редактировать',
              onPressed: _measuring ? null : () => setState(() =>
                _mode = _mode == LabMode.existing ? LabMode.creating : LabMode.existing),
              icon: Icon(_mode == LabMode.existing ? Icons.add : Icons.edit_outlined),
            ),
            IconButton(tooltip: 'Сбросить', onPressed: _measuring ? null : () => setState(() => _revision++),
              icon: const Icon(Icons.refresh)),
            TextButton(onPressed: _toggleMeasurement,
              child: Text(_measuring ? 'Стоп' : 'Замер')),
          ]),
        ),
        Expanded(child: Navigator(
          key: ValueKey('native-${_kind.name}-${_mode.name}-$_revision'),
          onGenerateRoute: (_) => MaterialPageRoute<void>(
            builder: (_) => _LabEditorSurface(editor: _kind, mode: _mode, wide: false),
          ),
        )),
      ])),
    ),
  );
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
  late String _savedSnapshot;
  String _snapshot() => <Object?>[_title.text, _categoryId, _start, _end, _linked,
    _selected.map((tag) => tag.tagId).join(','), _noteTags.map((tag) => tag.name).join(','), _repeat, _reminder, _parallelItems.join('\n'), _document.encode()].toString();
  bool get _hasChanges => _snapshot() != _savedSnapshot;
  void _documentChanged(NoteDocument value) {
    final wasDirty = _hasChanges;
    _document = value;
    if (mounted && wasDirty != _hasChanges) setState(() {});
  }
  void _saveAndClose() {
    if (_creating) { _finishCreation(); return; }
    _savedSnapshot = _snapshot();
    _close();
  }
  final _reading = ValueNotifier<double>(0);
  final _keyboard = ValueNotifier<String?>(null);
  bool _closed = false, _bodyFocused = false, _keyboardExiting = false;
  late bool _creating;
  int _tab = 0;
  String _repeat = 'Не повторять', _reminder = 'Нет';
  final _parallelItems = <String>[];
  final _parallelInput = TextEditingController();
  int? _categoryId;
  DateTime? _start, _end;
  final _selected = <Tag>[];
  final _noteTags = <Tag>[];
  static final _fallback = DateTime(2026, 11, 27);
  bool get _note => widget.editor == LabEditor.note;
  bool get _record => widget.editor == LabEditor.record;
  String _linked = 'Без связи';
  String get _category => _categoryId == null ? (_note ? 'Без категории' : 'Выбрать категорию') : CategoryTreeSource.pathLabel(_categoryId!);
  bool get _writing => _bodyFocused;
  @override
  void initState() {
    super.initState();
    _creating = widget.mode == LabMode.creating;
    _title = TextEditingController(text: _creating ? '' : _note ? 'Поездка в Петербург' : 'Тренировка в зале');
    _categoryId = _creating ? null : _note ? 6 : 21;
    if (!_creating && _note) _noteTags.addAll(const [Tag(tagId:101,name:'#поездка'),Tag(tagId:102,name:'#выходные')]);
    if (!_creating) {
      _start = DateTime(2026, 11, 27, 18, _record ? 34 : 30);
      _end = DateTime(2026, 11, 27, 19, _record ? 42 : 45);
      if (_record) _linked = 'Тренировка в зале';
    }
    _document = NoteDocument(blocks: _creating
      ? [const NoteBlock(id: 'empty', type: NoteBlockType.paragraph)]
      : _record ? _recordFixture() : _fixture(_note));
    _savedSnapshot = _snapshot();
  }
  @override
  void dispose() { _title.dispose(); _reading.dispose(); _keyboard.dispose(); _parallelInput.dispose(); super.dispose(); }
  void _close() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() { _closed = true; _bodyFocused = false; _keyboardExiting = false; });
  }
  Future<void> _confirmClose({bool delete = false}) async {
    if (!_creating && !delete) { _close(); return; }
    final yes = await showDialog<bool>(context: context, useRootNavigator: false, builder: (ctx) => AlertDialog(
      title: Text(delete ? (_record ? 'Удалить запись?' : 'Удалить план?') : 'Отменить создание?'),
      content: Text(delete ? 'Это действие нельзя отменить.' : 'Введённые данные черновика будут сброшены.'),
      actions: [AppButton.ghost(label: delete ? 'Отмена' : 'Продолжить', onPressed: () => Navigator.pop(ctx,false)),
        AppButton.destructive(label: delete ? 'Удалить' : 'Отменить создание', onPressed: () => Navigator.pop(ctx,true))]));
    if (yes != true || !mounted) return;
    _title.clear(); _start = null; _end = null; _categoryId = null; _selected.clear(); _linked = 'Без связи';
    _document = const NoteDocument(blocks: [NoteBlock(id:'empty', type: NoteBlockType.paragraph)]);
    _creating = true; _savedSnapshot = _snapshot(); _close();
  }
  void _finishCreation() {
    if (_title.text.trim().isEmpty) return;
    setState(() { _creating = false; _savedSnapshot = _snapshot(); });
    FocusManager.instance.primaryFocus?.unfocus();
  }
  void _focusChanged(bool focused) {
    if (!mounted || _bodyFocused == focused) return;
    final showPreviewKeyboard = kIsWeb && MediaQuery.widthOf(context) < 600 && MediaQuery.viewInsetsOf(context).bottom == 0;
    setState(() {
      _bodyFocused = focused;
      _keyboardExiting = !focused && showPreviewKeyboard;
    });
    if (!focused && _reading.value > 0) _reading.value = 1;
  }
  double? _pendingReading;
  bool _readingFrameScheduled = false;

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical || _writing) return false;
    // Same 24/5px hysteresis as the approved HTML; interpolate below.
    final value = n.metrics.pixels > 24 ? 1.0 : n.metrics.pixels < 5 ? 0.0 : (_pendingReading ?? _reading.value);
    _pendingReading = value;
    if (!_readingFrameScheduled && value != _reading.value) {
      _readingFrameScheduled = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _readingFrameScheduled = false;
        final next = _pendingReading;
        _pendingReading = null;
        if (mounted && !_writing && next != null && next != _reading.value) {
          _reading.value = next;
        }
      });
    }
    return false;
  }
  void _key(String key) { _keyboard.value = null; _keyboard.value = key; }
  Future<void> _addNoteTag() async {
    final controller = TextEditingController();
    final value = await showDialog<String>(context: context,useRootNavigator:false,builder:(ctx)=>AlertDialog(
      title: const Text('Название тега'),content: TextField(controller:controller,autofocus:true),
      actions:[AppButton.primary(label:'Добавить',onPressed:()=>Navigator.pop(ctx,controller.text.trim()))]));
    controller.dispose();
    if (mounted && value != null && value.isNotEmpty) setState(()=>_noteTags.add(Tag(tagId:200+_noteTags.length,name:value.startsWith('#')?value:'#$value')));
  }
  Future<void> _noteCategory() async {
    final id = await showCategoryTreePicker(context,initialCategoryId:_categoryId);
    if (mounted && id != null) setState(()=>_categoryId=id);
  }
  void _noteDone() {
    if (!_creating) { _close(); return; }
    if (_title.text.trim().isEmpty && _document.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Пустая заметка не создаётся.')));
      return;
    }
    if (_title.text.trim().isEmpty) _title.text = _document.toPlainText().split('\n').first;
    setState(()=>_creating=false);
  }
  Widget _realEditor({required bool inline}) => NoteEditorPage(
    key: ValueKey(inline ? 'lab-plan-document' : 'lab-note-document-$_creating'),
    task: PlanningTask(id: 0, title: _title.text, categoryId: _categoryId ?? 0, dateKey: '2026-11-27',
      tags: _note ? _noteTags.toList() : const [],
      updatedAt: _creating ? null : DateTime(2026, 11, 27, 10, 24)),
    parityPreview: true, previewMediaEnabled: true,
    previewClose: inline ? _close : _noteDone, previewTitleChanged: inline ? null : (value) => _title.text = value,
    previewTitleHint: 'Название заметки', previewBodyHint: inline ? 'Добавить заметку…' : 'Начните писать…',
    previewCreating: _creating && !inline, previewCategoryTap: inline ? null : _noteCategory,
    previewAddTag: inline ? null : _addNoteTag,
    previewCategoryLabel: _category, previewInput: inline ? _keyboard : null,
    inlineBodyOnly: inline, inlineKeyboardActive: inline && _writing,
    initialDocument: _document, onDocumentChanged: _documentChanged,
  );
  Future<void> _time(bool start, Rect? anchor) async {
    final initial = (start ? _start : _end) ?? DateTime(2026, 11, 27, start ? 18 : 19, start ? 30 : 45);
    final render = Overlay.of(context).context.findRenderObject();
    final rect = anchor == null || render is! RenderBox || !render.hasSize ? null
      : Rect.fromPoints(render.globalToLocal(anchor.topLeft),render.globalToLocal(anchor.bottomRight));
    final next = await showOmniDateTimePickerDialog(context, initial: initial,
      firstDate: DateTime(2020), lastDate: DateTime(2030, 12, 31),
      heading: start ? 'Начало' : 'Окончание', sourceRect: rect, useRootNavigator: false, htmlParity:true);
    if (next == null || !mounted) return;
    setState(() { if (start) { _start = next; } else { _end = next; } });
  }
  Widget _tabs() => Row(children: [
    for (final (i, label) in (_record ? ['Заметки','Параллельные активности'] : ['Заметки','Повтор','Параллельные планы']).indexed)
      Padding(padding: EdgeInsets.only(right: i == (_record ? 1 : 2) ? 0 : 15), child: _LabEditorTab(
        label:label, selected:_tab == i, creating:_creating,
        onTap: () { FocusManager.instance.primaryFocus?.unfocus(); setState(() => _tab = i); },
      )),
  ]);
  Widget _details(double p, Widget tags, Widget tabs) => Padding(padding: EdgeInsets.symmetric(horizontal: widget.wide ? 28 : 24),
    child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const SizedBox(height: 2),
      EditorV45TimeCard(start: _start, end: _end, fallbackDate: _fallback,
        onStart: (r) => _time(true, r), onEnd: (r) => _time(false, r), readingProgress: p),
      SizedBox(height: 18 - 14*p),
      EditorV45CategoryRow(value: _categoryId, display: _category, readingProgress:p,
        onChanged: (id) => setState(() => _categoryId = id)),
      if (_record) EditorV45ChoiceRow(
        icon:AppMenuIcons.icon(AppMenuIconRole.link),label:'Связь с планом',
        value:_linked,readingProgress:p,
        options:_creating ? const ['Без связи','Тренировка в зале'] : const ['Тренировка в зале','Без связи'],
        onChanged:(chosen)=>setState(()=>_linked=chosen),
      ),
      tags,
      SizedBox(height: 16 - 9*p),
      tabs,
    ]));
  Widget _extraPanel() {
    final scheme = Theme.of(context).colorScheme;
    final repeat = !_record && _tab == 1;
    final title = repeat ? 'Повтор и напоминания' : _record ? 'Параллельные активности' : 'Параллельные планы';
    final theme=Theme.of(context);
    final bodyStyle=theme.textTheme.bodyMedium!.copyWith(fontSize:14,height:1.4,color:scheme.onSurface,fontWeight:FontWeight.w400);
    final secondaryStyle=bodyStyle.copyWith(color:scheme.onSurfaceVariant);
    final inputStyle=InputDecoration(
      hintText:'Добавить элемент',hintStyle:secondaryStyle,isDense:true,
      contentPadding:const EdgeInsets.symmetric(horizontal:11,vertical:10),
      enabledBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(9),borderSide:BorderSide(color:scheme.outlineVariant)),
      focusedBorder:OutlineInputBorder(borderRadius:BorderRadius.circular(9),borderSide:BorderSide(color:scheme.primary)),
      border:OutlineInputBorder(borderRadius:BorderRadius.circular(9)));
    Widget choice(String label,String current,List<String> items,ValueChanged<String> change) =>
      Container(height:44,margin:const EdgeInsets.only(top:8),padding:const EdgeInsets.symmetric(horizontal:11),
        decoration:BoxDecoration(border:Border.all(color:scheme.outlineVariant),borderRadius:BorderRadius.circular(9)),
        child:Row(children:[Text(label,style:secondaryStyle),const SizedBox(width:8),
          Expanded(child:DropdownButtonHideUnderline(child:DropdownButton<String>(
            value:current,isExpanded:true,isDense:true,alignment:Alignment.centerRight,
            icon:Icon(Icons.expand_more_rounded,size:16,color:scheme.onSurfaceVariant),
            style:bodyStyle,borderRadius:BorderRadius.circular(12),
            selectedItemBuilder:(context)=>items.map((v)=>Align(alignment:Alignment.centerRight,
              child:Text(v,style:bodyStyle,maxLines:1,overflow:TextOverflow.ellipsis))).toList(),
            items:items.map((v)=>DropdownMenuItem(value:v,child:Text(v,style:bodyStyle))).toList(),
            onChanged:(v){if(v!=null)change(v);}))) ]));
    void addItem() {
      final value=_parallelInput.text.trim();
      if(value.isEmpty)return;
      setState((){_parallelItems.add(value);_parallelInput.clear();});
    }
    return ListView(padding:EdgeInsets.fromLTRB(widget.wide?28:24,14,widget.wide?28:24,110),children:[
      Text(title,key:const ValueKey('lab-extra-heading'),style:bodyStyle.copyWith(fontSize:16,fontWeight:FontWeight.w600)),
      if(repeat)...[
        choice('Повтор',_repeat,['Не повторять','Ежедневно','Еженедельно'],(v)=>setState(()=>_repeat=v)),
        choice('Напоминание',_reminder,['Нет','За 15 минут','За час'],(v)=>setState(()=>_reminder=v)),
      ] else ...[
        const SizedBox(height:6),
        if(_parallelItems.isEmpty) Text('Нет связанных элементов.',style:secondaryStyle),
        for(final item in _parallelItems) SizedBox(height:44,child:Row(children:[
          Expanded(child:Text(item,style:bodyStyle,maxLines:1,overflow:TextOverflow.ellipsis)),
          IconButton(tooltip:'Удалить элемент',onPressed:()=>setState(()=>_parallelItems.remove(item)),
            icon:Icon(Icons.close_rounded,size:18,color:scheme.onSurfaceVariant)),
        ])),
        const SizedBox(height:8),
        Row(children:[Expanded(child:TextField(controller:_parallelInput,style:bodyStyle,decoration:inputStyle,onSubmitted:(_)=>addItem())),
          const SizedBox(width:4),IconButton(tooltip:'Добавить элемент',onPressed:addItem,icon:const Icon(Icons.add_rounded,size:20))]),
      ],
    ]);
  }
  Widget _plan() {
    final keyboardVisible = _writing && MediaQuery.widthOf(context) < 600 && kIsWeb && MediaQuery.viewInsetsOf(context).bottom == 0;
    // A scroll-driven tween must never serialize rich text/media or recompute
    // formatted dates for each frame. Capture values once per parent build.
    final dirty = _hasChanges;
    final contextTime = editorV45Range(_start, _end);
    final tags = _record ? const SizedBox.shrink() : Padding(
      padding: const EdgeInsets.only(top:2),
      child: SizedBox(height:43, child: TagQuickPickStrip(
        tags: _tags, selected: _selected,
        variant: CategoryChipVariant.largePicker, editorInteraction: true,
        onToggle: (tag) => setState(() {
          if (_selected.contains(tag)) { _selected.remove(tag); }
          else { _selected.add(tag); }
        }),
      )),
    );
    final tabs = SingleChildScrollView(scrollDirection: Axis.horizontal, child: _tabs());
    return Column(children: [
      ValueListenableBuilder<double>(valueListenable: _reading, builder: (context, p, _) => TweenAnimationBuilder<double>(
        tween: Tween(end: p), duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 360), curve: Curves.easeInOutCubic,
        builder: (_, progress, __) => EditorV45Title(controller: _title, onChanged: (_) => setState(() {}), readingProgress: progress,
        onClose: () => _confirmClose(), hasChanges: dirty && (!_creating || _title.text.trim().isNotEmpty), onSave: _saveAndClose, creating: _creating, writing: _writing, titleHint:_record ? 'Название записи' : 'Название плана',
        contextLabel: _record ? 'Заметка записи' : 'Заметка плана', contextTime: contextTime))), 
      EditorV45Collapsible(collapsed: _writing && MediaQuery.widthOf(context)<600,
        child: ValueListenableBuilder<double>(valueListenable: _reading, builder: (context, p, _) =>
          TweenAnimationBuilder<double>(
            tween:Tween(end:p),
            duration:MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds:360),
            curve:Curves.easeInOutCubic,
            builder:(_,value,__)=>_details(value, tags, tabs),
          ))),
      Expanded(child: EditorV45ActionOverlay(visible: !_writing && !_keyboardExiting,
        content: Stack(children: [
          Offstage(offstage: _tab != 0 && !_writing, child: Focus(onFocusChange: _focusChanged,
            child: NotificationListener<ScrollNotification>(onNotification: _onScroll,
              child: _realEditor(inline: true)))),
          if (_tab != 0 && !_writing) _extraPanel(),
        ]),
        actions: EditorV45Actions(bottomInsetOverride: 9, primaryLabel: _creating ? (_record ? 'Создать запись' : 'Создать план') : dirty ? 'Сохранить' : 'Закрыть',
          onPrimary: _creating ? (_title.text.trim().isEmpty ? null : _finishCreation) : dirty ? _saveAndClose : _close,
          onCancel: _creating ? () => _confirmClose() : null,
          onDelete: _creating ? null : () => _confirmClose(delete: true)))),
      // Keyboard is preview chrome only. Its painted slide and opacity are
      // independent of the actual EditableText / native IME.
      if (kIsWeb && MediaQuery.widthOf(context)<600)
        TweenAnimationBuilder<double>(
          tween:Tween(end:keyboardVisible ? 1.0 : 0.0),
          onEnd:(){if(mounted && !_writing && _keyboardExiting) setState(()=>_keyboardExiting=false);},
          duration:MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds:360),
          curve:Curves.easeInOutCubic,
          builder:(context,value,child)=>ClipRect(child:Align(
            alignment:Alignment.topCenter,heightFactor:value,
            child:IgnorePointer(ignoring:!keyboardVisible,child:Opacity(opacity:.2+.8*value,child:child)))),
          child:_LabKeyboard(onKey:_key),
        ),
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
      child: _note && kIsWeb && Uri.base.queryParameters['dom'] == '1'
        ? DomNoteSurface(document: _document, title: _title.text,
            onDocumentChanged: _documentChanged, onClose: _close)
        : _note ? _realEditor(inline:false) : _plan()));
}

/// HTML B1 tabs: hover changes ink; press moves only the inner label by 1px.
class _LabEditorTab extends StatefulWidget {
  const _LabEditorTab({required this.label, required this.selected, required this.onTap, required this.creating});
  final String label;
  final bool selected, creating;
  final VoidCallback onTap;
  @override
  State<_LabEditorTab> createState() => _LabEditorTabState();
}
class _LabEditorTabState extends State<_LabEditorTab> {
  bool _hover = false, _pressed = false;
  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final reduced = MediaQuery.disableAnimationsOf(context);
    return InkWell(
      onTap: widget.onTap, onHover: (v) => setState(() => _hover = v),
      onHighlightChanged: (v) => setState(() => _pressed = v),
      overlayColor: const WidgetStatePropertyAll(Colors.transparent),
      splashFactory: NoSplash.splashFactory,
      child: SizedBox(height:widget.creating ? 40 : 44, child: Stack(
        alignment:Alignment.center,
        children:[
          Padding(padding:const EdgeInsets.only(bottom:2),
            child: TweenAnimationBuilder<double>(
              tween:Tween(end:_pressed && !reduced ? 1.0 : 0.0),
              duration:reduced ? Duration.zero : const Duration(milliseconds:120),
              curve:const Cubic(.25,.1,.25,1),
              builder:(_,y,child)=>Transform.translate(offset:Offset(0,y),transformHitTests:false,child:child),
              child:TweenAnimationBuilder<Color?>(
                tween:ColorTween(end:widget.selected || _hover || _pressed ? s.primary : s.onSurfaceVariant),
                duration:reduced ? Duration.zero : const Duration(milliseconds:150),
                curve:const Cubic(.25,.1,.25,1),
                builder:(_,ink,__)=>Text(widget.label,key:ValueKey('editor-tab-label-${widget.label}'),
                  maxLines:1,softWrap:false,
                  style:Theme.of(context).textTheme.bodyMedium!.copyWith(
                    fontSize:15,height:20/15,color:ink,decoration:TextDecoration.none,
                    fontWeight:widget.selected ? FontWeight.w600 : FontWeight.w500)),
              ),
            ),
          ),
          Positioned(left:0,right:0,bottom:0,child:IgnorePointer(child:ColoredBox(
            color:widget.selected ? s.primary : Colors.transparent,child:const SizedBox(height:2)))),
        ],
      )),
    );
  }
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
    return ExcludeFocus(child: Container(key:const ValueKey('lab-keyboard'), height: 300,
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

List<NoteBlock> _recordFixture() => [
  const NoteBlock(id:'h1',type:NoteBlockType.heading,level:1,text:'Итоги тренировки'),
  const NoteBlock(id:'p1',type:NoteBlockType.paragraph,text:'Силовая тренировка на верх тела. Нагрузка умеренная.'),
  const NoteBlock(id:'h2',type:NoteBlockType.heading,level:2,text:'Разминка'),
  const NoteBlock(id:'l1',type:NoteBlockType.bulletedList,text:'Дорожка — 7 минут'),
  const NoteBlock(id:'l2',type:NoteBlockType.bulletedList,text:'Разминка плеч и локтей'),
  const NoteBlock(id:'h3',type:NoteBlockType.heading,level:2,text:'Основная часть'),
  const NoteBlock(id:'table',type:NoteBlockType.table,table:NoteTableData(hasHeader:true,cells:[['Упражнение','Подходы','Вес'],['Жим лёжа','3 × 10','50 кг'],['Тяга блока','3 × 12','45 кг'],['Жим гантелей','3 × 10','12 кг'],['Планка','3 × 45 с','—']])),
  const NoteBlock(id:'p2',type:NoteBlockType.paragraph,text:'Самочувствие после тренировки хорошее.'),
];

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
  
  const NoteBlock(id:'audio',type:NoteBlockType.audio,audio:NoteAudioData(dataUrl:_referenceAudio,mimeType:'audio/mpeg',transcript:'В субботу сначала отправимся к Исаакиевскому собору, а затем прогуляемся по набережной.',transcriptStatus:NoteAudioTranscriptStatus.ready)),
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


const _referenceAudio = 'data:audio/mpeg;base64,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VFVQWBYCYcaKhOUnJCUJSQXwKpNCvBqiXPzlUMBDpk8hyiZtwVardvXuGJXTqVDZ2FQxcPo0r3cF69r7Wt/611iE+1aNvNdWth8+jcFXfDSjwKrDX/qPCLEUO0xBTUUzLjEwMFVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVX/82LEKwAAA0gAAAAAVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVMQU1FMy4xMDBVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV//NgxHAAAANIAAAAAFVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVTEFNRTMuMTAwVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV//NixG8AAANIAAAAAFVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVUxBTUUzLjEwMFVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVf/zYsRvAAADSAAAAABVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVXwGiAAISOkBnAbAagaGibgZAkIHtXv3aBplJ+Bg6DgBghBr2dAAAGoGAMUAGPoRHs+Bl+E0BhnDCBgYBQGh/+GWDEO8BEF4GEkD//+BhxAyBgcAkAKAExIGRMBoDv//4KASAwJAEAwRAWAQAUAIE7/82LEbwAAA0gBQAAABgpASH6FN/////YwNE076CH////+aUzdNZuZENFxkDIEKUDpCbV//////+XENDuyjQgZHSI////kokBkgtmICYwd1MfiTMy0yYbM0JjYUMzVJN2QDSyk36OMjTzJgYfPD9LE4kcHixQA59pBQ2tw2sBEkMSAl1AYQM3RWMAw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VVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVf/zYMRwAAADSAAAAABVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVUxBTUUzLjEwMFVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVf/zYsRvAAADSAAAAABVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVMQU1FMy4xMDBVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVX/82LEbwAAA0gAAAAAVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVTEFNRTMuMTAwVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV//NixG8AAANIAAAAAFVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVTEFNRTMuMTAwVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVf/zYMRwAAADSAAAAABVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVUxBTUUzLjEwMFVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVf/zYsRvAAADSAAAAABVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVMQU1FMy4xMDBVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVX/82LEbwAAA0gAAAAAVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVTEFNRTMuMTAwVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV//NixG8AAANIAAAAAFVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVTEFNRTMuMTAwVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVf/zYMRwAAADSAAAAABVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVUxBTUUzLjEwMFVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVf/zYsRvAAADSAAAAABVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVMQU1FMy4xMDBVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVX/82LEbwAAA0gAAAAAVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVTEFNRTMuMTAwVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV//NixG8AAANIAAAAAFVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVTEFNRTMuMTAwVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVf/zYMRwAAADSAAAAABVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVUxBTUUzLjEwMFVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVf/zYsRvAAADSAAAAABVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVMQU1FMy4xMDBVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVX/82LEbwAAA0gAAAAAVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVMQU1FMy4xMDBVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV//NgxHAAAANIAAAAAFVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVTEFNRTMuMTAwVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVV//NixG8AAANIAAAAAFVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVVQ==';
