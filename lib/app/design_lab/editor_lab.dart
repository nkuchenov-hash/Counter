import 'dart:math' as math;

import 'package:counter/core/theme.dart';
import 'package:counter/core/widgets/app_button.dart';
import 'package:counter/data/models.dart';
import 'package:counter/features/notes/note_editor_page.dart';
import 'package:counter/features/notes/notes_figma_tokens.dart';
import 'package:counter/features/shared/edit_sheet/editor_v45_chrome.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;

enum LabEditor { note, plan }
enum LabMode { existing, creating, writing }
enum LabDevice { phone, wide, desktop }

/// Independent review build: real Notes editor, local-only document, no auth.
/// Plan's time/category/confirmation are UI fixture actions, not production
/// persistence. Both editors use the exact same Notes document engine.
class EditorDesignLab extends StatefulWidget {
  const EditorDesignLab({super.key});
  @override
  State<EditorDesignLab> createState() => _EditorDesignLabState();
}

class _EditorDesignLabState extends State<EditorDesignLab> {
  LabEditor _editor = LabEditor.note;
  LabMode _mode = LabMode.existing;
  LabDevice _device = LabDevice.phone;
  bool _dark = false;
  bool _android = true;
  int _revision = 0;
  bool _finished = false;

  Widget _choice(String text, bool selected, VoidCallback action, String key) =>
      AppButton(key: ValueKey(key), label: text, onPressed: action,
        size: AppButtonSize.s,
        variant: selected ? AppButtonVariant.primary : AppButtonVariant.ghost);

  void _select(VoidCallback change) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() { change(); _revision++; _finished = false; });
  }

  @override
  Widget build(BuildContext context) {
    final theme = (_dark ? appDarkTheme : appLightTheme).copyWith(
      platform: _device == LabDevice.phone
        ? (_android ? TargetPlatform.android : TargetPlatform.iOS)
        : TargetPlatform.windows,
    );
    final writing = _mode == LabMode.writing && !_finished;
    return Theme(data: theme, child: Builder(builder: (context) {
      final s = Theme.of(context).colorScheme;
      return Scaffold(
        backgroundColor: s.surfaceContainerLow,
        body: SafeArea(child: Column(children: [
          Container(
            width: double.infinity, color: s.surface,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('LIFE OS / Design Lab', style: Theme.of(context).textTheme.titleLarge),
                  Text('02 · Редакторы · Локальные демоданные',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: s.onSurfaceVariant)),
                ])),
                AppButton.ghost(label: 'Сбросить', icon: Icons.refresh_rounded,
                  onPressed: () => _select(() {})),
              ]),
              Wrap(spacing: 4, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                _choice('Заметка', _editor == LabEditor.note, () => _select(() => _editor = LabEditor.note), 'lab-editor-note'),
                _choice('План', _editor == LabEditor.plan, () => _select(() => _editor = LabEditor.plan), 'lab-editor-plan'),
                const SizedBox(width: 8),
                _choice('Просмотр', _mode == LabMode.existing, () => _select(() => _mode = LabMode.existing), 'lab-mode-existing'),
                _choice('Создание', _mode == LabMode.creating, () => _select(() => _mode = LabMode.creating), 'lab-mode-creating'),
                _choice('Письмо', writing, () => _select(() => _mode = LabMode.writing), 'lab-mode-writing'),
              ]),
              Wrap(spacing: 4, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                for (final item in LabDevice.values)
                  _choice(switch (item) { LabDevice.phone => '390', LabDevice.wide => '760', LabDevice.desktop => '960' },
                    item == _device, () => setState(() => _device = item), 'lab-device-${item.name}'),
                _choice(_dark ? 'Тёмная' : 'Светлая', _dark, () => setState(() => _dark = !_dark), 'lab-theme'),
                _choice(_android ? 'Android' : 'iOS', _android, () => setState(() { _android = !_android; _device = LabDevice.phone; }), 'lab-platform'),
              ]),
            ]),
          ),
          Expanded(child: LayoutBuilder(builder: (context, constraints) {
            final width = switch (_device) { LabDevice.phone => 390.0, LabDevice.wide => 760.0, LabDevice.desktop => 960.0 };
            final height = _device == LabDevice.phone ? (writing ? 460.0 : 844.0) : 850.0;
            final frameWidth = math.min(width, math.max(1.0, constraints.maxWidth - 24));
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(12, 12, 12, 24),
              child: Center(child: Column(children: [
                Text('${frameWidth.toInt()} × ${height.toInt()} · ${writing ? 'Имитация высоты с клавиатурой' : 'Просмотр'}',
                  style: Theme.of(context).textTheme.labelSmall),
                const SizedBox(height: 8),
                SizedBox(width: frameWidth, height: height, child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      size: Size(frameWidth, height), padding: EdgeInsets.zero,
                      viewPadding: EdgeInsets.zero, viewInsets: EdgeInsets.zero,
                    ),
                    child: Material(
                      color: NotesFigmaTokens.surfaceCard(context),
                      child: _LabSurface(
                        key: ValueKey('${_editor.name}-${_mode.name}-$_revision'),
                        editor: _editor, mode: _mode, writing: writing,
                        onFinishWriting: () => setState(() => _finished = true),
                      ),
                    ),
                  ),
                )),
              ])),
            );
          })),
        ])),
      );
    }));
  }
}

