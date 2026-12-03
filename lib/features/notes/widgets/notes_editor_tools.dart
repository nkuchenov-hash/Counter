import 'package:counter/core/widgets/app_button.dart';
import 'package:counter/core/widgets/app_text_field.dart';
import 'package:counter/data/models.dart';
import 'package:counter/features/notes/notes_figma_tokens.dart';
import 'package:counter/features/notes/widgets/notes_canonical_components.dart';
import 'package:flutter/material.dart';
import 'package:counter/l10n/dictionary.dart';

String _toolLabel(String en,String ru)=>currentLocale.value.toLowerCase().startsWith('ru')?ru:en;

enum NotesTableEditCommand {
  addRowAbove,
  addRowBelow,
  addColumnLeft,
  addColumnRight,
  deleteRow,
  deleteColumn,
}

class NotesLinkDialogResult {
  const NotesLinkDialogResult(this.url);

  /// Null means remove the current link. A null dialog result means cancel.
  final String? url;
}

class NotesEditorToolbarHost extends StatefulWidget {
  const NotesEditorToolbarHost({
    super.key,
    required this.activeBlock,
    required this.onHeading,
    required this.onBody,
    required this.onQuote,
    required this.onList,
    this.onBulletedList,
    this.onNumberedList,
    required this.onChecklist,
    required this.onTable,
    this.selectionFormats = const <NotesInlineFormat>{},
    this.onFormatting,
    this.onMore,
    this.onDrawing,
    this.onImage,
    this.onAudio,
  });

  final NoteBlock? activeBlock;
  final Set<NotesInlineFormat> selectionFormats;
  final VoidCallback onHeading;
  final VoidCallback onBody;
  final VoidCallback? onFormatting;
  final VoidCallback onQuote;
  final VoidCallback onList;
  final VoidCallback? onBulletedList;
  final VoidCallback? onNumberedList;
  final VoidCallback onChecklist;
  final VoidCallback onTable;
  final VoidCallback? onMore;
  final VoidCallback? onDrawing;
  final VoidCallback? onImage;
  final VoidCallback? onAudio;

  @override
  State<NotesEditorToolbarHost> createState() =>
      _NotesEditorToolbarHostState();
}

class _NotesEditorToolbarHostState extends State<NotesEditorToolbarHost> {
  bool _finishNumberedConversion = false;

