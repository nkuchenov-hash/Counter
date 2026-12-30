part of 'notes_editor_screen.dart';

/// Shared Notes header: ordinary owner actions and scoped guest status/actions.
class _NotesNavigationHeader extends StatelessWidget {
  const _NotesNavigationHeader({
    required this.embedded,
    this.guestStatus,
    this.readOnly = false,
    required this.onDone,
    required this.pinned,
    required this.onTogglePinned,
    required this.onDelete,
    this.onUndo,
    this.onShare,
    required this.bulkSelectionMode,
    required this.onExitBulkSelection,
    required this.titleController,
    required this.showCompactTitle,
  });

  final bool embedded;
  final String? guestStatus;
  final bool readOnly;
  final VoidCallback onDone;
  final bool pinned;
  final VoidCallback onTogglePinned;
  final VoidCallback? onDelete;
  final VoidCallback? onUndo, onShare;
  final bool bulkSelectionMode;
  final VoidCallback? onExitBulkSelection;
  final TextEditingController titleController;
  final bool showCompactTitle;

  @override
  Widget build(BuildContext context) {
    final native = NotesFigmaTokens.nativeNotesLayout(context);
    final scheme = Theme.of(context).colorScheme;
    if (guestStatus != null) {
      final ru = currentLocale.value.startsWith('ru');
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 8),
        child: Row(
          children: [
            if (bulkSelectionMode && onExitBulkSelection != null)
              _NotesBulkDoneAction(onPressed: onExitBulkSelection!)
            else
              Expanded(
                child: Text(
                  guestStatus!,
                  key: const ValueKey('shared-note-editor-status'),
                  style: Theme.of(context).textTheme.bodySmall,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            if (bulkSelectionMode) const Spacer(),
            if (!readOnly && onUndo != null)
              AppIconButton(
                icon: AppUiIcons.arrowUndoDirectional,
                tooltip: ru ? 'Отменить' : 'Undo',
                onPressed: onUndo,
                size: AppIconButtonSize.s,
              ),
            if (!readOnly)
              AppIconButton(
                icon: AppUiIcons.checkmark,
                tooltip: ru ? 'Сохранить' : 'Save',
                onPressed: onDone,
                size: AppIconButtonSize.s,
              ),
          ],
        ),
      );
    }
    if (!embedded && !showCompactTitle && !bulkSelectionMode) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24),
        child: SizedBox(
          height: 46,
          child: Row(
            children: [
              Row(
                key: const ValueKey('notes-header-action-capsule'),
                mainAxisSize: MainAxisSize.min,
                children: [
                  _NotesHeaderAction(
                    icon: pinned
                        ? AppUiIcons.pinFilled
                        : AppUiIcons.pin,
                    tooltip: pinned ? 'Unpin' : 'Pin',
                    onPressed: onTogglePinned,
                    compact: true,
                  ),
                  _NotesHeaderMoreMenu(
                    pinned: pinned,
                    onTogglePinned: onTogglePinned,
                    onDelete: onDelete,
                    onUndo: onUndo,
                    onShare: onShare,
                    compact: true,
                  ),
                ],
              ),
              const Spacer(),
              AppIconButton(
                icon: AppUiIcons.dismiss,
                tooltip: 'Done',
                onPressed: onDone,
                size: AppIconButtonSize.s,
                shape: AppIconButtonShape.circular,
                variant: AppIconButtonVariant.filled,
              ),
            ],
          ),
        ),
      );
    }
    return Padding(
      padding: EdgeInsets.fromLTRB(
        native ? 18 : 8,
        embedded
            ? 22
            : native
            ? 16
            : 12,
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
                          icon: AppUiIcons.arrowUndoDirectional,
                          tooltip: 'Undo',
                          onPressed: onUndo!,
                        ),
                        if (!native) const SizedBox(width: 8),
                      ],
                      _NotesHeaderMoreMenu(
                        pinned: pinned,
                        onTogglePinned: onTogglePinned,
                        onDelete: onDelete,
                        onShare: onShare,
                      ),
                    ],
                  ),
                ),
                if (native) ...[
                  const SizedBox(width: 10),
                  Material(
                    color: scheme.surfaceContainerHigh,
                    shape: CircleBorder(
                      side: BorderSide(color: scheme.outlineVariant),
                    ),
                    child: _NotesHeaderAction(
                      icon: AppUiIcons.checkmark,
                      tooltip: 'Done',
                      onPressed: onDone,
                    ),
                  ),
                ],
              ],
            ),
        ],
      ),
    );
  }
}
