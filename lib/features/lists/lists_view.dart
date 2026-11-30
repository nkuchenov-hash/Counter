// ---------------------------------------------------------------------------
// LISTS / BACKLOG — Undated plans ([PlanningTask.startTime] == null). UI_ISOLATION.
// ---------------------------------------------------------------------------
import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;
import 'package:counter/core/app_snackbar.dart';
import 'package:counter/core/shell_layout_state.dart';
import 'package:counter/core/widgets/global_app_header.dart';
import 'package:counter/core/widgets/app_icon_button.dart';
import 'package:counter/data/database_service.dart';
import 'package:counter/data/models.dart';
import 'package:counter/data/smart_input_parser.dart';
import 'package:counter/core/tag_contrast.dart';
import 'package:counter/features/profile/tag_manager_page.dart';
import 'package:counter/core/widgets/chip_component.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:counter/core/widgets/app_loading.dart';
import 'package:counter/core/widgets/app_state_views.dart';
import 'package:counter/features/lists/lists_card.dart';
import 'package:counter/features/lists/notes_library_preferences.dart';
import 'package:counter/features/lists/lists_export.dart';
import 'package:counter/features/lists/lists_bulk_actions.dart';
import 'package:counter/features/lists/lists_empty_state.dart';
import 'package:counter/features/lists/lists_filters.dart';
import 'package:counter/features/notes/notes_glm_surface.dart';
import 'package:counter/features/notes/widgets/notes_library_production_shell.dart';
import 'package:counter/features/notes/note_editor_page.dart';
import 'package:counter/features/notes/widgets/note_card.dart';
import 'package:counter/features/notes/widgets/notes_library_body.dart';
/// Backlog screen: grouped headers by category path, Done + Delete, inline add.
class ListsPage extends StatefulWidget {
  const ListsPage({
    super.key,
    this.selectedDate,
    this.onDateChanged,
    this.onEditTask,
  });
  /// Wall day for the unified global header (Lists content stays backlog / undated).
  final DateTime? selectedDate;
  final ValueChanged<DateTime>? onDateChanged;
  /// Opens the shared planning task editor ([ActivityDetailSheet]).
  final ValueChanged<PlanningTask>? onEditTask;
  @override
  State<ListsPage> createState() => _ListsPageState();
}
class _ListsPageState extends State<ListsPage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;
  static const String _prefsKeyListsCategoryId = 'last_lists_category_id';
  static const String _prefsKeyChipMode = 'list_chip_mode';
  static const String _prefsKeyPinnedIds = 'list_pinned_ids';
  static const String _legacyPrefsKeyPinnedListChipIds = 'pinned_list_chip_ids';
  /// Full backlog snapshot for frequency-based chips (same rules as [fetchBacklogPlans] with no filter).
  List<PlanningTask> _allBacklogForFrequency = [];
  bool _loading = true;
  int? _filterCategoryId;
  String? _filterTagPbId;
  List<Tag> _listTagsForFilter = const [];
  /// `'manual'` = user-pinned IDs; `'frequent'` = top categories by local backlog counts.
  String _chipMode = 'frequent';
  /// Manual mode: category IDs persisted under [_prefsKeyPinnedIds].
  List<int> _pinnedChipIds = [];
  StreamSubscription<void>? _planRefreshSub;
  StreamSubscription<void>? _notesRecordRefreshSub;
  String _noteOriginFilter = 'all';
  bool _sortNotesByEvent = false;
  StreamSubscription<void>? _tagsCatalogSub;
  final ScrollController _chipBarScrollController = ScrollController();
  final ScrollController _tagFilterScrollController = ScrollController();
  static const double _kShellBulkBarReservePx = 56;
  static const String _kOptimisticPurgeDateKey = '2099-12-31';
  late final TextEditingController _inlineController;
  final FocusNode _inlineFocus = FocusNode();
  bool _listsSelectMode = false;
  final Set<String> _selectedListKeys = <String>{};
  bool _listsArchiveSectionExpanded = true;
  // Notes library search (local, in-memory; filters the displayed snapshot).
  String _notesSearchQuery = '';
  final TextEditingController _notesSearchController = TextEditingController();
  final FocusNode _notesSearchFocus = FocusNode();
  // GLM Notes v3 library view preferences.
  NotesLibraryView _notesView = NotesLibraryView.grid;
  bool _notesCheckboxesOn = false;
  bool _creatingNote = false;
  /// Stable key for backlog rows (matches Planning bulk selection).
  static String _listKey(PlanningTask t) {
    final p = t.planRowIdForBackend.trim();
    if (p.isNotEmpty) return p;
    return 'plan-fallback-${t.id}-${t.order}-${t.dateKey}-${t.categoryId}-${t.title}';
  }

  /// Brain SSOT + optional list-tag filter (Phase 1 overlay).
  List<PlanningTask> get _displayFlat {
    final db = DatabaseService.instance;
    var out = db.getNotesLibrarySnapshot(categoryId: _filterCategoryId);
    if (_noteOriginFilter != 'all') {
      out = out.where((task) => task.noteOrigin == _noteOriginFilter).toList();
    }
    final tagId = _filterTagPbId?.trim() ?? '';
    if (tagId.isNotEmpty) {
      out = [
        for (final t in out)
          if (t.tags.any((tag) => (tag.pbRecordId ?? '').trim() == tagId)) t,
      ];
    }
    return out;
  }

  /// [Notes Library] local search over the current snapshot. Matches title +
  /// notes_plain. Empty query returns the input unchanged.
  List<PlanningTask> _applyNotesSearch(List<PlanningTask> in_) {
    final q = _notesSearchQuery.trim().toLowerCase();
    if (q.isEmpty) return in_;
    final db = DatabaseService.instance;
    return [
      for (final t in in_)
        if (t.title.toLowerCase().contains(q) ||
            (t.notesPlain ?? '').toLowerCase().contains(q) ||
            db.parseNoteDocument(t).blocks.any(
              (b) => b.hasText && b.text.toLowerCase().contains(q),
            ) ||
            t.tags.any((tag) => tag.name.toLowerCase().contains(q)))
          t,
    ];
  }

  Future<void> _loadNotesLibraryPrefs() async {
    // Shared preference notifiers update this page through existing listeners.
    try { await NotesLibraryPreferences.load(); } catch (_) {}
  }
  Future<void> _persistNotesView(NotesLibraryView v) async {
    try {
      await NotesLibraryPreferences.select(
          v == NotesLibraryView.grid ? 'grid' : 'list');
    } catch (_) {}
  }
  void _onSharedNotesViewChanged() {
    final view = NotesLibraryPreferences.mode.value == 'list'
        ? NotesLibraryView.list : NotesLibraryView.grid;
    if (mounted && _notesView != view) setState(() => _notesView = view);
  }
  void _onSharedCheckboxModeChanged() {
    final enabled = NotesLibraryPreferences.checkboxMode.value;
    if (mounted && _notesCheckboxesOn != enabled) {
      setState(() => _notesCheckboxesOn = enabled);
    }
  }

  Future<void> _persistNotesCheckboxMode(bool on) async {
    try {
      await NotesLibraryPreferences.setCheckboxMode(on);
    } catch (_) {
      if (mounted) {
        setState(() => _notesCheckboxesOn =
            NotesLibraryPreferences.checkboxMode.value);
      }
    }
  }
  /// GLM v3 sort: unfinished first, pinned first, updated desc, stable fallback.
  void _notesLibrarySort(List<PlanningTask> list) {
    if (_notesCheckboxesOn) return;
    final db = DatabaseService.instance;
    list.sort((a, b) {
      final ad = !a.isLinkedNote && a.isDone;
      final bd = !b.isLinkedNote && b.isDone;
      if (ad != bd) return ad ? 1 : -1;
      final ap = db.isNotePinned(a);
      final bp = db.isNotePinned(b);
      if (ap != bp) return ap ? -1 : 1;
      if (_sortNotesByEvent) {
        final ae = a.noteEventDate;
        final be = b.noteEventDate;
        if (ae != null && be != null) {
          final eventOrder = ae.compareTo(be);
          if (eventOrder != 0) return eventOrder;
        } else if (ae != null) {
          return -1;
        } else if (be != null) {
          return 1;
        }
      }
      final am = db.parseNoteDocument(a).meta;
      final bm = db.parseNoteDocument(b).meta;
      final au = am.updatedAt ?? a.updatedAt ?? a.createdAt;
      final bu = bm.updatedAt ?? b.updatedAt ?? b.createdAt;
      if (au != null && bu != null) return bu.compareTo(au);
      if (au != null) return -1;
      if (bu != null) return 1;
      return _sortTasks(a, b);
    });
  }

  void _openNoteEditor(PlanningTask task) {
    unawaited(
      showNoteEditorPage(
        context: context,
        task: task,
        onClosed: _applyBacklogFromBrainSnapshot,
      ),
    );
  }

  void _syncListsShellFabBulkReserve() {
    if (!mounted) {
      return;
    }
    final shell = ShellLayoutScope.read(context, listen: false);
    if (shell.primaryTabIndex != 3) {
      return;
    }
    final show = _filterCategoryId != null && _selectedListKeys.isNotEmpty;
    final next = show ? _kShellBulkBarReservePx : 0.0;
    shell.setFabBottomReservePx(next);
  }

  void _exitListsSelectMode() {
    setState(() {
      _listsSelectMode = false;
      _selectedListKeys.clear();
    });
    _syncListsShellFabBulkReserve();
  }

  void _toggleListKey(String key) {
    setState(() {
      if (_selectedListKeys.contains(key)) {
        _selectedListKeys.remove(key);
      } else {
        _selectedListKeys.add(key);
      }
    });
    _syncListsShellFabBulkReserve();
  }

  void _toggleSelectAllVisibleLists(List<PlanningTask> visible) {
    if (visible.isEmpty) return;
    setState(() {
      if (_allVisibleListsSelected(visible)) {
        for (final t in visible) {
          _selectedListKeys.remove(_listKey(t));
        }
      } else {
        for (final t in visible) {
          _selectedListKeys.add(_listKey(t));
        }
      }
    });
    _syncListsShellFabBulkReserve();
  }

  bool _allVisibleListsSelected(List<PlanningTask> visible) {
    if (visible.isEmpty) return false;
    for (final t in visible) {
      if (!_selectedListKeys.contains(_listKey(t))) return false;
    }
    return true;
  }

  List<PlanningTask> _tasksMatchingSelectedKeys(List<PlanningTask> display) {
    final out = <PlanningTask>[];
    for (final t in display) {
      if (_selectedListKeys.contains(_listKey(t))) out.add(t);
    }
    return out;
  }

  Future<void> _listsBulkDelete(List<PlanningTask> display) async {
    final tasks = _tasksMatchingSelectedKeys(display);
    if (tasks.isEmpty) return;
    final ids = <String>[];
    final db = DatabaseService.instance;
    final backups = <PlanningTask>[];
    for (final task in tasks.where((t) => t.isLinkedNote)) {
      await db.deleteNote(task.planRowIdForBackend);
    }
    if (!mounted) return;
    for (final t in tasks.where((t) => !t.isLinkedNote)) {
      if (t.planRowIdForBackend.startsWith('optimistic-')) {
        db.clearOptimisticPlanningForPlanRow(t.planRowIdForBackend);
        continue;
      }
      final pid = t.planRowIdForBackend.trim();
      if (pid.isNotEmpty) ids.add(pid);
      backups.add(t);
      db.applyOptimisticPlanningTask(
        t.copyWith(dateKey: _kOptimisticPurgeDateKey),
      );
    }
    if (ids.isEmpty) {
      db.notifyPlanningRefresh(scheduleNetworkRefresh: false);
      setState(() {});
      _exitListsSelectMode();
      return;
    }
    db.notifyPlanningRefresh(scheduleNetworkRefresh: false);
    setState(() {});
    final ok = await db.deletePlanningTasksBulk(ids);
    if (!ok && mounted) {
      for (final t in backups) {
        db.applyOptimisticPlanningTask(t);
      }
      db.notifyPlanningRefresh(scheduleNetworkRefresh: false);
      setState(() {});
      AppSnack.failed();
    }
    if (mounted) _exitListsSelectMode();
  }

  Widget? _listsBulkBottomBar(
    BuildContext context,
    ColorScheme scheme,
    List<PlanningTask> display,
  ) {
    if (_selectedListKeys.isEmpty) return null;
    return ListsBulkBottomBar(
      locale: currentLocale.value,
      selectedCount: _selectedListKeys.length,
      onEdit: () => _openListsBulkEditFirst(display),
      onDelete: () => unawaited(_listsBulkDelete(display)),
    );
  }

  @override
  void initState() {
    super.initState();
    _inlineController = TextEditingController();
    NotesLibraryPreferences.mode.addListener(_onSharedNotesViewChanged);
    NotesLibraryPreferences.checkboxMode.addListener(_onSharedCheckboxModeChanged);
    NotesLibraryPreferences.categoryBarRequests.addListener(
      _onCategoryBarRequested,
    );
    final db = DatabaseService.instance;
    _planRefreshSub = db.planningRefreshNotifications.listen((_) {
      if (!mounted) return;
      _applyBacklogFromBrainSnapshot();
      unawaited(_reloadFromNetwork());
    });
    _notesRecordRefreshSub = db.timeUpdates.listen((_) {
      if (mounted) _applyBacklogFromBrainSnapshot();
    });
    _tagsCatalogSub = db.tagsCatalogUpdated.listen((_) {
      if (!mounted) return;
      unawaited(_loadListTagsForFilter());
    });
    unawaited(_bootstrap());
  }

  Future<void> _loadListTagsForFilter() async {
    final tags = await DatabaseService.instance.fetchTagsForCurrentUser(
      scope: TagCatalogScope.list,
    );
    if (!mounted) return;
    setState(() => _listTagsForFilter = tags);
  }

  void _applyBacklogFromBrainSnapshot() {
    final db = DatabaseService.instance;
    setState(() {
      _allBacklogForFrequency = db.getNotesLibrarySnapshot();
      _loading = false;
    });
  }

  Future<void> _bootstrap() async {
    await _loadPersistedFilter();
    await _loadChipModeAndPinnedIds();
    await _loadNotesLibraryPrefs();
    await _maybeMigrateListTagsPrefToUserScope();
    await _loadListTagsForFilter();
    if (!mounted) return;
    await _reload();
  }

  /// One-time: legacy global prefs key → auth-scoped prefs via [DatabaseService.persistShowListTagsOnCards].
  Future<void> _maybeMigrateListTagsPrefToUserScope() async {
    final prefs = await SharedPreferences.getInstance();
    const legacyGlobal = 'lists_show_tags_on_cards';
    final legacyVal = prefs.getBool(legacyGlobal);
    if (legacyVal == null) return;
    try {
      await DatabaseService.instance.persistShowListTagsOnCards(legacyVal);
      await prefs.remove(legacyGlobal);
    } catch (_) {
      // Auth not ready yet; retry on next Lists open.
    }
  }

  void _showListsRadialMenu(
    BuildContext anchorContext,
    PlanningTask task,
    String listKey,
  ) {
    final box = anchorContext.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    _showListsRadialMenuAt(rect.center, task, listKey);
  }

  void _showListsRadialMenuAt(
    Offset anchorCenter,
    PlanningTask task,
    String listKey,
  ) {
    if (task.isLinkedNote) {
      final loc = currentLocale.value;
      unawaited(showModalBottomSheet<void>(
        context: context,
        builder: (ctx) => SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: Text(loc == 'ru' ? 'Открыть заметку' : 'Open note'),
                onTap: () { Navigator.pop(ctx); _openNoteEditor(task); },
              ),
              ListTile(
                leading: const Icon(Icons.push_pin_outlined),
                title: Text(loc == 'ru' ? 'Закрепить / открепить' : 'Pin / unpin'),
                onTap: () {
                  Navigator.pop(ctx);
                  DatabaseService.instance.toggleNotePin(task.planRowIdForBackend);
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete_outline),
                title: Text(loc == 'ru' ? 'Удалить заметку' : 'Delete note'),
                onTap: () { Navigator.pop(ctx); unawaited(_confirmAndDelete(task)); },
              ),
            ],
          ),
        ),
      ));
      return;
    }
    final overlay = Overlay.maybeOf(context);
    if (overlay == null) return;
    late OverlayEntry entry;
    void dismiss() {
      entry.remove();
    }

    entry = OverlayEntry(
      builder: (ctx) {
        return ListsSemicircleMenuOverlay(
          anchorCenter: anchorCenter,
          onDismiss: dismiss,
          isPinned: DatabaseService.instance.isNotePinned(task),
          isDone: task.isDone,
          onTogglePin: () {
            dismiss();
            DatabaseService.instance.toggleNotePin(task.planRowIdForBackend);
            setState(() {});
          },
          onToggleDone: () {
            dismiss();
            DatabaseService.instance.toggleNoteDone(task.planRowIdForBackend);
            setState(() {});
          },
          onEdit: () {
            dismiss();
            widget.onEditTask?.call(task);
          },
          onSelect: () {
            dismiss();
            setState(() {
              _listsSelectMode = true;
              _selectedListKeys.add(listKey);
            });
            _syncListsShellFabBulkReserve();
          },
          onDelete: () {
            dismiss();
            unawaited(_confirmAndDelete(task));
          },
        );
      },
    );
    overlay.insert(entry);
  }

  Future<void> _loadPersistedFilter() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getInt(_prefsKeyListsCategoryId);
    if (!mounted) return;
    setState(() {
      if (raw != null &&
          raw >= 0 &&
          DatabaseService.instance.categoryExists(raw)) {
        _filterCategoryId = raw;
      }
    });
  }

  Future<void> _loadChipModeAndPinnedIds() async {
    final prefs = await SharedPreferences.getInstance();
    final modeRaw = prefs.getString(_prefsKeyChipMode)?.trim().toLowerCase();
    final mode = (modeRaw == 'manual' || modeRaw == 'frequent')
        ? modeRaw!
        : 'frequent';

    var rawPinned = prefs.getString(_prefsKeyPinnedIds);
    if (rawPinned == null || rawPinned.isEmpty) {
      rawPinned = prefs.getString(_legacyPrefsKeyPinnedListChipIds);
      if (rawPinned != null && rawPinned.isNotEmpty) {
        await prefs.setString(_prefsKeyPinnedIds, rawPinned);
      }
    }

    final pinned = _decodePinnedIdsList(rawPinned);
    if (!mounted) return;
    setState(() {
      _chipMode = mode;
      _pinnedChipIds = pinned;
    });
  }

  List<int> _decodePinnedIdsList(String? raw) {
    if (raw == null || raw.isEmpty) return [];
    try {
      final decoded = jsonDecode(raw);
      if (decoded is! List) return [];
      return _sanitizeCategoryIdsForChips(decoded);
    } catch (_) {
      return [];
    }
  }

  List<int> _sanitizeCategoryIdsForChips(List<dynamic> decoded) {
    final ids = <int>[];
    for (final e in decoded) {
      final id = e is int ? e : int.tryParse(e.toString());
      if (id != null) ids.add(id);
    }
    return _sanitizeIntCategoryIds(ids);
  }

  List<int> _sanitizeIntCategoryIds(List<int> ids) {
    final db = DatabaseService.instance;
    final out = <int>[];
    for (final id in ids) {
      if (!db.categoryExists(id)) continue;
      out.add(id);
    }
    return out;
  }

  Future<void> _persistPinnedChipIds(List<int> ids) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKeyPinnedIds, jsonEncode(ids));
  }

  Future<void> _persistChipMode(String mode) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_prefsKeyChipMode, mode);
  }

  Future<void> _persistFilterCategoryId(int? id) async {
    final prefs = await SharedPreferences.getInstance();
    if (id == null) {
      await prefs.remove(_prefsKeyListsCategoryId);
    } else {
      await prefs.setInt(_prefsKeyListsCategoryId, id);
    }
  }

  /// Default category when filter is "All" (any node, not leaf-only).
  int? _defaultCategoryWhenFilterAll() {
    final db = DatabaseService.instance;
    final d = db.defaultCategoryId;
    if (d != null && db.categoryExists(d)) {
      return d;
    }
    final pairs = db.allCategoryIdPathPairs;
    if (pairs.isEmpty) return null;
    return pairs.first.id;
  }

  /// New backlog row uses the active filter category, or [ _defaultCategoryWhenFilterAll ] when "All".
  int? _effectiveCategoryIdForNewTask() {
    final fid = _filterCategoryId;
    final db = DatabaseService.instance;
    if (fid != null && db.categoryExists(fid)) {
      return fid;
    }
    return _defaultCategoryWhenFilterAll();
  }

  /// Counts [categoryId] on undated backlog tasks (server snapshot + optimistic inline rows).
  List<int> _computeTopFrequentCategoryIds({int maxN = 5}) {
    final counts = <int, int>{};
    for (final t in _allBacklogForFrequency) {
      counts[t.categoryId] = (counts[t.categoryId] ?? 0) + 1;
    }
    final entries = counts.entries.toList()
      ..sort((a, b) {
        final byCount = b.value.compareTo(a.value);
        if (byCount != 0) return byCount;
        return a.key.compareTo(b.key);
      });
    final db = DatabaseService.instance;
    final out = <int>[];
    for (final e in entries) {
      if (out.length >= maxN) break;
      if (!db.categoryExists(e.key)) continue;
      out.add(e.key);
    }
    return out;
  }

  List<int> _chipIdsForBar() { final List<int> raw;
    if (_chipMode == 'frequent') {
      raw = _computeTopFrequentCategoryIds(maxN: 5);
    } else {
      raw = List<int>.from(_pinnedChipIds);
    }
    return notesStableTabIds(_sanitizeIntCategoryIds(raw), _filterCategoryId);
  }

  List<Tag> _tagsForFilterBar() {
    final tags = [
      for (final t in _listTagsForFilter)
        if (TagCatalogScope.list.matchesTag(t)) t,
    ];
    final active = _filterTagPbId?.trim() ?? '';
    if (active.isEmpty) return tags;
    final idx = tags.indexWhere((t) => (t.pbRecordId ?? '').trim() == active);
    if (idx <= 0) return tags;
    final picked = tags[idx];
    return [picked, ...tags.where((t) => t != picked)];
  }

  void _scrollChipBarToStart() {
    for (final c in [_chipBarScrollController, _tagFilterScrollController]) {
      if (!c.hasClients) continue;
      unawaited(
        c.animateTo(
          0,
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
        ),
      );
    }
  }

  void _onFilterChanged(int? id) {
    setState(() {
      _filterCategoryId = id;
      _listsSelectMode = false;
      _selectedListKeys.clear();
    });
    unawaited(_persistFilterCategoryId(id));
  }

  void _onTagFilterChanged(String? tagPbId) {
    final next = tagPbId?.trim();
    setState(() {
      _filterTagPbId = (next == null || next.isEmpty) ? null : next;
      _listsSelectMode = false;
      _selectedListKeys.clear();
    });
    _scrollChipBarToStart();
  }

  void _onCategoryBarRequested() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_openChipBarSettingsSheet());
    });
  }

  Future<void> _openChipBarSettingsSheet() async {
    await showListsChipBarSettingsSheet(
      context: context,
      locale: currentLocale.value,
      initialChipMode: _chipMode,
      initialPinnedChipIds: _pinnedChipIds,
      filterCategoryId: _filterCategoryId,
      displayFlat: _displayFlat,
      applyCompletionLayout: _listsApplyCompletionLayout,
      sanitizeCategoryIds: _sanitizeIntCategoryIds,
      persistChipMode: _persistChipMode,
      persistPinnedChipIds: _persistPinnedChipIds,
      onSaved: (mode, pinned) {
        setState(() {
          _chipMode = mode;
          if (mode == 'manual') {
            _pinnedChipIds = pinned;
          }
        });
      },
      reload: _reload,
      onFilterChanged: _onFilterChanged,
    );
  }

  @override
  void dispose() {
    _planRefreshSub?.cancel();
    _notesRecordRefreshSub?.cancel();
    _tagsCatalogSub?.cancel();
    NotesLibraryPreferences.mode.removeListener(_onSharedNotesViewChanged);
    NotesLibraryPreferences.checkboxMode.removeListener(_onSharedCheckboxModeChanged);
    NotesLibraryPreferences.categoryBarRequests.removeListener(
      _onCategoryBarRequested,
    );
    _chipBarScrollController.dispose();
    _tagFilterScrollController.dispose();
    _inlineController.dispose();
    _inlineFocus.dispose();
    _notesSearchController.dispose();
    _notesSearchFocus.dispose();
    super.dispose();
  }

  Future<void> _reload() async {
    _applyBacklogFromBrainSnapshot();
    await _reloadFromNetwork();
  }

  Future<void> _reloadFromNetwork() async {
    final db = DatabaseService.instance;
    await db.refreshNotesLibrary();
    final allBacklog = db.getNotesLibrarySnapshot();
    if (!mounted) return;
    setState(() {
      _allBacklogForFrequency = allBacklog;
      _loading = false;
    });
  }

  int _sortTasks(PlanningTask a, PlanningTask b) {
    final o = a.order.compareTo(b.order);
    if (o != 0) return o;
    return a.title.compareTo(b.title);
  }

  List<PlanningTask> _listsApplyCompletionLayout(
    List<PlanningTask> raw,
    String behNorm,
  ) {
    switch (behNorm) {
      case 'hide':
        return raw.where((t) => !t.isDone).toList();
      case 'bottom':
        final o = List<PlanningTask>.from(raw);
        o.sort((a, b) {
          if (a.isDone != b.isDone) return a.isDone ? 1 : -1;
          return _sortTasks(a, b);
        });
        return o;
      case 'archive':
      case 'stay':
      default:
        final o = List<PlanningTask>.from(raw)..sort(_sortTasks);
        return o;
    }
  }

  List<PlanningTask> _listsArchiveDoneSlice(List<PlanningTask> flat) {
    final o = flat.where((t) => t.isDone).toList()..sort(_sortTasks);
    return o;
  }

  List<({PlanningTask task, String path})> _listsFlattenGrouped(
    Map<String, List<PlanningTask>> grouped,
  ) {
    final out = <({PlanningTask task, String path})>[];
    for (final e in grouped.entries) {
      for (final t in e.value) {
        out.add((task: t, path: e.key));
      }
    }
    return out;
  }

  void _onListsReorder(int oldIndex, int newIndex, String listBehNorm) {
    final flat = _displayFlat;
    final forGrouping = listBehNorm == 'archive'
        ? (flat.where((t) => !t.isDone).toList()..sort(_sortTasks))
        : _listsApplyCompletionLayout(flat, listBehNorm);
    final grouped = _groupByCategoryPath(forGrouping);
    final snap = _listsFlattenGrouped(grouped);
    if (oldIndex < 0 || oldIndex >= snap.length) return;
    var ni = newIndex;
    if (ni > oldIndex) ni--;
    if (ni < 0 || ni >= snap.length) return;
    final row = snap[oldIndex].task;
    if (row.planRowIdForBackend.startsWith('optimistic-')) return;
    final orderedBefore = [for (final r in snap) r.task];
    final next = List<PlanningTask>.from(orderedBefore);
    next.removeAt(oldIndex);
    next.insert(ni, row);
    final withOrders = <PlanningTask>[
      for (var i = 0; i < next.length; i++) next[i].copyWith(order: i),
    ];
    final db = DatabaseService.instance;
    for (final t in withOrders) {
      db.applyOptimisticPlanningTask(t);
    }
    db.notifyPlanningRefresh(scheduleNetworkRefresh: false);
    setState(() {});
    unawaited(
      db.persistPlanningTaskOrder(
        withOrders,
        baselineBeforeReorder: orderedBefore,
      ),
    );
  }

  Widget _listsBacklogCard(
    PlanningTask task,
    String loc, {
    required bool showTagsStrip,
  }) {
    final key = _listKey(task);
    final isOptimistic = task.planRowIdForBackend.startsWith('optimistic-');
    if (_listsSelectMode) {
      return BacklogPlanCard(
        task: task,
        locale: loc,
        showTagsStrip: showTagsStrip,
        selectionMode: true,
        isSelected: _selectedListKeys.contains(key),
        onBodyTap: () => _toggleListKey(key),
        onToggleDone: (done) => _onListToggleDone(task, done),
        onDelete: () => unawaited(_confirmAndDelete(task)),
        onOpenMenu: (anchorCtx) => _showListsRadialMenu(anchorCtx, task, key),
      );
    }
    if (isOptimistic) {
      return BacklogPlanCard(
        task: task,
        locale: loc,
        showTagsStrip: showTagsStrip,
        selectionMode: false,
        isSelected: false,
        onBodyTap: () => widget.onEditTask?.call(task),
        onToggleDone: (done) => _onListToggleDone(task, done),
        onDelete: () => unawaited(_confirmAndDelete(task)),
        onOpenMenu: (anchorCtx) => _showListsRadialMenu(anchorCtx, task, key),
      );
    }
    // Persisted notes use the GLM v3 library body at the list level — this
    // path is only reached in bulk-select mode (handled above).
    return const SizedBox.shrink();
  }

  void _onListToggleDone(PlanningTask task, bool toDone) {
    if (task.planRowIdForBackend.startsWith('optimistic-')) return;
    if (task.isDone == toDone) return;
    final updated = task.copyWith(isDone: toDone);
    final db = DatabaseService.instance;
    db.applyOptimisticPlanningTask(updated);
    db.notifyPlanningRefresh(scheduleNetworkRefresh: false);
    setState(() {});
    unawaited(
      db
          .updatePlanningTask(
            task.planRowIdForBackend,
            planBusinessId: task.planRowId,
            isDone: toDone,
            suppressAppSnack: true,
          )
          .then((ok) {
            if (!ok && mounted) {
              db.applyOptimisticPlanningTask(task);
              db.notifyPlanningRefresh(scheduleNetworkRefresh: false);
              setState(() {});
              AppSnack.failed();
            }
          }),
    );
  }

  void _openListsBulkEditFirst(List<PlanningTask> display) {
    final tasks = _tasksMatchingSelectedKeys(display);
    if (tasks.isEmpty) return;
    if (tasks.first.isLinkedNote) {
      _openNoteEditor(tasks.first);
    } else {
      widget.onEditTask?.call(tasks.first);
    }
  }

  void _onManualChipReorder(List<int> chipIds, int oldIndex, int newIndex) {
    if (_chipMode != 'manual' || chipIds.length < 2) return;
    var ni = newIndex;
    if (ni > oldIndex) ni -= 1;
    if (oldIndex < 0 || oldIndex >= chipIds.length) return;
    if (ni < 0 || ni >= chipIds.length) return;
    final next = List<int>.from(chipIds);
    final row = next.removeAt(oldIndex);
    next.insert(ni, row);
    setState(() => _pinnedChipIds = _sanitizeIntCategoryIds(next));
    unawaited(_persistPinnedChipIds(_pinnedChipIds));
  }

  Map<String, List<PlanningTask>> _groupByCategoryPath(
    List<PlanningTask> tasks,
  ) {
    final map = <String, List<PlanningTask>>{};
    for (final t in tasks) {
      final path = DatabaseService.instance.getCategoryPath(t.categoryId).trim();
      final key = path.isEmpty ? '—' : path;
      map.putIfAbsent(key, () => []).add(t);
    }
    for (final e in map.entries) {
      e.value.sort(_sortTasks);
    }
    final keys = map.keys.toList()..sort((a, b) => a.compareTo(b));
    return {for (final k in keys) k: map[k]!};
  }

  void _submitInline() {
    if (_creatingNote) return;

    final raw = _inlineController.text.trim();
    final cat = _effectiveCategoryIdForNewTask();
    if (cat == null) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(t(currentLocale.value, 'lists_inline_add_no_category')),
        ),
      );
      return;
    }

    var title = '';
    if (raw.isNotEmpty) {
      final stripped = SmartInputParser.backlogTitleFromRaw(raw);
      final gt = DatabaseService.instance.getCleanTitleAndTags(stripped);
      title = gt.title.trim();
    }

    _inlineController.clear();
    setState(() => _creatingNote = true);

    unawaited(() async {
      try {
        final db = DatabaseService.instance;
        final rowId = await db.createEmptyNote(categoryId: cat, title: title);
        if (!mounted) return;
        if (rowId == null) {
          AppSnack.failed();
          return;
        }

        var task = db.getCachedPlanningTaskForEdit(rowId);
        if (task == null) {
          await db.fetchBacklogPlans(categoryId: cat, includeCompleted: true);
          if (!mounted) return;
          task = db.getCachedPlanningTaskForEdit(rowId);
        }
        if (task == null) {
          AppSnack.failed();
          return;
        }

        await showNoteEditorPage(
          context: context,
          task: task,
          onClosed: _applyBacklogFromBrainSnapshot,
        );
      } finally {
        if (mounted) {
          setState(() => _creatingNote = false);
        }
      }
    }());
  }

  Future<void> _confirmAndDelete(PlanningTask task) async {
    final loc = currentLocale.value;
    final go = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(t(loc, 'delete')),
        content: Text(task.isLinkedNote
            ? (loc == 'ru' ? 'Удалить только заметку? План или запись сохранятся.'
                : 'Delete only the note? The plan or record will remain.')
            : t(loc, 'lists_delete_backlog_confirm')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(t(loc, 'cancel')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(t(loc, 'delete')),
          ),
        ],
      ),
    );
    if (go != true || !mounted) return;
    _onDelete(task);
  }

  void _onDelete(PlanningTask task) {
    final id = task.planRowIdForBackend.trim();
    final db = DatabaseService.instance;
    if (task.isLinkedNote) {
      unawaited(db.deleteNote(id));
      return;
    }
    if (id.startsWith('optimistic-')) {
      db.clearOptimisticPlanningForPlanRow(id);
      db.notifyPlanningRefresh(scheduleNetworkRefresh: false);
      setState(() {});
      return;
    }

    final backup = task;
    db.applyOptimisticPlanningTask(
      task.copyWith(dateKey: _kOptimisticPurgeDateKey),
    );
    db.notifyPlanningRefresh(scheduleNetworkRefresh: false);
    setState(() {});
    unawaited(() async {
      final ok = await db.deletePlanningTasksBulk([id]);
      if (!mounted) return;
      if (!ok) {
        db.applyOptimisticPlanningTask(backup);
        db.notifyPlanningRefresh(scheduleNetworkRefresh: false);
        setState(() {});
        AppSnack.failed();
      }
    }());
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final loc = currentLocale.value;
    final theme = Theme.of(context);
    final filterId = _filterCategoryId;

    return StreamBuilder<UserSettings>(
      stream: DatabaseService.instance.userSettingsStream,
      initialData: DatabaseService.instance.settings,
      builder: (context, settingsSnap) {
        final listBeh = (settingsSnap.data ?? DatabaseService.instance.settings)
            .listCompletionBehavior
            .trim()
            .toLowerCase();
        final showListTagsOnCards =
            (settingsSnap.data ?? DatabaseService.instance.settings)
                .showListTagsOnCards;
        return Builder(
          builder: (context) {
            final chipIds = _chipIdsForBar();
            final flat = _applyNotesSearch(_displayFlat);
            final hasActiveTagFilter =
                (_filterTagPbId?.trim() ?? '').isNotEmpty;
            final forGrouping = _notesCheckboxesOn
                ? List<PlanningTask>.from(flat)
                : listBeh == 'archive'
                ? () {
                    final o = flat.where((t) => t.isLinkedNote || !t.isDone).toList();
                    _notesLibrarySort(o);
                    return o;
                  }()
                : () {
                    final o = [
                      ..._listsApplyCompletionLayout(
                        flat.where((t) => !t.isLinkedNote).toList(), listBeh),
                      ...flat.where((t) => t.isLinkedNote),
                    ];
                    _notesLibrarySort(o);
                    return o;
                  }();
            final archiveSlice = _notesCheckboxesOn
                ? const <PlanningTask>[]
                : listBeh == 'archive'
                ? _listsArchiveDoneSlice(flat.where((t) => !t.isLinkedNote).toList())
                : const <PlanningTask>[];
            final grouped = _groupByCategoryPath(forGrouping);
            final flatRows = _listsFlattenGrouped(grouped);
            final listBodyEmpty = forGrouping.isEmpty && archiveSlice.isEmpty;
            _syncListsShellFabBulkReserve();
            return Scaffold(
              backgroundColor: Colors.transparent,
              body: NotesLibraryProductionShell(
                topBar: null,
                onNewNote: _submitInline,
                onFolderTabsChanged: (ids) => setState(() { _chipMode = 'manual'; _pinnedChipIds = _sanitizeIntCategoryIds(ids); }),
                creatingNewNote: _creatingNote,
                header: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    _NotesLibraryHeader(
                        locale: loc,
                        searchController: _notesSearchController,
                        searchFocus: _notesSearchFocus,
                        searchQuery: _notesSearchQuery,
                        onSearchChanged: (v) =>
                            setState(() => _notesSearchQuery = v),
                        onClearSearch: () {
                          _notesSearchController.clear();
                          setState(() => _notesSearchQuery = '');
                        },
                        onOpenSettings: _openChipBarSettingsSheet,
                        notesView: _notesView,
                        checkboxesOn: _notesCheckboxesOn,
                        onViewChanged: (v) {
                          setState(() => _notesView = v);
                          unawaited(_persistNotesView(v));
                        },
                        onCheckboxModeChanged: (on) {
                          setState(() => _notesCheckboxesOn = on);
                          unawaited(_persistNotesCheckboxMode(on));
                        },
                      ),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          IconButton(
                            tooltip: loc == 'ru' ? 'Сортировка' : 'Sort notes',
                            icon: Icon(_sortNotesByEvent
                                ? Icons.event_outlined : Icons.update),
                            onPressed: () => setState(() {
                              _sortNotesByEvent = !_sortNotesByEvent;
                            }),
                          ),
                          for (final item in <(String, String, String)>[
                            ('all', 'Все', 'All'),
                            ('standalone', 'Самостоятельные', 'Standalone'),
                            ('plan', 'К планам', 'Plans'),
                            ('record', 'К записям', 'Records'),
                          ])
                            Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: ChoiceChip(
                                label: Text(loc == 'ru' ? item.$2 : item.$3),
                                selected: _noteOriginFilter == item.$1,
                                onSelected: (_) => setState(() {
                                  _noteOriginFilter = item.$1;
                                  _selectedListKeys.clear();
                                  _listsSelectMode = false;
                                }),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
                categoryBar: SizedBox(
                  height: 40,
                  child: ListsCategoryChipBar(
                    chipIds: chipIds,
                    chipMode: _chipMode,
                    filterCategoryId: filterId,
                    scrollController: _chipBarScrollController,
                    onFilterChanged: _onFilterChanged,
                    onManualChipReorder: (oldI, newI) =>
                        _onManualChipReorder(chipIds, oldI, newI),
                    glmPresentation: true,
                  ),
                ),
                tagBar: filterId != null && _tagsForFilterBar().isNotEmpty
                    ? ListsTagFilterBar(
                        locale: loc,
                        tags: _tagsForFilterBar(),
                        filterTagPbId: _filterTagPbId,
                        hasActiveTagFilter: hasActiveTagFilter,
                        scrollController: _tagFilterScrollController,
                        onTagFilterChanged: _onTagFilterChanged,
                        glmPresentation: true,
                      )
                    : null,
                inlineAdd: filterId != null
                    ? NotesGlmInlineAddRow(
                        locale: loc,
                        controller: _inlineController,
                        focusNode: _inlineFocus,
                        onSubmit: _submitInline,
                      )
                    : null,
                content: _loading
                    ? const ListsLoadingPanel()
                    : listBodyEmpty
                    ? (_notesSearchQuery.trim().isNotEmpty
                        ? _NotesLibraryEmptyState(
                            locale: loc,
                            noResults: true,
                          )
                        : ListsFilteredEmptyPanel(locale: loc))
                    : NotesLibraryBody(
                        tasks: [
                          ...forGrouping,
                          ...archiveSlice,
                        ],
                        view: _notesView,
                        checkboxesOn: _notesCheckboxesOn,
              selectionMode: _listsSelectMode,
              selectedKeys: _selectedListKeys,
              itemKey: _listKey,
              onToggleSelection: (task) =>
                  _toggleListKey(_listKey(task)),
              onTap: _openNoteEditor,
              onLongPress: (_) {},
              onOpenMenu: (anchorCenter, task) =>
                  _showListsRadialMenuAt(
                    anchorCenter,
                    task,
                    _listKey(task),
                  ),
                        onRefresh: _reload,
                      ),
              ),
              bottomNavigationBar:
                  filterId != null && _selectedListKeys.isNotEmpty
                  ? _listsBulkBottomBar(context, theme.colorScheme, flat)
                  : null,
            );
          },
        );
      },
    );
  }
}

