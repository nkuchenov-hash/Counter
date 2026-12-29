part of '../database_service.dart';

/// The shared text/checklist document uses the same canonical plan row.
/// A compact base travels with owner edits for a server-side three-way merge.
bool isShareableNoteDocument(NoteDocument doc) {
  const types = {
    NoteBlockType.paragraph, NoteBlockType.heading, NoteBlockType.checklist,
    NoteBlockType.bulletedList, NoteBlockType.numberedList, NoteBlockType.quote,
    NoteBlockType.codeBlock,
  };
  return doc.blocks.length <= 300 &&
      doc.blocks.every((b) => types.contains(b.type) &&
          b.effectiveText.length <= 10000) &&
      doc.encode().length <= 180000;
}

String encodeSharedNoteEdit(
  NoteDocument document, NoteDocument? base, String? baseTitle,
) {
  if (base == null || !base.meta.shared || !isShareableNoteDocument(base) ||
      (!isShareableNoteDocument(document) && !base.meta.shared)) return document.encode();
  return jsonEncode({
    ...document.toJson(),
    '_lifeosSharedEditBase': {
      'document': base.toJson(),
      'title': _notesVisibleTitle(baseTitle),
    },
  });
}

class SharedNoteLinks {
  const SharedNoteLinks({this.view, this.edit});
  final String? view;
  final String? edit;
  bool get active => view != null && edit != null;
}

class SharedNoteException implements Exception {
  const SharedNoteException(this.status);
  final int status;
}

extension SharedNoteService on DatabaseService {
  Future<SharedNoteLinks> shareNoteLink({
    required String noteRowId,
    String? action,
    String? title,
    NoteDocument? document,
  }) async {
    final owner = _userIdForWhere;
    final session = _recordsSessionGeneration;
    if (!_isCurrentPlanOwner(owner) || !_pb.authStore.isValid) {
      throw const SharedNoteException(401);
    }
    bool sameOwner() => _isCurrentPlanOwner(owner) &&
      _recordsSessionGeneration == session && _pb.authStore.isValid;
    final rowKey = noteRowId.trim();
    final business = _outboxBusinessPlanId(rowKey);
    String? cachedId() => _tryResolvePlanPbIdFromCacheOnly(
      rowKey, planBusinessId: business,
    );
    bool pending() => _hasPendingPlanMutationForBusinessId(business) ||
      _directPlanCreatesInFlight.contains((owner, business));
    bool localDraft() => rowKey.startsWith('optimistic-') &&
        _findCachedNoteTaskForEdit(rowKey) != null && cachedId() == null;

    // The editor retains the optimistic ID after the real row arrives.
    // Normalize it through the stable business key for both GET and POST.
    // Opening the share dialog on a newly staged draft is not a sync error.
    if (action == null && localDraft()) return const SharedNoteLinks();

    // Only an explicit enable waits for the selected note's durable writes.
    // A global plan drain can finish before a direct create / successor edit;
    // do not send a stale snapshot and do not wait for unrelated plan writes.
    if (action == 'enable' && (pending() || localDraft())) {
      _requestPlanMutationDrain();
      final deadline = Stopwatch()..start();
      while (sameOwner() && (pending() || localDraft()) &&
          deadline.elapsed < const Duration(seconds: 12)) {
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
      if (!sameOwner()) throw const SharedNoteException(401);
      if (pending()) throw const SharedNoteException(409);
    }
    if (!sameOwner()) throw const SharedNoteException(401);
    final id = cachedId() ?? await _fetchPbPlanSysIdByPlanIdField(business);
    if (!sameOwner()) throw const SharedNoteException(401);
    if (id == null) {
      if (action == null && localDraft()) return const SharedNoteLinks();
      throw const SharedNoteException(409);
    }
    final root = kPocketBaseUrl.replaceFirst(RegExp(r'/$'), '');
    final endpoint = Uri.parse('$root/api/lifeos/notes/share/$id');
    final headers = {'Authorization': 'Bearer ${_pb.authStore.token}',
      'Content-Type': 'application/json'};
    final response = await (action == null
      ? http.get(endpoint, headers: headers)
      : http.post(endpoint, headers: headers, body: jsonEncode({
          'action': action,
          if (action == 'enable') 'title': _notesVisibleTitle(title),
          if (action == 'enable') 'document': document?.toJson(),
        }))).timeout(const Duration(seconds: 15));
    if (!sameOwner()) throw const SharedNoteException(401);
    if (response.statusCode != 200) throw SharedNoteException(response.statusCode);
    final payload = jsonDecode(response.body) as Map<String, dynamic>;
    if (payload['active'] != true) return const SharedNoteLinks();
    final read = payload['readKey'] as String;
    final edit = payload['editKey'] as String;
    final validKey = RegExp(r'^[a-f0-9]{64}$');
    if (!validKey.hasMatch(read) || !validKey.hasMatch(edit)) {
      throw const SharedNoteException(500);
    }
    final viewUrl = '$root/api/lifeos/shared-note/$read';
    return SharedNoteLinks(view: viewUrl, edit: '$viewUrl#edit=$edit');
  }
}
