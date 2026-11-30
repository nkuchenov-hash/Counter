// Part of lib/data/database_service.dart — Notes (block-document) Brain helpers.
//
// Bridges the versioned [NoteDocument] envelope with the existing
// `plans.notes_delta` / `notes_plain` / `checklist` / `is_done` fields and the
// optimistic + debounced-autosave paths. UI never touches PocketBase directly;
// it calls these helpers, which keep the Brain cache + mirrors coherent and
// schedule a single PATCH per debounce window.
//
// No UI imports. No second autosave system — reuses [EditSheetAutosaveGate].

part of '../database_service.dart';

DateTime? _notesTimestampHydrationFetchedAt;
Future<void>? _notesTimestampHydrationInFlight;
const Duration _notesTimestampHydrationFreshTtl = Duration(minutes: 5);

// PocketBase requires `plans.title`, while Notes intentionally support a
// visually blank title. Keep this persistence-only sentinel out of the Notes UI
// and all plain-text/checklist projections.
const String _notesBlankTitlePersistenceSentinel = '\u2060';

String _notesVisibleTitle(String? raw) {
  final value = raw ?? '';
  if (!value.contains(_notesBlankTitlePersistenceSentinel)) return value;
  return value.replaceAll(_notesBlankTitlePersistenceSentinel, '');
}

String _notesPersistenceTitle(String? raw) {
  final visible = _notesVisibleTitle(raw).trim();
  return visible.isEmpty ? _notesBlankTitlePersistenceSentinel : visible;
}

/// Brain-side extension for the Life OS Notes block editor.
///
/// All methods are local-first: they mutate the Brain cache immediately, notify
/// the UI stream, and schedule a background PATCH. Failures keep optimistic
/// state and are retried via the existing plan mutation outbox.
extension NotesBrainExtension on DatabaseService {
  PlanningTask? _findCachedNoteTaskForEdit(String planRowIdForBackend) {
    final key = planRowIdForBackend.trim();
    if (key.isEmpty) return null;
    final businessId = key.startsWith('optimistic-')
        ? key.substring('optimistic-'.length)
        : '';
    return _findCachedPlanningTaskForEdit(
      key,
      planBusinessId: businessId.isEmpty ? null : businessId,
    );
  }

  List<PlanningTask> getNotesLibrarySnapshot({int? categoryId}) {
    if (!(currentProfileId?.isNotEmpty ?? false)) return [];
    final plans = <String, PlanningTask>{
      for (final task in _allPlansUserCache)
        if (!_isOptimisticPlanDeleted(task) &&
            !task.planRowIdForBackend.startsWith('virt-'))
          task.planRowIdForBackend: task,
    };
    for (final overlay in _planningOptimisticByDateKey.values) {
      for (final task in overlay.values) {
        if (!_isOptimisticPlanDeleted(task) &&
            !task.planRowIdForBackend.startsWith('virt-')) {
          plans[task.planRowIdForBackend] = task;
        }
      }
    }
    final out = <PlanningTask>[
      for (final task in getBacklogPlansSnapshot(includeCompleted: true))
        if (!task.isLinkedPlanNote && task.dateKey != '2099-12-31') task,
      for (final task in _dedupePlanningTasksByBusinessId(plans.values.toList()))
        if (task.isLinkedPlanNote && task.dateKey != '2099-12-31' &&
            !parseNoteDocument(task).isEmpty) task,
    ];
    final ownerIds = _recordRowOwnerIdMatchSet();
    for (final row in _cachedFlatRecords) {
      final owner = normalizeLinkScalar(row['user_id'])?.toString().trim();
      if (owner == null || !ownerIds.contains(owner)) continue;
      final map = _mergeOptimisticIntoRecordMap(_rowToRecordMap(row));
      final id = (map['record_id'] ?? '').toString().trim();
      final key = id.isNotEmpty ? id : (map['id'] ?? '').toString().trim();
      if (key.isEmpty || _optimisticDeletedKeys.contains(key) ||
          _optimisticDeletedKeys.contains((map['id'] ?? '').toString())) continue;
      final rec = TimelineRecord.fromMap(map);
      final doc = NoteDocument.tryParse(
        notesDeltaJson: rec.notesDeltaJson,
        notesPlain: rec.note,
        checklist: rec.checklist ?? const [],
      );
      if (doc.isEmpty) continue;
      out.add(PlanningTask(
        id: 0, planRowId: 'record-note:$key', title: rec.title,
        categoryId: rec.categoryId ?? 0,
        dateKey: (map['calendarDayStr'] ?? '').toString(),
        notesDeltaJson: doc.encode(), notesPlain: doc.toPlainText(),
        checklist: doc.toChecklistProjection(),
        createdAt: doc.meta.createdAt,
        updatedAt: doc.meta.updatedAt ??
            DateTime.tryParse((row['updated'] ?? '').toString()),
      ));
    }
    return out.where((task) =>
        categoryId == null || task.categoryId == categoryId).toList();
  }

