part of 'note_editor_page.dart';

/// One production editor canvas and its shared shell; owner and guest use
/// the same block presentation, toolbar, and scroll ownership.
extension _NoteEditorScreenComposition on _NoteEditorPageState {
  Widget _buildReorderableBlockList() {
    // Android text input must not compete with reorder recognizers.
    if (_guestReadOnly ||
        (Theme.of(context).platform == TargetPlatform.android &&
            !_blockSelectionMode)) {
      return ListView.builder(
        key: const ValueKey('notes-editor-content'),
        controller: _blockScrollController,
        padding: EdgeInsets.only(
          top: widget.inlineBodyOnly
              ? (widget.inlineKeyboardActive ? 16 : 18)
              : 0,
          bottom: widget.inlineBodyOnly ? 110 : 100,
        ),
        itemCount: _editor.visibleBlocks.length,
        itemBuilder: _buildBlock,
      );
    }
    return ReorderableListView.builder(
      key: const ValueKey('notes-editor-content'),
      scrollController: _blockScrollController,
      padding: EdgeInsets.only(
        top: widget.inlineBodyOnly
            ? (widget.inlineKeyboardActive ? 16 : 18)
            : 0,
        bottom: widget.inlineBodyOnly ? 110 : 100,
      ),
      buildDefaultDragHandles: false,
      proxyDecorator: (child, _, __) => child,
      itemCount: _editor.visibleBlocks.length,
      onReorder: (oldIndex, newIndex) {
        final visible = _editor.visibleBlocks;
        final draggedId = oldIndex >= 0 && oldIndex < visible.length
            ? visible[oldIndex].id
            : null;
        final mutation =
            draggedId != null && _selectedBlockIds.contains(draggedId)
            ? _editor.reorderVisibleGroup(_selectedBlockIds, oldIndex, newIndex)
            : _editor.reorderVisible(oldIndex, newIndex);
        _applyMutation(mutation);
      },
      itemBuilder: _buildBlock,
    );
  }

  Widget _buildEditorScreen(BuildContext context) {
    final loc = currentLocale.value;
    final activeType = _editor.activeBlock?.type;
    final category = _guest
        ? null
        : DatabaseService.instance.getCategoryRuleById(_task.categoryId);

    final screen = NotesEditorScreen(
      bodyOnly: widget.inlineBodyOnly,
      guestStatus: _guestStatus,
      readOnly: _guestReadOnly,
      showInlineToolbar:
          widget.inlineKeyboardActive ||
          _blockSelectionMode ||
          _focusNodes.values.any((node) => node.hasFocus),
      titleController: _titleController,
      titleHint: t(loc, 'notes_v3_editor_title_hint'),
      timestampLabel: (_task.updatedAt ?? _task.createdAt) == null
          ? null
          : DateFormat(
              'd MMMM, HH:mm',
              loc,
            ).format((_task.updatedAt ?? _task.createdAt)!.toLocal()),
      onTitleChanged: _scheduleSave,
      onDone: _close,
      pinned: !_guest && DatabaseService.instance.isNotePinned(_task),
      onTogglePinned: _togglePinned,
      onDelete: _deleteCurrentNote,
      onUndo: _undoLastEdit,
      onShare:
          _guest ||
              widget.parityPreview ||
              widget.inlineBodyOnly ||
              widget.onDocumentChanged != null
          ? null
          : () => _shareCurrentNote(this),
      bulkSelectionMode: _blockSelectionMode,
      onExitBulkSelection: _exitBlockSelectionMode,
      categoryLabel: category?.name,
      categoryColor: category?.colorOrDefault,
      tags: [
        for (final tag in _task.tags) NotesEditorMetadataTag(label: tag.name),
      ],
      toolbar: NotesEditorToolbarHost(
        activeBlock: _editor.activeBlock,
        selectionFormats: _selectionFormats(),
        onHeading: _showHeadingMenu,
        onBody: () => _convertActive(NotesBlockConversion.body),
        onFormatting: _showFormattingMenu,
        onQuote: () => _convertActive(NotesBlockConversion.quote),
        onList: () => _convertActive(
          activeType == NoteBlockType.bulletedList
              ? NotesBlockConversion.numberedList
              : NotesBlockConversion.bulletedList,
        ),
        onBulletedList: () => _convertActive(NotesBlockConversion.bulletedList),
        onNumberedList: () => _convertActive(NotesBlockConversion.numberedList),
        onChecklist: () => _convertActive(NotesBlockConversion.checklist),
        onTable: _guest ? null : () => _showTablePicker(),
        onDrawing: widget.parityPreview || _guest
            ? null
            : () {
                final block = _editor.activeBlock;
                _openDrawing(
                  editBlockId: block?.type == NoteBlockType.drawing
                      ? block!.id
                      : null,
                );
              },
        onAudio: widget.parityPreview || _guest ? null : _recordAudio,
        onImage: widget.parityPreview || _guest
            ? null
            : () {
                final block = _editor.activeBlock;
                _pickImage(
                  replaceBlockId: block?.type == NoteBlockType.image
                      ? block!.id
                      : null,
                );
              },
        onMore: _showActiveBlockOptions,
      ),
      content: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: _handleEditorPointerDown,
        onPointerUp: _scheduleSecondarySelectionGuardRelease,
        onPointerCancel: _scheduleSecondarySelectionGuardRelease,
        // All Android Notes use native selection during editing.
        child: _guestReadOnly
            ? SelectionArea(child: _buildReorderableBlockList())
            : _blockSelectionMode ||
                  Theme.of(context).platform == TargetPlatform.android
            ? _buildReorderableBlockList()
            : Focus(
                canRequestFocus: false,
                onKeyEvent: _onSelectionAreaKeyEvent,
                child: Actions(
                  actions: <Type, Action<Intent>>{
                    CopySelectionTextIntent: _NotesStructuredCopyAction(
                      onCopy: _copyCurrentStructuredSelection,
                    ),
                  },
                  child: SelectionArea(
                    contextMenuBuilder: _buildSelectionContextMenu,
                    onSelectionChanged: _captureStructuredSelection,
                    child: _buildReorderableBlockList(),
                  ),
                ),
              ),
      ),
    );
    final embeddedScope = NotesEmbeddedEditorScope.maybeOf(context);
    if (embeddedScope != null) {
      return NotesEmbeddedEditorScope(onClose: _close, child: screen);
    }
    if (widget.inlineBodyOnly || widget.parityPreview) return screen;
    return PopScope<void>(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_close());
      },
      child: screen,
    );
  }
}