  @override
  void didUpdateWidget(covariant NotesEditorToolbarHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!_finishNumberedConversion) return;
    final type = widget.activeBlock?.type;
    if (type == NoteBlockType.numberedList) {
      _finishNumberedConversion = false;
      return;
    }
    if (type != NoteBlockType.bulletedList) return;
    _finishNumberedConversion = false;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      // The production callback toggles bullets -> numbers. Waiting for the
      // rebuilt callback keeps the existing public toolbar contract intact.
      widget.onList();
    });
  }

  void _selectBulletedList() {
    _finishNumberedConversion = false;
    if (widget.activeBlock?.type == NoteBlockType.bulletedList) return;
    (widget.onBulletedList ?? widget.onList)();
  }

  void _selectNumberedList() {
    if (widget.activeBlock?.type == NoteBlockType.numberedList) return;
    // Direct numbered conversion avoids the old bullet-then-number double
    // rebuild, which jumped the caret and inserted extra visual spacing.
    final direct = widget.onNumberedList;
    if (direct != null) {
      _finishNumberedConversion = false;
      direct();
      return;
    }
    if (widget.activeBlock?.type != NoteBlockType.bulletedList) {
      _finishNumberedConversion = true;
    }
    widget.onList();
  }

  @override
  Widget build(BuildContext context) {
    final type = widget.activeBlock?.type;
    final convertible = type != null && _isConvertibleText(type);
    final actions = <NotesToolbarAction>[
        NotesToolbarAction(
          tool: NotesToolbarTool.heading,
          icon: Icons.title_rounded,
          tooltip: _toolLabel('Heading styles','Заголовки'),
          selected: type == NoteBlockType.heading,
          enabled: convertible,
          onPressed: widget.onHeading,
        ),
        NotesToolbarAction(
          tool: NotesToolbarTool.text,
          icon: Icons.text_fields_rounded,
          tooltip: widget.onFormatting == null
              ? _toolLabel('Body text','Обычный текст')
              : _toolLabel('Text formatting','Формат текста'),
          selected: widget.onFormatting == null
              ? type == NoteBlockType.paragraph
              : widget.selectionFormats.isNotEmpty,
          enabled: convertible,
          onPressed: widget.onFormatting ?? widget.onBody,
        ),
        NotesToolbarAction(
          tool: NotesToolbarTool.quote,
          icon: Icons.format_quote_rounded,
          tooltip: _toolLabel('Quote','Цитата'),
          selected: type == NoteBlockType.quote,
          enabled: convertible,
          onPressed: widget.onQuote,
        ),
        NotesToolbarAction(
          tool: NotesToolbarTool.list,
          icon: switch (type) {
            NoteBlockType.numberedList => Icons.format_list_numbered_rounded,
            NoteBlockType.checklist => Icons.checklist_rounded,
            _ => Icons.format_list_bulleted_rounded,
          },
          tooltip: _toolLabel('List','Списки'),
          selected:
              type == NoteBlockType.bulletedList ||
              type == NoteBlockType.numberedList ||
              type == NoteBlockType.checklist,
          enabled: convertible,
          onPressed: _noop,
          menuItems: [
            NotesToolbarMenuItem(
              icon: Icons.format_list_bulleted_rounded,
              tooltip: _toolLabel('Bulleted list','Маркированный список'),
              selected: type == NoteBlockType.bulletedList,
              onPressed: _selectBulletedList,
            ),
            NotesToolbarMenuItem(
              icon: Icons.format_list_numbered_rounded,
              tooltip: _toolLabel('Numbered list','Нумерованный список'),
              selected: type == NoteBlockType.numberedList,
              onPressed: _selectNumberedList,
            ),
            NotesToolbarMenuItem(
              icon: Icons.checklist_rounded,
              tooltip: _toolLabel('Checklist','Чек-лист'),
              selected: type == NoteBlockType.checklist,
              onPressed: widget.onChecklist,
            ),
          ],
        ),
        NotesToolbarAction(
            tool: NotesToolbarTool.checklist,
            icon: Icons.check_box_outlined,
            tooltip: _toolLabel('Checklist','Чек-лист'),
            selected: type == NoteBlockType.checklist,
            enabled: convertible,
            onPressed: widget.onChecklist,
          ),
        NotesToolbarAction(
          tool: NotesToolbarTool.table,
          icon: Icons.table_chart_outlined,
          tooltip: _toolLabel('Insert table','Вставить таблицу'),
          selected: type == NoteBlockType.table,
          onPressed: widget.onTable,
        ),
        NotesToolbarAction(
          tool: NotesToolbarTool.drawing,
          icon: Icons.draw_rounded,
          tooltip: type == NoteBlockType.drawing
              ? _toolLabel('Edit drawing','Изменить рисунок')
              : _toolLabel('Insert drawing','Рисунок'),
          selected: type == NoteBlockType.drawing,
          enabled: widget.onDrawing != null,
          onPressed: widget.onDrawing ?? _noop,
        ),
        NotesToolbarAction(
          tool: NotesToolbarTool.image,
          icon: Icons.image_outlined,
          tooltip: type == NoteBlockType.image
              ? _toolLabel('Replace image','Заменить фото')
              : _toolLabel('Insert image','Фото'),
          selected: type == NoteBlockType.image,
          enabled: widget.onImage != null,
          onPressed: widget.onImage ?? _noop,
        ),
        NotesToolbarAction(
          tool: NotesToolbarTool.audio,
          icon: Icons.mic_none_rounded,
          tooltip: type == NoteBlockType.audio
              ? _toolLabel('Record another audio','Записать ещё аудио')
              : _toolLabel('Record audio','Аудиозапись'),
          selected: type == NoteBlockType.audio,
          enabled: widget.onAudio != null,
          onPressed: widget.onAudio ?? _noop,
        ),
    ];
    // The approved v45 tool order is shared across all platforms.
    const order = <NotesToolbarTool>[
        NotesToolbarTool.text,
        NotesToolbarTool.image,
        NotesToolbarTool.drawing,
        NotesToolbarTool.checklist,
        NotesToolbarTool.table,
        NotesToolbarTool.list,
        NotesToolbarTool.heading,
        NotesToolbarTool.quote,
        NotesToolbarTool.audio,
      ];
    actions.sort((a, b) =>
        order.indexOf(a.tool).compareTo(order.indexOf(b.tool)));
    final toolbar = NotesEditorToolbar(actions: actions);
    final showOptions = widget.onMore;
    if (showOptions == null || widget.activeBlock == null) return toolbar;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPress: showOptions,
      onSecondaryTap: showOptions,
      child: toolbar,
    );
  }
}

