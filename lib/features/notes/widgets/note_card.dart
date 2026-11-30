// Note card for the Notes library (grid + list views).
// Direct visual port of LIFE_OS_Notes_MVP_v32_gapfix5.html. Mutations remain
// owned by the existing Brain paths and are emitted only through callbacks.

import 'dart:ui' show FontFeature;

import 'package:counter/data/models.dart';
import 'package:counter/features/notes/notes_glm_surface.dart';
import 'package:counter/features/notes/notes_visual_tokens.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:flutter/material.dart';

enum NotesLibraryView { grid, list }

class NoteCardData {
  const NoteCardData({
    required this.task,
    required this.doc,
    required this.stats,
    required this.categoryName,
    required this.categoryColor,
    required this.categoryIconCodePoint,
    required this.pinned,
  });

  final PlanningTask task;
  final NoteDocument doc;
  final NoteDocumentStats stats;
  final String? categoryName;
  final Color categoryColor;
  final int? categoryIconCodePoint;
  final bool pinned;
}

class NoteCard extends StatelessWidget {
  const NoteCard({
    super.key,
    required this.data,
    required this.view,
    required this.checkboxesOn,
    required this.onOpen,
    required this.onTogglePin,
    required this.onToggleDone,
    required this.onLongPress,
    required this.onOpenMenu,
    this.selected = false,
  });

  final NoteCardData data;
  final NotesLibraryView view;
  final bool checkboxesOn;
  final VoidCallback onOpen;
  final VoidCallback onTogglePin;
  final VoidCallback onToggleDone;
  final VoidCallback onLongPress;
  final ValueChanged<Offset> onOpenMenu;
  final bool selected;

  @override
  Widget build(BuildContext context) => view == NotesLibraryView.grid
      ? _GridCard(
          data: data,
          checkboxesOn: checkboxesOn,
          selected: selected,
          onOpen: onOpen,
          onToggleDone: onToggleDone,
          onLongPress: onLongPress,
          onOpenMenu: onOpenMenu,
        )
      : _ListRow(
          data: data,
          checkboxesOn: checkboxesOn,
          selected: selected,
          onOpen: onOpen,
          onToggleDone: onToggleDone,
          onLongPress: onLongPress,
          onOpenMenu: onOpenMenu,
        );
}

NotesSectionPalette _categoryPalette(NoteCardData data) =>
    NotesSectionPalette.forCategory(data.categoryName, data.categoryColor);

class _GridCard extends StatelessWidget {
  const _GridCard({
    required this.data,
    required this.checkboxesOn,
    required this.selected,
    required this.onOpen,
    required this.onToggleDone,
    required this.onLongPress,
    required this.onOpenMenu,
  });