  Future<void> refreshNotesLibrary() async {
    await Future.wait([_ensureAllPlansUserCacheFresh(), fetchRecords()]);
  }

  Future<void> _writeRecordLibraryNote(
    String recordId, NoteDocument doc, {String? title}
  ) async {
    final result = await updateRecord(
      recordId: recordId,
      // A linked note inherits its parent title; saving text must not rename it.
      note: doc.toPlainText(),
      notesDeltaJson: doc.isEmpty ? '' : doc.encode(),
      checklist: doc.toChecklistProjection(),
    );
    if (result == null) AppSnack.failed();
  }

  /// Returns the latest cached [PlanningTask] for a given row id, or null.
  /// Public read accessor for editor/library so they can refresh after a
  /// background sync without triggering a full refetch.
  PlanningTask? getCachedPlanningTaskForEdit(String planRowIdForBackend) {
    if (planRowIdForBackend.startsWith('record-note:')) {
      for (final task in getNotesLibrarySnapshot()) {
        if (task.planRowIdForBackend == planRowIdForBackend) return task;
      }
      return null;
    }
    final task = _findCachedNoteTaskForEdit(planRowIdForBackend);
    if (task == null) return null;
    final visibleTitle = _notesVisibleTitle(task.title);
    return visibleTitle == task.title ? task : task.copyWith(title: visibleTitle);
  }

  /// Hydrates PocketBase's immutable `created` and auto-managed `updated`
  /// timestamps into the existing Brain cache without refetching plan content.
  ///
  /// The Notes library renders immediately from the local cache; this metadata
  /// refresh is background-only and requests only `id,created,updated`.
  Future<void> ensureNoteTimestampsHydrated({bool force = false}) async {
    if (!_isInitialized || !_hasAuthenticatedUserId) return;
    if (!force &&
        _notesTimestampHydrationFetchedAt != null &&
        DateTime.now().difference(_notesTimestampHydrationFetchedAt!) <
            _notesTimestampHydrationFreshTtl) {
      return;
    }

    final existing = _notesTimestampHydrationInFlight;
    if (existing != null) return existing;

    final future = _hydrateNoteTimestampsFromPocketBase();
    _notesTimestampHydrationInFlight = future;
    try {
      await future;
    } finally {
      _notesTimestampHydrationInFlight = null;
    }
  }

