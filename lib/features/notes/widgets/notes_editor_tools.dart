import 'package:counter/core/app_colors.dart';
import 'package:counter/core/widgets/app_button.dart';
import 'package:counter/core/widgets/app_text_field.dart';
import 'package:counter/data/models.dart';
import 'package:counter/features/notes/notes_figma_tokens.dart';
import 'package:counter/features/notes/widgets/notes_canonical_components.dart';
import 'package:flutter/material.dart';

/// The same canonical confirmation buttons used by the full-screen editor.
Future<bool?> showNotesDeleteConfirmation({
  required BuildContext context,
  required String deleteLabel,
  required String cancelLabel,
}) => showDialog<bool>(
  context: context,
  builder: (dialogContext) => AlertDialog(
    title: Text(deleteLabel),
    actions: [
      AppButton.ghost(
        label: cancelLabel, size: AppButtonSize.s,
        onPressed: () => Navigator.of(dialogContext).pop(false),
      ),
      AppButton.destructive(
        label: deleteLabel, size: AppButtonSize.s,
        onPressed: () => Navigator.of(dialogContext).pop(true),
      ),
    ],
  ),
);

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
    this.onTable,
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
  final VoidCallback? onTable;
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
          tooltip: 'Heading styles',
          selected: type == NoteBlockType.heading,
          enabled: convertible,
          onPressed: widget.onHeading,
        ),
        NotesToolbarAction(
          tool: NotesToolbarTool.text,
          icon: Icons.text_fields_rounded,
          tooltip: widget.onFormatting == null
              ? 'Body text'
              : 'Text formatting',
          selected: widget.onFormatting == null
              ? type == NoteBlockType.paragraph
              : widget.selectionFormats.isNotEmpty,
          enabled: convertible,
          onPressed: widget.onFormatting ?? widget.onBody,
        ),
        NotesToolbarAction(
          tool: NotesToolbarTool.quote,
          icon: Icons.format_quote_rounded,
          tooltip: 'Quote',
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
          tooltip: 'List',
          selected:
              type == NoteBlockType.bulletedList ||
              type == NoteBlockType.numberedList ||
              type == NoteBlockType.checklist,
          enabled: convertible,
          onPressed: _noop,
          menuItems: [
            NotesToolbarMenuItem(
              icon: Icons.format_list_bulleted_rounded,
              tooltip: 'Bulleted list',
              selected: type == NoteBlockType.bulletedList,
              onPressed: _selectBulletedList,
            ),
            NotesToolbarMenuItem(
              icon: Icons.format_list_numbered_rounded,
              tooltip: 'Numbered list',
              selected: type == NoteBlockType.numberedList,
              onPressed: _selectNumberedList,
            ),
            NotesToolbarMenuItem(
              icon: Icons.checklist_rounded,
              tooltip: 'Checklist',
              selected: type == NoteBlockType.checklist,
              onPressed: widget.onChecklist,
            ),
          ],
        ),
        NotesToolbarAction(
            tool: NotesToolbarTool.checklist,
            icon: Icons.check_box_outlined,
            tooltip: 'Checklist',
            selected: type == NoteBlockType.checklist,
            enabled: convertible,
            onPressed: widget.onChecklist,
          ),
        if (widget.onTable != null) NotesToolbarAction(
          tool: NotesToolbarTool.table,
          icon: Icons.table_chart_outlined,
          tooltip: 'Insert table',
          selected: type == NoteBlockType.table,
          onPressed: widget.onTable!,
        ),
        NotesToolbarAction(
          tool: NotesToolbarTool.drawing,
          icon: Icons.draw_rounded,
          tooltip: type == NoteBlockType.drawing
              ? 'Edit drawing'
              : 'Insert drawing',
          selected: type == NoteBlockType.drawing,
          enabled: widget.onDrawing != null,
          onPressed: widget.onDrawing ?? _noop,
        ),
        NotesToolbarAction(
          tool: NotesToolbarTool.image,
          icon: Icons.image_outlined,
          tooltip: type == NoteBlockType.image
              ? 'Replace image'
              : 'Insert image',
          selected: type == NoteBlockType.image,
          enabled: widget.onImage != null,
          onPressed: widget.onImage ?? _noop,
        ),
        NotesToolbarAction(
          tool: NotesToolbarTool.audio,
          icon: Icons.mic_none_rounded,
          tooltip: type == NoteBlockType.audio
              ? 'Record another audio'
              : 'Record audio',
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
      title: const Text('Link'),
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
          label: 'Cancel',
          size: AppButtonSize.s,
          onPressed: () => Navigator.of(dialogContext).pop(),
        ),
        if ((currentUrl ?? '').isNotEmpty)
          AppButton.destructive(
            label: 'Remove',
            size: AppButtonSize.s,
            onPressed: () => Navigator.of(
              dialogContext,
            ).pop(const NotesLinkDialogResult(null)),
          ),
        AppButton.primary(
          label: 'Apply',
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
  VoidCallback? onTable,
  VoidCallback? onDivider,
  VoidCallback? onDrawing,
  VoidCallback? onImage,
  VoidCallback? onAudio,
}) {
  return showDialog<void>(
    context: context,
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
              'Heading',
              onHeading,
            ),
            _menuAction(
              dialogContext,
              Icons.text_fields_rounded,
              'Text',
              onText,
            ),
            if (onDrawing != null)
              _menuAction(
                dialogContext,
                Icons.draw_rounded,
                'Drawing',
                onDrawing,
              ),
            if (onImage != null)
              _menuAction(dialogContext, Icons.image_rounded, 'Image', onImage),
            _menuAction(
              dialogContext,
              Icons.format_quote_rounded,
              'Quote',
              onQuote,
            ),
            _menuAction(
              dialogContext,
              Icons.format_list_bulleted_rounded,
              'Bulleted list',
              onBulletedList,
            ),
            _menuAction(
              dialogContext,
              Icons.format_list_numbered_rounded,
              'Numbered list',
              onNumberedList,
            ),
            _menuAction(
              dialogContext,
              Icons.checklist_rounded,
              'Checklist',
              onChecklist,
            ),
            if (onTable != null) _menuAction(
              dialogContext,
              Icons.table_chart_rounded,
              'Table',
              onTable,
            ),
            if (onAudio != null)
              _menuAction(
                dialogContext,
                Icons.mic_rounded,
                'Audio record',
                onAudio,
              ),
            if (onDivider != null) _menuAction(
              dialogContext,
              Icons.horizontal_rule_rounded,
              'Divider',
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
                  ? 'Edit drawing'
                  : 'Replace image',
              onEditMedia,
            ),
          if (block.type == NoteBlockType.image) ...[
            if (onCropImage != null)
              _sheetAction(
                sheetContext,
                Icons.crop_rounded,
                'Crop',
                onCropImage,
              ),
            if (onEditImageCaption != null)
              _sheetAction(
                sheetContext,
                Icons.closed_caption_outlined,
                'Add or edit caption',
                onEditImageCaption,
              ),
            if (onCopyImage != null)
              _sheetAction(
                sheetContext,
                Icons.copy_rounded,
                'Copy image',
                onCopyImage,
              ),
            if (onSaveImage != null)
              _sheetAction(
                sheetContext,
                Icons.download_rounded,
                'Save to device',
                onSaveImage,
              ),
          ],
          if (block.type == NoteBlockType.table && onTableCommand != null) ...[
            _sheetAction(
              sheetContext,
              Icons.vertical_align_top_rounded,
              'Add row above',
              () => onTableCommand(NotesTableEditCommand.addRowAbove),
            ),
            _sheetAction(
              sheetContext,
              Icons.vertical_align_bottom_rounded,
              'Add row below',
              () => onTableCommand(NotesTableEditCommand.addRowBelow),
            ),
            _sheetAction(
              sheetContext,
              Icons.align_horizontal_left_rounded,
              'Add column left',
              () => onTableCommand(NotesTableEditCommand.addColumnLeft),
            ),
            _sheetAction(
              sheetContext,
              Icons.align_horizontal_right_rounded,
              'Add column right',
              () => onTableCommand(NotesTableEditCommand.addColumnRight),
            ),
            _sheetAction(
              sheetContext,
              Icons.remove_rounded,
              'Delete row',
              () => onTableCommand(NotesTableEditCommand.deleteRow),
            ),
            _sheetAction(
              sheetContext,
              Icons.view_column_outlined,
              'Delete column',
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
                  ? 'Delete table'
                  : 'Delete block',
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

class NotesBlockCircularMenuOverlay extends StatelessWidget {
  const NotesBlockCircularMenuOverlay({
    required this.anchorCenter,
    required this.selected,
    required this.onDismiss,
    required this.onSelect,
    required this.onDelete,
  });

  final Offset anchorCenter;
  final bool selected;
  final VoidCallback onDismiss;
  final VoidCallback onSelect;
  final VoidCallback onDelete;

  double _left(double centerX, double width) =>
      (centerX - 21).clamp(8.0, width - 50).toDouble();

  double _top(double centerY, double height) =>
      (centerY - 21).clamp(8.0, height - 50).toDouble();

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.sizeOf(context);
    final selectCenter = anchorCenter + const Offset(-48, -42);
    final deleteCenter = anchorCenter + const Offset(-64, 14);
    return Material(
      color: AppNeutralTones.transparent,
      child: Stack(
        children: [
Positioned.fill(
  child: GestureDetector(
    behavior: HitTestBehavior.translucent,
    onTap: onDismiss,
    child: const SizedBox.expand(),
  ),
),
Positioned(
  left: _left(selectCenter.dx, size.width),
  top: _top(selectCenter.dy, size.height),
  child: _NotesBlockRadialAction(
    tooltip: selected ? 'Deselect' : 'Select',
    icon: selected
        ? Icons.remove_done_rounded
        : Icons.check_circle_outline_rounded,
    onPressed: onSelect,
  ),
),
Positioned(
  left: _left(deleteCenter.dx, size.width),
  top: _top(deleteCenter.dy, size.height),
  child: _NotesBlockRadialAction(
    tooltip: 'Delete',
    icon: Icons.delete_outline_rounded,
    destructive: true,
    onPressed: onDelete,
  ),
),
        ],
      ),
    );
  }
}

class _NotesBlockRadialAction extends StatelessWidget {
  const _NotesBlockRadialAction({
    required this.tooltip,
    required this.icon,
    required this.onPressed,
    this.destructive = false,
  });

  final String tooltip;
  final IconData icon;
  final VoidCallback onPressed;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final foreground = destructive ? scheme.error : scheme.onSurface;
    return Tooltip(
      message: tooltip,
      child: Material(
        elevation: 5,
        shadowColor: AppNeutralTones.black.withValues(alpha: 0.18),
        color: scheme.surface,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
onTap: onPressed,
child: SizedBox.square(
  dimension: 42,
  child: Icon(icon, size: 20, color: foreground),
),
        ),
      ),
    );
  }
}
