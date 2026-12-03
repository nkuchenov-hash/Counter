import 'dart:math' as math;

import 'package:counter/core/theme.dart';
import 'package:counter/core/widgets/app_button.dart';
import 'package:counter/core/widgets/compact_nav_controls.dart';
import 'package:counter/data/models.dart';
import 'package:counter/features/notes/notes_figma_tokens.dart';
import 'package:counter/features/notes/note_editor_page.dart';
import 'package:counter/features/shared/edit_sheet/editor_v45_chrome.dart';
import 'package:flutter/material.dart';

enum LabEditor { note, plan }
enum LabMode { existing, creating, writing }
enum LabDevice { phone, wide, desktop }

/// The laboratory is deliberately an in-memory surface. Its only editor
/// dependencies are the actual production UI components and document models.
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

  String _name(LabEditor editor) => switch (editor) {
    LabEditor.note => 'Заметка', LabEditor.plan => 'План',
  };
  String _modeName(LabMode mode) => switch (mode) {
    LabMode.existing => 'Существующий', LabMode.creating => 'Создание', LabMode.writing => 'Письмо',
  };
  String _deviceName(LabDevice device) => switch (device) {
    LabDevice.phone => '390', LabDevice.wide => '760', LabDevice.desktop => '960',
  };

  Widget _choice(String text, bool selected, VoidCallback action, {Key? key}) =>
    AppButton(key: key, label: text, onPressed: action,
      size: AppButtonSize.s,
      variant: selected ? AppButtonVariant.primary : AppButtonVariant.ghost);

  @override
  Widget build(BuildContext context) {
    final theme = (_dark ? appDarkTheme : appLightTheme).copyWith(
      platform: _device == LabDevice.phone
        ? (_android ? TargetPlatform.android : TargetPlatform.iOS)
        : TargetPlatform.windows,
    );
    return Theme(data: theme, child: Builder(builder: (context) {
      final s = Theme.of(context).colorScheme;
      return Scaffold(
        backgroundColor: s.surfaceContainerLow,
        body: SafeArea(child: Column(children: [
          Container(
            width: double.infinity,
            color: s.surface,
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 10),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  Text('LIFE OS / Design Lab', style: Theme.of(context).textTheme.titleLarge),
                  Text('02 · Заметки и планы · Flutter · Только демоданные',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: s.onSurfaceVariant)),
                ])),
                AppButton.ghost(key: const ValueKey('lab-reset'), label: 'Сбросить',
                  icon: Icons.refresh_rounded, onPressed: () => setState(() => _revision++)),
              ]),
              const SizedBox(height: 8),
              Wrap(spacing: 4, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                for (final item in LabEditor.values)
                  _choice(_name(item), item == _editor, () => setState(() { _editor = item; _revision++; }),
                    key: ValueKey('lab-editor-${item.name}')),
                const SizedBox(width: 8),
                for (final item in LabMode.values)
                  _choice(_modeName(item), item == _mode, () => setState(() { _mode = item; _revision++; }),
                    key: ValueKey('lab-mode-${item.name}')),
              ]),
              Wrap(spacing: 4, runSpacing: 4, crossAxisAlignment: WrapCrossAlignment.center, children: [
                for (final item in LabDevice.values)
                  _choice(_deviceName(item), item == _device, () => setState(() => _device = item),
                    key: ValueKey('lab-device-${item.name}')),
                const SizedBox(width: 8),
                _choice(_dark ? 'Тёмная' : 'Светлая', _dark, () => setState(() => _dark = !_dark),
                  key: const ValueKey('lab-theme')),
                _choice(_android ? 'Android' : 'iOS', _android, () => setState(() { _android = !_android; _device = LabDevice.phone; }),
                  key: const ValueKey('lab-platform')),
              ]),
            ]),
          ),
          Expanded(child: LayoutBuilder(builder: (context, constraints) {
            final width = switch (_device) { LabDevice.phone => 390.0, LabDevice.wide => 760.0, LabDevice.desktop => 960.0 };
            final height = _device == LabDevice.phone ? 844.0 : 850.0;
            final frameWidth = math.min(width, math.max(1.0, constraints.maxWidth - 24));
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(12, 16, 12, 24),
              child: Center(child: Column(children: [
                Text('${_name(_editor)} · ${frameWidth.toInt()} × ${height.toInt()}',
                  style: Theme.of(context).textTheme.labelSmall),
                const SizedBox(height: 10),
                SizedBox(width: frameWidth, height: height, child: ClipRRect(
                  borderRadius: BorderRadius.circular(20),
                  child: MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      size: Size(frameWidth, height),
                      padding: EdgeInsets.zero, viewPadding: EdgeInsets.zero,
                    ),
                    child: Material(
                      color: NotesFigmaTokens.surfaceCard(context),
                      child: _LabEditorSurface(
                        key: ValueKey('${_editor.name}-${_mode.name}-$_revision'),
                        editor: _editor, mode: _mode,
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

class _LabEditorSurface extends StatefulWidget {
  const _LabEditorSurface({super.key, required this.editor, required this.mode});
  final LabEditor editor;
  final LabMode mode;
  @override
  State<_LabEditorSurface> createState() => _LabEditorSurfaceState();
}

class _LabEditorSurfaceState extends State<_LabEditorSurface> {
  late final TextEditingController _title;
  late NoteDocument _document;
  final _reading = ValueNotifier<double>(0);
  bool _closed = false;
  bool _bodyFocused = false;
  bool _startWriting = false;
  int _tab = 0;
  String _category = 'Спорт / Тренировки';
  DateTime _start = DateTime(2026, 11, 27, 18, 30);
  DateTime _end = DateTime(2026, 11, 27, 19, 45);

  bool get _note => widget.editor == LabEditor.note;
  bool get _creating => widget.mode == LabMode.creating;
  bool get _writing => _bodyFocused || _startWriting;
  @override
  void initState() {
    super.initState();
    _title = TextEditingController(text: _creating ? '' : _note ? 'Поездка в Петербург' : 'Тренировка в зале');
    if (_note) _category = 'Личное / Поездки';
    _startWriting = widget.mode == LabMode.writing;
    _document = NoteDocument(blocks: _creating
      ? [const NoteBlock(id: 'empty', type: NoteBlockType.paragraph)]
      : [..._fixture(_note, false),
        for (var i = 0; i < 10; i++) NoteBlock(id: 'long-$i', type: NoteBlockType.paragraph,
          text: 'Дополнительная строка ${i+1}. Проверяем плавную прокрутку длинной заметки и устойчивость многострочного ввода.')]);
  }

  @override
  void dispose() {
    _title.dispose();
    _reading.dispose();
    super.dispose();
  }

  void _close() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() { _closed = true; _startWriting = false; _bodyFocused = false; });
  }

  void _focusChanged(bool focused) {
    if (!mounted || (_bodyFocused == focused && !_startWriting)) return;
    setState(() { _bodyFocused = focused; _startWriting = false; });
  }

  bool _onScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical || _writing) return false;
    final value = (n.metrics.pixels / 128).clamp(0.0, 1.0).toDouble();
    if (value != _reading.value) WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && !_writing) _reading.value = value;
    });
    return false;
  }

  Widget _realEditor({required bool inline}) => NoteEditorPage(
    key: ValueKey(inline ? 'lab-plan-document' : 'lab-note-document'),
    task: PlanningTask(id: 0, title: _title.text, categoryId: 0, dateKey: '2026-11-27',
      updatedAt: _creating ? null : DateTime(2026, 11, 27, 10, 24)),
    parityPreview: true,
    previewClose: _close,
    previewTitleChanged: inline ? null : (value) => _title.text = value,
    previewCategoryLabel: _category,
    previewStartWriting: _startWriting,
    inlineBodyOnly: inline,
    inlineKeyboardActive: inline && _writing,
    initialDocument: _document,
    onDocumentChanged: (value) => _document = value,
  );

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

  Widget _plan() => Column(children: [
    EditorV45Title(controller: _title, onChanged: (_) {}, onClose: _close,
      creating: _creating, writing: _writing,
      contextLabel: _category, contextTime: editorV45Range(_start, _end)),
    ValueListenableBuilder<double>(valueListenable: _reading,
      builder: (context, progress, child) => ClipRect(child: Align(alignment: Alignment.topCenter,
        heightFactor: _writing ? 0 : 1-progress, child: child)),
      child: Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: Column(children: [
        EditorV45TimeCard(start: _start, end: _end, onStart: (_) => _time(true), onEnd: (_) => _time(false)),
        const SizedBox(height: 8),
        EditorV45MetadataRow(icon: Icons.folder_outlined, label: 'Категория', value: _category),
        const Padding(padding: EdgeInsets.fromLTRB(0, 4, 0, 12),
          child: Align(alignment: Alignment.centerLeft, child: Text('#спорт    #вечер'))),
      ]))),
    if (!_writing) Padding(padding: const EdgeInsets.symmetric(horizontal: 24), child: Row(children: [
      for (final (i, label) in ['Заметки', 'Повтор', 'Параллельные планы'].indexed)
        Flexible(child: InkWell(onTap: () => setState(() => _tab = i),
          child: DecoratedBox(decoration: BoxDecoration(border: Border(bottom: BorderSide(width: 2,
            color: _tab == i ? Theme.of(context).colorScheme.primary : Theme.of(context).colorScheme.outlineVariant))),
            child: AppCompactTextTab(text: label, fontSize: 15)))),
    ])),
    Expanded(child: Stack(children: [
      Offstage(offstage: _tab != 0 && !_writing, child: Focus(onFocusChange: _focusChanged,
        child: NotificationListener<ScrollNotification>(onNotification: _onScroll,
          child: _realEditor(inline: true)))),
      if (_tab != 0 && !_writing) const Center(child: Text('Только оформление вкладки')),
      if (!_writing) Positioned(left: 0, right: 0, bottom: 0, child: EditorV45Actions(
        primaryLabel: _creating ? 'Создать план' : 'Закрыть',
        onPrimary: _close, onCancel: _creating ? _close : null, onDelete: _creating ? null : _close)),
    ])),
  ]);

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: const Duration(milliseconds: 320),
    reverseDuration: const Duration(milliseconds: 240),
    switchInCurve: Curves.easeOutCubic,
    switchOutCurve: Curves.easeInCubic,
    transitionBuilder: (child, animation) => FadeTransition(opacity: animation,
      child: SlideTransition(position: Tween(begin: const Offset(0, .045), end: Offset.zero).animate(animation), child: child)),
    child: _closed
      ? Center(key: const ValueKey('lab-closed'), child: AppButton.primary(label: 'Открыть снова',
          onPressed: () => setState(() { _closed = false; _reading.value = 0; })))
      : TweenAnimationBuilder<double>(key: const ValueKey('lab-open'),
          tween: Tween(begin: 0, end: 1), duration: const Duration(milliseconds: 320),
          curve: Curves.easeOutCubic,
          builder: (context, t, child) => Opacity(opacity: t, child: Transform.translate(offset: Offset(0, 24*(1-t)), child: child)),
          child: _note ? _realEditor(inline: false) : _plan()),
  );
}

