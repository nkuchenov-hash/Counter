part of 'lists_view.dart';

/// Resolves the durable local note without waiting for a server list.
extension _InlineNoteNavigation on _ListsPageState {
  bool get _isListsActive => widget.activeTab?.value == 3 || widget.activeTab == null;

  void _onListsTabActivityChanged() {
    _visibilityGeneration++;
    if (!mounted || !_isListsActive) return;
    final generation = _visibilityGeneration;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_isListsActive || generation != _visibilityGeneration) return;
      _applyBacklogFromBrainSnapshot();
      unawaited(_reloadFromNetwork());
      unawaited(_loadListTagsForFilter());
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  Future<void> _reloadFromNetwork() async {
    final generation = _visibilityGeneration;
    final db = DatabaseService.instance;
    final allBacklog = await db.fetchBacklogPlans(categoryId: null);
    if (!mounted || !_isListsActive || generation != _visibilityGeneration) return;
    _applyFetchedBacklog(allBacklog);
  }

  Future<void> _openCreatedInlineNote(
    DatabaseService db,
    String? owner,
    String? rowId,
    String input,
  ) async {
    if (!mounted || db.currentProfileId != owner) return;
    if (rowId == null) {
      AppSnack.failed();
      return;
    }

    final task = db.getCachedPlanningTaskForEdit(rowId);
    if (task == null) {
      AppSnack.failed();
      return;
    }

    if (_inlineController.text == input) {
      _inlineController.clear();
    }
    await showNoteEditorPage(
      context: context,
      task: task,
      onClosed: _applyBacklogFromBrainSnapshot,
    );
  }
}