  final NoteCardData data;
  final bool checkboxesOn;
  final bool selected;
  final VoidCallback onOpen;
  final VoidCallback onToggleDone;
  final VoidCallback onLongPress;
  final ValueChanged<Offset> onOpenMenu;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final loc = currentLocale.value;
    final isDone = !data.task.isLinkedNote && data.task.isDone;
    final title = data.task.title.trim().isEmpty
        ? t(loc, 'notes_v3_untitled')
        : data.task.title.trim();
    final preview = _plainPreview(data);
    final activePalette = NotesSectionPaletteScope.of(context);
    final baseFill = dark ? scheme.surfaceContainerHigh : activePalette.note;
    final doneFill = dark
        ? Color.lerp(baseFill, scheme.surfaceContainerHighest, 0.40)!
        : Color.lerp(baseFill, activePalette.pane, 0.40)!;
    final borderColor = selected
        ? scheme.primary.withValues(alpha: 0.40)
        : dark
            ? scheme.outlineVariant.withValues(alpha: 0.62)
            : Color.lerp(
                activePalette.tab,
                kNotesCardBorder,
                0.76,
              )!;

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onOpen,
      onLongPress: onLongPress,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 140),
        decoration: BoxDecoration(
          color: isDone ? doneFill : baseFill,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: borderColor,
            width: selected ? 1.2 : 1,
          ),
        ),
        padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 25,
              child: Row(
                children: [
                  if (checkboxesOn) ...[
                    _DoneCheck(
                      isDone: isDone,
                      onToggle: onToggleDone,
                      size: 25,
                    ),
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Opacity(
                      opacity: isDone ? 0.60 : 1,
                      child: _CategoryBadge(data: data),
                    ),
                  ),
                  _NoteCardMenuButton(onPressed: onOpenMenu),
                ],
              ),
            ),
            const SizedBox(height: 17),
            Opacity(
              opacity: isDone ? 0.60 : 1,
              child: _LifeSelectableText(
                title,
                onTap: onOpen,
                maxLines: 3,
                style: TextStyle(
                  fontSize: 16,
                  height: 1.22,
                  letterSpacing: -0.2,
                  fontWeight: FontWeight.w700,
                  decoration: isDone ? TextDecoration.lineThrough : null,
                  color: scheme.onSurface,
                ),
              ),
            ),
            const SizedBox(height: 7),
            // The preview MUST stay in natural document flow. An Expanded
            // SelectableText occupies the remaining card height and can place
            // its glyphs near the bottom, creating a fake title/body gap.
            Opacity(
              opacity: isDone ? 0.60 : 1,
              child: _LifeSelectableText(
                preview.isEmpty ? t(loc, 'notes_library_no_text') : preview,
                onTap: onOpen,
                maxLines: 4,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.4,
                  color: scheme.onSurfaceVariant,
                  fontStyle: preview.isEmpty ? FontStyle.italic : null,
                ),
              ),
            ),
            const Spacer(),
            const SizedBox(height: 6),
            SizedBox(
              height: 20,
              child: Align(
                alignment: Alignment.centerRight,
                child: Opacity(
                  opacity: isDone ? 0.60 : 1,
                  child: _StatusMeta(data: data),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ListRow extends StatelessWidget {
  const _ListRow({
    required this.data,
    required this.checkboxesOn,
    required this.selected,
    required this.onOpen,
    required this.onToggleDone,
    required this.onLongPress,
    required this.onOpenMenu,
  });

  final NoteCardData data;
  final bool checkboxesOn;
  final bool selected;
  final VoidCallback onOpen;
  final VoidCallback onToggleDone;
  final VoidCallback onLongPress;
  final ValueChanged<Offset> onOpenMenu;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final dark = Theme.of(context).brightness == Brightness.dark;
    final loc = currentLocale.value;
    final isDone = !data.task.isLinkedNote && data.task.isDone;
    final title = data.task.title.trim().isEmpty
        ? t(loc, 'notes_v3_untitled')
        : data.task.title.trim();
    final preview = _plainPreview(data);
    final activePalette = NotesSectionPaletteScope.of(context);
    final normalFill = dark
        ? scheme.surfaceContainerHigh.withValues(alpha: 0.72)
        : Colors.white.withValues(alpha: 0.56);
    final doneFill = dark
        ? Color.lerp(normalFill, scheme.surfaceContainerHighest, 0.38)!
        : Color.lerp(Colors.white, activePalette.pane, 0.38)!;
    final selectedFill = dark
        ? scheme.surfaceContainerHighest
        : const Color(0xFFF3F7FB);

    return LayoutBuilder(
      builder: (context, constraints) {
        final mobile = constraints.maxWidth <= 520;
        final compact = constraints.maxWidth <= 820;
        final mid = constraints.maxWidth <= 1180;
        final gap = mid ? 10.0 : 14.0;
        final statusWidth = compact ? 128.0 : (mid ? 136.0 : 148.0);

        if (mobile) {
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onOpen,
            onLongPress: onLongPress,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 140),
              constraints: const BoxConstraints(minHeight: 92),
              padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
              decoration: BoxDecoration(
                color: selected
                    ? selectedFill
                    : (isDone ? doneFill : normalFill),
                border: Border(
                  bottom: BorderSide(
                    color: dark
                        ? scheme.outlineVariant.withValues(alpha: 0.42)
                        : const Color(0xFFE6E8EC),
                  ),
                ),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  if (checkboxesOn) ...[
                    _DoneCheck(
                      isDone: isDone,
                      onToggle: onToggleDone,
                      size: 30,
                    ),
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Opacity(
                      opacity: isDone ? 0.60 : 1,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          _LifeSelectableText(
                            title,
                            onTap: onOpen,
                            maxLines: 1,
                            style: TextStyle(
                              fontSize: 18,
                              height: 1.2,
                              fontWeight: FontWeight.w600,
                              decoration:
                                  isDone ? TextDecoration.lineThrough : null,
                              color: scheme.onSurface,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  preview.isEmpty
                                      ? t(loc, 'notes_library_no_text')
                                      : preview.replaceAll('\n', ' '),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 13.5,
                                    height: 1.2,
                                    color: scheme.onSurfaceVariant
                                        .withValues(alpha: 0.72),
                                    fontStyle: preview.isEmpty
                                        ? FontStyle.italic
                                        : null,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 10),
                              _StatusMeta(data: data),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  _NoteCardMenuButton(onPressed: onOpenMenu),
                ],
              ),
            ),
          );
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onOpen,
          onLongPress: onLongPress,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 140),
            constraints: const BoxConstraints(minHeight: 76),
            decoration: BoxDecoration(
              color: selected ? selectedFill : (isDone ? doneFill : normalFill),
              border: Border(
                bottom: BorderSide(
                  color: dark
                      ? scheme.outlineVariant.withValues(alpha: 0.60)
                      : const Color(0xFFDAE1EA).withValues(alpha: 0.90),
                ),
              ),
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            child: Row(
              children: [
                SizedBox(
                  width: 46,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: checkboxesOn
                        ? _DoneCheck(
                            isDone: isDone,
                            onToggle: onToggleDone,
                            size: 36,
                          )
                        : Opacity(
                            opacity: isDone ? 0.60 : 1,
                            child: _CategoryTile(data: data),
                          ),
                  ),
                ),
                SizedBox(width: gap),
                Expanded(
                  flex: mid ? 145 : 160,
                  child: Opacity(
                    opacity: isDone ? 0.60 : 1,
                    child: _LifeSelectableText(
                      title,
                      onTap: onOpen,
                      maxLines: 1,
                      style: TextStyle(
                        fontSize: 14,
                        height: 1.3,
                        fontWeight: FontWeight.w600,
                        decoration: isDone ? TextDecoration.lineThrough : null,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                ),
                if (!compact) ...[
                  SizedBox(width: gap),
                  Expanded(
                    flex: mid ? 100 : 125,
                    child: Opacity(
                      opacity: isDone ? 0.60 : 1,
                      child: _LifeSelectableText(
                        preview.isEmpty
                            ? t(loc, 'notes_library_no_text')
                            : preview,
                        onTap: onOpen,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 12,
                          height: 1.35,
                          color: scheme.onSurfaceVariant,
                          fontStyle: preview.isEmpty ? FontStyle.italic : null,
                        ),
                      ),
                    ),
                  ),
                ],
                SizedBox(width: gap),
                SizedBox(
                  width: statusWidth,
                  child: Align(
                    alignment: Alignment.centerRight,
                    child: Opacity(
                      opacity: isDone ? 0.60 : 1,
                      child: _StatusMeta(data: data),
                    ),
                  ),
                ),
                const SizedBox(width: 4),
                SizedBox(
                  width: 34,
                  child: _NoteCardMenuButton(onPressed: onOpenMenu),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _CategoryBadge extends StatelessWidget {
  const _CategoryBadge({required this.data});
  final NoteCardData data;

  @override
  Widget build(BuildContext context) {
    final name = data.categoryName?.trim() ?? '';
    if (name.isEmpty) return const SizedBox.shrink();
    final palette = _categoryPalette(data);
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        height: 25,
        constraints: const BoxConstraints(maxWidth: 150),
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(
          color: palette.badge,
          borderRadius: BorderRadius.circular(7),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (data.categoryIconCodePoint != null) ...[
              Icon(
                IconData(data.categoryIconCodePoint!, fontFamily: 'MaterialIcons'),
                size: 13,
                color: palette.accent,
              ),
              const SizedBox(width: 6),
            ],
            Flexible(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 11.5,
                  height: 1,
                  fontWeight: FontWeight.w600,
                  color: palette.accent,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.data});
  final NoteCardData data;

  @override
  Widget build(BuildContext context) {
    final palette = _categoryPalette(data);
    return Container(
      width: 36,
      height: 36,
      decoration: BoxDecoration(
        color: palette.badge,
        borderRadius: BorderRadius.circular(8),
      ),
      child: data.categoryIconCodePoint == null
          ? null
          : Icon(
              IconData(data.categoryIconCodePoint!, fontFamily: 'MaterialIcons'),
              size: 20,
              color: palette.accent,
            ),
    );
  }
}

class _DoneCheck extends StatelessWidget {
  const _DoneCheck({
    required this.isDone,
    required this.onToggle,
    required this.size,
  });

  final bool isDone;
  final VoidCallback onToggle;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        checked: isDone,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onToggle,
          child: Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: isDone ? kNotesInk : Colors.white,
              borderRadius: BorderRadius.circular(size >= 30 ? 8 : 7),
              border: Border.all(
                color: isDone ? kNotesInk : const Color(0xFFB8C3D1),
                width: 1.5,
              ),
            ),
            child: isDone
                ? Icon(
                    Icons.check_rounded,
                    size: size >= 30 ? 18 : 13,
                    color: Colors.white,
                  )
                : null,
          ),
        ),
      );
}

class _StatusMeta extends StatelessWidget {
  const _StatusMeta({required this.data});
  final NoteCardData data;

  @override
  Widget build(BuildContext context) {
    final date = data.task.noteEventDate ??
        data.doc.meta.createdAt?.toLocal() ??
        (data.task.isLinkedNote ? null : noteCardCreationDate(data.task));
    final dateLabel = date == null
        ? '—'
        : '${date.day.toString().padLeft(2, '0')}.${date.month.toString().padLeft(2, '0')}.${date.year}';
    final color = notesGlmMetaColor(context);
    final textStyle = TextStyle(
      fontSize: 11,
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (data.stats.hasChecklist) ...[
          Icon(Icons.checklist_rounded, size: 13, color: color),
          const SizedBox(width: 3),
          Text(
            '${data.stats.checklistChecked}/${data.stats.checklistTotal}',
            style: textStyle,
          ),
          const SizedBox(width: 8),
        ],
        if (data.task.isLinkedNote) ...[
          Icon(data.task.isRecordNote ? Icons.history : Icons.event_outlined,
              size: 12, color: color),
          const SizedBox(width: 4),
        ],
        Text(dateLabel, key: const ValueKey('note-card-created-date'),
            style: textStyle, maxLines: 1,
            overflow: TextOverflow.ellipsis),
      ],
    );
  }
}

/// Prefer creation time over updates: the footer describes when this note was
/// made. Legacy imported notes may have only updatedAt; do not fabricate dates.
DateTime? noteCardCreationDate(PlanningTask task) =>
    (task.createdAt ?? task.updatedAt)?.toLocal();

/// Compact 2–4 line structural preview. Checklists take priority over
/// unrelated paragraphs, with their saved completion state visible. Bulleted
/// and numbered lists are also distinguished from ordinary text.
String noteCardPreview(NoteDocument document) {
  final blocks = document.blocks;
  final checklist = blocks
      .where((block) => block.type == NoteBlockType.checklist &&
          block.effectiveText.trim().isNotEmpty)
      .take(4)
      .toList();
  if (checklist.isNotEmpty) {
    return checklist
        .map((block) => '${block.checked ? '☑' : '☐'} ${block.effectiveText.trim()}')
        .join('\n');
  }
  final chunks = <String>[];
  var orderedIndex = 0;
  for (final block in blocks) {
    final text = block.effectiveText.trim();
    if (text.isEmpty) continue;
    String prefix = '';
    if (block.type == NoteBlockType.bulletedList) prefix = '• ';
    if (block.type == NoteBlockType.numberedList) {
      orderedIndex++;
      prefix = '${orderedIndex}. ';
    }
    chunks.add('$prefix$text');
    if (chunks.length == 4) break;
  }
  return chunks.join('\n');
}

String _plainPreview(NoteCardData data) => noteCardPreview(data.doc);

class _NoteCardMenuButton extends StatefulWidget {
  const _NoteCardMenuButton({required this.onPressed});
  final ValueChanged<Offset> onPressed;

  @override
  State<_NoteCardMenuButton> createState() => _NoteCardMenuButtonState();
}

class _NoteCardMenuButtonState extends State<_NoteCardMenuButton> {
  final GlobalKey _anchorKey = GlobalKey();

  void _open() {
    final box = _anchorKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    widget.onPressed(rect.center);
  }

  @override
  Widget build(BuildContext context) => Tooltip(
        message: t(currentLocale.value, 'notes_editor_more_tooltip'),
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: _open,
            borderRadius: BorderRadius.circular(7),
            child: SizedBox(
              key: _anchorKey,
              width: 28,
              height: 26,
              child: Icon(
                Icons.more_horiz_rounded,
                size: 18,
                color: Theme.of(context).colorScheme.onSurfaceVariant,
              ),
            ),
          ),
        ),
      );
}

/// Lists-specific selectable text with the large Life OS droplet handle.
class _LifeSelectableText extends StatelessWidget {
  const _LifeSelectableText(
    this.data, {
    this.style,
    this.maxLines,
    this.onTap,
  });

  final String data;
  final TextStyle? style;
  final int? maxLines;
  final VoidCallback? onTap;

  static final TextSelectionControls _controls = _LifeTextSelectionControls();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return LayoutBuilder(
      builder: (context, constraints) {
        // SelectableText reserves the height of maxLines even for a
        // one-line title. Compute the *actual* line count first so a short
        // title never creates two empty rows before the card's preview.
        final maxAllowedLines = maxLines;
        var visibleLines = maxAllowedLines;
        if (maxAllowedLines != null && constraints.maxWidth.isFinite) {
          final painter = TextPainter(
            text: TextSpan(text: data, style: style),
            textDirection: Directionality.of(context),
            textScaler: MediaQuery.textScalerOf(context),
            maxLines: maxAllowedLines,
          )..layout(maxWidth: constraints.maxWidth);
          visibleLines = painter.computeLineMetrics().length
              .clamp(1, maxAllowedLines)
              .toInt();
          painter.dispose();
        }
        return TextSelectionTheme(
          data: TextSelectionTheme.of(context).copyWith(
            cursorColor: scheme.primary,
            selectionColor: scheme.primary.withValues(alpha: 0.28),
            selectionHandleColor: scheme.primary,
          ),
          child: SelectableText(
            data,
            style: style,
            maxLines: visibleLines,
            onTap: onTap,
            selectionControls: _controls,
            contextMenuBuilder: (context, editableTextState) =>
                AdaptiveTextSelectionToolbar.editableText(
              editableTextState: editableTextState,
            ),
          ),
        );
      },
    );
  }
}

class _LifeTextSelectionControls extends MaterialTextSelectionControls {
  static const double _handleWidth = 44;
  static const double _handleHeight = 52;

  @override
  Size getHandleSize(double textLineHeight) =>
      const Size(_handleWidth, _handleHeight);

  @override
  Offset getHandleAnchor(TextSelectionHandleType type, double textLineHeight) =>
      const Offset(_handleWidth / 2, 2);

  @override
  Widget buildHandle(
    BuildContext context,
    TextSelectionHandleType type,
    double textLineHeight, [
    VoidCallback? onTap,
  ]) {
    final color = Theme.of(context).colorScheme.primary;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onTap: onTap,
      child: const SizedBox(width: _handleWidth, height: _handleHeight),
    ).buildWithChild(
      CustomPaint(painter: _LifeSelectionDropPainter(color: color)),
    );
  }
}

extension on Widget {
  Widget buildWithChild(Widget child) => Stack(
        fit: StackFit.passthrough,
        children: [this, Positioned.fill(child: IgnorePointer(child: child))],
      );
}

class _LifeSelectionDropPainter extends CustomPainter {
  const _LifeSelectionDropPainter({required this.color});
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()..color = color;
    final cx = size.width / 2;
    final path = Path()
      ..moveTo(cx, 2)
      ..cubicTo(cx - 2.5, 7, cx - 9, 12, cx - 10.5, 20)
      ..cubicTo(cx - 13, 32, cx - 7, 42, cx, 46)
      ..cubicTo(cx + 7, 42, cx + 13, 32, cx + 10.5, 20)
      ..cubicTo(cx + 9, 12, cx + 2.5, 7, cx, 2)
      ..close();
    canvas.drawPath(path, paint);
    canvas.drawCircle(Offset(cx, 29), 11.5, paint);
  }

  @override
  bool shouldRepaint(covariant _LifeSelectionDropPainter oldDelegate) =>
      oldDelegate.color != color;
}