  Future<void> _hydrateNoteTimestampsFromPocketBase() async {
    try {
      await ensurePocketBaseReady();
      if (_pbHttpBackoffActive) return;
      final ownerFilter = _pocketBaseOwnerFilterClauseForRecords();
      if (ownerFilter == null || ownerFilter.isEmpty) return;
      final rows = await _pb
          .collection(PbCollections.plans)
          .getFullList(
            filter: ownerFilter,
            fields: 'id,created,updated',
            batch: 200,
          );

      final byId = <String, ({DateTime? createdAt, DateTime? updatedAt})>{};
      for (final row in rows) {
        final id = row.id.trim();
        if (id.isEmpty) continue;
        final createdRaw = row.created.trim();
        final updatedRaw = row.updated.trim();
        byId[id] = (
          createdAt: createdRaw.isEmpty ? null : DateTime.tryParse(createdRaw),
          updatedAt: updatedRaw.isEmpty ? null : DateTime.tryParse(updatedRaw),
        );
      }

      DateTime? latest(DateTime? a, DateTime? b) {
        if (a == null) return b;
        if (b == null) return a;
        return a.isAfter(b) ? a : b;
      }

      var changed = false;
      final next = <PlanningTask>[];
      for (final task in _allPlansUserCache) {
        final pbId = task.pocketRecordId?.trim() ?? '';
        final stamp = byId[pbId];
        if (stamp == null) {
          next.add(task);
          continue;
        }
        final createdAt = stamp.createdAt ?? task.createdAt;
        final updatedAt = latest(task.updatedAt, stamp.updatedAt);
        if (createdAt != task.createdAt || updatedAt != task.updatedAt) {
          changed = true;
          next.add(
            task.copyWith(createdAt: createdAt, updatedAt: updatedAt),
          );
        } else {
          next.add(task);
        }
      }
      if (changed) {
        _allPlansUserCache = next;
        notifyPlanningRefresh(scheduleNetworkRefresh: false);
      }
      _notesTimestampHydrationFetchedAt = DateTime.now();
    } catch (_) {
      // Metadata hydration must never block or blank the local Notes library.
    }
  }

  /// Parses a [PlanningTask]'s stored `notes_delta` (+ legacy fallbacks) into
  /// a typed [NoteDocument]. Pure read — does not mutate state.
  NoteDocument parseNoteDocument(PlanningTask task) {
    return NoteDocument.tryParse(
      notesDeltaJson: task.notesDeltaJson,
      notesPlain: task.notesPlain,
      checklist: task.checklist,
    );
  }

  /// Returns the pin state for a note. Stored in [NoteDocumentMeta.pinned].
  bool isNotePinned(PlanningTask task) {
    return parseNoteDocument(task).meta.pinned;
  }

  /// Toggle a note's pin. Local-first: applies optimistically, then schedules
  /// a background PATCH with the full document envelope.
  void toggleNotePin(String planRowIdForBackend) {
    final task = getCachedPlanningTaskForEdit(planRowIdForBackend);
    if (task == null) return;
    final doc = parseNoteDocument(task);
    final next = doc.copyWith(
      meta: doc.meta.copyWith(pinned: !doc.meta.pinned),
    );
    if (task.isRecordNote) {
      unawaited(_writeRecordLibraryNote(task.noteRecordId!, next));
      return;
    }
    _applyNoteDocument(
      task,
      next,
      title: task.title,
      categoryId: task.categoryId,
    );
  }

  /// Toggle a note's whole-note done state. Local-first.
  void toggleNoteDone(String planRowIdForBackend) {
    final task = getCachedPlanningTaskForEdit(planRowIdForBackend);
    if (task == null || task.isLinkedNote) return;
    final updated = task.copyWith(
      isDone: !task.isDone,
      updatedAt: DateTime.now(),
    );
    applyOptimisticPlanningTask(updated);
    notifyPlanningRefresh(scheduleNetworkRefresh: false);
    unawaited(
      updatePlanningTask(
        updated.planRowIdForBackend,
        planBusinessId: updated.planRowId,
        isDone: updated.isDone,
        suppressAppSnack: true,
      ),
    );
  }