// ---------------------------------------------------------------------------
// Notes Library header + empty state — product visual pass for the Lists tab.
// Pure presentational widgets composed by [_ListsPageState]. No Brain imports
// beyond what the page already owns.
// ---------------------------------------------------------------------------

class _NotesLibraryHeader extends StatelessWidget {
  const _NotesLibraryHeader({
    required this.locale,
    required this.searchController,
    required this.searchFocus,
    required this.searchQuery,
    required this.onSearchChanged,
    required this.onClearSearch,
    required this.onOpenSettings,
    required this.notesView,
    required this.checkboxesOn,
    required this.onViewChanged,
    required this.onCheckboxModeChanged,
  });

  final String locale;
  final TextEditingController searchController;
  final FocusNode searchFocus;
  final String searchQuery;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onClearSearch;
  final VoidCallback onOpenSettings;
  final NotesLibraryView notesView;
  final bool checkboxesOn;
  final ValueChanged<NotesLibraryView> onViewChanged;
  final ValueChanged<bool> onCheckboxModeChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final wide = MediaQuery.sizeOf(context).width >= 900;
    return Padding(
      padding: EdgeInsets.fromLTRB(wide ? 0 : 0, 12, 12, 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Text(
                  t(locale, 'notes_v3_title'),
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: wide ? 30 : 24,
                    fontWeight: FontWeight.w700,
                    letterSpacing: -0.4,
                    height: 1.15,
                    color: scheme.onSurface,
                  ),
                ),
              ),
              AppIconButton(
                tooltip: checkboxesOn
                    ? t(locale, 'notes_v3_checkbox_mode_off')
                    : t(locale, 'notes_v3_checkbox_mode_on'),
                icon: checkboxesOn
                    ? Icons.check_box_rounded
                    : Icons.check_box_outline_blank_rounded,
                selected: checkboxesOn,
                size: AppIconButtonSize.s,
                onPressed: () => onCheckboxModeChanged(!checkboxesOn),
              ),
              Container(
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerHighest.withValues(alpha: 0.6),
                  borderRadius: BorderRadius.circular(20),
                ),
                padding: const EdgeInsets.all(2),
                child: Row(
                  children: [
                    AppIconButton(
                      icon: Icons.grid_view_rounded,
                      selected: notesView == NotesLibraryView.grid,
                      onPressed: () => onViewChanged(NotesLibraryView.grid),
                      tooltip: t(locale, 'notes_v3_view_grid'),
                      size: AppIconButtonSize.s,
                    ),
                    AppIconButton(
                      icon: Icons.view_list_rounded,
                      selected: notesView == NotesLibraryView.list,
                      onPressed: () => onViewChanged(NotesLibraryView.list),
                      tooltip: t(locale, 'notes_v3_view_list'),
                      size: AppIconButtonSize.s,
                    ),
                  ],
                ),
              ),

              AppIconButton(
                tooltip: t(locale, 'notes_editor_more_tooltip'),
                icon: Icons.tune_rounded,
                size: AppIconButtonSize.s,
                onPressed: onOpenSettings,
              ),
            ],
          ),
          const SizedBox(height: 8),
          NotesGlmLibraryInput(
  controller: searchController,
  focusNode: searchFocus,
  hintText: t(locale, 'notes_v3_search_hint'),
  textInputAction: TextInputAction.search,
  textCapitalization: TextCapitalization.sentences,
  onChanged: onSearchChanged,
  suffixIcon: searchQuery.trim().isNotEmpty
      ? AppIconButton(
          tooltip: t(locale, 'cancel'),
          icon: Icons.close_rounded,
          size: AppIconButtonSize.s,
          onPressed: onClearSearch,
        )
      : null,
),
        ],
      ),
    );
  }
}

class _NotesLibraryEmptyState extends StatelessWidget {
  const _NotesLibraryEmptyState({required this.locale, this.noResults = false});

  final String locale;
  final bool noResults;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final title = noResults
        ? t(locale, 'notes_library_no_results')
        : t(locale, 'notes_library_empty');
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(vertical: 80, horizontal: 32),
      children: [
        Icon(
          noResults ? Icons.search_off_rounded : Icons.note_add_outlined,
          size: 56,
          color: scheme.onSurfaceVariant.withValues(alpha: 0.5),
        ),
        const SizedBox(height: 16),
        Text(
          title,
          textAlign: TextAlign.center,
          style: theme.textTheme.titleMedium?.copyWith(
            fontWeight: FontWeight.w600,
          ),
        ),
        if (!noResults) ...[
          const SizedBox(height: 6),
          Text(
            t(locale, 'notes_library_empty_sub'),
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
        ],
      ],
    );
  }
}