class _LabSurface extends StatefulWidget {
  const _LabSurface({super.key, required this.editor, required this.mode,
    required this.writing, required this.onFinishWriting});
  final LabEditor editor;
  final LabMode mode;
  final bool writing;
  final VoidCallback onFinishWriting;
  @override
  State<_LabSurface> createState() => _LabSurfaceState();
}

class _LabSurfaceState extends State<_LabSurface> {
  late NoteDocument _draft;
  late final TextEditingController _title;
  final _navigatorKey = GlobalKey<NavigatorState>();
  DateTime _start = DateTime(2026, 12, 3, 18, 30);
  DateTime _end = DateTime(2026, 12, 3, 19, 45);
  String _category = 'Спорт / Тренировки';
  bool _closed = false;
  int _openCount = 0;
  final ValueNotifier<double> _reading = ValueNotifier<double>(0);
  bool _scrolling = false;
  bool _scrollUpdateScheduled = false;
  double _nextReading = 0;

  bool get _note => widget.editor == LabEditor.note;
  bool get _creating => widget.mode == LabMode.creating;

  @override
  void initState() {
    super.initState();
    _draft = _creating
        ? const NoteDocument(blocks: [NoteBlock(id: 'empty', type: NoteBlockType.paragraph)])
        : NoteDocument(blocks: _fixture(_note));
    _title = TextEditingController(text: _creating ? '' : _note ? 'Поездка в Петербург' : 'Тренировка в зале');
  }
  @override
  void dispose() { _title.dispose(); _reading.dispose(); super.dispose(); }

  Widget _realDocument({bool inline = false}) => NoteEditorPage(
    key: ValueKey('lab-real-editor-$_openCount'),
    task: PlanningTask(id: 1, title: _title.text,
      categoryId: 1, dateKey: inline ? '2026-12-03' : '',
      notesDeltaJson: _draft.encode(), updatedAt: DateTime(2026,12,3,10,24),
      tags: _creating ? [] : const [Tag(tagId:1, name:'#поездка'), Tag(tagId:2, name:'#выходные')]),
    parityPreview: true,
    previewAutofocus: widget.writing,
    onPreviewFinishWriting: widget.onFinishWriting,
    inlineBodyOnly: inline,
    inlineKeyboardActive: inline && widget.writing,
    initialDocument: _draft,
    onDocumentChanged: (document) { _draft = document; },
  );

  Route<void> _noteRoute() => notesEditorRoute(_realDocument());

