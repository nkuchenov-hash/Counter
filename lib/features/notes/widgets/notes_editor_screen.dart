import 'package:counter/core/widgets/app_icon_button.dart';
import 'package:counter/core/app_colors.dart';
import 'package:counter/features/notes/notes_figma_tokens.dart';
import 'package:counter/features/notes/notes_glm_surface.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart' show ScrollDirection;
import 'package:counter/l10n/dictionary.dart';

class NotesEditorMetadataTag {
  const NotesEditorMetadataTag({required this.label, this.color});

  final String label;
  final Color? color;
}


/// Canonical Notes editing body shared by the standalone Notes screen and
/// activity edit sheets. This keeps the block canvas and floating toolbar
/// identical everywhere without duplicating editor UI.
class NotesEditorBody extends StatelessWidget {
  const NotesEditorBody({
    super.key,
    required this.content,
    required this.toolbar,
    this.embedded = false,
    this.showToolbar = true,
  });

  final Widget content;
  final Widget toolbar;
  final bool embedded;
  final bool showToolbar;

  @override
  Widget build(BuildContext context) {
    final native = NotesFigmaTokens.nativeNotesLayout(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        // Scroll the document under the independent feathered dock. A
        // scroll-end inset belongs to the document, not this viewport: a
        // shortened viewport produced the opaque empty strip reported in UX.
        Positioned.fill(child: content),
        if (showToolbar) Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: NotesBottomGlassFade(
            height: native ? 90 : embedded ? 78 : 86,
            toolbarBottomInset: native ? 14 : embedded ? 14 : 8,
            // Preserve the feather gradient, but avoid a GPU blur behind
            // the moving text on every Android keystroke (both note modes).
            enableBackdropBlur: !native,
            child: RepaintBoundary(
              child: Align(
                alignment: Alignment.bottomCenter,
                child: Padding(
                  padding: EdgeInsets.only(
                    bottom: native ? 14 : embedded ? 14 : 8,
                  ),
                  child: toolbar,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// Marks a Notes editor as part of the desktop master-detail workspace.
///
/// In this mode the editor must not create another application-like canvas,
/// card, safe area, or mobile navigation label. The surrounding Lists page
/// already owns the workspace and supplies the close action.
class NotesEmbeddedEditorScope extends InheritedWidget {
  const NotesEmbeddedEditorScope({
    super.key,
    required this.onClose,
    required super.child,
  });

  final VoidCallback onClose;

  static NotesEmbeddedEditorScope? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<NotesEmbeddedEditorScope>();
  }

  @override
  bool updateShouldNotify(NotesEmbeddedEditorScope oldWidget) {
    return oldWidget.onClose != onClose;
  }
}

/// Shared production shell for the Figma Notes editor.
///
/// Mobile uses the dedicated full-screen surface. Wide web and desktop can use
/// the same editor inside [NotesEmbeddedEditorScope], where it becomes a plain
/// workspace column with an 880 px content rail and no nested modal chrome.
class NotesEditorScreen extends StatelessWidget {
  const NotesEditorScreen({
    super.key,
    required this.titleController,
    required this.onTitleChanged,
    required this.onDone,
    required this.pinned,
    required this.onTogglePinned,
    required this.onDelete,
    this.onUndo,
    this.bulkSelectionMode = false,
    this.onExitBulkSelection,
    required this.content,
    required this.toolbar,
    this.categoryLabel,
    this.categoryColor,
    this.tags = const <NotesEditorMetadataTag>[],
    this.titleHint,
    this.timestampLabel,
    this.bodyOnly = false,
    this.showInlineToolbar = true,
    this.documentEditing = false,
    this.onFinishWriting,
  });

  final TextEditingController titleController;
  final ValueChanged<String> onTitleChanged;
  final VoidCallback onDone;
  final bool pinned;
  final VoidCallback onTogglePinned;
  final VoidCallback onDelete;
  final VoidCallback? onUndo;
  final bool bulkSelectionMode;
  final VoidCallback? onExitBulkSelection;
  final Widget content;
  final Widget toolbar;
  final String? categoryLabel;
  final Color? categoryColor;
  final List<NotesEditorMetadataTag> tags;
  final String? titleHint, timestampLabel;
  final bool bodyOnly;
  final bool showInlineToolbar;
  final bool documentEditing;
  final VoidCallback? onFinishWriting;

  @override
  Widget build(BuildContext context) {
    if (bodyOnly) {
      // The host edit sheet is already resized by the platform keyboard.
      // Adding viewInsets here would subtract the keyboard height a second
      // time and collapse both the Notes canvas and its toolbar.
      return Material(
        color: AppNeutralTones.transparent,
        child: NotesEditorBody(
          content: content,
          toolbar: toolbar,
          embedded: true,
          showToolbar: showInlineToolbar,
        ),
      );
    }
    final embeddedScope = NotesEmbeddedEditorScope.maybeOf(context);
    final embedded = embeddedScope != null;
    final editor = LayoutBuilder(
      builder: (context, constraints) {
        final desktop = embedded || constraints.maxWidth >= 768;
        final frameWidth = embedded
            ? constraints.maxWidth
            : (constraints.maxWidth -
                      (desktop
                          ? NotesFigmaTokens.editorDesktopOuterInset * 2
                          : 0))
                  .clamp(0.0, NotesFigmaTokens.editorSurfaceMaxWidth)
                  .toDouble();
        final frameHeight = embedded
            ? constraints.maxHeight
            : (constraints.maxHeight -
                      (desktop
                          ? NotesFigmaTokens.editorDesktopOuterInset * 2
                          : 0))
                  .clamp(0.0, 920.0)
                  .toDouble();

        final frame = SizedBox(
          width: frameWidth,
          height: frameHeight,
          child: _NotesEditorSurface(
            desktop: desktop,
            embedded: embedded,
            child: _NotesEditorRail(
              embedded: embedded,
              documentEditing: documentEditing,
              onFinishWriting: onFinishWriting,
              onDone: embeddedScope?.onClose ?? onDone,
              pinned: pinned,
              onTogglePinned: onTogglePinned,
              onDelete: onDelete,
              onUndo: onUndo,
              bulkSelectionMode: bulkSelectionMode,
              onExitBulkSelection: onExitBulkSelection,
              titleController: titleController,
              onTitleChanged: onTitleChanged,
              categoryLabel: categoryLabel,
              categoryColor: categoryColor,
              tags: tags,
              titleHint: titleHint,
              timestampLabel: timestampLabel,
              content: content,
              toolbar: toolbar,
            ),
          ),
        );

        if (embedded) return frame;
        return ColoredBox(
          color: NotesFigmaTokens.canvas(context),
          child: Center(child: frame),
        );
      },
    );

    if (embedded) {
      // The folder paper must be visible around the embedded sheet's corners.
      return Material(color: Colors.transparent, child: editor);
    }
    return Scaffold(
      backgroundColor: NotesFigmaTokens.canvas(context),
      resizeToAvoidBottomInset: true,
      body: editor,
    );
  }
}

class _NotesEditorRail extends StatefulWidget {
  const _NotesEditorRail({
    required this.embedded,
    required this.documentEditing,
    this.onFinishWriting,
    required this.onDone,
    required this.pinned,
    required this.onTogglePinned,
    required this.onDelete,
    this.onUndo,
    required this.bulkSelectionMode,
    required this.onExitBulkSelection,
    required this.titleController,
    required this.onTitleChanged,
    required this.categoryLabel,
    required this.categoryColor,
    required this.tags,
    required this.titleHint,
    this.timestampLabel,
    required this.content,
    required this.toolbar,
  });

  final bool embedded;
  final bool documentEditing;
  final VoidCallback? onFinishWriting;
  final VoidCallback onDone;
  final bool pinned;
  final VoidCallback onTogglePinned;
  final VoidCallback? onDelete;
  final VoidCallback? onUndo;
  final bool bulkSelectionMode;
  final VoidCallback? onExitBulkSelection;
  final TextEditingController titleController;
  final ValueChanged<String> onTitleChanged;
  final String? categoryLabel;
  final Color? categoryColor;
  final List<NotesEditorMetadataTag> tags;
  final String? titleHint, timestampLabel;
  final Widget content;
  final Widget toolbar;

  @override
  State<_NotesEditorRail> createState() => _NotesEditorRailState();
}

class _NotesEditorRailState extends State<_NotesEditorRail> {
  final ValueNotifier<double> _readingProgress = ValueNotifier<double>(0);
  bool _userScrolling = false;
  double _pendingProgress = 0;
  bool _updateScheduled = false;

  bool _onReadingScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    if (n is UserScrollNotification) {
      _userScrolling = n.direction != ScrollDirection.idle;
    }
    // Never let IME caret scrolling resize the header while the user types.
    if (widget.documentEditing || MediaQuery.viewInsetsOf(context).bottom > 0) return false;
    if (n is ScrollUpdateNotification && (_userScrolling || n.dragDetails != null)) {
      _pendingProgress = (n.metrics.pixels / 110).clamp(0.0, 1.0).toDouble();
      if (!_updateScheduled) {
        _updateScheduled = true;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          _updateScheduled = false;
          if (mounted && !widget.documentEditing) _readingProgress.value = _pendingProgress;
        });
      }
    }
    return false;
  }

  @override
  void didUpdateWidget(covariant _NotesEditorRail oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.documentEditing && !oldWidget.documentEditing) {
      _userScrolling = false;
      _pendingProgress = 0;
      _readingProgress.value = 0;
    }
  }

  @override
  void dispose() {
    _readingProgress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    Widget rail = LayoutBuilder(
      builder: (context, constraints) {
        final horizontalPadding = widget.embedded
            ? (constraints.maxWidth >= NotesFigmaTokens.editorSurfaceMaxWidth
                  ? 40.0
                  : 24.0)
            : 0.0;
        final contentWidth = (constraints.maxWidth - horizontalPadding * 2)
            .clamp(0.0, NotesFigmaTokens.editorContentMaxWidth)
            .toDouble();
        // Compact the standalone Notes header only in truly short
        // viewports (e.g. after the keyboard opens). This recovers enough
        // writing space without changing block geometry between keystrokes.
        // Embedded record notes have no title header and do not use this path.
        final collapseTitleForKeyboard = !widget.embedded && constraints.maxHeight < 570;
        return Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            key: const ValueKey('notes-editor-content-rail'),
            width: contentWidth,
            height: constraints.maxHeight,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _NotesNavigationHeader(
                  embedded: widget.embedded,
                  onDone: widget.onDone,
                  pinned: widget.pinned,
                  onTogglePinned: widget.onTogglePinned,
                  onDelete: widget.onDelete,
                  onUndo: widget.onUndo,
                  bulkSelectionMode: widget.bulkSelectionMode,
                  onExitBulkSelection: widget.onExitBulkSelection,
                  titleController: widget.titleController,
                  showCompactTitle: collapseTitleForKeyboard,
                  onFinishWriting: widget.onFinishWriting,
                ),
                ValueListenableBuilder<double>(
                  valueListenable: _readingProgress,
                  builder: (context, progress, child) {
                    final fraction = collapseTitleForKeyboard || widget.documentEditing ? 1.0 : 1.0 - progress;
                    return ClipRect(child: Align(
                      alignment: Alignment.topCenter,
                      heightFactor: fraction,
                      child: IgnorePointer(ignoring: fraction < .05,
                        child: Opacity(opacity: fraction, child: child)),
                    ));
                  },
                  child: _NotesTitleBlock(
                  controller: widget.titleController,
                  onChanged: widget.onTitleChanged,
                  categoryLabel: widget.categoryLabel,
                  categoryColor: widget.categoryColor,
                  tags: widget.tags,
                  hintText: widget.titleHint,
                  timestampLabel: widget.timestampLabel,
                  collapseForKeyboard: collapseTitleForKeyboard,
                ),
                ),
                Expanded(
                  child: NotesEditorBody(
                    content: NotificationListener<ScrollNotification>(
                      onNotification: _onReadingScroll,
                      child: widget.content,
                    ),
                    toolbar: widget.toolbar,
                    embedded: widget.embedded,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );

    if (!widget.embedded) rail = SafeArea(child: rail);
    return rail;
  }
}

class _NotesEditorSurface extends StatelessWidget {
  const _NotesEditorSurface({
    required this.desktop,
    required this.embedded,
    required this.child,
  });

  final bool desktop;
  final bool embedded;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (embedded) {
      return ClipRRect(
        key: const ValueKey('notes-embedded-editor-rounded-surface'),
        borderRadius: BorderRadius.circular(20),
        child: ColoredBox(
          color: NotesFigmaTokens.surfaceCard(context),
          child: child,
        ),
      );
    }
    if (!desktop) {
      return ColoredBox(
        color: NotesFigmaTokens.surfaceCard(context),
        child: child,
      );
    }

    return DecoratedBox(
      decoration: BoxDecoration(
        color: NotesFigmaTokens.surfaceCard(context),
        borderRadius: BorderRadius.circular(
          NotesFigmaTokens.editorSurfaceRadius,
        ),
        border: Border.all(color: NotesFigmaTokens.glassStroke(context)),
        boxShadow: [NotesFigmaTokens.editorShadow],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(
          NotesFigmaTokens.editorSurfaceRadius,
        ),
        child: ColoredBox(
          color: NotesFigmaTokens.surfaceCard(context),
          child: child,
        ),
      ),
    );
  }
}

class _NotesNavigationHeader extends StatelessWidget {
  const _NotesNavigationHeader({
    required this.embedded,
    required this.onDone,
    required this.pinned,
    required this.onTogglePinned,
    required this.onDelete,
    this.onUndo,
    required this.bulkSelectionMode,
    required this.onExitBulkSelection,
    required this.titleController,
    required this.showCompactTitle,
    this.onFinishWriting,
  });

  final bool embedded;
  final VoidCallback onDone;
  final bool pinned;
  final VoidCallback onTogglePinned;
  final VoidCallback? onDelete;
  final VoidCallback? onUndo;
  final bool bulkSelectionMode;
  final VoidCallback? onExitBulkSelection;
  final TextEditingController titleController;
  final bool showCompactTitle;
  final VoidCallback? onFinishWriting;

  @override
  Widget build(BuildContext context) {
    final native = NotesFigmaTokens.nativeNotesLayout(context);
    final scheme = Theme.of(context).colorScheme;
    if (!embedded && !showCompactTitle && !bulkSelectionMode) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: SizedBox(height: 56, child: Row(children: [
          Row(key: const ValueKey('notes-header-action-capsule'), mainAxisSize: MainAxisSize.min, children: [
            _NotesHeaderAction(icon: pinned ? Icons.push_pin_rounded : Icons.push_pin_outlined,
              tooltip: pinned ? 'Unpin' : 'Pin', onPressed: onTogglePinned, compact: true),
            _NotesHeaderMoreMenu(pinned: pinned, onTogglePinned: onTogglePinned,
              onDelete: onDelete, onUndo: onUndo, compact: true),
          ]),
          const Spacer(),
          AppIconButton(
            key: const ValueKey('notes-close'),
            icon: Icons.close_rounded,
            tooltip: currentLocale.value == 'ru' ? 'Закрыть' : 'Close',
            onPressed: onDone,
            size: AppIconButtonSize.l,
            shape: AppIconButtonShape.circular,
            variant: AppIconButtonVariant.frosted,
          ),
        ])),
      );
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(
        native ? 18 : 8,
        embedded ? 22 : native ? 16 : 12,
        native ? 18 : 16,
        native ? 14 : 10,
      ),
      child: Row(
        children: [
          _NotesBackHeaderAction(onPressed: onDone),
          if (showCompactTitle && !bulkSelectionMode) ...[
            const SizedBox(width: 4),
            Expanded(
              child: ValueListenableBuilder<TextEditingValue>(
                valueListenable: titleController,
                builder: (context, value, child) {
                  final title = value.text.trim();
                  if (title.isEmpty) return const SizedBox.shrink();
                  return Text(
                    title,
                    key: const ValueKey('notes-editor-compact-title'),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 16,
                      height: 1.2,
                      fontWeight: FontWeight.w600,
                      letterSpacing: -0.1,
                      color: NotesFigmaTokens.textSecondary(context),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(width: 12),
          ] else
            const Spacer(),
          if (bulkSelectionMode && onExitBulkSelection != null)
            _NotesBulkDoneAction(onPressed: onExitBulkSelection!)
          else
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                DecoratedBox(
                  key: const ValueKey('notes-header-action-capsule'),
                  decoration: BoxDecoration(
                    color: native
                        ? scheme.surfaceContainerHigh.withValues(alpha: 0.96)
                        : scheme.surface.withValues(alpha: 0),
                    borderRadius: BorderRadius.circular(999),
                    border: native
                        ? Border.all(color: scheme.outlineVariant)
                        : null,
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (onUndo != null) ...[
                        _NotesHeaderAction(
                          icon: Icons.undo_rounded,
                          tooltip: 'Undo',
                          onPressed: onUndo!,
                        ),
                        if (!native) const SizedBox(width: 8),
                      ],
                      _NotesHeaderMoreMenu(
                        pinned: pinned,
                        onTogglePinned: onTogglePinned,
                        onDelete: onDelete,
                      ),
                    ],
                  ),
                ),
                if (native || showCompactTitle) ...[
                  const SizedBox(width: 10),
                  AppIconButton(
                    key: const ValueKey('notes-finish-writing'),
                    icon: Icons.check_rounded,
                    tooltip: currentLocale.value == 'ru' ? 'Готово' : 'Done',
                    onPressed: showCompactTitle
                        ? () {
                          FocusManager.instance.primaryFocus?.unfocus();
                          onFinishWriting?.call();
                        }
                        : onDone,
                    size: AppIconButtonSize.l,
                    shape: AppIconButtonShape.circular,
                    variant: AppIconButtonVariant.frosted,
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }
}

class _NotesBackHeaderAction extends StatelessWidget {
  const _NotesBackHeaderAction({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    final native = NotesFigmaTokens.nativeNotesLayout(context);
    final scheme = Theme.of(context).colorScheme;
    return Tooltip(
      message: 'Back',
      child: Material(
        color: native
            ? scheme.surfaceContainerHigh
            : scheme.surface.withValues(alpha: 0),
        shape: CircleBorder(
          side: native
              ? BorderSide(color: scheme.outlineVariant)
              : BorderSide.none,
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          customBorder: const CircleBorder(),
          hoverColor: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.07),
          child: SizedBox.square(
            dimension: native ? 52 : 48,
            child: Icon(
              Icons.arrow_back_rounded,
              size: native ? 28 : 26,
              color: NotesFigmaTokens.iconSecondary(context),
            ),
          ),
        ),
      ),
    );
  }
}

class _NotesBulkDoneAction extends StatelessWidget {
  const _NotesBulkDoneAction({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: NotesFigmaTokens.glassFill(context),
      elevation: 1,
      shadowColor: Colors.black.withValues(alpha: 0.08),
      borderRadius: BorderRadius.circular(20),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onPressed,
        child: const SizedBox(
          height: 40,
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: 14),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.check_rounded, size: 18),
                SizedBox(width: 6),
                Text('Done'),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum _NotesHeaderMenuAction { pin, delete, undo }

class _NotesHeaderMoreMenu extends StatelessWidget {
  const _NotesHeaderMoreMenu({
    required this.pinned,
    required this.onTogglePinned,
    required this.onDelete,
    this.onUndo,
    this.compact = false,
  });

  final bool pinned;
  final VoidCallback onTogglePinned;
  final VoidCallback? onDelete, onUndo;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return PopupMenuButton<_NotesHeaderMenuAction>(
      tooltip: 'More',
      position: PopupMenuPosition.under,
      onSelected: (action) {
        switch (action) {
          case _NotesHeaderMenuAction.pin:
            onTogglePinned();
          case _NotesHeaderMenuAction.delete:
            onDelete?.call();
          case _NotesHeaderMenuAction.undo:
            onUndo?.call();
        }
      },
      itemBuilder: (context) => [
        if (onUndo != null) const PopupMenuItem<_NotesHeaderMenuAction>(
          value: _NotesHeaderMenuAction.undo,
          child: Row(children: [Icon(Icons.undo_rounded), SizedBox(width: 10), Text('Undo')]),
        ),
        PopupMenuItem<_NotesHeaderMenuAction>(
          value: _NotesHeaderMenuAction.pin,
          child: Row(
            children: [
              Icon(pinned ? Icons.push_pin_outlined : Icons.push_pin_rounded),
              const SizedBox(width: 10),
              Text(pinned ? 'Unpin' : 'Pin'),
            ],
          ),
        ),
        if (onDelete != null)
          PopupMenuItem<_NotesHeaderMenuAction>(
            value: _NotesHeaderMenuAction.delete,
            child: Row(
              children: [
                Icon(
                  Icons.delete_outline_rounded,
                  color: Theme.of(context).colorScheme.error,
                ),
                const SizedBox(width: 10),
                Text(
                  'Delete',
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
              ],
            ),
          ),
      ],
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: SizedBox.square(
          dimension: compact ? 32 : NotesFigmaTokens.nativeNotesLayout(context) ? 48 : 40,
          child: Icon(
            Icons.more_horiz_rounded,
            size: NotesFigmaTokens.nativeNotesLayout(context) ? 26 : 19,
            color: NotesFigmaTokens.iconSecondary(context),
          ),
        ),
      ),
    );
  }
}

class _NotesBackAction extends StatelessWidget {
  const _NotesBackAction({required this.onPressed});

  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.arrow_back_rounded,
                size: 20,
                color: NotesFigmaTokens.iconSecondary(context),
              ),
              const SizedBox(width: 6),
              Text(
                'Done',
                style: TextStyle(
                  fontSize: 16,
                  color: NotesFigmaTokens.iconSecondary(context),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NotesHeaderAction extends StatelessWidget {
  const _NotesHeaderAction({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.selected = false,
    this.subtle = false,
    this.compact = false,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onPressed;
  final bool selected;
  final bool subtle, compact;

  @override
  Widget build(BuildContext context) {
    final foreground = selected
        ? NotesFigmaTokens.textPrimary(context)
        : NotesFigmaTokens.iconSecondary(context);
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onPressed,
          customBorder: const CircleBorder(),
          hoverColor: Theme.of(context).colorScheme.onSurface.withValues(alpha: 0.07),
          child: SizedBox.square(
            dimension: compact ? 32 : NotesFigmaTokens.nativeNotesLayout(context) ? 48 : 40,
            child: Icon(
              icon,
              size: compact ? 18 : NotesFigmaTokens.nativeNotesLayout(context) ? 26 : 17,
              color: foreground,
            ),
          ),
        ),
      ),
    );
  }
}

class _NotesTitleBlock extends StatefulWidget {
  const _NotesTitleBlock({
    required this.controller,
    required this.onChanged,
    required this.categoryLabel,
    required this.categoryColor,
    required this.tags,
    required this.collapseForKeyboard,
    this.hintText,
    this.timestampLabel,
  });

  final TextEditingController controller;
  final ValueChanged<String> onChanged;
  final String? categoryLabel;
  final Color? categoryColor;
  final List<NotesEditorMetadataTag> tags;
  final bool collapseForKeyboard;
  final String? hintText, timestampLabel;

  @override
  State<_NotesTitleBlock> createState() => _NotesTitleBlockState();
}

class _NotesTitleBlockState extends State<_NotesTitleBlock> {
  final FocusNode _titleFocusNode = FocusNode(debugLabel: 'notes-title');

  @override
  void initState() {
    super.initState();
    _titleFocusNode.addListener(_onTitleFocusChanged);
  }

  @override
  void dispose() {
    _titleFocusNode
      ..removeListener(_onTitleFocusChanged)
      ..dispose();
    super.dispose();
  }

  void _onTitleFocusChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    // When the body owns the IME and space is limited, keep the title in the
    // navigation header and return this height to the writing canvas.
    // Never hide the title field WHILE editing the title itself.
    if (widget.collapseForKeyboard && !_titleFocusNode.hasFocus) {
      return const SizedBox.shrink(
        key: ValueKey('notes-editor-title-collapsed-for-keyboard'),
      );
    }
    final native = NotesFigmaTokens.nativeNotesLayout(context);
    return Padding(
      padding: EdgeInsets.fromLTRB(
        24,
        10,
        24,
        widget.timestampLabel == null ? 8 : 16,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextField(
            key: const ValueKey('notes-editor-title'),
            controller: widget.controller,
            focusNode: _titleFocusNode,
            textCapitalization: TextCapitalization.sentences,
            textInputAction: TextInputAction.next,
            minLines: 1,
            maxLines: 2,
            scrollPadding: const EdgeInsets.fromLTRB(
              20,
              20,
              20,
              NotesFigmaTokens.toolbarHeight + 48,
            ),
            onChanged: widget.onChanged,
            style: TextStyle(
              fontSize: native
                  ? NotesFigmaTokens.nativeTitleSize
                  : NotesFigmaTokens.titleSize,
              height:
                  (native
                      ? NotesFigmaTokens.nativeTitleLineHeight
                      : NotesFigmaTokens.titleLineHeight) /
                  (native
                      ? NotesFigmaTokens.nativeTitleSize
                      : NotesFigmaTokens.titleSize),
              fontWeight: FontWeight.w700,
              letterSpacing: -0.5,
              color: NotesFigmaTokens.textPrimary(context),
            ),
            decoration: InputDecoration(
              hintText: widget.hintText,
              hintStyle: TextStyle(
                fontSize: native
                  ? NotesFigmaTokens.nativeTitleSize
                  : NotesFigmaTokens.titleSize,
                height: (native
                        ? NotesFigmaTokens.nativeTitleLineHeight
                        : NotesFigmaTokens.titleLineHeight) /
                    (native
                        ? NotesFigmaTokens.nativeTitleSize
                        : NotesFigmaTokens.titleSize),
                fontWeight: FontWeight.w700,
                color: NotesFigmaTokens.textSecondary(
                  context,
                ).withValues(alpha: 0.55),
              ),
              filled: false,
              fillColor: Colors.transparent,
              hoverColor: Colors.transparent,
              focusColor: Colors.transparent,
              border: InputBorder.none,
              enabledBorder: InputBorder.none,
              focusedBorder: InputBorder.none,
              disabledBorder: InputBorder.none,
              isDense: true,
              constraints: const BoxConstraints(),
              contentPadding: EdgeInsets.zero,
            ),
          ),
          const SizedBox(height: 8),
          _NotesMetadataRow(
            categoryLabel: widget.categoryLabel,
            categoryColor: widget.categoryColor,
            tags: widget.tags,
          ),
          if (widget.timestampLabel != null) ...[
            const SizedBox(height: 8),
            Text(widget.timestampLabel!, style: TextStyle(fontSize: 13, height: 19 / 13,
              color: NotesFigmaTokens.textSecondary(context))),
          ],
        ],
      ),
    );
  }
}

class _NotesMetadataRow extends StatelessWidget {
  const _NotesMetadataRow({
    required this.categoryLabel,
    required this.categoryColor,
    required this.tags,
  });

  final String? categoryLabel;
  final Color? categoryColor;
  final List<NotesEditorMetadataTag> tags;

  @override
  Widget build(BuildContext context) {
    final label = categoryLabel?.trim() ?? '';
    return SizedBox(
      height: 21,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: (label.isNotEmpty ? 1 : 0) + tags.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (context, index) {
          if (label.isNotEmpty && index == 0) {
            return _NotesMetadataBadge(
              label: label,
              color: categoryColor ?? Theme.of(context).colorScheme.primary,
            );
          }
          final tagIndex = label.isNotEmpty ? index - 1 : index;
          final tag = tags[tagIndex];
          return _NotesMetadataBadge(
            label: tag.label,
            color: tag.color ?? Theme.of(context).colorScheme.primary,
          );
        },
      ),
    );
  }
}

class _NotesMetadataBadge extends StatelessWidget {
  const _NotesMetadataBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.15),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: NotesFigmaTokens.badgeSize,
            height:
                NotesFigmaTokens.badgeLineHeight / NotesFigmaTokens.badgeSize,
            fontWeight: FontWeight.w600,
            color: color,
          ),
        ),
      ),
    );
  }
}
