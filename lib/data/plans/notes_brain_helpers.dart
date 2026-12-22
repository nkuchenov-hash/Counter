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
(String, String, int)? _notesTimestampHydrationSession;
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

/// Serialize the note payload for a plan create; old malformed deltas are ignored.
void _writePlanCreateNoteFields(Map<String, dynamic> body, PlanningTask task) {
  final np = task.notesPlain?.trim() ?? '';
  if (np.isNotEmpty) {
    body['notes_plain'] = np;
  }
  final ndRaw = task.notesDeltaJson?.trim() ?? '';
  if (ndRaw.isNotEmpty) {
    try {
      body['notes_delta'] = jsonDecode(ndRaw);
    } catch (_) {}
  }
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

  /// Returns the latest cached [PlanningTask] for a given row id, or null.
  /// Public read accessor for editor/library so they can refresh after a
  /// background sync without triggering a full refetch.
  PlanningTask? getCachedPlanningTaskForEdit(String planRowIdForBackend) {
    final task = _findCachedNoteTaskForEdit(planRowIdForBackend);
    if (task == null) return null;
    final visibleTitle = _notesVisibleTitle(task.title);
    return visibleTitle == task.title ? task : task.copyWith(title: visibleTitle);
  }

  /// Hydrates PocketBase's immutable `created` and auto-managed `updated`
  /// timestamps into the existing Brain cache without refetching plan content.
  ///
  /// The Notes library renders immediately from the local cache; this metadata
  /// refresh is background-only and requests only identity and timestamps.
  Future<void> ensureNoteTimestampsHydrated({bool force = false}) async {
    final owner = _userIdForWhere;
    final token = _pocketBase?.authStore.token;
    if (!_isInitialized || owner == null || token == null ||
        !_isCurrentPlanOwner(owner) || token.isEmpty) {
      return;
    }
    final session = (owner, token, _recordsSessionGeneration);
    if (_notesTimestampHydrationSession != session) {
      _notesTimestampHydrationSession = session;
      _notesTimestampHydrationFetchedAt = null;
      _notesTimestampHydrationInFlight = null;
    }
    if (!force &&
        _notesTimestampHydrationFetchedAt != null &&
        DateTime.now().difference(_notesTimestampHydrationFetchedAt!) <
            _notesTimestampHydrationFreshTtl) {
      return;
    }

    final existing = _notesTimestampHydrationInFlight;
    if (existing != null) return existing;
    final ownerFilter = _pocketBaseOwnerFilterClauseForRecords();
    if (ownerFilter == null || ownerFilter.isEmpty) return;
    final ownerIds = _recordRowOwnerIdMatchSet();
    bool sameSession() => _notesTimestampHydrationSession == session &&
        _recordsSessionGeneration == session.$3 &&
        _isCurrentPlanOwner(owner) && _pb.authStore.token == token;
    final future = _hydrateNoteTimestampsFromPocketBase(
      ownerFilter, ownerIds, token, sameSession,
    );
    _notesTimestampHydrationInFlight = future;
    try {
      await future;
    } finally {
      if (identical(_notesTimestampHydrationInFlight, future)) {
        _notesTimestampHydrationInFlight = null;
      }
    }
  }

  Future<void> _hydrateNoteTimestampsFromPocketBase(
    String ownerFilter, Set<String> ownerIds, String token,
    bool Function() sameSession,
  ) async {
    try {
      await ensurePocketBaseReady(verifyReachability: false);
      if (!sameSession() || _pbHttpBackoffActive) return;
      final rows = await _pb
          .collection(PbCollections.plans)
          .getFullList(
            filter: ownerFilter,
            fields: 'id,user_id,created,updated',
            batch: 200,
            headers: {'Authorization': token},
          ).timeout(const Duration(seconds: 12));
      if (!sameSession()) return;

      final byId = <String, ({DateTime? createdAt, DateTime? updatedAt})>{};
      for (final row in rows) {
        final id = row.id.trim();
        if (id.isEmpty || !ownerIds.contains(row.getStringValue('user_id').trim().toLowerCase())) {
          continue;
        }
        final createdRaw = row.getStringValue('created').trim();
        final updatedRaw = row.getStringValue('updated').trim();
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
    final task = _findCachedNoteTaskForEdit(planRowIdForBackend);
    if (task == null) return;
    final doc = parseNoteDocument(task);
    final next = doc.copyWith(
      meta: doc.meta.copyWith(pinned: !doc.meta.pinned),
    );
    _applyNoteDocument(
      task,
      next,
      title: task.title,
      categoryId: task.categoryId,
    );
  }

  /// Toggle a note's whole-note done state. Local-first.
  void toggleNoteDone(String planRowIdForBackend) {
    final task = _findCachedNoteTaskForEdit(planRowIdForBackend);
    if (task == null) return;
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
    final task = _findCachedNoteTaskForEdit(planRowIdForBackend);
    if (task == null) return;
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
    final visibleTitle = _notesVisibleTitle(title ?? task.title).trim();
    final encoded = doc.encode();
    final plain = doc.toPlainText(title: visibleTitle);
    final checklistProjection = doc.toChecklistProjection();

    final updated = task.copyWith(
      title: visibleTitle,
      categoryId: categoryId ?? task.categoryId,
      isDone: isDone ?? task.isDone,
      notesDeltaJson: encoded,
      notesPlain: plain,
      checklist: checklistProjection,
      tags: tags ?? task.tags,
      updatedAt: DateTime.now(),
    );
    applyOptimisticPlanningTask(updated);
    notifyPlanningRefresh(scheduleNetworkRefresh: false);

    unawaited(
      updatePlanningTask(
        updated.planRowIdForBackend,
        planBusinessId: updated.planRowId,
        title: _notesPersistenceTitle(updated.title),
        categoryId: updated.categoryId,
        notesPlain: plain,
        notesDeltaJson: encoded,
        checklist: updated.checklist,
        isDone: updated.isDone,
        tags: updated.tags,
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
    bool openAfterLocalStaging = false,
  }) async {
    final owner = currentProfileId;
    final authOwner = _userIdForWhere;
    final token = _pocketBase?.authStore.token;
    bool sameSession() => currentProfileId == owner &&
        _isCurrentPlanOwner(authOwner) && token == _pocketBase?.authStore.token;
    if (owner == null || owner.isEmpty || !sameSession()) return null;
    final now = DateTime.now();
    final clientPlanId = DatabaseService._newClientRecordUuid();
    final optimisticId = 'optimistic-$clientPlanId';
    final order = getBacklogPlansSnapshot(categoryId: null).fold<int>(
      -1, (maxOrder, task) => task.order > maxOrder ? task.order : maxOrder,
    ) + 1;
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
      planRowId: clientPlanId,
      pocketRecordId: optimisticId,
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
      notesPlain: trimmedTitle,
      isSynced: false,
      createdAt: now,
      updatedAt: now,
    );
    final staged = Completer<String?>();
    final write = addPlanningTask(
      created,
      clientPlanId: clientPlanId,
      allowDeferredCategoryRelation: true,
      draftOwner: openAfterLocalStaging ? owner : null,
      onCreateStaged: () {
        staged.complete(sameSession() ? optimisticId : null);
      },
    );
    void onWriteSettled() {
      if (staged.isCompleted) return;
      if (sameSession()) {
        clearOptimisticPlanningForPlanRow(optimisticId);
        notifyPlanningRefresh(scheduleNetworkRefresh: false);
      }
      staged.complete(null);
    }
    unawaited(write.then<void>(
      (_) => onWriteSettled(),
      onError: (Object error, StackTrace stack) {
        DatabaseService._log('NOTE_CREATE: ${error.runtimeType}');
        onWriteSettled();
      },
    ));
    return staged.future;
  }

  /// Use the canonical plan deletion path; never discard the note's cache or
  /// editor draft before durable staging.
  Future<bool> deleteNote(String planRowIdForBackend) async {
    final task = _findCachedNoteTaskForEdit(planRowIdForBackend);
    if (task == null) return false;
    return deletePlanningTasksBulk([task.planRowIdForBackend]);
  }
}
