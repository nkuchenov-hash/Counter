import 'package:intl/intl.dart';
// Full-screen structured Notes editor.
//
// The production surface uses the versioned Life OS note document, stable block
// ids, canonical Notes components, and local-first debounced persistence.

import 'dart:async';
import 'dart:convert';
import 'package:counter/core/app_snackbar.dart';
import 'package:counter/data/database_service.dart';
import 'package:counter/data/models.dart';
import 'package:counter/data/plans/shared_note_guest_session.dart';
import 'package:counter/features/notes/drawing_canvas_page.dart';
import 'package:counter/features/notes/notes_audio_controller.dart';
import 'package:counter/features/notes/notes_editor_document_controller.dart';
import 'package:counter/features/notes/widgets/notes_editor_screen.dart';
import 'package:counter/features/notes/widgets/notes_share_dialog.dart';
import 'package:counter/features/notes/notes_image_tools.dart';
import 'package:counter/features/notes/shared_note_guest_unload.dart';
import 'package:counter/features/notes/widgets/note_editor_block_widgets.dart';
import 'package:counter/features/notes/widgets/notes_canonical_components.dart';
import 'package:counter/features/notes/widgets/notes_editor_tools.dart';
import 'package:counter/features/shared/edit_sheet/sheet_autosave_gate.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

part 'note_editor_format_actions.dart';

/// In-process structural companion to the platform plain-text clipboard.
///
/// SelectionArea itself only publishes plain text. We keep the matching Notes
/// blocks in memory and only reuse them when the platform clipboard still
/// contains exactly the text produced by that selection. External clipboard
/// content therefore remains safe and falls back to normal/plain parsing.
class _NotesStructuredClipboard {
  static String? plainText;
  static List<NoteBlock> blocks = const <NoteBlock>[];
}

class _NotesStructuredCopyAction extends Action<CopySelectionTextIntent> {
  _NotesStructuredCopyAction({required this.onCopy});

  final bool Function() onCopy;

  @override
  Object? invoke(CopySelectionTextIntent intent) {
    if (onCopy()) return null;
    return callingAction?.invoke(intent);
  }
}

Future<void> showNoteEditorPage({
  required BuildContext context,
  required PlanningTask task,
  VoidCallback? onClosed,
}) {
  return Navigator.of(context).push<void>(
    MaterialPageRoute<void>(
      fullscreenDialog: true,
      builder: (_) => NoteEditorPage(task: task, onClosed: onClosed),
    ),
  );
}

/// A desktop library must await the current editor's local staging before
/// replacing it with another note. No PocketBase latency is involved.
class NoteEditorSaveGuard {
  Future<bool> Function()? _flush;
  Future<bool> flush() => _flush?.call() ?? Future<bool>.value(true);
}

class NoteEditorPage extends StatefulWidget {
  const NoteEditorPage({
    super.key,
    required this.task,
    this.onClosed,
    this.parityPreview = false,
    this.inlineBodyOnly = false,
    this.inlineKeyboardActive = false,
    this.initialDocument,
    this.onDocumentChanged,
    this.saveGuard,
    this.guestSession,
    this.guestSnapshot,
    this.onGuestUnavailable,
  }) : assert((guestSession == null) == (guestSnapshot == null));

  final PlanningTask task;
  final VoidCallback? onClosed;
  final bool parityPreview;

  /// Reuse the exact production Notes block canvas + toolbar inside another
  /// editor without duplicating the Notes title/navigation chrome.
  final bool inlineBodyOnly;

  /// True only while an embedded Notes field owns focus and the keyboard is open.
  /// Host editors use this to avoid collapsing their chrome for unrelated fields.
  final bool inlineKeyboardActive;

  /// Explicit document used by non-plan hosts such as Timeline records.
  final NoteDocument? initialDocument;

  /// Delegates persistence to the host. When null, normal plan-backed Notes
  /// persistence remains unchanged.
  final ValueChanged<NoteDocument>? onDocumentChanged;
  final NoteEditorSaveGuard? saveGuard;
  /// Capability-scoped guest mode uses the exact same canvas and tools;
  /// never initialize the private account or call account-only actions.
  final SharedNoteGuestSession? guestSession;
  final SharedNoteGuestSnapshot? guestSnapshot;
  final VoidCallback? onGuestUnavailable;

  @override
  State<NoteEditorPage> createState() => _NoteEditorPageState();
}

class _NoteEditorPageState extends State<NoteEditorPage> with WidgetsBindingObserver {
  late PlanningTask _task;
  late NoteDocument _sourceDocument;
  late final NotesEditorDocumentController _editor;
  late final TextEditingController _titleController;
  late final EditSheetAutosaveGate _gate;