  /// Applies a full note document edit (blocks, meta, title, category, tags,
  /// done) to the Brain cache and schedules a single debounced PATCH.
  ///
  /// Called by the editor on every block mutation / title edit / metadata
  /// change. The [EditSheetAutosaveGate] in the editor owns the debounce; this
  /// helper performs the local apply + the network sync.
  ///
  /// [title], [categoryId], [tags], [isDone] are the latest scalar values
  /// (passed from the editor's live state). Only [doc] is required.
  void applyNoteEdit({
    required String planRowIdForBackend,
    required NoteDocument doc,
    String? title,
    int? categoryId,
    List<Tag>? tags,
    bool? isDone,
  }) {
    final task = getCachedPlanningTaskForEdit(planRowIdForBackend);
    if (task == null) return;
    if (task.isRecordNote) {
      unawaited(_writeRecordLibraryNote(task.noteRecordId!, doc, title: title));
      return;
    }
    _applyNoteDocument(
      task,
      doc,
      title: title,
      categoryId: categoryId,
      tags: tags,
      isDone: isDone,
    );
  }

  /// Internal: encodes the document, updates the Brain cache with mirrored
  /// projections (notes_plain, checklist), then fires a background PATCH.
  void _applyNoteDocument(
    PlanningTask task,
    NoteDocument doc, {
    String? title,
    int? categoryId,
    List<Tag>? tags,
    bool? isDone,
  }) {
    final visibleTitle = _notesVisibleTitle(task.isLinkedPlanNote
        ? task.title : (title ?? task.title)).trim();
    final encoded = doc.encode();
    final plain = doc.toPlainText(title: visibleTitle);
    final storedPlain = task.isLinkedPlanNote ? doc.toPlainText() : plain;
    final checklistProjection = doc.toChecklistProjection();

    final updated = task.copyWith(
      title: visibleTitle,
      categoryId: categoryId ?? task.categoryId,
      isDone: task.isLinkedPlanNote ? task.isDone : (isDone ?? task.isDone),
      notesDeltaJson: doc.isEmpty && storedPlain.isEmpty ? null : encoded,
      notesPlain: storedPlain.isEmpty ? null : storedPlain,
      checklist: checklistProjection,
      tags: tags ?? task.tags,
      clearNotes: doc.isEmpty && storedPlain.isEmpty,
      updatedAt: DateTime.now(),
    );
    applyOptimisticPlanningTask(updated);
    notifyPlanningRefresh(scheduleNetworkRefresh: false);

    unawaited(
      updatePlanningTask(
        updated.planRowIdForBackend,
        planBusinessId: updated.planRowId,
        title: _notesPersistenceTitle(updated.title),
        categoryId: task.isLinkedPlanNote ? null : updated.categoryId,
        notesPlain: updated.notesPlain ?? '',
        notesDeltaJson: updated.notesDeltaJson ?? '',
        checklist: updated.checklist,
        isDone: task.isLinkedPlanNote ? null : updated.isDone,
        tags: task.isLinkedPlanNote ? null : updated.tags,
        suppressAppSnack: true,
      ),
    );
  }

