import 'dart:async';
import 'dart:convert';
import 'package:counter/core/app_snackbar.dart';
import 'package:counter/core/widgets/compact_nav_controls.dart';
import 'package:counter/core/widgets/app_text_field.dart';
import 'package:counter/core/widgets/omni_date_time_picker_dialog.dart';
import 'package:counter/core/picker_entry_modes.dart';
import 'package:counter/core/theme.dart';
import 'package:counter/features/shared/edit_sheet/category_edit_draft.dart';
import 'package:counter/shared/categories/picker/category_tree_picker.dart';
import 'package:counter/data/database_service.dart';
import 'package:counter/data/models.dart';
import 'package:counter/data/recurrence_edit_scope.dart';
import 'package:counter/features/planning/recurrence_scope_dialog.dart';
import 'package:counter/features/notes/note_editor_page.dart';
import 'package:counter/features/notes/notes_figma_tokens.dart';
import 'package:counter/features/profile/tag_settings_hub.dart';
import 'package:counter/core/widgets/chip_component.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:omni_datetime_picker/omni_datetime_picker.dart';

import 'package:counter/features/shared/edit_sheet/parallel_record_panels.dart';
import 'package:counter/features/shared/edit_sheet/plan_repeat_helpers.dart';
import 'package:counter/features/shared/edit_sheet/sheet_autosave_gate.dart';
import 'package:counter/features/shared/edit_sheet/sheet_time_helpers.dart';
import 'package:counter/features/shared/edit_sheet/sheet_time_picker.dart';
import 'package:counter/features/shared/edit_sheet/editor_v45_chrome.dart';
import 'package:counter/shared/categories/picker/category_picker_contracts.dart';