  final Map<String, NotesTextEditingController> _textControllers = {};
  final Map<String, TextEditingController> _captionControllers = {};
  final Map<String, FocusNode> _focusNodes = {};
  final Map<String, TextSelection> _lastSelections = {};
  NoteDocument? _ordinalDocument;
  List<int> _ordinalCache = const <int>[];
  final Set<String> _pendingImeBlockSplits = <String>{};
  final Map<String, Timer> _imeSplitTimers = <String, Timer>{};
  late final NotesAudioPlaybackController _audioPlayback;
  final Set<String> _transcribingAudioIds = <String>{};
  String? _editingBlockId;
  bool _blockSelectionMode = false;
  final Set<String> _selectedBlockIds = <String>{};
  final ScrollController _blockScrollController = ScrollController();
  final Map<String, GlobalKey> _blockItemKeys = <String, GlobalKey>{};
  Timer? _secondarySelectionGuardTimer;
  bool _secondarySelectionGuardActive = false;
  bool _dirty = false;
  int _draftRevision = 0;
  int? _dispatchedRevision;
  Future<bool>? _saveInFlight;
  bool _closing = false;
  late final String? _draftOwner;
  late final Future<bool> Function() _flushDraft;
  int? _notesEditorSessionGeneration;
  StreamSubscription<void>? _sharedNoteUpdates;
  SharedNoteGuestSnapshot? _guestBase;
  Timer? _guestPoll;
  VoidCallback? _guestUnloadCleanup;
  bool _guestReading = false;
  bool _guestRevoked = false;
  String? _guestStatus;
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
    _task = _task.copyWith(title: snapshot.title, notesDeltaJson: snapshot.document.encode());
    final changed = _editor.document.encode() != snapshot.document.encode();
    if (changed) {
      _editor.acceptRemoteSharedDocument(snapshot.document);
      _syncEditorsWithDocument();
    }
    if (_titleController.text != snapshot.title) _titleController.text = snapshot.title;
  }

  Future<void> _refreshGuest() async {
    if (_guestReading || WidgetsBinding.instance.lifecycleState == AppLifecycleState.hidden ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.paused) return;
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
    } finally { _guestReading = false; }
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _task = widget.task;
    _draftOwner = _guest ? null : DatabaseService.instance.currentProfileId;
    _guestBase = widget.guestSnapshot;
    _flushDraft = _flushBeforeLeave;
    widget.saveGuard?._flush = _flushDraft;
    _sourceDocument = widget.guestSnapshot?.document ??
        widget.initialDocument ?? DatabaseService.instance.parseNoteDocument(_task);
    _editor = NotesEditorDocumentController(_sourceDocument);
    _titleController = TextEditingController(text: _task.title);
    _gate = EditSheetAutosaveGate(debounce: _guest
        ? const Duration(milliseconds: 350) : const Duration(seconds: 15));
    _audioPlayback = NotesAudioPlaybackController()
      ..addListener(_onAudioPlaybackChanged);
    if (!_guest && !widget.parityPreview) {
      _notesEditorSessionGeneration = DatabaseService.instance.beginNotesEditorSession();
    }
    _syncEditorsWithDocument();
    if (!_guest && !widget.parityPreview && !widget.inlineBodyOnly && widget.onDocumentChanged == null) {
      _sharedNoteUpdates = DatabaseService.instance.planningRefreshEvents.listen((_) => _refreshSharedNote(this));
    }
    if (_guest) {
      _guestStatus = _guestReadOnly ? _guestText('Только просмотр', 'Read only')
          : _guestText('Общая заметка', 'Shared note');
      if (!_guestReadOnly) _guestUnloadCleanup = installSharedNoteUnloadGuard(() => _dirty || _saveInFlight != null);
      _guestPoll = Timer.periodic(const Duration(seconds: 3), (_) => unawaited(_refreshGuest()));
    }
    // Existing documents open in the v45 reading state, without stealing
    // keyboard focus. A genuinely empty standalone draft can start writing.
    if (!_guestReadOnly && !widget.inlineBodyOnly && _sourceDocument.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        NoteBlock? firstEditable;
        for (final block in _editor.visibleBlocks) {
          if (NotesEditorDocumentController.isEditableText(block.type)) {
            firstEditable = block;
            break;
          }
        }
        if (firstEditable == null) return;
        _requestFocus(
          firstEditable.id,
          TextSelection.collapsed(
            offset: firstEditable.effectiveText.length,
          ),
        );
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_guest && state == AppLifecycleState.resumed) unawaited(_refreshGuest());
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden || state == AppLifecycleState.detached) {
      if (_dirty && !widget.parityPreview) _gate.flush(_syncToBrain);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_sharedNoteUpdates?.cancel());
    _guestPoll?.cancel();
    _guestUnloadCleanup?.call();
    _secondarySelectionGuardTimer?.cancel();
    for (final timer in _imeSplitTimers.values) {
      timer.cancel();
    }
    _imeSplitTimers.clear();
    if (_dirty && !widget.parityPreview && !_guestRevoked) {
      _gate.flush(_syncToBrain, force: true);
    }
    if (identical(widget.saveGuard?._flush, _flushDraft)) {
      widget.saveGuard?._flush = null;
    }
    _gate.dispose();
    _blockScrollController.dispose();
    _audioPlayback
      ..removeListener(_onAudioPlaybackChanged)
      ..dispose();
    _titleController.dispose();
    for (final controller in _textControllers.values) {
      controller.dispose();
    }
    for (final controller in _captionControllers.values) {
      controller.dispose();
    }
    for (final node in _focusNodes.values) {
      node.dispose();
    }
    final generation = _notesEditorSessionGeneration;
    if (generation != null) {
      DatabaseService.instance.endNotesEditorSession(generation);
      _notesEditorSessionGeneration = null;
    }
    widget.onClosed?.call();
    super.dispose();
  }

  void _applySharedRemote(VoidCallback apply) => setState(apply);

  void _onAudioPlaybackChanged() {
    if (mounted) setState(() {});
  }

  void _scheduleSave([String? _]) {
    if (_guestReadOnly) return;
    if (_guest) _setGuestStatus(_guestText('Сохранение…', 'Saving…'));
    _dirty = true;
    _draftRevision++;
    if (widget.onDocumentChanged != null) {
      _syncToBrain(); // Record host only caches this draft.
    } else {
      _gate.schedule(_syncToBrain);
    }
  }

  void _syncToBrain() {
    unawaited(_saveCurrentDraft());
  }

  Future<bool> _saveCurrentDraft() {
    if (!_dirty || widget.parityPreview) return Future<bool>.value(true);
    final revision = _draftRevision;
    final previous = _saveInFlight;
    if (previous != null && _dispatchedRevision == revision) return previous;
    // Capture before any await, including a forced lifecycle dispose.
    final title = _titleController.text.trim();
    final document = _editor.document;
    if (_guest) {
      if (_guestReadOnly || _guestRevoked) return Future<bool>.value(false);
      _dispatchedRevision = revision;
      late final Future<bool> flight;
      flight = (() async {
        if (previous != null && !await previous) return false;
        if (_guestRevoked) return false;
        final base = _guestBase!;
        try {
          final receipt = await widget.guestSession!.save(base, title, document);
          // Keep the exact local base while a newer local edit is pending;
          // only publish the merged snapshot when there are no successors.
          if (_draftRevision == revision) {
            _dirty = false;
            if (mounted) setState(() => _acceptGuestSnapshot(receipt.current));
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
          _setGuestStatus(error.status == 409
              ? _guestText('Конфликт. Черновик не сохранён', 'Conflict. Draft not saved')
              : _guestText('Не сохранено. Повторить', 'Not saved. Retry'));
          return false;
        } catch (_) {
          _setGuestStatus(_guestText('Нет связи. Черновик не сохранён', 'Offline. Draft not saved'));
          return false;
        }
      })().whenComplete(() {
        if (identical(_saveInFlight, flight)) _saveInFlight = null;
      });
      _saveInFlight = flight;
      return flight;
    }
    final delegated = widget.onDocumentChanged;
    if (delegated != null) {
      delegated(document);
      _sourceDocument = document;
      _dirty = false;
      return Future<bool>.value(true);
    }
    final task = _task;
    final brain = DatabaseService.instance;
    _dispatchedRevision = revision;
    late final Future<bool> flight;
    flight = (() async {
      if (previous != null) await previous;
      if (_draftOwner == null || brain.currentProfileId != _draftOwner) return false;
      final accepted = await brain.applyNoteEdit(
        planRowIdForBackend: task.planRowIdForBackend,
        doc: document,
        baseDocument: _sourceDocument,
        baseTitle: _task.title,
        title: title,
      );
      if (accepted) {
        _sourceDocument = document;
        _task = task.copyWith(
          title: title,
          notesDeltaJson: document.encode(),
          updatedAt: DateTime.now(),
        );
        if (_draftRevision == revision) _dirty = false;
      } else if (!accepted && mounted && _draftRevision == revision) {
        AppSnack.failed();
      }
      return accepted;
    })().catchError((Object error, StackTrace stack) {
      if (mounted && _draftRevision == revision) AppSnack.failed();
      return false;
    }).whenComplete(() {
      if (identical(_saveInFlight, flight)) { _saveInFlight = null; _refreshSharedNote(this); }
    });
    _saveInFlight = flight;
    return flight;
  }

  Future<bool> _flushBeforeLeave() async {
    _gate.flush(() {}, force: true);
    while (_dirty && !widget.parityPreview) {
      if (!await _saveCurrentDraft()) return false;
    }
    return true;
  }

  Future<void> _close() async {
    if (_closing) return;
    _closing = true;
    try {
      if (!await _flushBeforeLeave() || !mounted) return;
      if (_guest) { FocusManager.instance.primaryFocus?.unfocus(); return; }
      final embeddedScope = NotesEmbeddedEditorScope.maybeOf(context);
      if (embeddedScope != null) {
        embeddedScope.onClose();
      } else {
        Navigator.of(context).pop();
      }
    } finally {
      _closing = false;
    }
  }

  NotesTextEditingController _textControllerFor(NoteBlock block) {
    return _textControllers.putIfAbsent(block.id, () {
      final controller = NotesTextEditingController(
        text: block.effectiveText,
        runs: block.effectiveRuns,
      );
      _lastSelections[block.id] = controller.selection;
      controller.addListener(() {
        final previous = _lastSelections[block.id];
        final next = controller.selection;
        if (previous == next) return;
        // Preserve the valid caret across temporary IME focus loss.
        if (!next.isValid) return;
        _lastSelections[block.id] = next;
        _editor.updateSelection(block.id, next);
        if (!mounted || _editor.activeBlockId != block.id) return;
        final androidIme = Theme.of(context).platform == TargetPlatform.android;
        if (!androidIme && previous?.isCollapsed != next.isCollapsed) {
          setState(() {});
        }
      });
      return controller;
    });
  }
  TextEditingController _captionControllerFor(NoteBlock block) {
    return _captionControllers.putIfAbsent(
      block.id,
      () => TextEditingController(text: block.caption ?? ''),
    );
  }
  FocusNode? _focusNodeFor(NoteBlock block) {
    if (block.type == NoteBlockType.quote) return null;
    return _focusNodes.putIfAbsent(block.id, () {
      final node = FocusNode(debugLabel: 'notes-block-${block.id}');
      node.canRequestFocus = !_secondarySelectionGuardActive;
      node.addListener(() {
        if (!mounted) return;
        if (!node.hasFocus) {
          if (widget.inlineBodyOnly) setState(() {});
          return;
        }
        if (_blockSelectionMode) {
          node.unfocus();
          return;
        }
        final selection = _textControllers[block.id]?.selection;
        final activeChanged = _editor.selectBlock(block.id, selection);
        if (_editingBlockId != block.id || activeChanged) {
          setState(() => _editingBlockId = block.id);
        }
        if (Theme.of(context).platform != TargetPlatform.android) {
          _ensureBlockVisible(block.id);
        }
      });
      return node;
    });
  }
  void _syncEditorsWithDocument() {
    final visibleIds = <String>{};
    final textIds = <String>{};
    final captionIds = <String>{};
    final focusIds = <String>{};
    for (final block in _editor.visibleBlocks) {
      visibleIds.add(block.id);
      if (NotesEditorDocumentController.isEditableText(block.type)) {
        textIds.add(block.id);
        final controller = _textControllerFor(block);
        if ((controller.text != block.effectiveText ||
            !_sameRuns(controller.runs, block.effectiveRuns)) &&
            !((_focusNodes[block.id]?.hasFocus == true ||
                _editingBlockId == block.id) &&
                controller.value.composing.isValid &&
                !controller.value.composing.isCollapsed)) {
          // Do not overwrite Gboard's live composing value during a rebuild.
          controller.syncDocument(
            text: block.effectiveText,
            runs: block.effectiveRuns,
            selection: controller.selection,
          );
        }
        if (block.type != NoteBlockType.quote) {
          focusIds.add(block.id);
          _focusNodeFor(block);
        }
      }
      if (block.type == NoteBlockType.image ||
          block.type == NoteBlockType.drawing) {
        captionIds.add(block.id);
        final controller = _captionControllerFor(block);
        final caption = block.caption ?? '';
        if (controller.text != caption) {
          controller.value = TextEditingValue(
            text: caption,
            selection: TextSelection.collapsed(
              offset: controller.selection.extentOffset
                  .clamp(0, caption.length)
                  .toInt(),
            ),
          );
        }
      }
    }
    _blockItemKeys.removeWhere((id, _) => !visibleIds.contains(id));
    _disposeRemoved(_textControllers, textIds);
    _disposeRemoved(_captionControllers, captionIds);
    _disposeRemoved(_focusNodes, focusIds);
    _lastSelections.removeWhere((id, _) => !textIds.contains(id));
    if (_editingBlockId != null && !textIds.contains(_editingBlockId)) {
      _editingBlockId = null;
    }
  }
  void _disposeRemoved<T extends ChangeNotifier>(
    Map<String, T> values,
    Set<String> retainedIds,
  ) {
    final removed = values.keys
        .where((id) => !retainedIds.contains(id))
        .toList(growable: false);
    for (final id in removed) {
      values.remove(id)?.dispose();
    }
  }
  void _applyMutation(NotesEditorMutation mutation) {
    if (!mutation.changed) return;
    _scheduleSave();
    if (mutation.requiresRebuild) setState(_syncEditorsWithDocument);
    if (mutation.focusBlockId != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        _requestFocus(
          mutation.focusBlockId!,
          mutation.selection ?? const TextSelection.collapsed(offset: 0),
        );
      });
    }
  }
  void _requestFocus(String blockId, TextSelection selection) {
    if (_guestReadOnly || _blockSelectionMode) return;
    final block = _editor.blockById(blockId);
    if (block == null ||
        !NotesEditorDocumentController.isEditableText(block.type)) {
      return;
    }
    final controller = _textControllerFor(block);
    final targetSelection = TextSelection(
      baseOffset: selection.baseOffset.clamp(0, controller.text.length).toInt(),
      extentOffset: selection.extentOffset
          .clamp(0, controller.text.length)
          .toInt(),
    );
    if (controller.selection != targetSelection) {
      controller.selection = targetSelection;
    }
    final changedActive = _editor.selectBlock(blockId, controller.selection);
    if (block.type == NoteBlockType.quote) {
      if (mounted && (_editingBlockId != blockId || changedActive)) {
        setState(() => _editingBlockId = blockId);
      }
      return;
    }
    final node = _focusNodeFor(block);
    if (node?.hasFocus != true) node?.requestFocus();
    if (mounted && (_editingBlockId != blockId || changedActive)) {
      setState(() => _editingBlockId = blockId);
    }
  }
  void _onBlockTextChanged(NoteBlock block, String value) {
    final controller = _textControllerFor(block);
    final original = _editor.blockById(block.id);
    final androidIme = Theme.of(context).platform == TargetPlatform.android;
    final needsStructuralEnter = androidIme &&
        original != null &&
        original.type != NoteBlockType.paragraph &&
        '\n'.allMatches(value).length >
            '\n'.allMatches(original.effectiveText).length;
    final mutation = _editor.applyTextInput(
      block.id,
      value,
      controller.selection,
      preserveLineBreaks: androidIme,
    );
    if (mutation.changed && !mutation.requiresRebuild) {
      final updated = _editor.blockById(block.id);
      if (updated != null) {
        // Avoid a second EditableText notification for the same keystroke.
        controller.setRuns(updated.effectiveRuns, notify: false);
      }
    }
    _applyMutation(mutation);
    if (needsStructuralEnter || _pendingImeBlockSplits.contains(block.id)) {
      _pendingImeBlockSplits.add(block.id);
      _imeSplitTimers.remove(block.id)?.cancel();
      // Structural split is allowed only after Gboard composition commits.
      _imeSplitTimers[block.id] = Timer(const Duration(milliseconds: 220), () {
        _imeSplitTimers.remove(block.id);
        if (!mounted) return;
        final live = _editor.blockById(block.id);
        final field = _textControllers[block.id];
        if (live == null || field == null || !live.effectiveText.contains('\n')) {
          _pendingImeBlockSplits.remove(block.id);
          return;
        }
        final composing = field.value.composing;
        if (composing.isValid && !composing.isCollapsed) return;
        _pendingImeBlockSplits.remove(block.id);
        final caret = field.selection.isValid ? field.selection
            : TextSelection.collapsed(offset: live.effectiveText.length);
        _applyMutation(_editor.splitEmbeddedLineBreak(block.id, caret));
      });
    }
  }
  String _normalizeClipboardStructure(String value) {
    final buffer = StringBuffer();
    var pendingSpace = false;
    for (final rune in value.runes) {
      final whitespace = rune == 9 || rune == 10 || rune == 13 || rune == 32;
      if (whitespace) {
        pendingSpace = buffer.isNotEmpty;
        continue;
      }
      if (pendingSpace) {
        buffer.write(' ');
        pendingSpace = false;
      }
      buffer.writeCharCode(rune);
    }
    return buffer.toString().trim();
  }
  String _normalizeClipboardMeaning(String value) {
    final normalizedLines = value
        .replaceAll('\r\n', '\n')
        .replaceAll('\r', '\n')
        .split('\n')
        .map((line) {
var cleaned = line.trimLeft();
cleaned = cleaned.replaceFirst(
  RegExp(r'^(?:[-*•]\s+|\d+[.)]\s+|\[(?: |x|X)\]\s+|[☐☑✓✔]\s*)'),
  '',
);
return cleaned;
        })
        .join('\n');
    return _normalizeClipboardStructure(normalizedLines);
  }
  bool _structuredClipboardMatchesSystemText(String plain) {
    final candidate = _NotesStructuredClipboard.plainText;
    final blocks = _NotesStructuredClipboard.blocks;
    if (candidate == null || blocks.isEmpty) return false;
    final normalizedPlain = _normalizeClipboardStructure(plain);
    if (_normalizeClipboardStructure(candidate) == normalizedPlain) return true;
    final blockPlain = blocks.map((block) => block.effectiveText).join('\n');
    if (_normalizeClipboardStructure(blockPlain) == normalizedPlain) return true;
    final meaning = _normalizeClipboardMeaning(plain);
    return _normalizeClipboardMeaning(candidate) == meaning ||
        _normalizeClipboardMeaning(blockPlain) == meaning;
  }
  String _structuredClipboardExportText(List<NoteBlock> blocks) {
    final lines = <String>[];
    var numberedOrdinal = 0;
    var previousWasNumbered = false;
    for (final block in blocks) {
      final value = block.effectiveText;
      if (block.type == NoteBlockType.numberedList) {
        numberedOrdinal = previousWasNumbered ? numberedOrdinal + 1 : 1;
        previousWasNumbered = true;
      } else {
        numberedOrdinal = 0;
        previousWasNumbered = false;
      }
      switch (block.type) {
        case NoteBlockType.checklist:
lines.add('- [${block.checked ? 'x' : ' '}] $value');
        case NoteBlockType.bulletedList:
lines.add('- $value');
        case NoteBlockType.numberedList:
lines.add('$numberedOrdinal. $value');
        case NoteBlockType.heading:
final level = block.level.clamp(1, 3).toInt();
final marker = List<String>.filled(level, '#').join();
lines.add('$marker $value');
        case NoteBlockType.quote:
lines.add('> $value');
        default:
lines.add(value);
      }
    }
    return lines.join('\n');
  }
  bool _copyCurrentStructuredSelection() {
    if (_blockSelectionMode) return false;
    final blocks = _NotesStructuredClipboard.blocks;
    if (blocks.isEmpty) return false;
    final export = _structuredClipboardExportText(blocks);
    if (export.isEmpty) return false;
    _NotesStructuredClipboard.plainText = export;
    unawaited(Clipboard.setData(ClipboardData(text: export)));
    return true;
  }
  Widget _buildSelectionContextMenu(
    BuildContext context,
    SelectableRegionState selectableRegionState,
  ) {
    final items = <ContextMenuButtonItem>[
      for (final item in selectableRegionState.contextMenuButtonItems)
        if (item.type == ContextMenuButtonType.copy)
item.copyWith(
  onPressed: () {
    if (_copyCurrentStructuredSelection()) {
      selectableRegionState.hideToolbar();
    } else {
      item.onPressed?.call();
    }
  },
)
        else
item,
    ];
    return AdaptiveTextSelectionToolbar.buttonItems(
      anchors: selectableRegionState.contextMenuAnchors,
      buttonItems: items,
    );
  }
  bool _deleteCurrentStructuredSelection() {
    if (_editingBlockId != null || _blockSelectionMode) return false;
    final slices = _NotesStructuredClipboard.blocks;
    if (slices.length < 2) return false;
    final firstSource = _editor.blockById(slices.first.id);
    final lastSource = _editor.blockById(slices.last.id);
    if (firstSource == null || lastSource == null) return false;
    final firstNeedle = slices.first.effectiveText;
    final lastNeedle = slices.last.effectiveText;
    var firstStart = firstSource.effectiveText.length - firstNeedle.length;
    if (firstStart < 0 ||
        !firstSource.effectiveText.endsWith(firstNeedle)) {
      firstStart = firstSource.effectiveText.indexOf(firstNeedle);
    }
    if (firstStart < 0) return false;
    var lastEnd = lastNeedle.length;
    if (!lastSource.effectiveText.startsWith(lastNeedle)) {
      final lastStart = lastSource.effectiveText.indexOf(lastNeedle);
      if (lastStart < 0) return false;
      lastEnd = lastStart + lastNeedle.length;
    }
    final prefix = firstSource.effectiveText.substring(0, firstStart);
    final suffix = lastSource.effectiveText.substring(lastEnd);
    _editor.applyTextInput(
      firstSource.id,
      '$prefix$suffix',
      TextSelection.collapsed(offset: prefix.length),
    );
    for (final slice in slices.skip(1).toList().reversed) {
      _editor.deleteBlock(slice.id);
    }
    _NotesStructuredClipboard.plainText = null;
    _NotesStructuredClipboard.blocks = const <NoteBlock>[];
    _scheduleSave();
    setState(_syncEditorsWithDocument);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _editor.blockById(firstSource.id) == null) return;
      _requestFocus(
        firstSource.id,
        TextSelection.collapsed(offset: prefix.length),
      );
    });
    return true;
  }
  KeyEventResult _onSelectionAreaKeyEvent(FocusNode node, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    if (event.logicalKey != LogicalKeyboardKey.delete &&
        event.logicalKey != LogicalKeyboardKey.backspace) {
      return KeyEventResult.ignored;
    }
    return _deleteCurrentStructuredSelection()
        ? KeyEventResult.handled
        : KeyEventResult.ignored;
  }
  Future<void> _pasteClipboardIntoBlock(
    NoteBlock block,
    TextSelection selection,
  ) async {
    ClipboardData? data;
    try {
      data = await Clipboard.getData(Clipboard.kTextPlain);
    } catch (_) {
      return;
    }
    if (!mounted) return;
    final plain = data?.text ?? '';
    if (plain.isEmpty) return;
    final hasMatchingStructure =
        _structuredClipboardMatchesSystemText(plain);
    final mutation = hasMatchingStructure
        ? _editor.pasteBlocks(
  block.id,
  selection,
  _NotesStructuredClipboard.blocks,
)
        : _editor.pastePlainText(block.id, selection, plain);
    if (!mutation.changed) return;
    if (!mutation.requiresRebuild) {
      final updated = _editor.blockById(block.id);
      if (updated != null) {
        final controller = _textControllerFor(updated);
        controller.syncDocument(
          text: updated.effectiveText,
          runs: updated.effectiveRuns,
          selection:
              _editor.activeSelection ??
              TextSelection.collapsed(offset: updated.effectiveText.length),
        );
      }
    }
    _applyMutation(mutation);
  }
  KeyEventResult _onBlockKeyEvent(NoteBlock block, KeyEvent event) {
    if (event is! KeyDownEvent) return KeyEventResult.ignored;
    final controller = _textControllerFor(block);
    final selection = controller.selection;
    final keyboard = HardwareKeyboard.instance;
    if (event.logicalKey == LogicalKeyboardKey.keyC &&
        (keyboard.isControlPressed || keyboard.isMetaPressed) &&
        selection.isValid &&
        !selection.isCollapsed) {
      final slice = _editor.structuralSliceForSelection(block.id, selection);
      if (slice != null) {
        final start = selection.start.clamp(0, controller.text.length).toInt();
        final end = selection.end.clamp(0, controller.text.length).toInt();
        final plain = controller.text.substring(start, end);
        _NotesStructuredClipboard.plainText = plain;
        _NotesStructuredClipboard.blocks = <NoteBlock>[slice];
        unawaited(Clipboard.setData(ClipboardData(text: plain)));
        return KeyEventResult.handled;
      }
    }
    if (event.logicalKey == LogicalKeyboardKey.keyV &&
        (keyboard.isControlPressed || keyboard.isMetaPressed)) {
      unawaited(_pasteClipboardIntoBlock(block, selection));
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.enter) {
      // Let the Android TextField insert a newline into the active block.
      // Replacing blocks in this key event destroys the IME's current
      // editing connection before it finishes its transaction.
      if (Theme.of(context).platform == TargetPlatform.android) {
        return KeyEventResult.ignored;
      }
      final mutation = _editor.handleEnter(block.id, selection);
      if (!mutation.changed) return KeyEventResult.ignored;
      _applyMutation(mutation);
      return KeyEventResult.handled;
    }
    if (event.logicalKey == LogicalKeyboardKey.backspace &&
        selection.isValid &&
        selection.isCollapsed &&
        selection.extentOffset == 0) {
      final mutation = _editor.handleBackspaceAtStart(block.id);
      if (!mutation.changed) return KeyEventResult.ignored;
      _applyMutation(mutation);
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }
  /// SelectionArea exposes plain text only. Flutter concatenates selected child
  /// contents without inventing a delimiter, so locate that exact substring in
  /// contiguous Notes text blocks and retain the matching block slices.
  void _captureStructuredSelection(SelectedContent? selected) {
    if (_secondarySelectionGuardActive &&
        _NotesStructuredClipboard.blocks.length >= 2) {
      return;
    }
    final plain = selected?.plainText ?? '';
    if (plain.isEmpty) return;
    final blocks = _inferStructuredSelectionBlocks(plain);
    if (blocks.isEmpty) {
      _NotesStructuredClipboard.plainText = null;
      _NotesStructuredClipboard.blocks = const <NoteBlock>[];
      return;
    }
    final frozen = List<NoteBlock>.unmodifiable(blocks);
    _NotesStructuredClipboard.blocks = frozen;
    _NotesStructuredClipboard.plainText =
        _structuredClipboardExportText(frozen);
  }
  List<NoteBlock> _inferStructuredSelectionBlocks(String plain) {
    if (plain.isEmpty) return const <NoteBlock>[];
    final textBlocks = <NoteBlock>[
      for (final block in _editor.visibleBlocks)
        if (NotesEditorDocumentController.isEditableText(block.type) &&
            block.effectiveText.isNotEmpty)
          block,
    ];
    if (textBlocks.isEmpty) return const <NoteBlock>[];
    final normalizedSelection = _normalizeClipboardStructure(plain);
    List<NoteBlock>? wholeBlockBest;
    for (var start = 0; start < textBlocks.length; start++) {
      for (var end = start; end < textBlocks.length; end++) {
        final window = textBlocks.sublist(start, end + 1);
        final candidate = _normalizeClipboardStructure(
window.map((block) => block.effectiveText).join('\n'),
        );
        if (candidate != normalizedSelection) continue;
        final preservesMeaning =
  window.length > 1 || window.single.type != NoteBlockType.paragraph;
        if (!preservesMeaning) continue;
        if (wholeBlockBest == null || window.length < wholeBlockBest.length) {
wholeBlockBest = List<NoteBlock>.from(window);
        }
      }
    }
    if (wholeBlockBest != null) return wholeBlockBest;
    List<NoteBlock>? best;
    var bestWindow = 1 << 30;
    for (var startIndex = 0; startIndex < textBlocks.length; startIndex++) {
      final buffer = StringBuffer();
      final offsets = <int>[0];
      for (
        var endIndex = startIndex;
        endIndex < textBlocks.length;
        endIndex++
      ) {
        buffer.write(textBlocks[endIndex].effectiveText);
        offsets.add(buffer.length);
        if (buffer.length < plain.length) continue;
        final joined = buffer.toString();
        var searchFrom = 0;
        while (searchFrom <= joined.length - plain.length) {
          final foundAt = joined.indexOf(plain, searchFrom);
          if (foundAt < 0) break;
          final selectedEnd = foundAt + plain.length;
          final slices = <NoteBlock>[];
          for (
            var localIndex = 0;
            localIndex <= endIndex - startIndex;
            localIndex++
          ) {
            final source = textBlocks[startIndex + localIndex];
            final blockStart = offsets[localIndex];
            final blockEnd = offsets[localIndex + 1];
            final overlapStart = foundAt > blockStart ? foundAt : blockStart;
            final overlapEnd = selectedEnd < blockEnd ? selectedEnd : blockEnd;
            if (overlapStart >= overlapEnd) continue;
            final localStart = overlapStart - blockStart;
            final localEnd = overlapEnd - blockStart;
            if (localStart == 0 && localEnd == source.effectiveText.length) {
              slices.add(source);
            } else {
              slices.add(
                source.copyWith(
                  text: source.effectiveText.substring(localStart, localEnd),
                  runs: const <NoteTextRun>[],
                ),
              );
            }
          }
          // A single selected text fragment should behave like normal clipboard
          // text. Structure matters once selection crosses a block boundary.
          if (slices.length >= 2) {
            final window = endIndex - startIndex + 1;
            if (window < bestWindow) {
              best = slices;
              bestWindow = window;
            }
          }
          searchFrom = foundAt + 1;
        }
        if (bestWindow == 2) break;
      }
      if (bestWindow == 2) break;
    }
    return best ?? const <NoteBlock>[];
  }
  double? _captureBlockScrollOffset() {
    if (!_blockScrollController.hasClients) return null;
    return _blockScrollController.offset;
  }
  void _restoreBlockScrollOffset(double? offset) {
    if (offset == null) return;
    void restore() {
      if (!mounted || !_blockScrollController.hasClients) return;
      final position = _blockScrollController.position;
      _blockScrollController.jumpTo(
        offset.clamp(position.minScrollExtent, position.maxScrollExtent),
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      restore();
      WidgetsBinding.instance.addPostFrameCallback((_) => restore());
    });
  }
  void _toggleBlockSelection(String blockId) {
    if (_editor.blockById(blockId) == null) return;
    final scrollOffset = _captureBlockScrollOffset();
    if (!_blockSelectionMode) {
      FocusManager.instance.primaryFocus?.unfocus();
      for (final node in _focusNodes.values) {
        if (node.hasFocus) node.unfocus();
      }
      _editor.activeSelection = null;
    }
    setState(() {
      _editingBlockId = null;
      _blockSelectionMode = true;
      if (!_selectedBlockIds.add(blockId)) {
        _selectedBlockIds.remove(blockId);
      }
      if (_selectedBlockIds.isEmpty) _blockSelectionMode = false;
    });
    _restoreBlockScrollOffset(scrollOffset);
  }
  void _exitBlockSelectionMode() {
    if (!_blockSelectionMode && _selectedBlockIds.isEmpty) return;
    final scrollOffset = _captureBlockScrollOffset();
    FocusManager.instance.primaryFocus?.unfocus();
    for (final node in _focusNodes.values) {
      if (node.hasFocus) node.unfocus();
    }
    _editor.activeSelection = null;
    setState(() {
      _editingBlockId = null;
      _selectedBlockIds.clear();
      _blockSelectionMode = false;
    });
    _restoreBlockScrollOffset(scrollOffset);
  }
  void _handleBlockTap(String blockId) {
    if (_guestReadOnly) return;
    if (_blockSelectionMode) {
      _toggleBlockSelection(blockId);
      return;
    }
    _selectBlock(blockId);
  }
  void _deleteBlockFromMenu(String blockId) {
    if (_selectedBlockIds.contains(blockId)) {
      setState(() {
        _selectedBlockIds.remove(blockId);
        if (_selectedBlockIds.isEmpty) _blockSelectionMode = false;
      });
    }
    _applyMutation(_editor.deleteBlock(blockId));
  }
  void _showBlockActionMenu(Offset anchorCenter, NoteBlock block) {
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;
    late OverlayEntry entry;
    void dismiss() => entry.remove();
    entry = OverlayEntry(
      builder: (overlayContext) => NotesBlockCircularMenuOverlay(
        anchorCenter: anchorCenter,
        selected: _selectedBlockIds.contains(block.id),
        onDismiss: dismiss,
        onSelect: () {
dismiss();
_toggleBlockSelection(block.id);
        },
        onDelete: () {
dismiss();
_deleteBlockFromMenu(block.id);
        },
      ),
    );
    overlay.insert(entry);
  }
  void _selectBlock(String blockId) {
    final block = _editor.blockById(blockId);
    if (block == null) return;
    final controller = NotesEditorDocumentController.isEditableText(block.type)
        ? _textControllerFor(block)
        : null;
    final selection = controller?.selection;
    final safeSelection = selection != null && selection.isValid
        ? selection
        : TextSelection.collapsed(offset: controller?.text.length ?? 0);
    final changed = _editor.selectBlock(blockId, selection);
    if (NotesEditorDocumentController.isEditableText(block.type)) {
      _requestFocus(block.id, safeSelection);
    } else if (mounted) {
      FocusManager.instance.primaryFocus?.unfocus();
      if (changed || _editingBlockId != null) setState(() => _editingBlockId = null);
    }
  }
  void _convertActive(NotesBlockConversion conversion) =>
      _convertNotesBlockSelection(this, conversion);
  void _insertAfter(
    String? anchorId,
    NoteBlockType type, {
    int level = 2,
    NoteTableData? table,
  }) {
    _applyMutation(
      _editor.insertAfter(anchorId, type, level: level, table: table),
    );
  }
  Future<void> _editLink(String blockId, TextSelection selection) async {
    final result = await showNotesLinkDialog(
      context: context,
      currentUrl: _editor.linkForSelection(blockId, selection),
    );
    if (!mounted || result == null) return;
    _applyInlineFormat(
      blockId,
      selection,
      NotesInlineFormat.link,
      link: result.url,
    );
  }
  void _applyInlineFormat(
    String blockId,
    TextSelection selection,
    NotesInlineFormat format, {
    String? link,
  }) {
    final mutation = _editor.applyInlineFormat(
      blockId,
      selection,
      format,
      link: link,
    );
    if (!mutation.changed) return;
    final updated = _editor.blockById(blockId);
    if (updated != null) {
      _textControllerFor(updated).setRuns(updated.effectiveRuns);
    }
    _scheduleSave();
    setState(() {});
  }
  void _focusOrInsertParagraphAfter(String blockId) {
    final visible = _editor.visibleBlocks;
    final index = visible.indexWhere((block) => block.id == blockId);
    if (index < 0) return;
    if (index + 1 < visible.length) {
      final next = visible[index + 1];
      if (NotesEditorDocumentController.isEditableText(next.type)) {
        _requestFocus(next.id, const TextSelection.collapsed(offset: 0));
        return;
      }
    }
    _applyMutation(_editor.insertAfter(blockId, NoteBlockType.paragraph));
  }
  void _applyInsertedNonTextWithTrailingParagraph(
    NotesEditorMutation mutation,
  ) {
    if (!mutation.changed) return;
    final insertedId = _editor.activeBlockId;
    _applyMutation(mutation);
    if (insertedId != null) _focusOrInsertParagraphAfter(insertedId);
  }
  GlobalKey _blockItemKeyFor(String blockId) {
    return _blockItemKeys.putIfAbsent(
      blockId,
      () => GlobalKey(debugLabel: 'notes-editor-block-$blockId'),
    );
  }
  Rect? _blockGlobalRect(String blockId) {
    final blockContext = _blockItemKeys[blockId]?.currentContext;
    final render = blockContext?.findRenderObject();
    if (render is! RenderBox || !render.hasSize) return null;
    return render.localToGlobal(Offset.zero) & render.size;
  }
  void _ensureBlockVisible(String blockId) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final blockContext = _blockItemKeys[blockId]?.currentContext;
      if (blockContext == null) return;
      if (!_blockScrollController.hasClients) return;
      final blockRenderObject = blockContext.findRenderObject();
      if (blockRenderObject == null || !blockRenderObject.attached) return;
      // Scroll only the Notes block list. Scrollable.ensureVisible(context)
      // walks ALL ancestors, including the draggable record sheet, which
      // caused the entire dialog to move whenever a block gained focus.
      unawaited(
        _blockScrollController.position.ensureVisible(
          blockRenderObject,
          duration: const Duration(milliseconds: 100),
          curve: Curves.easeOut,
          alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
        ),
      );
    });
  }
  void _clearActiveBlock() {
    if (_blockSelectionMode) return;
    FocusManager.instance.primaryFocus?.unfocus();
    for (final node in _focusNodes.values) {
      if (node.hasFocus) node.unfocus();
    }
    final changed = _editor.activeBlockId != null || _editingBlockId != null;
    _editor.activeBlockId = null;
    _editor.activeSelection = null;
    if (changed && mounted) setState(() => _editingBlockId = null);
  }
  void _beginSecondarySelectionGuard(PointerDownEvent event) {
    if ((event.buttons & kSecondaryMouseButton) == 0 ||
        _NotesStructuredClipboard.blocks.length < 2) {
      return;
    }
    _secondarySelectionGuardTimer?.cancel();
    _secondarySelectionGuardActive = true;
    for (final node in _focusNodes.values) {
      node.canRequestFocus = false;
    }
  }
  void _scheduleSecondarySelectionGuardRelease(PointerEvent event) {
    if (!_secondarySelectionGuardActive) return;
    _secondarySelectionGuardTimer?.cancel();
    _secondarySelectionGuardTimer = Timer(const Duration(milliseconds: 350), () {
      if (!mounted) return;
      _secondarySelectionGuardActive = false;
      for (final node in _focusNodes.values) {
        node.canRequestFocus = true;
      }
    });
  }
  void _handleEditorPointerDown(PointerDownEvent event) {
    if (_guestReadOnly) return;
    _beginSecondarySelectionGuard(event);
    _handleEditorBackgroundPointer(event);
  }
  void _handleEditorBackgroundPointer(PointerDownEvent event) {
    if (_blockSelectionMode) return;
    // Android TextFields own focus and scroll; O(n) GlobalKey rect scans on
    // every pointer-down cause unnecessary UI-isolate work while typing.
    if (widget.inlineBodyOnly &&
        Theme.of(context).platform == TargetPlatform.android) return;
    if ((event.buttons & kSecondaryMouseButton) != 0) return;
    NoteBlock? preceding;
    var nearestBottom = double.negativeInfinity;
    for (final block in _editor.visibleBlocks) {
      final rect = _blockGlobalRect(block.id);
      if (rect == null) continue;
      if (rect.contains(event.position)) return;
      if (rect.bottom <= event.position.dy && rect.bottom > nearestBottom) {
        nearestBottom = rect.bottom;
        preceding = block;
      }
    }
    if (preceding != null &&
        !NotesEditorDocumentController.isEditableText(preceding.type)) {
      _focusOrInsertParagraphAfter(preceding.id);
      return;
    }
    _clearActiveBlock();
  }
  Future<void> _showTablePicker({String? anchorId}) {
    return showNotesTablePicker(
      context: context,
      onSelected: (table) {
        _applyInsertedNonTextWithTrailingParagraph(
_editor.insertAfter(
  anchorId ?? _editor.activeBlockId,
  NoteBlockType.table,
  table: table,
),
        );
      },
    );
  }
  Future<void> _showInsertMenu(String anchorId) {
    if (_guestReadOnly) return Future<void>.value();
    return showNotesInsertMenu(
      context: context,
      onHeading: () => _insertAfter(anchorId, NoteBlockType.heading, level: 1),
      onText: () => _insertAfter(anchorId, NoteBlockType.paragraph),
      onQuote: () => _insertAfter(anchorId, NoteBlockType.quote),
      onBulletedList: () => _insertAfter(anchorId, NoteBlockType.bulletedList),
      onNumberedList: () => _insertAfter(anchorId, NoteBlockType.numberedList),
      onChecklist: () => _insertAfter(anchorId, NoteBlockType.checklist),
      onTable: _guest ? null : () => _showTablePicker(anchorId: anchorId),
      onDivider: _guest ? null : () => _applyInsertedNonTextWithTrailingParagraph(
        _editor.insertAfter(anchorId, NoteBlockType.divider),
      ),
      onDrawing: widget.parityPreview || _guest ? null : () => _openDrawing(),
      onImage: widget.parityPreview || _guest ? null : () => _pickImage(),
      onAudio: widget.parityPreview || _guest ? null : _recordAudio,
    );
  }
  Future<void> _pickImage({String? replaceBlockId}) async {
    if (widget.parityPreview) return;
    try {
      final picked = await pickNotesImage(context: context);
      if (!mounted || picked == null) return;
      if (replaceBlockId == null) {
        _applyInsertedNonTextWithTrailingParagraph(_editor.insertAfter(
          _editor.activeBlockId, NoteBlockType.image, imageData: picked.dataUrl,
        ));
      } else {
        _applyMutation(
_editor.updateMedia(replaceBlockId, imageData: picked.dataUrl),
        );
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(t(currentLocale.value, 'notes_v3_editor_load_failed')),
        ),
      );
    }
  }
  Future<void> _cropImage(String blockId) async {
    final dataUrl = _editor.blockById(blockId)?.imageData;
    if (dataUrl == null || dataUrl.isEmpty) return;
    final cropped = await showNotesImageCropper(
      context: context,
      dataUrl: dataUrl,
    );
    if (!mounted || cropped == null) return;
    _applyMutation(_editor.updateMedia(blockId, imageData: cropped));
  }
  Future<void> _editImageCaption(String blockId) async {
    final block = _editor.blockById(blockId);
    if (block == null || block.type != NoteBlockType.image) return;
    final result = await showNotesImageCaptionDialog(
      context: context,
      currentCaption: block.caption,
    );
    if (!mounted || result == null) return;
    _applyMutation(_editor.updateCaption(blockId, result.caption ?? ''));
  }
  Future<void> _copyImage(String blockId) async {
    final dataUrl = _editor.blockById(blockId)?.imageData;
    if (dataUrl == null || dataUrl.isEmpty) return;
    try {
      await copyNotesImage(dataUrl);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t(currentLocale.value, 'notes_image_copied'))),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(t(currentLocale.value, 'notes_image_copy_failed')),
        ),
      );
    }
  }

  Future<void> _saveImage(String blockId) async {
    final dataUrl = _editor.blockById(blockId)?.imageData;
    if (dataUrl == null || dataUrl.isEmpty) return;
    try {
      await saveNotesImage(dataUrl);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(t(currentLocale.value, 'notes_image_saved'))),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(t(currentLocale.value, 'notes_image_save_failed')),
        ),
      );
    }
  }

  Future<void> _openDrawing({String? editBlockId}) {
    final initial = editBlockId == null
        ? null
        : _editor.blockById(editBlockId)?.drawingData;
    return showDrawingCanvas(
      context: context,
      initialData: initial,
      onSave: (dataUrl) {
        if (!mounted) return;
        if (editBlockId != null) {
_applyMutation(
  _editor.updateMedia(editBlockId, drawingData: dataUrl),
);
return;
        }
        _applyInsertedNonTextWithTrailingParagraph(
_editor.insertAfter(
  _editor.activeBlockId,
  NoteBlockType.drawing,
  drawingData: dataUrl,
),
        );
      },
    );
  }

  Future<void> _recordAudio() async {
    if (widget.parityPreview) return;
    final audio = await showNotesAudioRecorder(context: context);
    if (!mounted || audio == null) return;
    final mutation = _editor.insertAfter(
      _editor.activeBlockId,
      NoteBlockType.audio,
      audio: audio,
    );
    final blockId = _editor.activeBlockId;
    _applyInsertedNonTextWithTrailingParagraph(mutation);
    if (blockId != null) unawaited(_transcribeAudio(blockId));
  }

  Future<void> _toggleAudio(String blockId) async {
    final audio = _editor.blockById(blockId)?.audio;
    if (audio == null) return;
    try {
      await _audioPlayback.toggle(blockId, audio);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(t(currentLocale.value, 'notes_audio_play_failed')),
        ),
      );
    }
  }

  NotesAudioState _audioState(String blockId) {
    if (_transcribingAudioIds.contains(blockId)) {
      return NotesAudioState.transcribing;
    }
    if (_audioPlayback.isPlaying(blockId)) return NotesAudioState.playing;
    final audio = _editor.blockById(blockId)?.audio;
    if (audio?.transcriptStatus == NoteAudioTranscriptStatus.error) {
      return NotesAudioState.transcriptError;
    }
    return NotesAudioState.ready;
  }

  Future<void> _transcribeAudio(String blockId) async {
    final audio = _editor.blockById(blockId)?.audio;
    if (audio == null || _transcribingAudioIds.contains(blockId)) return;
    setState(() => _transcribingAudioIds.add(blockId));
    try {
      final transcript = await DatabaseService.instance.transcribeNoteAudio(
        audio,
      );
      if (!mounted) return;
      _applyMutation(
        _editor.updateAudio(
          blockId,
          audio.copyWith(
            transcript: transcript,
            transcriptStatus: NoteAudioTranscriptStatus.ready,
            transcriptError: null,
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      _applyMutation(
        _editor.updateAudio(
          blockId,
          audio.copyWith(
            transcriptStatus: NoteAudioTranscriptStatus.error,
            transcriptError: error.toString(),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _transcribingAudioIds.remove(blockId));
    }
  }

  Future<void> _openAudioTranscript(String blockId) async {
    final audio = _editor.blockById(blockId)?.audio;
    if (audio == null) return;
    await showNotesTranscriptDialog(
      context: context,
      audio: audio,
      playbackState: _audioState(blockId),
      onPlayPause: () => _toggleAudio(blockId),
      onRetry: () {
        Navigator.of(context).pop();
        _transcribeAudio(blockId);
      },
    );
  }

  Future<void> _showActiveBlockOptions() {
    final block = _editor.activeBlock;
    if (block == null) return Future<void>.value();
    return showNotesBlockOptionsMenu(
      context: context,
      block: block,
      onDeleteBlock: () => _applyMutation(_editor.deleteBlock(block.id)),
      onTableCommand: block.type == NoteBlockType.table
          ? (command) => _applyMutation(
              _editor.editTable(block.id, command, row: 0, column: 0),
            )
          : null,
      onEditMedia: switch (block.type) {
        NoteBlockType.image => () => _pickImage(replaceBlockId: block.id),
        NoteBlockType.drawing => () => _openDrawing(editBlockId: block.id),
        _ => null,
      },
      onCropImage: block.type == NoteBlockType.image
          ? () => _cropImage(block.id)
          : null,
      onEditImageCaption: block.type == NoteBlockType.image
          ? () => _editImageCaption(block.id)
          : null,
      onCopyImage: block.type == NoteBlockType.image
          ? () => _copyImage(block.id)
          : null,
      onSaveImage: block.type == NoteBlockType.image
          ? () => _saveImage(block.id)
          : null,
    );
  }

  Widget? _desktopDrawingPreview(BuildContext context, NoteBlock block) {
    if (block.type != NoteBlockType.drawing ||
        MediaQuery.sizeOf(context).width < 768) {
      return null;
    }
    final raw = block.drawingData?.trim() ?? '';
    if (raw.isEmpty) return null;
    final comma = raw.indexOf(',');
    final encoded = raw.startsWith('data:') && comma >= 0
        ? raw.substring(comma + 1)
        : raw;
    try {
      final bytes = base64Decode(encoded);
      final scheme = Theme.of(context).colorScheme;
      return Padding(
        padding: const EdgeInsets.fromLTRB(
          kNotesContentInset,
          0,
          kNotesContentInset,
          kNotesBlockVerticalPadding,
        ),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => _handleBlockTap(block.id),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: SizedBox(
                width: double.infinity,
                height: 280,
                child: Image.memory(
                  bytes,
                  width: double.infinity,
                  height: 280,
                  alignment: Alignment.topCenter,
                  fit: BoxFit.contain,
                  gaplessPlayback: true,
                  filterQuality: FilterQuality.medium,
                  errorBuilder: (_, __, ___) => Center(
                    child: Icon(
                      Icons.broken_image_outlined,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    } on FormatException {
      return null;
    }
  }

  Widget _buildBlock(BuildContext context, int index) {
    final blocks = _editor.visibleBlocks;
    final block = blocks[index];
    final editable = NotesEditorDocumentController.isEditableText(block.type);
    final focusNode = editable && !_guestReadOnly ? _focusNodeFor(block) : null;
    final active = !_blockSelectionMode && _editor.activeBlockId == block.id;
    Widget item = NotesEditorBlockItem(
      block: block,
      index: index,
      numberedOrdinal: _notesOrdinalFor(this, index),
      previousBlockType: index > 0 ? blocks[index - 1].type : null,
      active: active && !_guestReadOnly,
      readOnly: _guestReadOnly,
      editing: !_guestReadOnly && editable && !_blockSelectionMode && _editingBlockId == block.id,
      directEditOnTap: !_guestReadOnly && editable &&
          Theme.of(context).platform == TargetPlatform.android &&
          !_blockSelectionMode,
      textController: editable && !_guestReadOnly ? _textControllerFor(block) : null,
      focusNode: focusNode,
      captionController:
block.type == NoteBlockType.image ||
    block.type == NoteBlockType.drawing
? _captionControllerFor(block)
: null,
      onTap: () => _handleBlockTap(block.id),
      onOpenImage: !widget.parityPreview && !_blockSelectionMode && isLocalNotesImage(block.imageData)
          ? () => unawaited(showNotesImageViewer(context, block.imageData!)) : null,
      onDeleteMedia: !widget.parityPreview && !_blockSelectionMode && (block.type == NoteBlockType.image || block.type == NoteBlockType.drawing) ? () => _deleteBlockFromMenu(block.id) : null,
      onKeyEvent: (event) => _onBlockKeyEvent(block, event),
      onTextChanged: editable && !_guestReadOnly
? (value) => _onBlockTextChanged(block, value)
: null,
      onCheckedChanged: !_guestReadOnly && block.type == NoteBlockType.checklist
? (checked) =>
      _applyMutation(_editor.toggleChecklist(block.id, checked))
: null,
      onTableChanged: block.type == NoteBlockType.table
? (table) => _applyMutation(_editor.updateTable(block.id, table))
: null,
      onCaptionChanged:
block.type == NoteBlockType.image ||
    block.type == NoteBlockType.drawing
? (caption) =>
      _applyMutation(_editor.updateCaption(block.id, caption))
: null,
      onEmptyLongPress: !_guestReadOnly && editable && block.effectiveText.isEmpty
? () => _showInsertMenu(block.id)
: null,
      audioState: block.type == NoteBlockType.audio
? _audioState(block.id)
: NotesAudioState.ready,
      onAudioPlayPause: block.type == NoteBlockType.audio
? () => _toggleAudio(block.id)
: null,
      onOpenTranscript: block.type == NoteBlockType.audio
? () => _openAudioTranscript(block.id)
: null,
    );
    final drawingPreview = _desktopDrawingPreview(context, block);
    if (drawingPreview != null) {
      item = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [item, drawingPreview],
      );
    }

    if (widget.parityPreview || _guestReadOnly) return item;

    final selectedForBulk = _selectedBlockIds.contains(block.id);
    final blockContent = !editable && !_blockSelectionMode &&
        (index + 1 == blocks.length || !NotesEditorDocumentController.isEditableText(blocks[index + 1].type))
        ? Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
            item,
            Semantics(button: true, label: currentLocale.value.startsWith('ru') ? 'Продолжить текст' : 'Continue writing',
              child: GestureDetector(key: ValueKey('notes-continue-after-${block.id}'),
                behavior: HitTestBehavior.opaque, onTap: () => _focusOrInsertParagraphAfter(block.id),
                child: const SizedBox(height: 32))),
          ])
        : item;
    final content = Padding(
      key: ValueKey<String>(block.id),
      padding: EdgeInsets.zero,
      child: GestureDetector(
        behavior: HitTestBehavior.translucent,
        onSecondaryTapDown: (details) => _showBlockActionMenu(details.globalPosition, block),
        onLongPressStart: editable && (block.effectiveText.isEmpty || _editingBlockId == block.id)
          ? null : (details) => _showBlockActionMenu(details.globalPosition, block),
        child: blockContent,
      ),
    );
    return Stack(
      key: _blockItemKeyFor(block.id),
      clipBehavior: Clip.none,
      children: [
        if (selectedForBulk)
Positioned.fill(
  child: IgnorePointer(
    child: DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary.withValues(
          alpha: 0.06,
        ),
        borderRadius: BorderRadius.circular(10),
      ),
    ),
  ),
),
        content,
        if (selectedForBulk)
Positioned(
  left: -24,
  top: 6,
  child: Container(
    width: 18,
    height: 18,
    decoration: BoxDecoration(
      color: Theme.of(context).colorScheme.primary,
      shape: BoxShape.circle,
    ),
    child: Icon(
      Icons.check_rounded,
      size: 12,
      color: Theme.of(context).colorScheme.onPrimary,
    ),
  ),
),

      ],
    );
  }
  void _undoLastEdit() {
    final mutation = _editor.undo();
    if (!mutation.changed) return;
    _NotesStructuredClipboard.plainText = null;
    _NotesStructuredClipboard.blocks = const <NoteBlock>[];
    _selectedBlockIds.clear();
    _blockSelectionMode = false;
    _editingBlockId = null;
    _applyMutation(mutation);
  }
  void _togglePinned() {
    if (_guest) return;
    final brain = DatabaseService.instance;
    brain.toggleNotePin(_task.planRowIdForBackend);
    final cached = brain.getCachedPlanningTaskForEdit(
      _task.planRowIdForBackend,
    );
    if (cached != null && mounted) setState(() => _task = cached);
  }

  Future<void> _deleteCurrentNote() async {
    if (_guest) return;
    final loc = currentLocale.value;
    final confirmed = await showNotesDeleteConfirmation(
      context: context, deleteLabel: t(loc, 'delete'), cancelLabel: t(loc, 'cancel'),
    );
    if (confirmed != true || !mounted) return;
    _gate.flush(() {});
    final deleted = await DatabaseService.instance.deleteNote(_task.planRowIdForBackend);
    if (!mounted) return;
    if (!deleted) {
      AppSnack.failed();
      if (_dirty) _gate.schedule(_syncToBrain);
      return;
    }
    _dirty = false;
    final embeddedScope = NotesEmbeddedEditorScope.maybeOf(context);
    if (embeddedScope != null) {
      embeddedScope.onClose();
    } else {
      Navigator.of(context).pop();
    }
  }

  Widget _buildReorderableBlockList() {
    // Android text input must not compete with reorder recognizers.
    if (_guestReadOnly || (Theme.of(context).platform == TargetPlatform.android &&
        !_blockSelectionMode)) {
      return ListView.builder(
        key: const ValueKey('notes-editor-content'),
        controller: _blockScrollController,
        padding: EdgeInsets.only(
          top: widget.inlineBodyOnly ? (widget.inlineKeyboardActive ? 16 : 18) : 0,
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
          top: widget.inlineBodyOnly ? (widget.inlineKeyboardActive ? 16 : 18) : 0,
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
        final mutation = draggedId != null &&
      _selectedBlockIds.contains(draggedId)
  ? _editor.reorderVisibleGroup(
      _selectedBlockIds,
      oldIndex,
      newIndex,
    )
  : _editor.reorderVisible(oldIndex, newIndex);
        _applyMutation(mutation);
      },
      itemBuilder: _buildBlock,
    );
  }

  @override
  Widget build(BuildContext context) {
    final loc = currentLocale.value;
    final activeType = _editor.activeBlock?.type;
    final category = _guest ? null : DatabaseService.instance.getCategoryRuleById(
      _task.categoryId,
    );

    final screen = NotesEditorScreen(
      bodyOnly: widget.inlineBodyOnly,
      guestStatus: _guestStatus,
      readOnly: _guestReadOnly,
      showInlineToolbar: widget.inlineKeyboardActive || _blockSelectionMode || _focusNodes.values.any((node) => node.hasFocus),
      titleController: _titleController,
      titleHint: t(loc, 'notes_v3_editor_title_hint'),
      timestampLabel: (_task.updatedAt ?? _task.createdAt) == null ? null : DateFormat('d MMMM, HH:mm', loc).format((_task.updatedAt ?? _task.createdAt)!.toLocal()),
      onTitleChanged: _scheduleSave,
      onDone: _close,
      pinned: !_guest && DatabaseService.instance.isNotePinned(_task),
      onTogglePinned: _togglePinned,
      onDelete: _deleteCurrentNote,
      onUndo: _undoLastEdit,
      onShare: _guest || widget.parityPreview || widget.inlineBodyOnly || widget.onDocumentChanged != null
          ? null : () => _shareCurrentNote(this),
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
