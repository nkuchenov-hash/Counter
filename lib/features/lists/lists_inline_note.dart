part of 'lists_view.dart';

/// Resolves the new note for editing without fetching Android's locally staged row.
extension _InlineNoteNavigation on _ListsPageState {
  Future<void> _openCreatedInlineNote(
    DatabaseService db,
    String? owner,
    String? rowId,
    int cat,
    String input,
    bool openAfterLocalStaging,
  ) async {
    if (!mounted ||
        (openAfterLocalStaging && db.currentProfileId != owner)) return;
    if (rowId == null) {
      AppSnack.failed();
      return;
    }

    var task = db.getCachedPlanningTaskForEdit(rowId);
    if (task == null && !openAfterLocalStaging) {
      await db.fetchBacklogPlans(categoryId: cat, includeCompleted: true);
      if (!mounted) return;
      task = db.getCachedPlanningTaskForEdit(rowId);
    }
    if (task == null) {
      AppSnack.failed();
      return;
    }

    if (openAfterLocalStaging && _inlineController.text == input) {
      _inlineController.clear();
    }
    await showNoteEditorPage(
      context: context,
      task: task,
      onClosed: _applyBacklogFromBrainSnapshot,
    );
  }
}
