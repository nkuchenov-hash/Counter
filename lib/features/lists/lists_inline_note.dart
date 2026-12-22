part of 'lists_view.dart';

/// Resolves the durable local note without waiting for a server list.
extension _InlineNoteNavigation on _ListsPageState {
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