Future<void> showNotesHeadingStylesMenu({
  required BuildContext context,
  required NotesTextBlockStyle? selected,
  required ValueChanged<NotesTextBlockStyle> onSelected,
}) {
  return showDialog<void>(
    context: context,
    useRootNavigator: false,
    requestFocus: false,
    barrierColor: Colors.black.withValues(alpha: 0.18),
    builder: (dialogContext) => Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: NotesHeadingStylesMenu(
          selected: selected,
          onSelected: (style) {
            Navigator.of(dialogContext).pop();
            onSelected(style);
          },
        ),
      ),
    ),
  );
}

Future<void> showNotesTextFormattingMenu({
  required BuildContext context,
  required Set<NotesInlineFormat> selected,
  required ValueChanged<NotesInlineFormat> onSelected,
}) {
  return showDialog<void>(
    context: context,
    useRootNavigator: false,
    requestFocus: false,
    barrierColor: Colors.black.withValues(alpha: 0.18),
    builder: (dialogContext) => Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: NotesTextFormattingMenu(
          selected: selected,
          onSelected: (format) {
            Navigator.of(dialogContext).pop();
            onSelected(format);
          },
        ),
      ),
    ),
  );
}

Future<NotesLinkDialogResult?> showNotesLinkDialog({
  required BuildContext context,
  String? currentUrl,
}) {
  final controller = TextEditingController(text: currentUrl ?? '');
  return showDialog<NotesLinkDialogResult>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(_toolLabel('Link','Ссылка')),
      content: AppTextField(
        controller: controller,
        autofocus: true,
        keyboardType: TextInputType.url,
        textInputAction: TextInputAction.done,
        hintText: 'https://example.com',
        onSubmitted: (value) {
          final clean = value.trim();
          if (clean.isEmpty) return;
          Navigator.of(dialogContext).pop(NotesLinkDialogResult(clean));
        },
      ),
      actions: [
        AppButton.ghost(
          label: _toolLabel('Cancel','Отмена'),
          size: AppButtonSize.s,
          onPressed: () => Navigator.of(dialogContext).pop(),
        ),
        if ((currentUrl ?? '').isNotEmpty)
          AppButton.destructive(
            label: _toolLabel('Remove','Удалить'),
            size: AppButtonSize.s,
            onPressed: () => Navigator.of(
              dialogContext,
            ).pop(const NotesLinkDialogResult(null)),
          ),
        AppButton.primary(
          label: _toolLabel('Apply','Применить'),
          size: AppButtonSize.s,
          onPressed: () {
            final clean = controller.text.trim();
            if (clean.isEmpty) return;
            Navigator.of(dialogContext).pop(NotesLinkDialogResult(clean));
          },
        ),
      ],
    ),
  ).whenComplete(controller.dispose);
}