  /// Sends a persisted WAV audio block to the app-owned transcription route.
  /// No client vendor SDK or secret is used. The original audio stays playable
  /// when this method throws or the server returns an empty transcript.
  Future<String> transcribeNoteAudio(NoteAudioData audio) async {
    final payload = audio.dataUrl.trim();
    final comma = payload.indexOf(',');
    final audioBase64 = payload.startsWith('data:') && comma >= 0
        ? payload.substring(comma + 1)
        : payload;
    if (audioBase64.isEmpty) throw StateError('audio_missing');

    await ensurePocketBaseReady();
    final token = pocketBase.authStore.token.trim();
    if (token.isEmpty) throw StateError('auth_required');

    final base = kPocketBaseUrl.replaceAll(RegExp(r'/$'), '');
    final uri = Uri.parse('$base${PbAppApiRoutes.aiTranscribeCommand}');
    final response = await http
        .post(
          uri,
          headers: {
            'Content-Type': 'application/json',
            'Authorization': 'Bearer $token',
          },
          body: jsonEncode({
            'audio_base64': audioBase64,
            'language_hint': currentLocale.value,
            'command_mode': false,
            'glossary_terms': const <String>[],
          }),
        )
        .timeout(const Duration(seconds: 40));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw StateError('transcript_http_${response.statusCode}');
    }
    final decoded = jsonDecode(response.body);
    if (decoded is! Map) throw StateError('transcript_invalid_response');
    final map = Map<String, dynamic>.from(decoded);
    final serverError = map['error']?.toString().trim() ?? '';
    if (serverError.isNotEmpty) throw StateError(serverError);
    final transcript = (map['raw_transcript'] ?? map['transcript'] ?? '')
        .toString()
        .trim();
    if (transcript.isEmpty) throw StateError('empty_transcript');
    return transcript;
  }

  /// Creates a new empty note (plan) and returns the row id for editing.

  /// Local-first: inserts an optimistic row immediately so the editor can
  /// open without waiting for PocketBase.
  ///
  /// Returns the [planRowIdForBackend] of the new row, or null on failure.
  Future<String?> createEmptyNote({
    required int categoryId,
    String title = '',
  }) async {
    final now = DateTime.now();
    final clientPlanId = DatabaseService._newClientRecordUuid();
    final optimisticId = 'optimistic-$clientPlanId';
    final order = await nextBacklogPlanningOrder();
    final doc = NoteDocument(
      blocks: [
        NoteBlock(
          id: generateNoteBlockId(),
          type: NoteBlockType.paragraph,
          text: '',
        ),
      ],
    );
    final trimmedTitle = _notesVisibleTitle(title).trim();
    final task = PlanningTask(
      id: 0,
      planRowId: optimisticId,
      title: trimmedTitle,
      categoryId: categoryId,
      isDone: false,
      dateKey: '',
      order: order,
      notesDeltaJson: doc.encode(),
      notesPlain: trimmedTitle.isEmpty ? '' : trimmedTitle,
      isSynced: false,
      createdAt: now,
      updatedAt: now,
    );
    applyOptimisticPlanningTask(task);
    notifyPlanningRefresh(scheduleNetworkRefresh: false);

    // `plans.title` is required by PocketBase. Notes may still be visually
    // untitled: only the persistence copy receives the reserved sentinel.
    final created = PlanningTask(
      id: 0,
      planRowId: clientPlanId,
      title: _notesPersistenceTitle(trimmedTitle),
      categoryId: categoryId,
      isDone: false,
      dateKey: '',
      order: order,
      notesDeltaJson: doc.encode(),
      isSynced: false,
      createdAt: now,
      updatedAt: now,
    );
    final ok = await addPlanningTask(created, clientPlanId: clientPlanId);
    if (!ok) return optimisticId;

    // Online creates already have a real PocketBase row; offline/outbox creates
    // keep the optimistic id and are later resolved by the business plan_id.
    final materialized = _findCachedPlanningTaskForEdit(
      clientPlanId,
      planBusinessId: clientPlanId,
    );
    return materialized?.planRowIdForBackend ?? optimisticId;
  }

  /// Deletes a note (plan) optimistically: removes from local cache first,
  /// then schedules a background DELETE. The editor calls this and pops.
  Future<void> deleteNote(String planRowIdForBackend) async {
    final task = getCachedPlanningTaskForEdit(planRowIdForBackend);
    if (task == null) return;
    if (task.isRecordNote) {
      await _writeRecordLibraryNote(task.noteRecordId!, const NoteDocument());
      return;
    }
    if (task.isLinkedPlanNote) {
      final ok = await updatePlanningTask(
        task.planRowIdForBackend, planBusinessId: task.planRowId,
        notesPlain: '', notesDeltaJson: '', checklist: const [],
        suppressAppSnack: true,
      );
      if (!ok) AppSnack.failed();
      return;
    }
    final pid = task.planRowIdForBackend;
    _removePlanFromUserCache(pid);
    clearOptimisticPlanningForPlanRow(pid);
    notifyPlanningRefresh(scheduleNetworkRefresh: false);
    unawaited(deletePlanningTask(pid));
  }
}
