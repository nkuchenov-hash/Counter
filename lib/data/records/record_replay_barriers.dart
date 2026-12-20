part of '../database_service.dart';

/// All known aliases must remain ordered, including legacy REST ids.
@visibleForTesting
Set<String> recordOutboxIdentityKeys(Map<String, dynamic> item) => {
  for (final field in ['businessId', 'pocketBaseId', 'originalQueryId'])
    if ((item[field] ?? '').toString().trim().isNotEmpty)
      (item[field] ?? '').toString().trim(),
};

/// Preliminary eligibility; server ownership and child status still need proof.
@visibleForTesting
bool recordOutboxCanBypassBlockedEntries(
  Map<String, dynamic> item,
  Set<String> deferredKeys,
) {
  if (item['kind'] != RecordMutationOutbox.kindRecordUpdate) return false;
  final businessId = (item['businessId'] ?? '').toString().trim();
  final pbId = (item['pocketBaseId'] ?? '').toString().trim();
  if (businessId.isEmpty ||
      DatabaseService.pocketRelationIdOrNull(pbId) != pbId ||
      pbId.isEmpty)
    return false;
  if (recordOutboxIdentityKeys(item).any(deferredKeys.contains)) return false;
  final payload = item['payload'];
  return payload is Map &&
      payload.isNotEmpty &&
      payload.keys.every(_recordReplayMetadataFields.contains);
}

/// Only classified local/validation failures may be isolated.
@visibleForTesting
bool recordOutboxFailureAllowsIndependentReplay(String error) {
  return const {
        'record_create_waiting_for_category',
        'record_start HTTP 409',
        'record_stop_waiting_for_create',
        'resolve_failed:records/update',
        'resolve_failed:records/delete',
      }.contains(error) ||
      RegExp(r'^record_(create|start|stop|update|delete) HTTP (400|404|422)$')
          .hasMatch(error);
}

/// A failed plain child create cannot mutate the primary interval chain.
/// An atomic start that returned a placement conflict also wrote nothing.
/// Keep its dependent mutations behind it without blocking later starts.
class _RecordReplayBarriers {
  final keys = <String>{};
  final _childKeys = <String>{};
  final _unplacedKeys = <String>{};
  final parentKeys = <String>{};
  bool _onlyIsolated = true;

  void defer(Map<String, dynamic> item, {bool placementConflict = false}) {
    final current = recordOutboxIdentityKeys(item);
    final kind = item['kind'];
    final payload = item['payload'];
    final parent = _recordReplayParent(item);
    if ((placementConflict && kind == RecordMutationOutbox.kindHighlanderStart) ||
        current.any(_unplacedKeys.contains) ||
        (parent != null && _unplacedKeys.contains(parent))) {
      _unplacedKeys.addAll(current);
      keys.addAll(current);
      return;
    }
    final childChange =
        current.isNotEmpty &&
        current.any(_childKeys.contains) &&
        (kind == RecordMutationOutbox.kindStopPatch ||
            (kind == RecordMutationOutbox.kindRecordUpdate &&
                payload is Map &&
                payload.keys.every(_recordReplayMetadataFields.contains)));
    if (parent != null || childChange) {
      if (parent != null) parentKeys.add(parent);
      _childKeys.addAll(current);
    } else {
      _onlyIsolated = false;
    }
    keys.addAll(current);
  }

  bool allowsCreate(Map<String, dynamic> item) {
    final kind = item['kind'];
    if (!_onlyIsolated ||
        (kind != RecordMutationOutbox.kindRecordCreate &&
            kind != RecordMutationOutbox.kindHighlanderStart))
      return false;
    if (recordOutboxIdentityKeys(item).any(keys.contains)) return false;
    final parent = _recordReplayParent(item);
    return parent == null ||
        (!keys.contains(parent) && !parentKeys.contains(parent));
  }
}

const _recordReplayMetadataFields = {
  'title',
  'note',
  'notes_delta',
  'checklist',
};

String? _recordReplayParent(Map<String, dynamic> item) {
  final payload = item['payload'];
  if (item['kind'] != RecordMutationOutbox.kindRecordCreate ||
      payload is! Map ||
      (payload['record_id'] ?? '').toString().trim() !=
          (item['businessId'] ?? '').toString().trim())
    return null;
  final parent = payload['parent_id'];
  final key = parent is String || parent is num ? parent.toString().trim() : '';
  return key.isEmpty ? null : key;
}

@visibleForTesting
bool recordOutboxCanReplayCreate(
  Map<String, dynamic> item,
  Iterable<Map<String, dynamic>> deferred, {
  Set<String> unplacedBusinessIds = const {},
}) {
  final barriers = _RecordReplayBarriers();
  for (final entry in deferred) {
    barriers.defer(entry, placementConflict: unplacedBusinessIds.contains(entry['businessId']));
  }
  return barriers.allowsCreate(item);
}

extension _RecordReplayProbe on DatabaseService {
  // Even metadata PATCHes on primary records invoke interval hooks.
  Future<bool?> _canReplayIndependentChildEdit(
    Map<String, dynamic> item,
    Set<String> deferredKeys,
    String ownerId,
  ) async {
    if (!recordOutboxCanBypassBlockedEntries(item, deferredKeys)) return false;
    final id = (item['pocketBaseId'] ?? '').toString().trim();
    try {
      final row = await _pb.collection(PbCollections.records).getOne(id);
      final parent = (row.data['parent_id'] ?? '').toString().trim();
      return _pb.authStore.isValid &&
          _pb.authStore.record?.id == ownerId &&
          row.id == id &&
          row.data['user_id'] == ownerId &&
          row.data['record_id'] == _bizKey(item) &&
          DatabaseService.pocketRelationIdOrNull(parent) == parent &&
          parent.isNotEmpty &&
          !deferredKeys.contains(parent);
    } on ClientException catch (e) {
      if (e.statusCode == 404) return false;
      if (e.statusCode == 401 || e.statusCode == 403) {
        offlineSync.setAuthPaused(true, message: 'HTTP ${e.statusCode}');
      } else {
        offlineSync.setLastError('record_bypass_probe HTTP ${e.statusCode}');
      }
      return null;
    } catch (_) {
      offlineSync.setLastError('record_bypass_probe_failed');
      return null;
    }
  }
}