Future<void> showNotesTablePicker({
  required BuildContext context,
  required ValueChanged<NoteTableData> onSelected,
}) {
  final wide = MediaQuery.sizeOf(context).width >= 768;
  return showDialog<void>(
    context: context,
    useRootNavigator: false,
    requestFocus: false,
    barrierColor: Colors.black.withValues(alpha: 0.18),
    builder: (dialogContext) => Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: NotesTableSizePicker(
          maxRows: wide ? 8 : 5,
          maxColumns: wide ? 6 : 5,
          onSelected: (table) {
            Navigator.of(dialogContext).pop();
            onSelected(table);
          },
        ),
      ),
    ),
  );
}

Future<void> showNotesInsertMenu({
  required BuildContext context,
  required VoidCallback onHeading,
  required VoidCallback onText,
  required VoidCallback onQuote,
  required VoidCallback onBulletedList,
  required VoidCallback onNumberedList,
  required VoidCallback onChecklist,
  required VoidCallback onTable,
  required VoidCallback onDivider,
  VoidCallback? onDrawing,
  VoidCallback? onImage,
  VoidCallback? onAudio,
}) {
  return showDialog<void>(
    context: context,
    useRootNavigator: false,
    requestFocus: false,
    barrierColor: Colors.black.withValues(alpha: 0.18),
    builder: (dialogContext) => Align(
      alignment: Alignment.bottomCenter,
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: NotesInsertMenu(
          actions: [
            _menuAction(
              dialogContext,
              Icons.title_rounded,
              _toolLabel('Heading','Заголовок'),
              onHeading,
            ),
            _menuAction(
              dialogContext,
              Icons.text_fields_rounded,
              _toolLabel('Text','Текст'),
              onText,
            ),
            if (onDrawing != null)
              _menuAction(
                dialogContext,
                Icons.draw_rounded,
                _toolLabel('Drawing','Рисунок'),
                onDrawing,
              ),
            if (onImage != null)
              _menuAction(dialogContext, Icons.image_rounded, _toolLabel('Image','Фото'), onImage),
            _menuAction(
              dialogContext,
              Icons.format_quote_rounded,
              _toolLabel('Quote','Цитата'),
              onQuote,
            ),
            _menuAction(
              dialogContext,
              Icons.format_list_bulleted_rounded,
              _toolLabel('Bulleted list','Маркированный список'),
              onBulletedList,
            ),
            _menuAction(
              dialogContext,
              Icons.format_list_numbered_rounded,
              _toolLabel('Numbered list','Нумерованный список'),
              onNumberedList,
            ),
            _menuAction(
              dialogContext,
              Icons.checklist_rounded,
              _toolLabel('Checklist','Чек-лист'),
              onChecklist,
            ),
            _menuAction(
              dialogContext,
              Icons.table_chart_rounded,
              _toolLabel('Table','Таблица'),
              onTable,
            ),
            if (onAudio != null)
              _menuAction(
                dialogContext,
                Icons.mic_rounded,
                _toolLabel('Audio record','Аудиозапись'),
                onAudio,
              ),
            _menuAction(
              dialogContext,
              Icons.horizontal_rule_rounded,
              _toolLabel('Divider','Разделитель'),
              onDivider,
            ),
          ],
        ),
      ),
    ),
  );
}