List<NoteBlock> _fixture(bool note, bool record) => [
  NoteBlock(id: 'h1', type: NoteBlockType.heading, level: 1,
    text: note ? 'Подготовка' : record ? 'Итоги тренировки' : 'Программа тренировки'),
  NoteBlock(id: 'p1', type: NoteBlockType.paragraph, runs: [
    NoteTextRun(text: note ? 'В первую очередь нужно ' : 'Силовая тренировка на верх тела. '),
    NoteTextRun(text: note ? 'купить билеты и забронировать жильё.' : 'Не работать до отказа.',
      marks: const NoteInlineMarks(bold: true)),
    NoteTextRun(text: note ? ' Это будет наша первая поездка в этом году.' : ' Нагрузка умеренная.'),
  ]),
  NoteBlock(id: 'h2', type: NoteBlockType.heading, level: 2, text: note ? 'Что взять с собой' : 'Разминка'),
  NoteBlock(id: 'l1', type: NoteBlockType.bulletedList, text: note ? 'Удобную обувь для прогулок' : 'Дорожка — 7 минут'),
  NoteBlock(id: 'l2', type: NoteBlockType.bulletedList, text: note ? 'Тёплую одежду и зонт' : 'Разминка плеч и локтей'),
  NoteBlock(id: 'l3', type: NoteBlockType.bulletedList, text: note ? 'Зарядку и пауэрбанк' : 'Два лёгких подхода жима'),
  NoteBlock(id: 'h3', type: NoteBlockType.heading, level: 2, text: note ? 'Документы' : 'Основная часть'),
  if (note) ...[
    const NoteBlock(id: 'n1', type: NoteBlockType.numberedList, text: 'Паспорт'),
    const NoteBlock(id: 'n2', type: NoteBlockType.numberedList, text: 'Билеты туда и обратно'),
    const NoteBlock(id: 'c1', type: NoteBlockType.checklist, text: 'Забронировать жильё', checked: true),
  ] else
    const NoteBlock(id: 't1', type: NoteBlockType.table, table: NoteTableData(hasHeader: true, cells: [
      ['Упражнение', 'Подходы', 'Вес'], ['Жим лёжа', '3 × 10', '50 кг'],
      ['Тяга блока', '3 × 12', '45 кг'], ['Жим гантелей', '3 × 10', '12 кг'], ['Планка', '3 × 45 с', '—'],
    ])),
];