  Widget _launcher() => Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
    Text(_title.text.isEmpty ? 'Новая заметка' : _title.text),
    const SizedBox(height: 16),
    AppButton.primary(label: 'Открыть заметку', onPressed: () {
      _openCount++;
      _navigatorKey.currentState?.push(_noteRoute());
    }),
  ]));

  Future<void> _time(bool start) async {
    final old = start ? _start : _end;
    final next = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(old));
    if (next == null || !mounted) return;
    final value = DateTime(old.year, old.month, old.day, next.hour, next.minute);
    setState(() {
      if (start) { _start = value; if (_end.isBefore(value)) _end = value.add(const Duration(hours: 1)); }
      else { _end = value.isBefore(_start) ? value.add(const Duration(days: 1)) : value; }
    });
  }

  bool _onReadingScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    if (n is UserScrollNotification) _scrolling = n.direction != ScrollDirection.idle;
    if (widget.writing) return false;
    if (n is ScrollUpdateNotification && (_scrolling || n.dragDetails != null)) {
      _nextReading = (n.metrics.pixels / 130).clamp(0.0, 1.0).toDouble();
      if (!_scrollUpdateScheduled) {
        _scrollUpdateScheduled = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _scrollUpdateScheduled = false;
          if (mounted && !widget.writing) _reading.value = _nextReading;
        });
      }
    }
    return false;
  }

  void _finish() {
    FocusManager.instance.primaryFocus?.unfocus();
    widget.onFinishWriting();
  }
  @override
  Widget build(BuildContext context) {
    if (_note) return Navigator(
      key: _navigatorKey,
      onGenerateInitialRoutes: (_, __) => [
        MaterialPageRoute<void>(builder: (_) => _launcher()),
        _noteRoute(),
      ],
      onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => _launcher()),
    );
    if (_closed) return Center(child: AppButton.primary(label: 'Открыть план',
      onPressed: () => setState(() { _openCount++; _closed = false; })));
    return Material(color: NotesFigmaTokens.surfaceCard(context), child: Column(children: [
      EditorV45Title(controller: _title, onChanged: (_) {},
        onClose: () => setState(() => _closed = true),
        onFinishWriting: _finish,
        creating: _creating, writing: widget.writing,
        contextLabel: _category, contextTime: editorV45Range(_start, _end)),
      if (!widget.writing) ValueListenableBuilder<double>(
        valueListenable: _reading,
        builder: (context, progress, child) => ClipRect(child: Align(
          alignment: Alignment.topCenter,
          heightFactor: 1 - progress,
          child: IgnorePointer(ignoring: progress > .95,
            child: Opacity(opacity: 1 - progress, child: child)),
        )),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: EditorV45TimeCard(
          start: _start, end: _end, onStart: (_) => _time(true), onEnd: (_) => _time(false))),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: EditorV45MetadataRow(
          icon: Icons.folder_outlined, label: 'Категория', value: _category,
          onTap: () async {
            final value = await showDialog<String>(context: context, builder: (context) => SimpleDialog(
              title: const Text('Категория'),
              children: [for (final item in ['Спорт / Тренировки', 'Работа', 'Личное'])
                SimpleDialogOption(onPressed: () => Navigator.pop(context, item), child: Text(item))],
            ));
            if (mounted && value != null) setState(() => _category = value);
          },
        )),
        const Padding(padding: EdgeInsets.fromLTRB(24, 4, 24, 8),
          child: Align(alignment: Alignment.centerLeft, child: Text('Заметки'))),
      ])),
      Expanded(child: EditorV45ActionOverlay(
        content: NotificationListener<ScrollNotification>(
          onNotification: _onReadingScroll,
          child: _realDocument(inline: true),
        ), visible: !widget.writing,
        actions: EditorV45Actions(primaryLabel: _creating ? 'Создать план' : 'Закрыть',
          onPrimary: () => setState(() => _closed = true),
          onCancel: _creating ? () => setState(() => _closed = true) : null,
          onDelete: !_creating ? () => setState(() => _closed = true) : null),
      )),
    ]));
  }
}

List<NoteBlock> _fixture(bool note) => [
  NoteBlock(id:'h1',type:NoteBlockType.heading,level:1,text:note?'Подготовка':'Программа тренировки'),
  NoteBlock(id:'p1',type:NoteBlockType.paragraph,text:note?
    'В первую очередь нужно купить билеты и забронировать жильё. Это будет наша первая поездка в этом году.':
    'Силовая тренировка на верх тела. Основная цель — техника и постепенное увеличение рабочих весов.'),
  const NoteBlock(id:'p2',type:NoteBlockType.paragraph,text:'Первая строка для проверки ввода.\nВторая строка.\nТретья строка.'),
  NoteBlock(id:'h2',type:NoteBlockType.heading,level:2,text:note?'Что взять с собой':'Разминка'),
  const NoteBlock(id:'l1',type:NoteBlockType.bulletedList,text:'Подготовить всё заранее'),
  const NoteBlock(id:'l2',type:NoteBlockType.bulletedList,text:'Проверить список'),
  const NoteBlock(id:'l3',type:NoteBlockType.bulletedList,text:'Уточнить время'),
  const NoteBlock(id:'c1',type:NoteBlockType.checklist,text:'Выполнить первый пункт',checked:true),
  const NoteBlock(id:'c2',type:NoteBlockType.checklist,text:'Выполнить второй пункт'),
  const NoteBlock(id:'h3',type:NoteBlockType.heading,level:2,text:'Дополнительно'),
  for (var i=0;i<8;i++) NoteBlock(id:'long-$i',type:NoteBlockType.paragraph,
    text:'Абзац ${i+1}. Длинный документ для проверки плавной прокрутки, сжатия заголовка и устойчивости курсора при наборе нескольких строк.'),
];