Future<void> showNotesBlockOptionsMenu({
  required BuildContext context,
  required NoteBlock block,
  required VoidCallback onDeleteBlock,
  ValueChanged<NotesTableEditCommand>? onTableCommand,
  VoidCallback? onEditMedia,
  VoidCallback? onCropImage,
  VoidCallback? onEditImageCaption,
  VoidCallback? onCopyImage,
  VoidCallback? onSaveImage,
}) {
  return showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (sheetContext) => SafeArea(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (onEditMedia != null)
            _sheetAction(
              sheetContext,
              block.type == NoteBlockType.drawing
                  ? Icons.draw_rounded
                  : Icons.image_rounded,
              block.type == NoteBlockType.drawing
                  ? _toolLabel('Edit drawing','Изменить рисунок')
                  : _toolLabel('Replace image','Заменить фото'),
              onEditMedia,
            ),
          if (block.type == NoteBlockType.image) ...[
            if (onCropImage != null)
              _sheetAction(
                sheetContext,
                Icons.crop_rounded,
                _toolLabel('Crop','Обрезать'),
                onCropImage,
              ),
            if (onEditImageCaption != null)
              _sheetAction(
                sheetContext,
                Icons.closed_caption_outlined,
                _toolLabel('Add or edit caption','Изменить подпись'),
                onEditImageCaption,
              ),
            if (onCopyImage != null)
              _sheetAction(
                sheetContext,
                Icons.copy_rounded,
                _toolLabel('Copy image','Копировать фото'),
                onCopyImage,
              ),
            if (onSaveImage != null)
              _sheetAction(
                sheetContext,
                Icons.download_rounded,
                _toolLabel('Save to device','Сохранить на устройство'),
                onSaveImage,
              ),
          ],
          if (block.type == NoteBlockType.table && onTableCommand != null) ...[
            _sheetAction(
              sheetContext,
              Icons.vertical_align_top_rounded,
              _toolLabel('Add row above','Добавить строку выше'),
              () => onTableCommand(NotesTableEditCommand.addRowAbove),
            ),
            _sheetAction(
              sheetContext,
              Icons.vertical_align_bottom_rounded,
              _toolLabel('Add row below','Добавить строку ниже'),
              () => onTableCommand(NotesTableEditCommand.addRowBelow),
            ),
            _sheetAction(
              sheetContext,
              Icons.align_horizontal_left_rounded,
              _toolLabel('Add column left','Добавить столбец слева'),
              () => onTableCommand(NotesTableEditCommand.addColumnLeft),
            ),
            _sheetAction(
              sheetContext,
              Icons.align_horizontal_right_rounded,
              _toolLabel('Add column right','Добавить столбец справа'),
              () => onTableCommand(NotesTableEditCommand.addColumnRight),
            ),
            _sheetAction(
              sheetContext,
              Icons.remove_rounded,
              _toolLabel('Delete row','Удалить строку'),
              () => onTableCommand(NotesTableEditCommand.deleteRow),
            ),
            _sheetAction(
              sheetContext,
              Icons.view_column_outlined,
              _toolLabel('Delete column','Удалить столбец'),
              () => onTableCommand(NotesTableEditCommand.deleteColumn),
            ),
            const Divider(height: 1),
          ],
          ListTile(
            leading: Icon(
              Icons.delete_outline_rounded,
              color: Theme.of(sheetContext).colorScheme.error,
            ),
            title: Text(
              block.type == NoteBlockType.table
                  ? _toolLabel('Delete table','Удалить таблицу')
                  : _toolLabel('Delete block','Удалить блок'),
              style: TextStyle(color: Theme.of(sheetContext).colorScheme.error),
            ),
            onTap: () {
              Navigator.of(sheetContext).pop();
              onDeleteBlock();
            },
          ),
        ],
      ),
    ),
  );
}

NotesInsertMenuAction _menuAction(
  BuildContext dialogContext,
  IconData icon,
  String label,
  VoidCallback action,
) {
  return NotesInsertMenuAction(
    icon: icon,
    label: label,
    onPressed: () {
      Navigator.of(dialogContext).pop();
      action();
    },
  );
}

Widget _sheetAction(
  BuildContext sheetContext,
  IconData icon,
  String label,
  VoidCallback action,
) {
  return ListTile(
    leading: Icon(icon),
    title: Text(label),
    onTap: () {
      Navigator.of(sheetContext).pop();
      action();
    },
  );
}

bool _isConvertibleText(NoteBlockType type) {
  return type == NoteBlockType.paragraph ||
      type == NoteBlockType.heading ||
      type == NoteBlockType.bulletedList ||
      type == NoteBlockType.numberedList ||
      type == NoteBlockType.checklist ||
      type == NoteBlockType.quote;
}

void _noop() {}
