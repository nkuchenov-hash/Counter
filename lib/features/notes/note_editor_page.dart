import 'package:intl/intl.dart';
// Full-screen structured Notes editor.
//
// The production surface uses the versioned Life OS note document, stable block
// ids, canonical Notes components, and local-first debounced persistence.

import 'dart:async';
import 'dart:convert';
import 'package:counter/core/widgets/app_button.dart';
import 'package:counter/core/widgets/editor_wheel_scroll_controller.dart';
import 'package:counter/data/database_service.dart';
import 'package:counter/data/models.dart';
import 'package:counter/features/notes/drawing_canvas_page.dart';
import 'package:counter/features/notes/notes_audio_controller.dart';
import 'package:counter/features/notes/notes_editor_document_controller.dart';
import 'package:counter/features/notes/widgets/notes_editor_screen.dart';
import 'package:counter/features/notes/notes_image_tools.dart';
import 'package:counter/features/notes/notes_figma_tokens.dart';
import 'package:counter/features/notes/widgets/note_editor_block_widgets.dart';
import 'package:counter/features/notes/widgets/notes_canonical_components.dart';
import 'package:counter/features/notes/widgets/notes_editor_tools.dart';
import 'package:counter/features/shared/edit_sheet/sheet_autosave_gate.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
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
    this.previewClose,
    this.previewTitleChanged,
    this.previewCategoryLabel,
    this.previewStartWriting = false,
    this.previewInput,
    this.previewMediaEnabled = false,
    this.previewTitleHint,
    this.previewBodyHint,
    this.previewCreating = false,
    this.previewCategoryTap,
    this.previewAddTag,
  });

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
  final VoidCallback? previewClose;
  final ValueChanged<String>? previewTitleChanged;
  final String? previewCategoryLabel;
  final bool previewStartWriting;
  final ValueNotifier<String?>? previewInput;
  final bool previewMediaEnabled;
  final String? previewTitleHint, previewBodyHint;
  final bool previewCreating;
  final VoidCallback? previewCategoryTap, previewAddTag;
  bool get localMediaAllowed => !parityPreview || previewMediaEnabled;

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
  NotesAudioPlaybackController? _audioPlayback;
  bool _previewPinned = false;
  final Set<String> _transcribingAudioIds = <String>{};
  String? _editingBlockId;
  bool _blockSelectionMode = false;
  final Set<String> _selectedBlockIds = <String>{};
  late final ScrollController _blockScrollController = widget.parityPreview
      ? EditorWheelScrollController(
          // Browser wheel events are already delivered by the OS/browser.
          // Avoid creating 140ms animation jobs for each discrete event.
          // Retain the old policy as an explicit A/B test in the web lab.
          smoothWheel: () => mounted && !MediaQuery.disableAnimationsOf(context) &&
              (!kIsWeb || Uri.base.queryParameters['wheel'] == 'smooth'),
        )
      : ScrollController();
  bool _caretRevealPending = false;
  bool _caretRevealForResize = false;
  final Map<String, GlobalKey> _blockItemKeys = <String, GlobalKey>{};
  Timer? _secondarySelectionGuardTimer;
  bool _secondarySelectionGuardActive = false;
  bool _dirty = false;
  bool _notesEditorSessionRegistered = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _task = widget.task;
    _sourceDocument =
        widget.initialDocument ?? DatabaseService.instance.parseNoteDocument(_task);
    _editor = NotesEditorDocumentController(_sourceDocument);
    _titleController = TextEditingController(text: _task.title);
    _gate = EditSheetAutosaveGate(debounce: const Duration(seconds: 15));
    if (!widget.parityPreview) {
      _audioPlayback = NotesAudioPlaybackController()..addListener(_onAudioPlaybackChanged);
    }
    if (!widget.parityPreview) {
      DatabaseService.instance.beginNotesEditorSession();
      _notesEditorSessionRegistered = true;
    }
    _syncEditorsWithDocument();
    // Existing documents open in the v45 reading state, without stealing
    // keyboard focus. A genuinely empty standalone draft can start writing.
    widget.previewInput?.addListener(_onPreviewInput);
    if ((!widget.parityPreview && !widget.inlineBodyOnly && _sourceDocument.isEmpty) || (widget.parityPreview && widget.previewStartWriting)) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        NoteBlock? firstEditable;
        for (final block in _editor.visibleBlocks) {
          if (NotesEditorDocumentController.isEditableText(block.type) &&
              (!widget.previewStartWriting || block.type == NoteBlockType.paragraph)) {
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
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden || state == AppLifecycleState.detached) {
      if (_dirty && !widget.parityPreview) _gate.flush(_syncToBrain);
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.previewInput?.removeListener(_onPreviewInput);
    _secondarySelectionGuardTimer?.cancel();
    for (final timer in _imeSplitTimers.values) {
      timer.cancel();
    }
    _imeSplitTimers.clear();
    if (_dirty && !widget.parityPreview) {
      _gate.flush(_syncToBrain, force: true);
    }
    _gate.dispose();
    _blockScrollController.dispose();
    _audioPlayback?.removeListener(_onAudioPlaybackChanged);
    _audioPlayback?.dispose();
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
    if (_notesEditorSessionRegistered) {
      DatabaseService.instance.endNotesEditorSession();
      _notesEditorSessionRegistered = false;
    }
    widget.onClosed?.call();
    super.dispose();
  }

  void _onAudioPlaybackChanged() {
    if (mounted) setState(() {});
  }

  void _scheduleSave([String? _]) {
    if (widget.parityPreview) {
      widget.onDocumentChanged?.call(_editor.document);
      widget.previewTitleChanged?.call(_titleController.text);
      return;
    }
    _dirty = true;
    if (widget.onDocumentChanged != null) {
      _syncToBrain(); // Record host only caches this draft.
    } else {
      _gate.schedule(_syncToBrain);
    }
  }

  void _syncToBrain() {
    if (!_dirty || widget.parityPreview) return;
    final title = _titleController.text.trim();
    final document = _editor.document;
    final delegated = widget.onDocumentChanged;
    if (delegated != null) {
      delegated(document);
      _sourceDocument = document;
      _dirty = false;
      return;
    }
    DatabaseService.instance.applyNoteEdit(
      planRowIdForBackend: _task.planRowIdForBackend,
      doc: document,
      title: title,
      categoryId: _task.categoryId,
      tags: _task.tags,
      isDone: _task.isDone,
    );
    _sourceDocument = document;
    _task = _task.copyWith(
      title: title,
      notesDeltaJson: document.encode(),
      updatedAt: DateTime.now(),
    );
    _dirty = false;
  }

  void _close() {
    if (widget.parityPreview && widget.previewClose != null) { widget.previewClose!(); return; }
    if (_dirty && !widget.parityPreview) {
      _gate.flush(_syncToBrain, force: true);
    }
    Navigator.of(context).pop();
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
        if (_focusNodes[block.id]?.hasFocus == true) _scheduleCaretReveal();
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
          if (widget.inlineBodyOnly || widget.parityPreview) setState(() {});
          return;
        }
        if (_blockSelectionMode) {
          node.unfocus();
          return;
        }
        final selection = _textControllers[block.id]?.selection;
        final activeChanged = _editor.selectBlock(block.id, selection);
        if (widget.parityPreview || _editingBlockId != block.id || activeChanged) {
          setState(() => _editingBlockId = block.id);
        }
        _scheduleCaretReveal();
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
    if (_blockSelectionMode) return;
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
  // The lab's simulated keyboard feeds the same text mutation path as EditableText.
  // Never synthesise events for a different or unfocused block.
  void _onPreviewInput() {
    if (!widget.parityPreview) return;
    final key = widget.previewInput?.value;
    final block = _editor.activeBlock;
    if (key == null || block == null || _focusNodes[block.id]?.hasFocus != true) return;
    final c = _textControllerFor(block);
    final s = c.selection;
    if (!s.isValid) return;
    var start = s.start;
    final end = s.end;
    if (key == '\b' && start == end && start > 0) start--;
    final inserted = key == '\b' ? '' : key;
    final value = c.text.replaceRange(start, end, inserted);
    c.value = TextEditingValue(text: value, selection: TextSelection.collapsed(offset: start + inserted.length));
    _onBlockTextChanged(block, value);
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
        // Never let an old Enter timer move focus back to a block the user left.
        if (_focusNodes[block.id]?.hasFocus != true || _editor.activeBlockId != block.id) {
          _pendingImeBlockSplits.remove(block.id);
          return;
        }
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
      builder: (overlayContext) => _NotesBlockCircularMenuOverlay(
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
    } else if (changed && mounted) {
      setState(() {});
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
  // Reveal the actual caret, not the entire sheet or a nominal selected block.
  // The formatting dock is an overlay: its height is not deducted from the
  // ScrollPosition viewport. Keep the insertion point above that dock, also
  // while the keyboard and host chrome are changing the available height.
  void _scheduleCaretReveal({bool viewportResized = false}) {
    final activeId = _editor.activeBlockId;
    if (!mounted || _blockSelectionMode || activeId == null ||
        _focusNodes[activeId]?.hasFocus != true) return;
    _caretRevealForResize |= viewportResized;
    if (_caretRevealPending) return;
    _caretRevealPending = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _caretRevealPending = false;
      final resizing = _caretRevealForResize;
      _caretRevealForResize = false;
      if (!mounted || _blockSelectionMode || !_blockScrollController.hasClients) return;
      final id = _editor.activeBlockId;
      if (id == null || _focusNodes[id]?.hasFocus != true) return;
      final block = _blockItemKeys[id]?.currentContext?.findRenderObject();
      if (block == null || !block.attached) return;
      RenderEditable? editable;
      void findEditable(RenderObject object) {
        if (editable != null) return;
        if (object is RenderEditable) {
          editable = object;
          return;
        }
        object.visitChildren(findEditable);
      }
      findEditable(block);
      final render = editable;
      final selection = _textControllers[id]?.selection;
      if (render == null || !render.attached || !render.hasSize ||
          selection == null || !selection.isValid) return;
      final viewport = RenderAbstractViewport.maybeOf(render);
      if (viewport == null) return;
      final position = _blockScrollController.position;
      if (!position.hasContentDimensions) return;
      final caret = render.getLocalRectForCaret(selection.extent);
      // The native toolbar occupies 90px, the embedded toolbar 78px.
      final dockHeight = NotesFigmaTokens.nativeNotesLayout(context)
        ? 90.0 : widget.inlineBodyOnly ? 78.0 : 86.0;
      final reserve = (dockHeight + 12).clamp(0.0, position.viewportDimension * .65).toDouble();
      final bottom = viewport.getOffsetToReveal(render, 1, rect:caret).offset + reserve;
      final top = viewport.getOffsetToReveal(render, 0, rect:caret).offset - 12;
      final current = position.pixels;
      final target = (bottom > current ? bottom : top < current ? top : current)
        .clamp(position.minScrollExtent, position.maxScrollExtent).toDouble();
      if ((target-current).abs() < 1) return;
      // Track changing viewport geometry without restarting an animation on
      // every keyboard frame. A discrete focus change scrolls smoothly.
      if (resizing || MediaQuery.disableAnimationsOf(context)) {
        position.jumpTo(target);
      } else {
        unawaited(position.animateTo(target,duration:const Duration(milliseconds:150),curve:Curves.easeOutCubic));
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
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
    if (preceding != null) {
      if (!NotesEditorDocumentController.isEditableText(preceding.type)) {
        _focusOrInsertParagraphAfter(preceding.id);
        return;
      }
      if (widget.parityPreview) {
        _requestFocus(preceding.id, TextSelection.collapsed(offset:preceding.effectiveText.length));
        return;
      }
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
    return showNotesInsertMenu(
      context: context,
      onHeading: () => _insertAfter(anchorId, NoteBlockType.heading, level: 1),
      onText: () => _insertAfter(anchorId, NoteBlockType.paragraph),
      onQuote: () => _insertAfter(anchorId, NoteBlockType.quote),
      onBulletedList: () => _insertAfter(anchorId, NoteBlockType.bulletedList),
      onNumberedList: () => _insertAfter(anchorId, NoteBlockType.numberedList),
      onChecklist: () => _insertAfter(anchorId, NoteBlockType.checklist),
      onTable: () => _showTablePicker(anchorId: anchorId),
      onDivider: () => _applyInsertedNonTextWithTrailingParagraph(
        _editor.insertAfter(anchorId, NoteBlockType.divider),
      ),
      onDrawing: !widget.localMediaAllowed ? null : () => _openDrawing(),
      onImage: !widget.localMediaAllowed ? null : () => _pickImage(),
      onAudio: !widget.localMediaAllowed ? null : _recordAudio,
    );
  }
  Future<void> _pickImage({String? replaceBlockId}) async {
    if (!widget.localMediaAllowed) return;
    try {
      final picked = await pickNotesImage(context: context);
      if (!mounted || picked == null) return;
      if (replaceBlockId == null) {
        _applyInsertedNonTextWithTrailingParagraph(
_editor.insertAfter(
  _editor.activeBlockId,
  NoteBlockType.image,
  imageData: picked.dataUrl,
),
        );
      } else {
        _applyMutation(
_editor.updateMedia(replaceBlockId, imageData: picked.dataUrl),
        );
      }
    } on NotesImageTooLargeException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            t(currentLocale.value, 'notes_v3_editor_image_too_large'),
          ),
        ),
      );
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
    if (!widget.localMediaAllowed) return;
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
      if (!widget.localMediaAllowed) return;
      _audioPlayback ??= NotesAudioPlaybackController()..addListener(_onAudioPlaybackChanged);
      await _audioPlayback!.toggle(blockId, audio);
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
    if (_audioPlayback?.isPlaying(blockId) == true) return NotesAudioState.playing;
    final audio = _editor.blockById(blockId)?.audio;
    if (audio?.transcriptStatus == NoteAudioTranscriptStatus.error) {
      return NotesAudioState.transcriptError;
    }
    return NotesAudioState.ready;
  }

  Future<void> _transcribeAudio(String blockId) async {
    if (widget.parityPreview) return;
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
    final focusNode = editable ? _focusNodeFor(block) : null;
    // The stored document selection is not a visible cursor. In the preview,
    // display the text-line marker only while that exact field owns focus.
    final active = !_blockSelectionMode && _editor.activeBlockId == block.id &&
        (!widget.parityPreview || !editable || (focusNode?.hasFocus ?? false));
    Widget item = NotesEditorBlockItem(
      block: block,
      // A placeholder belongs to an empty document, never to every blank paragraph.
      paragraphHint: block.type == NoteBlockType.paragraph && blocks.length != 1
          ? '' : widget.parityPreview ? widget.previewBodyHint : null,
      index: index,
      numberedOrdinal: _notesOrdinalFor(this, index),
      previousBlockType: index > 0 ? blocks[index - 1].type : null,
      active: active,
      editing: editable && !_blockSelectionMode && _editingBlockId == block.id,
      directEditOnTap: editable &&
           (widget.parityPreview || Theme.of(context).platform == TargetPlatform.android) &&
          !_blockSelectionMode,
      textController: editable ? _textControllerFor(block) : null,
      focusNode: focusNode,
      captionController:
block.type == NoteBlockType.image ||
    block.type == NoteBlockType.drawing
? _captionControllerFor(block)
: null,
      onTap: () => _handleBlockTap(block.id),
      onKeyEvent: (event) => _onBlockKeyEvent(block, event),
      onTextChanged: editable
? (value) => _onBlockTextChanged(block, value)
: null,
      onCheckedChanged: block.type == NoteBlockType.checklist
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
      onEmptyLongPress: editable && block.effectiveText.isEmpty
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

    // Preview uses the same keyed block hit-testing, scroll visibility and
    // right-click/long-press contracts as the production document.
    // Fixed right action rail: activation and selection never change width,
    // wrapping, or vertical metrics of the block.
    final selectedForBulk = _selectedBlockIds.contains(block.id);
    final blockContent = !editable && !_blockSelectionMode
        ? Column(
  crossAxisAlignment: CrossAxisAlignment.stretch,
  mainAxisSize: MainAxisSize.min,
  children: [
    item,
    MouseRegion(
      cursor: SystemMouseCursors.text,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => _focusOrInsertParagraphAfter(block.id),
        child: const SizedBox(height: 24),
      ),
    ),
  ],
)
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
    if (widget.parityPreview) { setState(() => _previewPinned = !_previewPinned); return; }
    final brain = DatabaseService.instance;
    brain.toggleNotePin(_task.planRowIdForBackend);
    final cached = brain.getCachedPlanningTaskForEdit(
      _task.planRowIdForBackend,
    );
    if (cached != null && mounted) setState(() => _task = cached);
  }

  Future<void> _deleteCurrentNote() async {
    final loc = currentLocale.value;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(t(loc, 'delete')),
        actions: [
AppButton.ghost(
  label: t(loc, 'cancel'),
  size: AppButtonSize.s,
  onPressed: () => Navigator.of(dialogContext).pop(false),
),
AppButton.destructive(
  label: t(loc, 'delete'),
  size: AppButtonSize.s,
  onPressed: () => Navigator.of(dialogContext).pop(true),
),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    _gate.flush(() {});
    _dirty = false;
    if (widget.parityPreview) { widget.previewClose?.call(); return; }
    await DatabaseService.instance.deleteNote(_task.planRowIdForBackend);
    if (!mounted) return;
    final embeddedScope = NotesEmbeddedEditorScope.maybeOf(context);
    if (embeddedScope != null) {
      embeddedScope.onClose();
    } else {
      Navigator.of(context).pop();
    }
  }

  Widget _buildReorderableBlockList() => NotificationListener<ScrollMetricsNotification>(
    onNotification:(notification) {
      if(notification.depth == 0) _scheduleCaretReveal(viewportResized:true);
      return false;
    },
    child:widget.parityPreview ? ScrollConfiguration(
      behavior:ScrollConfiguration.of(context).copyWith(scrollbars:false),
      child:RawScrollbar(controller:_blockScrollController,
        thickness:3,radius:const Radius.circular(3),
        thumbColor:Theme.of(context).colorScheme.onSurface.withValues(alpha:.26),
        mainAxisMargin:6,crossAxisMargin:3,
        child:_buildBlockList()),
    ) : _buildBlockList(),
  );

  Widget _buildBlockList() {
    // Android text input must not compete with reorder recognizers.
    if ((widget.parityPreview || Theme.of(context).platform == TargetPlatform.android) &&
         !_blockSelectionMode) {
      return ListView.builder(
        key: const ValueKey('notes-editor-content'),
        controller: _blockScrollController,
        padding: EdgeInsets.only(
          top: widget.inlineBodyOnly ? 18 : 0,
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
          top: widget.inlineBodyOnly ? 18 : 0,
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
    final category = widget.parityPreview ? null : DatabaseService.instance.getCategoryRuleById(
      _task.categoryId,
    );

    return NotesEditorScreen(
      bodyOnly: widget.inlineBodyOnly,
      showInlineToolbar: widget.inlineKeyboardActive || _blockSelectionMode || _focusNodes.values.any((node) => node.hasFocus),
      titleController: _titleController,
      titleHint: widget.previewTitleHint ?? t(loc, 'notes_v3_editor_title_hint'),
      creating: widget.previewCreating,
      onCategoryTap: widget.previewCategoryTap,
      onAddTag: widget.previewAddTag,
      timestampLabel: (_task.updatedAt ?? _task.createdAt) == null ? null : DateFormat('d MMMM, HH:mm', loc).format((_task.updatedAt ?? _task.createdAt)!.toLocal()),
      onTitleChanged: _scheduleSave,
      onDone: _close,
      pinned: widget.parityPreview ? _previewPinned : DatabaseService.instance.isNotePinned(_task),
      readingScrollController: _blockScrollController,
      onFinishEditing: !widget.inlineBodyOnly && _focusNodes.values.any((node) => node.hasFocus)
        ? () { FocusManager.instance.primaryFocus?.unfocus(); setState(() => _editingBlockId = null); }
        : null,
      onTogglePinned: _togglePinned,
      onDelete: _deleteCurrentNote,
      onUndo: _undoLastEdit,
      bulkSelectionMode: _blockSelectionMode,
      onExitBulkSelection: _exitBlockSelectionMode,
      categoryLabel: widget.parityPreview ? widget.previewCategoryLabel : category?.name,
      categoryColor: category?.colorOrDefault,
      tags: [
        for (final tag in widget.parityPreview ? widget.task.tags : _task.tags) NotesEditorMetadataTag(label: tag.name),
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
        onTable: () => _showTablePicker(),
        onDrawing: !widget.localMediaAllowed
  ? null
  : () {
      final block = _editor.activeBlock;
      _openDrawing(
        editBlockId: block?.type == NoteBlockType.drawing
            ? block!.id
            : null,
      );
    },
        onAudio: !widget.localMediaAllowed ? null : _recordAudio,
        onImage: !widget.localMediaAllowed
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
        child: _blockSelectionMode || widget.parityPreview ||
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
  }
}

class _NotesBlockCircularMenuOverlay extends StatelessWidget {
  const _NotesBlockCircularMenuOverlay({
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
      color: Colors.transparent,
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
        shadowColor: Colors.black.withValues(alpha: 0.18),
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

bool _sameRuns(List<NoteTextRun> left, List<NoteTextRun> right) {
  if (identical(left, right)) return true;
  if (left.length != right.length) return false;
  for (var index = 0; index < left.length; index++) {
    if (left[index].text != right[index].text ||
        left[index].marks.toJson().toString() !=
            right[index].marks.toJson().toString()) {
      return false;
    }
  }
  return true;
}
