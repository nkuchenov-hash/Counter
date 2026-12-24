part of 'note_editor_page.dart';

/// Capability-only guest persistence and lifecycle. The editor canvas and
/// document controller are shared with the owner editor.
extension _SharedGuestEditor on _NoteEditorPageState {
  bool get _guest => widget.guestSession != null;
  bool get _guestReadOnly => _guest && !widget.guestSession!.canEdit;
  String _guestText(String ru, String en) =>
      currentLocale.value.startsWith('ru') ? ru : en;

  void _setGuestStatus(String text) {
    if (mounted && _guestStatus != text) setState(() => _guestStatus = text);
  }

  void _acceptGuestSnapshot(SharedNoteGuestSnapshot snapshot) {
    _guestBase = snapshot;
    _sourceDocument = snapshot.document;
    _task = _task.copyWith(
      title: snapshot.title,
      notesDeltaJson: snapshot.document.encode(),
    );
    final changed = _editor.document.encode() != snapshot.document.encode();
    if (changed) {
      _editor.acceptRemoteSharedDocument(snapshot.document);
      _syncEditorsWithDocument();
    }
    if (_titleController.text != snapshot.title)
      _titleController.text = snapshot.title;
  }

  Future<void> _refreshGuest() async {
    if (_guestReading ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.hidden ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.paused)
      return;
    _guestReading = true;
    try {
      final snapshot = await widget.guestSession!.read();
      if (!mounted || _dirty || _saveInFlight != null) return;
      if (_guestBase?.title != snapshot.title ||
          _guestBase?.document.encode() != snapshot.document.encode()) {
        setState(() => _acceptGuestSnapshot(snapshot));
      }
    } on SharedNoteGuestException catch (error) {
      if (error.status == 404 && mounted) {
        _guestRevoked = true;
        widget.onGuestUnavailable?.call();
      }
    } catch (_) {
      // A transient read cannot erase or replace the active note.
    } finally {
      _guestReading = false;
    }
  }

  Future<bool> _saveGuestCurrentDraft(
    int revision,
    Future<bool>? previous,
    String title,
    NoteDocument document,
  ) {
    if (_guestReadOnly || _guestRevoked) return Future<bool>.value(false);
    _dispatchedRevision = revision;
    late final Future<bool> flight;
    flight =
        (() async {
          if (previous != null && !await previous) return false;
          if (_guestRevoked) return false;
          final base = _guestBase!;
          try {
            final receipt = await widget.guestSession!.save(
              base,
              title,
              document,
            );
            // Keep the exact local base while a newer local edit is pending;
            // only publish the merged snapshot when there are no successors.
            if (_draftRevision == revision) {
              _dirty = false;
              if (mounted)
                setState(() => _acceptGuestSnapshot(receipt.current));
              _setGuestStatus(_guestText('Сохранено', 'Saved'));
            } else {
              _guestBase = receipt.submitted;
              _sourceDocument = receipt.submitted.document;
            }
            return true;
          } on SharedNoteGuestException catch (error) {
            if (error.status == 404 && mounted) {
              _guestRevoked = true;
              widget.onGuestUnavailable?.call();
            }
            _setGuestStatus(
              error.status == 409
                  ? _guestText(
                      'Конфликт. Черновик не сохранён',
                      'Conflict. Draft not saved',
                    )
                  : _guestText('Не сохранено. Повторить', 'Not saved. Retry'),
            );
            return false;
          } catch (_) {
            _setGuestStatus(
              _guestText(
                'Нет связи. Черновик не сохранён',
                'Offline. Draft not saved',
              ),
            );
            return false;
          }
        })().whenComplete(() {
          if (identical(_saveInFlight, flight)) _saveInFlight = null;
        });
    _saveInFlight = flight;
    return flight;
  }
}