class PlanningTaskEditSheet extends StatefulWidget {
  const PlanningTaskEditSheet({
    required this.task,
    required this.dateKey,
    required this.scrollController,
    this.onDelete,
    this.onSaved,
  });
  final PlanningTask task;
  final String dateKey;
  final ScrollController scrollController;
  final void Function(PlanningTask task)? onDelete;
  final void Function(dynamic updated)? onSaved;
  @override
  State<PlanningTaskEditSheet> createState() => PlanningTaskEditSheetState();
}
class PlanningTaskEditSheetState extends State<PlanningTaskEditSheet>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final TextEditingController _titleController;
  late NoteDocument _noteDocument;
  late int _categoryId;
  DateTime? _scheduledTime;
  DateTime? _endTime;
  late DateTime _date;
  /// Undated backlog / list item before any schedule is set (no wall date in [dateKey]).
  late final bool _startedAsUndatedBacklog;
  /// Non-null only for list-item / Idea mode (3-tab Strike 19 layout).
  TabController? _tabController;

  /// Dated plan mode: Notes / Checklist / schedule & recurrence (Strike 24).
  TabController? _planTabController;
  List<Tag> _availableTags = [];

  bool _tagsLoading = false;
  StreamSubscription<void>? _tagsCatalogSubscription;
  TagCatalogScope get _tagScope => _startedAsUndatedBacklog
      ? TagCatalogScope.list : TagCatalogScope.plan;

  void _readTagsFromCatalog() {
    final tags = DatabaseService.instance.cachedTagsForScope(_tagScope);
    _availableTags = [
      ...tags,
      ..._selectedTags.where((selected) => !tags.any((tag) =>
          tag.pbRecordId != null && selected.pbRecordId != null
              ? tag.pbRecordId == selected.pbRecordId
              : tag.tagId == selected.tagId)),
    ];
  }

  Future<void> _refreshUnknownTags() async {
    final brain = DatabaseService.instance;
    if (brain.tagCatalogKnown || _tagsLoading) return;
    setState(() => _tagsLoading = true);
    await brain.refreshTagCatalog();
    if (!mounted) return;
    setState(() {
      _tagsLoading = false;
      _readTagsFromCatalog();
    });
  }
  bool _notesEditorFocused = false;
  bool _notesReading = false;
  bool _readingScroll(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    final next = n.metrics.pixels > 24;
    if (next != _notesReading) WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _notesReading != next) setState(() => _notesReading = next);
    });
    return false;
  }
  late List<Tag> _selectedTags;
  int? _reminderMinutes;
  late PlanRepeatUi _repeatUi;
  String? _rruleCustomRaw;
  late final TextEditingController _rruleCustomController;
  late final PlanningTask _baselineTask;
  final _planAutosaveGate = EditSheetAutosaveGate(debounce: const Duration(milliseconds: 1500));
  final RecurrenceEditScopeGate _recurrenceScopeGate = RecurrenceEditScopeGate();
  Timer? _titleAssistDebounce;

  bool get _isPersistedPlan => widget.task.planRowIdForBackend.trim().isNotEmpty;
  bool get _baselineIsRecurring => DatabaseService.instance.planningTaskIsRecurringForScope(_baselineTask);

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _baselineTask = widget.task;
    _startedAsUndatedBacklog =
        widget.task.startTime == null && widget.task.dateKey.trim().length < 10;
    if (_startedAsUndatedBacklog) {
      _tabController = TabController(length: 2, vsync: this);
    } else {
      _planTabController = TabController(length: 3, vsync: this);
    }
    _titleController = TextEditingController(text: widget.task.title);
    _noteDocument = NoteDocument.tryParse(
      notesDeltaJson: widget.task.notesDeltaJson,
      notesPlain: widget.task.notesPlain,
      checklist: widget.task.checklist
          .map(
            (item) => <String, dynamic>{
              'text': item['text']?.toString() ?? '',
              'done': item['isDone'] == true || item['done'] == true,
            },
          )
          .toList(),
    );
    _categoryId = widget.task.categoryId;
    _selectedTags = List<Tag>.from(widget.task.tags);
    final recurrenceSource = DatabaseService.instance.planningRecurrenceEditSource(widget.task);
    _reminderMinutes = widget.task.reminderOffset ?? recurrenceSource.reminderOffset;
    _repeatUi = planRepeatUiFromTask(recurrenceSource);
    _rruleCustomRaw = _repeatUi == PlanRepeatUi.custom ? recurrenceSource.rrule?.trim() : null;
    _rruleCustomController = TextEditingController(
      text: _repeatUi == PlanRepeatUi.custom ? (recurrenceSource.rrule?.trim() ?? '') : '',
    );
    _readTagsFromCatalog();
    _tagsCatalogSubscription = DatabaseService.instance.tagsCatalogUpdated.listen((_) {
      if (mounted) setState(_readTagsFromCatalog);
    });
    if (!DatabaseService.instance.tagCatalogKnown) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) unawaited(_refreshUnknownTags());
      });
    }
    // [PlanningTask.startTime] / [endDateTime] from Brain are profile wall components, not UTC.
    _scheduledTime = widget.task.startTime;
    _endTime = widget.task.endDateTime;
    _date =
        planningDateFromKey(widget.task.dateKey) ??
        widget.task.date ??
        DateTime.now();
    _date = DateTime(_date.year, _date.month, _date.day);
  }

  bool get _shouldShowGraduateUi =>
      _startedAsUndatedBacklog && _scheduledTime != null;

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_tagsCatalogSubscription?.cancel());
    if (_isPersistedPlan &&
        !_recurrenceScopeGate.requiresChoice(_baselineIsRecurring)) {
      _planAutosaveGate.flush(() {
        final latest = _buildDraftTask();
        if (latest != null) {
          // Closing the card is also a commit boundary. Keep the newest
          // embedded-note draft in the local Brain immediately, then persist
          // it even though this widget is about to unmount.
          _applyPlanDraftLocally(latest);
          unawaited(_syncPlanDraftToNetwork(latest));
        }
      }, force: _planAutosaveGate.isDirty);
    }
    _titleAssistDebounce?.cancel();
    _planAutosaveGate.dispose();
    _tabController?.dispose();
    _planTabController?.dispose();
    _titleController.dispose();
    _rruleCustomController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.hidden &&
        state != AppLifecycleState.paused &&
        state != AppLifecycleState.detached) {
      return;
    }
    _flushDirtyPlanDraftForLifecycle();
  }

  void _flushDirtyPlanDraftForLifecycle() {
    if (!_isPersistedPlan || !_planAutosaveGate.isDirty) return;
    if (_recurrenceScopeGate.requiresChoice(_baselineIsRecurring)) return;
    _planAutosaveGate.flush(() {
      final latest = _buildDraftTask();
      if (latest == null) return;
      _applyPlanDraftLocally(latest);
      unawaited(_syncPlanDraftToNetwork(latest));
    });
  }

  void _applyFuzzyCategoryFromTitle(String title) {
    final fuzzy = DatabaseService.instance.findCategoryByFuzzyMatch(title);
    if (fuzzy != null && fuzzy.id != _categoryId && mounted) {
      setState(() => _categoryId = fuzzy.id);
      _onPlanFieldChanged(immediate: true);
    }
  }

  void _onTitleChanged(String raw) {
    // Title input owns title/category only. A time selected on the Time View
    // grid may change only through an explicit time control. Debounce fuzzy
    // category matching so typing does not scan the category tree per key.
    _titleAssistDebounce?.cancel();
    _titleAssistDebounce = Timer(const Duration(milliseconds: 450), () {
      if (!mounted) return;
      _applyFuzzyCategoryFromTitle(
        raw.trim().isEmpty ? _titleController.text : raw,
      );
    });
    _onPlanFieldChanged();
  }

  Future<void> _openTagManagerAndReload() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (ctx) => TagSettingsHub(
          tagCreateDomain: _startedAsUndatedBacklog ? 'list' : 'plan',
        ),
      ),
    );
    if (!mounted) return;
    setState(_readTagsFromCatalog);
    if (!DatabaseService.instance.tagCatalogKnown) {
      await _refreshUnknownTags();
    }
  }

  void _toggleTag(Tag t) {
    setState(() {
      final next = List<Tag>.from(_selectedTags);
      final i = next.indexWhere((x) => x.tagId == t.tagId);
      if (i >= 0) {
        next.removeAt(i);
      } else {
        next.add(t);
      }
      _selectedTags = next;
    });
    _onPlanFieldChanged(immediate: true);
  }

  void _applyPlanDraftLocally(PlanningTask draft) {
    if (!_isPersistedPlan) return;
    DatabaseService.instance.applyOptimisticPlanningTask(draft);
    DatabaseService.instance.notifyPlanningRefresh();
  }

  Future<void> _syncPlanDraftToNetwork(PlanningTask draft) async {
    if (!_isPersistedPlan) return;

    // Non-recurring cards must be able to finish autosaving after the edit
    // sheet has already closed. Going through resolve() introduces an async
    // gap and the old mounted check then discarded that final note update.
    final RecurrenceEditScope? scope;
    if (_baselineIsRecurring) {
      scope = await _recurrenceScopeGate.resolve(
        context,
        task: _baselineTask,
        isRecurring: true,
      );
      if (!mounted || scope == null) {
        _planAutosaveGate.markClean();
        return;
      }
    } else {
      scope = RecurrenceEditScope.singleOccurrence;
    }
    final baseline = _baselineTask;
    final anchorShort = DatabaseService.instance.planningAuditAnchorDateKey(
      baseline,
    );
    const minKeyLen = 10;
    final persistInitial = anchorShort.length >= minKeyLen
        ? anchorShort
        : DatabaseService.instance.planningWallScheduleDateKey(baseline);
    final newSk = DatabaseService.instance.planningWallScheduleDateKey(draft);
    final initForPatch = persistInitial.length >= minKeyLen
        ? persistInitial
        : (newSk.length >= minKeyLen ? newSk : '');
    final postponed =
        !draft.isDone &&
        initForPatch.length >= minKeyLen &&
        DatabaseService.instance.planningShouldMarkPostponed(
          anchorKey: initForPatch,
          newScheduleKey: newSk.length >= minKeyLen ? newSk : initForPatch,
        );
    await DatabaseService.instance.updatePlanningTaskWithRecurrenceScope(
      draft.planRowIdForBackend,
      scope: scope,
      planBusinessId: draft.planRowId,
      title: draft.title,
      categoryId: draft.categoryId,
      isDone: draft.isDone,
      notesPlain: draft.notesPlain,
      notesDeltaJson: draft.notesDeltaJson,
      checklist: draft.checklist,
      parentPlanId: draft.parentPlanId,
      startTimeDisplay: draft.startTime,
      endDateTimeDisplay: draft.endDateTime,
      clearEnd: draft.endDateTime == null,
      tags: draft.tags,
      suppressAppSnack: true,
      planInitialDateKey: initForPatch.length >= minKeyLen
          ? initForPatch
          : null,
      planIsPostponed: postponed,
      patchPlanAlarmRecurrence: true,
      planRrule: draft.rrule,
      planReminderOffset: draft.reminderOffset,
      planExceptionDates:
          (draft.rrule != null && draft.rrule!.trim().isNotEmpty)
          ? draft.exceptionDates
          : const <String>[],
      recurrenceInstanceDateKey:
          draft.recurrenceInstanceDateKey ?? baseline.recurrenceInstanceDateKey,
    );
    _planAutosaveGate.markClean();
  }

  void _onPlanFieldChanged({bool immediate = false, bool fromNotes = false}) {
    // New drafts are committed once by the shell on explicit Save. Building a
    // Quill/checklist draft on every keypress is wasted work on web.
    if (!_isPersistedPlan) return;

    // A recurring edit has no persistence scope until the user explicitly
    // presses Save. Keep title/notes/checklist/category/tag/time changes as
    // an in-sheet draft so autosave can never open the recurrence dialog.
    if (_baselineIsRecurring) {
      _planAutosaveGate.markDirty();
      return;
    }

    void applyAndSync(PlanningTask draft) {
      _applyPlanDraftLocally(draft);
      unawaited(_syncPlanDraftToNetwork(draft));
    }

    if (immediate) {
      final draft = _buildDraftTask();
      if (draft == null) return;
      _planAutosaveGate.markDirty();
      _planAutosaveGate.flush(() => applyAndSync(draft));
      return;
    }

    // Text/notes/checklist typing updates the visible field immediately, but
    // coalesces the expensive global optimistic merge + Planning refresh.
    _planAutosaveGate.schedule(() {
      final latest = _buildDraftTask();
      if (latest != null) applyAndSync(latest);
    }, delay: fromNotes ? const Duration(seconds: 15) : null);
  }

  bool _planDraftsSemanticallyEqual(PlanningTask a, PlanningTask b) {
    return a.title == b.title &&
        a.categoryId == b.categoryId &&
        a.dateKey == b.dateKey &&
        a.startTime == b.startTime &&
        a.endDateTime == b.endDateTime &&
        a.notesPlain == b.notesPlain &&
        a.notesDeltaJson == b.notesDeltaJson &&
        jsonEncode(a.checklist) == jsonEncode(b.checklist) &&
        jsonEncode(a.tags.map((t) => t.tagId).toList()) ==
            jsonEncode(b.tags.map((t) => t.tagId).toList()) &&
        a.rrule == b.rrule &&
        a.reminderOffset == b.reminderOffset;
  }


  String _dateKeyFromDate(DateTime d) =>
      '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  String _shortMonth(int month) =>
      month >= 1 && month <= 12 ? kShortMonths[month - 1] : '';

  void _commitSave() => unawaited(_commitSaveAsync());

  Future<void> _commitSaveAsync() async {
    var updated = _buildDraftTask();
    if (updated == null) {
      AppSnack.warning(t(currentLocale.value, 'edit_save_title_required'));
      return;
    }
    if (_isPersistedPlan) {
      final scope = await _recurrenceScopeGate.resolve(
        context,
        task: _baselineTask,
        isRecurring: _baselineIsRecurring,
      );
      if (!mounted || scope == null) return;
      updated = _buildDraftTask();
      if (updated == null) return;
    }
    if (!_baselineIsRecurring) _applyPlanDraftLocally(updated);
    if (_isPersistedPlan) {
      _planAutosaveGate.flush(
        () => unawaited(_syncPlanDraftToNetwork(updated!)),
        force: true,
      );
    }
    AppSnack.changesSaved();
    if (widget.onSaved != null) {
      widget.onSaved!(updated);
    } else {
      Navigator.of(context).pop<PlanningTask?>(updated);
    }
  }

  PlanningTask? _buildDraftTask() {
    final title = _titleController.text.trim();
    if (title.isEmpty) return null;
    final catId = resolvePlanningEditDraftCategoryId(
      draftCategoryId: _categoryId,
      originalTaskCategoryId: widget.task.categoryId,
      existsInTree: DatabaseService.instance.categoryExists(_categoryId),
      knownPairIds: DatabaseService.instance.allCategoryIdPathPairs.map(
        (p) => p.id,
      ),
    );
    final newDateKey = _dateKeyFromDate(_date);
    final List<Map<String, dynamic>> checklist = _noteDocument.blocks
        .where((block) => block.type == NoteBlockType.checklist)
        .map(
          (block) => <String, dynamic>{
            'text': block.effectiveText,
            'isDone': block.checked,
          },
        )
        .where((item) => (item['text'] as String).trim().isNotEmpty)
        .toList();
    if (_repeatUi == PlanRepeatUi.custom) {
      _rruleCustomRaw = _rruleCustomController.text.trim();
    }
    final rruleWire = rruleWireFromRepeatUi(_repeatUi, _rruleCustomRaw);
    final clearR = rruleWire == null;
    final deltaJson = _noteDocument.encode();
    final plainTrimmed = _noteDocument.toPlainText().trim();
    String? notesPlainOut;
    String? notesDeltaJsonOut;
    if (_startedAsUndatedBacklog) {
      notesPlainOut = plainTrimmed.isEmpty ? null : plainTrimmed;
      notesDeltaJsonOut = deltaJson;
    } else {
      notesPlainOut = plainTrimmed.isEmpty ? null : plainTrimmed;
      notesDeltaJsonOut = deltaJson;
    }
    final shouldClear = notesPlainOut == null && _noteDocument.isEmpty;
    return shouldClear
        ? widget.task.copyWith(
            title: title,
            categoryId: catId,
            startTime: _scheduledTime,
            date: _date,
            dateKey: newDateKey,
            endDateTime: _endTime != null
                ? DateTime(
                    _date.year,
                    _date.month,
                    _date.day,
                    _endTime!.hour,
                    _endTime!.minute,
                  )
                : null,
            endDateKey: _endTime != null ? newDateKey : null,
            checklist: checklist,
            clearNotes: true,
            tags: List<Tag>.from(_selectedTags),
            rrule: rruleWire,
            clearRrule: clearR,
            exceptionDates: clearR
                ? const <String>[]
                : List<String>.from(widget.task.exceptionDates),
            reminderOffset: _reminderMinutes,
            clearReminderOffset: _reminderMinutes == null,
          )
        : widget.task.copyWith(
            title: title,
            categoryId: catId,
            startTime: _scheduledTime,
            date: _date,
            dateKey: newDateKey,
            endDateTime: _endTime != null
                ? DateTime(
                    _date.year,
                    _date.month,
                    _date.day,
                    _endTime!.hour,
                    _endTime!.minute,
                  )
                : null,
            endDateKey: _endTime != null ? newDateKey : null,
            checklist: checklist,
            notesPlain: notesPlainOut,
            notesDeltaJson: notesDeltaJsonOut,
            tags: List<Tag>.from(_selectedTags),
            rrule: rruleWire,
            clearRrule: clearR,
            exceptionDates: clearR
                ? const <String>[]
                : List<String>.from(widget.task.exceptionDates),
            reminderOffset: _reminderMinutes,
            clearReminderOffset: _reminderMinutes == null,
          );
  }
  Widget _buildPlanNotes(bool notesEditing) => Focus(
    onFocusChange: (focused) {
      if (!mounted || _notesEditorFocused == focused) return;
      setState(() => _notesEditorFocused = focused);
    },
    child: NotificationListener<ScrollNotification>(onNotification: _readingScroll,
    child: NoteEditorPage(
      task: widget.task,
      inlineKeyboardActive: notesEditing,
      inlineBodyOnly: true,
      initialDocument: _noteDocument,
      onDocumentChanged: (document) {
        _noteDocument = document;
        _onPlanFieldChanged(fromNotes: true);
      },
    )),
  );

  @override
  Widget build(BuildContext context) {
    final dropdownValue = resolveEditFieldCategoryId(
      db: DatabaseService.instance,
      categoryId: _categoryId,
    );
    final kbBottom = MediaQuery.viewInsetsOf(context).bottom;
    final keyboardOpen = kbBottom > 0;
    final notesEditing = _startedAsUndatedBacklog ? keyboardOpen && _notesEditorFocused : _notesEditorFocused;
    final compactChrome = notesEditing;
    final mobileDated =
        !_startedAsUndatedBacklog && MediaQuery.sizeOf(context).width <= 600;
    return Material(
      color: _startedAsUndatedBacklog ? Theme.of(context).colorScheme.surface : NotesFigmaTokens.surfaceCard(context),
      borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
      child: Column(
        children: [
          if (!_startedAsUndatedBacklog)
            EditorV45Title(
              controller: _titleController,
              onChanged: _onTitleChanged,
              onClose: () => Navigator.of(context).pop<PlanningTask?>(null),
              creating: !_isPersistedPlan,
              writing: notesEditing,
              contextLabel: currentLocale.value == 'ru' ? 'Заметка плана' : 'Plan note',
              contextTime: editorV45Range(_scheduledTime, _endTime),
            )
          else
          Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              compactChrome ? 6 : 12,
              16,
              compactChrome ? 4 : 8,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (mobileDated) ...[
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () =>
                        Navigator.of(context).pop<PlanningTask?>(null),
                  ),
                  const SizedBox(width: 8),
                ],
                Expanded(
                  child: TextFormField(
                    controller: _titleController,
                    autofocus: _startedAsUndatedBacklog,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                      fontSize: mobileDated ? 20 : null,
                    ),
                    minLines: 1,
                    maxLines: compactChrome ? 2 : (mobileDated ? 2 : 4),
                    textCapitalization: TextCapitalization.sentences,
                    decoration: InputDecoration(
                      hintText: t(currentLocale.value, 'title_label'),
                      border: InputBorder.none,
                      enabledBorder: InputBorder.none,
                      focusedBorder: InputBorder.none,
                      disabledBorder: InputBorder.none,
                      isDense: true,
                      filled: false,
                      contentPadding: EdgeInsets.zero,
                    ),
                    onChanged: _onTitleChanged,
                  ),
                ),
                if (!mobileDated)
                  IconButton(
                    icon: const Icon(Icons.close_rounded),
                    onPressed: () =>
                        Navigator.of(context).pop<PlanningTask?>(null),
                  ),
              ],
            ),
          ),
          const Divider(height: 1),
          if (!notesEditing && _startedAsUndatedBacklog)
          Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              compactChrome ? 4 : 8,
              16,
              compactChrome ? 2 : 4,
            ),
            child: CategoryTreeFormField(
              value: dropdownValue,
              decoration: InputDecoration(
                labelText: t(currentLocale.value, 'category_label'),
                isDense: mobileDated,
                contentPadding: mobileDated
                    ? const EdgeInsets.symmetric(horizontal: 14, vertical: 12)
                    : null,
              ),
              onChanged: (id) {
                setState(() => _categoryId = id ?? _categoryId);
                _onPlanFieldChanged(immediate: true);
              },
            ),
          ),
          Expanded(
            child: Column(
              children: [
                if (_startedAsUndatedBacklog)
                  Expanded(
                    key: const ValueKey('planning-edit-notes-pane'),
                    child: _buildPlanNotes(notesEditing),
                  ),
                if (!notesEditing && _startedAsUndatedBacklog) ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: SizedBox(
                      height: kAppCompactControlHeight,
                      child: TabBar(
                        controller: _tabController!,
                        isScrollable: true,
                        indicatorSize: TabBarIndicatorSize.tab,
                        labelPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                        ),
                        tabAlignment: TabAlignment.start,
                        padding: EdgeInsets.zero,
                        tabs: [
                          AppCompactTextTab(
                            text: t(currentLocale.value, 'lists_subitems_tab'),
                          ),
                          AppCompactTextTab(
                            text: t(
                              currentLocale.value,
                              'plan_idea_tab_schedule',
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Expanded(
                    child: TabBarView(
                      controller: _tabController!,
                      children: [
                        BacklogSubItemsPanel(
                          parentTask: widget.task,
                          categoryId: _categoryId,
                        ),
                        ListView(
                          padding: EdgeInsets.fromLTRB(
                            16,
                            compactChrome ? 8 : 12,
                            16,
                            compactChrome ? 12 : 24,
                          ),
                          children: [
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                _scheduledTime == null
                                    ? t(currentLocale.value, 'scheduled')
                                    : '${_date.day} ${_shortMonth(_date.month)} ${_date.year}, ${_scheduledTime!.hour.toString().padLeft(2, '0')}:${_scheduledTime!.minute.toString().padLeft(2, '0')}',
                              ),
                              trailing: const Icon(Icons.schedule_rounded),
                              onTap: () async {
                                final initial = DateTime(
                                  _date.year,
                                  _date.month,
                                  _date.day,
                                  _scheduledTime?.hour ?? 9,
                                  _scheduledTime?.minute ?? 0,
                                );
                                final picked = await showAppDateTimePicker(
                                  context,
                                  initial: initial,
                                );
                                if (picked != null && mounted) {
                                  setState(() {
                                    _date = DateTime(
                                      picked.year,
                                      picked.month,
                                      picked.day,
                                    );
                                    _scheduledTime = picked;
                                  });
                                  _onPlanFieldChanged(immediate: true);
                                }
                              },
                            ),
                            const SizedBox(height: 8),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              title: Text(
                                _endTime == null
                                    ? t(currentLocale.value, 'no_end_time')
                                    : '${_endTime!.hour.toString().padLeft(2, '0')}:${_endTime!.minute.toString().padLeft(2, '0')}',
                              ),
                              trailing: const Icon(Icons.schedule_rounded),
                              onTap: () async {
                                final initial = DateTime(
                                  _date.year,
                                  _date.month,
                                  _date.day,
                                  _endTime?.hour ?? 10,
                                  _endTime?.minute ?? 0,
                                );
                                final picked = await showAppDateTimePicker(
                                  context,
                                  initial: initial,
                                );
                                if (picked != null && mounted) {
                                  setState(
                                    () => _endTime = DateTime(
                                      _date.year,
                                      _date.month,
                                      _date.day,
                                      picked.hour,
                                      picked.minute,
                                    ),
                                  );
                                  _onPlanFieldChanged(immediate: true);
                                }
                              },
                            ),
                            const SizedBox(height: 12),
                            DropdownButtonFormField<int?>(
                              initialValue: _reminderMinutes,
                              isExpanded: true,
                              decoration: InputDecoration(
                                labelText: t(
                                  currentLocale.value,
                                  'plan_reminder_label',
                                ),
                              ),
                              items: [
                                DropdownMenuItem<int?>(
                                  value: null,
                                  child: Text(
                                    t(
                                      currentLocale.value,
                                      'plan_reminder_none',
                                    ),
                                  ),
                                ),
                                DropdownMenuItem<int?>(
                                  value: 5,
                                  child: Text(
                                    t(currentLocale.value, 'plan_reminder_5m'),
                                  ),
                                ),
                                DropdownMenuItem<int?>(
                                  value: 15,
                                  child: Text(
                                    t(currentLocale.value, 'plan_reminder_15m'),
                                  ),
                                ),
                                DropdownMenuItem<int?>(
                                  value: 30,
                                  child: Text(
                                    t(currentLocale.value, 'plan_reminder_30m'),
                                  ),
                                ),
                                DropdownMenuItem<int?>(
                                  value: 60,
                                  child: Text(
                                    t(currentLocale.value, 'plan_reminder_1h'),
                                  ),
                                ),
                              ],
                              onChanged: (v) {
                                setState(() => _reminderMinutes = v);
                                _onPlanFieldChanged(immediate: true);
                              },
                            ),
                            const SizedBox(height: 12),
                            DropdownButtonFormField<PlanRepeatUi>(
                              initialValue: _repeatUi,
                              isExpanded: true,
                              decoration: InputDecoration(
                                labelText: t(
                                  currentLocale.value,
                                  'plan_repeat_label',
                                ),
                              ),
                              items: [
                                DropdownMenuItem(
                                  value: PlanRepeatUi.none,
                                  child: Text(
                                    t(currentLocale.value, 'plan_repeat_none'),
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: PlanRepeatUi.daily,
                                  child: Text(
                                    t(currentLocale.value, 'plan_repeat_daily'),
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: PlanRepeatUi.weekdays,
                                  child: Text(
                                    t(
                                      currentLocale.value,
                                      'plan_repeat_weekdays',
                                    ),
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: PlanRepeatUi.weekly,
                                  child: Text(
                                    t(
                                      currentLocale.value,
                                      'plan_repeat_weekly',
                                    ),
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: PlanRepeatUi.monthly,
                                  child: Text(
                                    t(
                                      currentLocale.value,
                                      'plan_repeat_monthly',
                                    ),
                                  ),
                                ),
                                DropdownMenuItem(
                                  value: PlanRepeatUi.yearly,
                                  child: Text(
                                    t(
                                      currentLocale.value,
                                      'plan_repeat_yearly',
                                    ),
                                  ),
                                ),
                                if (_repeatUi == PlanRepeatUi.custom)
                                  DropdownMenuItem(
                                    value: PlanRepeatUi.custom,
                                    child: Text(
                                      t(
                                        currentLocale.value,
                                        'plan_repeat_custom',
                                      ),
                                    ),
                                  ),
                              ],
                              onChanged: (v) {
                                if (v == null) return;
                                setState(() {
                                  _repeatUi = v;
                                  if (v != PlanRepeatUi.custom) {
                                    _rruleCustomRaw = null;
                                    _rruleCustomController.clear();
                                  } else {
                                    _rruleCustomRaw = widget.task.rrule?.trim();
                                    _rruleCustomController.text =
                                        _rruleCustomRaw ?? '';
                                  }
                                });
                                _onPlanFieldChanged(immediate: true);
                              },
                            ),
                            if (_repeatUi == PlanRepeatUi.custom) ...[
                              const SizedBox(height: 12),
                              AppTextField(
                                controller: _rruleCustomController,
                                variant: AppTextFieldVariant.multiline,
                                minLines: 2,
                                maxLines: 5,
                                onChanged: (_) => _onPlanFieldChanged(),
                                labelText: t(currentLocale.value, 'plan_repeat_custom'),
                                ),
                            ],
                          ],
                        ),
                      ],
                    ),
                  ),
                ] else if (!_startedAsUndatedBacklog) ...[
                        EditorV45Collapsible(collapsed: notesEditing || (keyboardOpen && _titleController.text.isNotEmpty),
                        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                        Padding(
                          key: const ValueKey('planning-edit-time-row'),
                          padding: EdgeInsets.fromLTRB(24, 4, 24, _notesReading ? 12 : 18),
                          child: EditorV45TimeCard(
                            compact: _notesReading,
                            start: _scheduledTime,
                            end: _endTime,
                            fallbackDate: _date,
                            onStart: (anchor) async {
                              final initial = DateTime(_date.year, _date.month, _date.day,
                                _scheduledTime?.hour ?? 9, _scheduledTime?.minute ?? 0);
                              final picked = await showAppDateTimePicker(context, initial: initial, sourceRect: anchor,
                                heading: currentLocale.value == 'ru' ? 'Начало' : 'Start');
                              if (picked != null && mounted) {
                                setState(() {
                                  _date = DateTime(picked.year, picked.month, picked.day);
                                  _scheduledTime = picked;
                                });
                                _onPlanFieldChanged(immediate: true);
                              }
                            },
                            onEnd: (anchor) async {
                              final initial = DateTime(_date.year, _date.month, _date.day,
                                _endTime?.hour ?? 10, _endTime?.minute ?? 0);
                              final picked = await showAppDateTimePicker(context, initial: initial, sourceRect: anchor,
                                heading: currentLocale.value == 'ru' ? 'Окончание' : 'End');
                              if (picked != null && mounted) {
                                setState(() => _endTime = DateTime(_date.year, _date.month, _date.day,
                                  picked.hour, picked.minute));
                                _onPlanFieldChanged(immediate: true);
                              }
                            },
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: EditorV45CategoryRow(
                            value: dropdownValue,
                            display: CategoryTreeSource.exists(dropdownValue)
                                ? CategoryTreeSource.pathLabel(dropdownValue)
                                : t(currentLocale.value, 'category_label'),
                            onChanged: (id) {
                              setState(() => _categoryId = id);
                              _onPlanFieldChanged(immediate: true);
                            },
                          ),
                        ),
                        Padding(
                          key: const ValueKey('planning-edit-tag-strip'),
                          padding: const EdgeInsets.fromLTRB(24, 0, 24, 16),
                          child: SizedBox(
                            height: 50,
                            child: _tagsLoading && _availableTags.isEmpty
                                ? Center(
                                    child: SizedBox(
                                      width: 22,
                                      height: 22,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Theme.of(
                                          context,
                                        ).colorScheme.primary,
                                      ),
                                    ),
                                  )
                                : _availableTags.isEmpty && !DatabaseService.instance.tagCatalogKnown
                                ? Align(
                                    alignment: AlignmentDirectional.centerStart,
                                    child: OutlinedButton.icon(
                                      onPressed: _refreshUnknownTags,
                                      icon: const Icon(Icons.refresh),
                                      label: Text(t(currentLocale.value, 'tag_catalog_unavailable')),
                                    ),
                                  )
                                : _availableTags.isEmpty
                                ? Align(
                                    alignment: AlignmentDirectional.centerStart,
                                    child: OutlinedButton.icon(
                                      onPressed: _openTagManagerAndReload,
                                      icon: const Icon(
                                        Icons.add_rounded,
                                        size: 20,
                                      ),
                                      label: Text(
                                        t(
                                          currentLocale.value,
                                          'tags_empty_create_first',
                                        ),
                                      ),
                                    ),
                                  )
                                : TagQuickPickStrip(
                                    tags: _availableTags,
                                    selected: _selectedTags,
                                    onToggle: _toggleTag,
                                    variant: CategoryChipVariant.largePicker,
                                    editorInteraction: true,
                                  ),
                          ),
                        ),
                        Padding(
                          key: const ValueKey('planning-edit-primary-tabs'),
                          padding: const EdgeInsets.symmetric(horizontal: 24),
                          child: SizedBox(
                            height: kAppCompactControlHeight,
                            child: TabBar(
                              controller: _planTabController!,
                              isScrollable: true,
                              indicatorSize: TabBarIndicatorSize.tab,
                              labelPadding: const EdgeInsets.only(right: 15), labelStyle: const TextStyle(fontWeight: FontWeight.w600), unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w500),
                              tabAlignment: TabAlignment.start,
                              padding: EdgeInsets.zero,
                              tabs: [
                                AppCompactTextTab(fontSize: 15, inheritWeight: true,
                                  text: t(currentLocale.value, 'notes_tab'),
                                ),
                                AppCompactTextTab(fontSize: 15, inheritWeight: true,
                                  text: t(
                                    currentLocale.value,
                                    'plan_repeat_label',
                                  ),
                                ),
                                AppCompactTextTab(fontSize: 15, inheritWeight: true,
                                  text: t(
                                    currentLocale.value,
                                    'plan_parallel_plans_tab',
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        ])),
                        Expanded(
                          key: const ValueKey('planning-edit-tab-content'),
                          child: EditorV45ActionOverlay(visible: !notesEditing && !keyboardOpen,
                            actions: EditorV45Actions(
                              key: const ValueKey('planning-edit-action-bar'),
                              primaryLabel: _isPersistedPlan ? (currentLocale.value == 'ru' ? 'Закрыть' : 'Close') : (currentLocale.value == 'ru' ? 'Создать план' : 'Create plan'),
                              onPrimary: _commitSave,
                              onCancel: _isPersistedPlan ? null : () => Navigator.of(context).pop<PlanningTask?>(null),
                              onDelete: !_isPersistedPlan || widget.onDelete == null ? null : () { widget.onDelete!(widget.task); Navigator.of(context).pop<PlanningTask?>(null); },
                            ),
                            content: TabBarView(
                            controller: _planTabController!,
                            children: [
                              KeyedSubtree(
                                key: const ValueKey('planning-edit-notes-pane'),
                                child: _buildPlanNotes(notesEditing),
                              ),
                              ListView(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  12,
                                  16,
                                  110,
                                ),
                                children: [
                                  DropdownButtonFormField<int?>(
                                    initialValue: _reminderMinutes,
                                    isExpanded: true,
                                    decoration: InputDecoration(
                                      labelText: t(
                                        currentLocale.value,
                                        'plan_reminder_label',
                                      ),
                                    ),
                                    items: [
                                      DropdownMenuItem<int?>(
                                        value: null,
                                        child: Text(
                                          t(
                                            currentLocale.value,
                                            'plan_reminder_none',
                                          ),
                                        ),
                                      ),
                                      DropdownMenuItem<int?>(
                                        value: 5,
                                        child: Text(
                                          t(
                                            currentLocale.value,
                                            'plan_reminder_5m',
                                          ),
                                        ),
                                      ),
                                      DropdownMenuItem<int?>(
                                        value: 15,
                                        child: Text(
                                          t(
                                            currentLocale.value,
                                            'plan_reminder_15m',
                                          ),
                                        ),
                                      ),
                                      DropdownMenuItem<int?>(
                                        value: 30,
                                        child: Text(
                                          t(
                                            currentLocale.value,
                                            'plan_reminder_30m',
                                          ),
                                        ),
                                      ),
                                      DropdownMenuItem<int?>(
                                        value: 60,
                                        child: Text(
                                          t(
                                            currentLocale.value,
                                            'plan_reminder_1h',
                                          ),
                                        ),
                                      ),
                                    ],
                                    onChanged: (v) {
                                      setState(() => _reminderMinutes = v);
                                      _onPlanFieldChanged(immediate: true);
                                    },
                                  ),
                                  const SizedBox(height: 12),
                                  DropdownButtonFormField<PlanRepeatUi>(
                                    initialValue: _repeatUi,
                                    isExpanded: true,
                                    decoration: InputDecoration(
                                      labelText: t(
                                        currentLocale.value,
                                        'plan_repeat_label',
                                      ),
                                    ),
                                    items: [
                                      DropdownMenuItem(
                                        value: PlanRepeatUi.none,
                                        child: Text(
                                          t(
                                            currentLocale.value,
                                            'plan_repeat_none',
                                          ),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: PlanRepeatUi.daily,
                                        child: Text(
                                          t(
                                            currentLocale.value,
                                            'plan_repeat_daily',
                                          ),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: PlanRepeatUi.weekdays,
                                        child: Text(
                                          t(
                                            currentLocale.value,
                                            'plan_repeat_weekdays',
                                          ),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: PlanRepeatUi.weekly,
                                        child: Text(
                                          t(
                                            currentLocale.value,
                                            'plan_repeat_weekly',
                                          ),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: PlanRepeatUi.monthly,
                                        child: Text(
                                          t(
                                            currentLocale.value,
                                            'plan_repeat_monthly',
                                          ),
                                        ),
                                      ),
                                      DropdownMenuItem(
                                        value: PlanRepeatUi.yearly,
                                        child: Text(
                                          t(
                                            currentLocale.value,
                                            'plan_repeat_yearly',
                                          ),
                                        ),
                                      ),
                                      if (_repeatUi == PlanRepeatUi.custom)
                                        DropdownMenuItem(
                                          value: PlanRepeatUi.custom,
                                          child: Text(
                                            t(
                                              currentLocale.value,
                                              'plan_repeat_custom',
                                            ),
                                          ),
                                        ),
                                    ],
                                    onChanged: (v) {
                                      if (v == null) return;
                                      setState(() {
                                        _repeatUi = v;
                                        if (v != PlanRepeatUi.custom) {
                                          _rruleCustomRaw = null;
                                          _rruleCustomController.clear();
                                        } else {
                                          _rruleCustomRaw = widget.task.rrule
                                              ?.trim();
                                          _rruleCustomController.text =
                                              _rruleCustomRaw ?? '';
                                        }
                                      });
                                      _onPlanFieldChanged(immediate: true);
                                    },
                                  ),
                                  if (_repeatUi == PlanRepeatUi.custom) ...[
                                    const SizedBox(height: 12),
                                    AppTextField(
                                      controller: _rruleCustomController,
                                      variant: AppTextFieldVariant.multiline,
                                      minLines: 2,
                                      maxLines: 5,
                                      onChanged: (_) => _onPlanFieldChanged(),
                                      labelText: t(currentLocale.value, 'plan_repeat_custom'),
                                      ),
                                  ],
                                ],
                              ),
                              Padding(padding: const EdgeInsets.only(bottom: 100), child: BacklogSubItemsPanel(
                                parentTask: widget.task,
                                categoryId: _categoryId,
                              )),
                            ],
                          )),
                        ),
                ],
                if (_shouldShowGraduateUi)
                  Padding(
                    padding: EdgeInsets.fromLTRB(
                      16,
                      0,
                      16,
                      notesEditing ? 4 : 8,
                    ),
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        t(currentLocale.value, 'plan_graduate_warning'),
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                if (!notesEditing && _startedAsUndatedBacklog)
                  SafeArea(
                    key: const ValueKey('planning-edit-action-bar'),
                    top: false,
                    minimum: const EdgeInsets.only(bottom: 4),
                    child: Container(
                      decoration: mobileDated
                          ? BoxDecoration(
                              color: Theme.of(context).colorScheme.surface,
                              border: Border(
                                top: BorderSide(
                                  color: Theme.of(context)
                                      .colorScheme
                                      .outlineVariant
                                      .withValues(alpha: 0.45),
                                ),
                              ),
                            )
                          : null,
                      padding: EdgeInsets.fromLTRB(
                        kPlanningEditActionBarPadH,
                        mobileDated ? 8 : kPlanningEditActionBarPadV,
                        kPlanningEditActionBarPadH,
                        mobileDated ? 6 : kPlanningEditActionBarBottomPad,
                      ),
                      child: Row(
                        children: [
                          if (widget.onDelete != null)
                            TextButton(
                              onPressed: () {
                                widget.onDelete!(widget.task);
                                Navigator.of(context).pop<PlanningTask?>(null);
                              },
                              child: Text(
                                t(currentLocale.value, 'delete'),
                                style: TextStyle(
                                  color: Theme.of(context).colorScheme.error,
                                ),
                              ),
                            ),
                          const Spacer(),
                          TextButton(
                            onPressed: () =>
                                Navigator.of(context).pop<PlanningTask?>(null),
                            child: Text(t(currentLocale.value, 'cancel')),
                          ),
                          const SizedBox(width: 8),
                          FilledButton(
                            onPressed: _commitSave,
                            child: Text(
                              t(
                                currentLocale.value,
                                _shouldShowGraduateUi
                                    ? 'plan_graduate_from_idea'
                                    : 'save',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
