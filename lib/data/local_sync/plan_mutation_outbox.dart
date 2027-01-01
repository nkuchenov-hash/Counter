import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'web_record_journal.dart';

final class PlanMutationReceipt {
  const PlanMutationReceipt({
    required this.operationId,
    required this.revision,
    required this.kind,
    required this.businessId,
    this.draftOwner,
    this.owner,
    this.legacyDraftOnly = false,
  });

  final String operationId;
  final int revision;
  final String kind;
  final String businessId;
  final String? draftOwner;
  final String? owner;
  final bool legacyDraftOnly;

  bool belongsTo(String? authOwner, String? verifiedDraftAlias) =>
      authOwner != null &&
      owner != null &&
      (owner == authOwner || (legacyDraftOnly && owner == verifiedDraftAlias));
}

/// Local-only queue for PocketBase **plans** mutations (Planning + Lists).
///
/// Writes are serialized. Every coalesced mutation carries a monotonically
/// increasing revision so an older network response cannot acknowledge a newer
/// edit for the same plan.
abstract final class PlanMutationOutbox {
  static const String _prefsKey = 'plan_mutation_outbox_v1';
  static const String _legacyCreateKey = 'plan_create_outbox_v1';

  // Top-level journal metadata; never part of a PocketBase request body.
  static const draftOwnerKey = 'androidListsDraftOwner';
  static const ownerKey = 'owner_id';
  static const recoveryProjectionKey = 'recoveryProjection';
  static const _draftOwnerPrefPrefix = 'android_lists_note_owner_v1:';

  /// Never infer ownership from the currently logged-in account. Old creates
  /// contain their original owner in the request body; old draft rows have a
  /// dedicated owner marker. Conflicting or unknown ownership is quarantined
  /// in-place (retained, but never sent/coalesced/cancelled).
  static String? ownerOf(Map<String, dynamic> item) {
    final payload = item['payload'];
    final candidates = <Object?>[
      item[ownerKey],
      if (payload is Map) payload['user_id'],
    ];
    final owners = <String>{};
    for (final candidate in candidates) {
      if (candidate == null) continue;
      if (candidate is! String || candidate.trim().isEmpty) return null;
      owners.add(candidate.trim());
    }
    if (owners.isNotEmpty) return owners.length == 1 ? owners.single : null;
    final draft = item[draftOwnerKey];
    return draft is String && draft.trim().isNotEmpty ? draft.trim() : null;
  }

  /// Profile.user_id can be a legacy business UUID, distinct from the PB auth
  /// row ID. Only a verified alias on the signed-in auth record may identify
  /// an old draft marker; it must never override a known canonical owner.
  static bool isLegacyDraftOnly(Map<String, dynamic> item) {
    final payload = item['payload'];
    return item[ownerKey] == null &&
        (payload is! Map || payload['user_id'] == null) &&
        item[draftOwnerKey] is String;
  }

  static bool visibleToOwner(
    Map<String, dynamic> item,
    String? owner, {
    String? legacyDraftOwner,
  }) {
    if (owner == null || owner.isEmpty) return false;
    final recorded = ownerOf(item);
    return recorded == owner ||
        (recorded != null &&
            isLegacyDraftOnly(item) &&
            recorded == legacyDraftOwner);
  }

  static (String, String)? _scope(Map<String, dynamic> item) {
    final owner = ownerOf(item);
    final biz = _bizKey(item);
    return owner == null || biz.isEmpty ? null : (owner, biz);
  }

  static const String kindPlanCreate = 'plan_create';
  static const String kindPlanUpdate = 'plan_update';
  static const String kindPlanDelete = 'plan_delete';
  static const String kindPlanRecurrenceSkip = 'plan_recurrence_skip';

  static const String syncStatusPending = 'pending';
  static const String syncStatusPausedAuth = 'paused_auth';

  /// Reserved local payload keys. They are removed before scalar PocketBase writes.
  static const String payloadTagsLinkKey = '__tags_link_pb_ids';
  static const String payloadTagsSnapshotKey = '__tags_snapshot';

  static Future<void> _writeChain = Future<void>.value();

  static Future<T> _withWriteLock<T>(Future<T> Function() action) async {
    final previous = _writeChain;
    final release = Completer<void>();
    _writeChain = release.future;
    await previous;
    try {
      return await action();
    } finally {
      release.complete();
    }
  }

  static List<Map<String, dynamic>> _decode(String? raw) {
    if (raw == null) return [];
    final decoded = jsonDecode(raw);
    if (decoded is! List || decoded.any((entry) => entry is! Map)) {
      throw const FormatException('Invalid plan outbox journal');
    }
    return [
      for (final entry in decoded) Map<String, dynamic>.from(entry as Map),
    ];
  }

  /// Move BOTH old plan queues to IndexedDB atomically before removing any
  /// localStorage key. The marker prevents importing the same plans twice.
  static Future<void> _ensureWebMigration(SharedPreferences prefs) async {
    final current = prefs.getString(_prefsKey);
    final legacy = prefs.getString(_legacyCreateKey);
    final importedNow = await WebRecordJournal.transactPlan<bool>((
      raw,
      imported,
      put,
    ) async {
      if (imported) return false;
      final merged = coalesceQueue([
        ..._decode(raw),
        ..._decode(current),
        ..._legacyCreates(_decode(legacy)),
      ]);
      await put(jsonEncode(merged), true);
      return true;
    });
    if (!importedNow) return;
    for (final key in [_prefsKey, _legacyCreateKey]) {
      try {
        await prefs.remove(key);
      } catch (_) {}
    }
  }

  static Future<List<Map<String, dynamic>>> load(SharedPreferences prefs) =>
      _withWriteLock(() => _loadUnlocked(prefs));

  static Future<List<Map<String, dynamic>>> _loadUnlocked(
    SharedPreferences prefs,
  ) async {
    if (kIsWeb) {
      final snapshot = await WebRecordJournal.readPlanQueueState();
      if (snapshot.migrated) return _decode(snapshot.raw);
      await _ensureWebMigration(prefs);
      return _decode(await WebRecordJournal.readPlanRaw());
    }
    final current = _decode(prefs.getString(_prefsKey));
    if (current.isNotEmpty) return current;
    return _migrateLegacyCreates(prefs);
  }

  static List<Map<String, dynamic>> _legacyCreates(
    List<Map<String, dynamic>> legacy,
  ) {
    final migrated = <Map<String, dynamic>>[];
    for (final item in legacy) {
      final wrapped = item['body'];
      if (wrapped is! Map) {
        throw const FormatException('Invalid legacy plan payload');
      }
      final body = Map<String, dynamic>.from(wrapped);
      final biz = (body['plan_id'] ?? '').toString().trim();
      if (biz.isEmpty) {
        throw const FormatException('Missing legacy plan identity');
      }
      migrated.add(
        newPlanCreateItem(
          businessId: biz,
          payload: body,
          createdAt: (item['enqueuedAt'] as num?)?.toInt(),
        ),
      );
    }
    return migrated;
  }

  static Future<List<Map<String, dynamic>>> _migrateLegacyCreates(
    SharedPreferences prefs,
  ) async {
    final legacy = _decode(prefs.getString(_legacyCreateKey));
    if (legacy.isEmpty) return [];
    final migrated = _legacyCreates(legacy);
    if (migrated.isNotEmpty) {
      await save(prefs, migrated);
      await prefs.remove(_legacyCreateKey);
    }
    return migrated;
  }

  static Future<void> save(
    SharedPreferences prefs,
    List<Map<String, dynamic>> items,
  ) async {
    if (kIsWeb) {
      await _ensureWebMigration(prefs);
      await WebRecordJournal.transactPlan<void>(
        (_, imported, put) => put(jsonEncode(items), imported),
      );
      return;
    }
    final saved = await prefs.setString(_prefsKey, jsonEncode(items));
    if (!saved) {
      throw StateError('Unable to persist plan mutation outbox');
    }
  }

  static Future<void> replaceAll(
    SharedPreferences prefs,
    List<Map<String, dynamic>> items,
  ) => _withWriteLock(() async {
    await _loadUnlocked(prefs);
    await save(prefs, items);
  });

  static String _newOperationId() {
    final r = Random.secure();
    final b = List<int>.generate(16, (_) => r.nextInt(256));
    b[6] = (b[6] & 0x0f) | 0x40;
    b[8] = (b[8] & 0x3f) | 0x80;
    const hex = '0123456789abcdef';
    String h2(int x) => '${hex[(x >> 4) & 15]}${hex[x & 15]}';
    return '${h2(b[0])}${h2(b[1])}${h2(b[2])}${h2(b[3])}-'
        '${h2(b[4])}${h2(b[5])}-'
        '${h2(b[6])}${h2(b[7])}-'
        '${h2(b[8])}${h2(b[9])}-'
        '${h2(b[10])}${h2(b[11])}${h2(b[12])}${h2(b[13])}${h2(b[14])}${h2(b[15])}';
  }

  static String _bizKey(Map<String, dynamic> item) =>
      (item['businessId'] ?? '').toString().trim();

  static bool _isDeleteItem(Map<String, dynamic> item) {
    final kind = (item['kind'] ?? '').toString();
    final op = (item['operationType'] ?? '').toString();
    return kind == kindPlanDelete || op == 'delete';
  }

  static bool _isCreateItem(Map<String, dynamic> item) =>
      (item['kind'] ?? '').toString() == kindPlanCreate;

  static bool _isUpdateItem(Map<String, dynamic> item) =>
      (item['kind'] ?? '').toString() == kindPlanUpdate;

  static int _revisionOf(Map<String, dynamic> item) =>
      (item['revision'] as num?)?.toInt() ?? 1;

  static List<Map<String, dynamic>> coalesceQueue(
    List<Map<String, dynamic>> q,
  ) {
    final out = <Map<String, dynamic>>[];
    final updateIndexByBiz = <(String, String), int>{};

    for (final raw in q) {
      final item = Map<String, dynamic>.from(raw);
      final scope = _scope(item);
      if (scope == null) {
        out.add(item);
        continue;
      }

      if (_isCreateItem(item)) {
        final existingIndex = out.indexWhere(
          (e) => _scope(e) == scope && _isCreateItem(e),
        );
        if (existingIndex >= 0) {
          final existing = out[existingIndex];
          item['operationId'] = existing['operationId'];
          item['createdAt'] = existing['createdAt'];
          item['revision'] = _revisionOf(existing) + 1;
          out[existingIndex] = item;
          continue;
        }
      }

      if (_isDeleteItem(item)) {
        out.removeWhere((e) => _scope(e) == scope);
        updateIndexByBiz.clear();
        for (var i = 0; i < out.length; i++) {
          final candidate = out[i];
          if (_isUpdateItem(candidate)) {
            final candidateScope = _scope(candidate);
            if (candidateScope != null) updateIndexByBiz[candidateScope] = i;
          }
        }
        out.add(item);
        continue;
      }

      if (out.any((e) => _scope(e) == scope && _isDeleteItem(e))) {
        continue;
      }

      if (_isUpdateItem(item)) {
        if (updateIndexByBiz.containsKey(scope)) {
          final idx = updateIndexByBiz[scope]!;
          final existing = Map<String, dynamic>.from(out[idx]);
          final prevPayload = existing['payload'] is Map
              ? Map<String, dynamic>.from(existing['payload'] as Map)
              : <String, dynamic>{};
          final nextPayload = item['payload'] is Map
              ? Map<String, dynamic>.from(item['payload'] as Map)
              : <String, dynamic>{};
          existing['payload'] = mergePlanMutationPayloads(prevPayload, nextPayload);
          // The projection is local-only and represents the newest complete
          // edit. Never restore an older snapshot for a newer legacy write.
          existing.remove(recoveryProjectionKey);
          if (item[recoveryProjectionKey] is Map) {
            existing[recoveryProjectionKey] = item[recoveryProjectionKey];
          }
          final pb = (item['pocketBaseId'] ?? '').toString().trim();
          if (pb.isNotEmpty) existing['pocketBaseId'] = pb;
          existing['revision'] = _revisionOf(existing) + 1;
          existing['syncStatus'] = item['syncStatus'];
          if (item.containsKey('lastError')) {
            existing['lastError'] = item['lastError'];
          }
          out[idx] = existing;
          continue;
        }
        updateIndexByBiz[scope] = out.length;
        out.add(item);
        continue;
      }

      out.add(item);
    }
    return out;
  }

  static Map<String, dynamic> _baseItem({
    required String operationType,
    required String businessId,
    required String kind,
    required Map<String, dynamic> payload,
    String? pocketBaseId,
    String? originalQueryId,
    String? owner,
    Object? error,
    String syncStatus = syncStatusPending,
    int? createdAt,
  }) {
    return <String, dynamic>{
      'operationId': _newOperationId(),
      'revision': 1,
      'collection': 'plans',
      if (owner != null) ownerKey: owner,
      'operationType': operationType,
      'businessId': businessId,
      if (pocketBaseId != null && pocketBaseId.isNotEmpty)
        'pocketBaseId': pocketBaseId,
      'kind': kind,
      'payload': payload,
      if (originalQueryId != null && originalQueryId.isNotEmpty)
        'originalQueryId': originalQueryId,
      'createdAt': createdAt ?? DateTime.now().millisecondsSinceEpoch,
      'retryCount': 0,
      if (error != null) 'lastError': error.toString(),
      'syncStatus': syncStatus,
    };
  }

  static Map<String, dynamic> newPlanCreateItem({
    required String businessId,
    required Map<String, dynamic> payload,
    String? owner,
    Object? error,
    String syncStatus = syncStatusPending,
    int? createdAt,
  }) => _baseItem(
    operationType: 'create',
    businessId: businessId,
    kind: kindPlanCreate,
    payload: payload,
    originalQueryId: businessId,
    owner: owner,
    error: error,
    syncStatus: syncStatus,
    createdAt: createdAt,
  );

  static Map<String, dynamic> newPlanUpdateItem({
    required String businessId,
    required Map<String, dynamic> patchFields,
    String? pocketBaseId,
    required String originalQueryId,
    String? owner,
    List<String>? tagsLinkPbIds,
    Map<String, dynamic>? recoveryProjection,
    Object? error,
    String syncStatus = syncStatusPending,
  }) {
    final payload = Map<String, dynamic>.from(patchFields);
    if (tagsLinkPbIds != null) {
      payload[payloadTagsLinkKey] = tagsLinkPbIds;
    }
    return {
      ..._baseItem(
        operationType: 'update',
        businessId: businessId,
        pocketBaseId: pocketBaseId,
        originalQueryId: originalQueryId,
        owner: owner,
        kind: kindPlanUpdate,
        payload: payload,
        error: error,
        syncStatus: syncStatus,
      ),
      if (recoveryProjection != null) recoveryProjectionKey: recoveryProjection,
    };
  }

  static Map<String, dynamic> newPlanDeleteItem({
    required String businessId,
    String? pocketBaseId,
    required String originalQueryId,
    String? owner,
    Object? error,
    String syncStatus = syncStatusPending,
  }) => _baseItem(
    operationType: 'delete',
    businessId: businessId,
    pocketBaseId: pocketBaseId,
    originalQueryId: originalQueryId,
    owner: owner,
    kind: kindPlanDelete,
    payload: const <String, dynamic>{},
    error: error,
    syncStatus: syncStatus,
  );

  static Map<String, dynamic> newRecurringSkipItem({
    required String owner, required String businessId, required String virtualId,
    required Map<String, dynamic> payload,
  }) => _baseItem(
    operationType: 'delete', businessId: businessId,
    originalQueryId: virtualId, owner: owner,
    kind: kindPlanRecurrenceSkip, payload: payload,
  );

  static PlanMutationReceipt? receiptForItem(Map<String, dynamic> item) {
    final operationId = (item['operationId'] ?? '').toString().trim();
    final kind = (item['kind'] ?? '').toString().trim();
    final businessId = _bizKey(item);
    if (operationId.isEmpty || kind.isEmpty || businessId.isEmpty) return null;
    return PlanMutationReceipt(
      operationId: operationId,
      revision: _revisionOf(item),
      kind: kind,
      businessId: businessId,
      draftOwner: item[draftOwnerKey] is String
          ? item[draftOwnerKey] as String
          : null,
      owner: ownerOf(item),
      legacyDraftOnly: isLegacyDraftOnly(item),
    );
  }

  static bool _matchesReceipt(
    Map<String, dynamic> item,
    PlanMutationReceipt receipt,
  ) =>
      (item['operationId'] ?? '').toString() == receipt.operationId &&
      _revisionOf(item) == receipt.revision &&
      (item['kind'] ?? '').toString() == receipt.kind &&
      _bizKey(item) == receipt.businessId &&
      ownerOf(item) == receipt.owner;

  static Map<String, dynamic> _appendOwnedMutation(
    List<Map<String, dynamic>> q,
    Map<String, dynamic> item, {
    required String? remembered,
    required String? legacyDraftOwner,
    required bool Function(String owner)? canMutateDraft,
  }) {
    final explicit = ownerOf(item);
    if (explicit != null && legacyDraftOwner != null) {
      for (var i = 0; i < q.length; i++) {
        final old = q[i];
        if (isLegacyDraftOnly(old) &&
            ownerOf(old) == legacyDraftOwner &&
            _bizKey(old) == _bizKey(item)) {
          q[i] = {...old, ownerKey: explicit};
        }
      }
    }
    final inheritedDraft =
        q
            .where(
              (queued) =>
                  _bizKey(queued) == _bizKey(item) &&
                  (explicit == null || ownerOf(queued) == explicit),
            )
            .map((queued) => queued[draftOwnerKey])
            .whereType<String>()
            .firstOrNull ??
        remembered;
    // Remembered Android draft ownership is authoritative only for that
    // draft identity. Never associate it with a different explicit owner.
    if (inheritedDraft != null &&
        explicit != null &&
        inheritedDraft != explicit &&
        inheritedDraft != legacyDraftOwner) {
      throw StateError('Conflicting Android note draft owner');
    }
    final owner = explicit ?? inheritedDraft;
    if (owner == null || canMutateDraft?.call(owner) == false) {
      throw StateError('Plan mutation owner is unknown or no longer active');
    }
    final owned = <String, dynamic>{
      ...item,
      ownerKey: owner,
      if (inheritedDraft != null) draftOwnerKey: inheritedDraft,
    };
    if (ownerOf(owned) != owner) {
      throw StateError('Conflicting plan mutation owner');
    }
    q.add(owned);
    return owned;
  }

  static Future<PlanMutationReceipt?> enqueue(
    SharedPreferences prefs,
    Map<String, dynamic> item, {
    bool Function(String owner)? canMutateDraft,
    String? legacyDraftOwner,
  }) async {
    if (kIsWeb) WebRecordJournal.requirePlanStartupRecoveryComplete();
    return _withWriteLock(() async {
      if (kIsWeb) WebRecordJournal.requirePlanStartupRecoveryComplete();
    final draftPrefKey = '$_draftOwnerPrefPrefix${_bizKey(item)}';
    final remembered = kIsWeb ? null : prefs.getString(draftPrefKey);
    final declared = item[draftOwnerKey];
    final explicit = ownerOf(item);
    if (declared != null &&
        (explicit == null ||
            (declared != explicit && declared != legacyDraftOwner))) {
      throw StateError('Conflicting plan mutation owner');
    }
    if (declared is String && remembered != null && declared != remembered) {
      throw StateError('Conflicting Android note draft owner');
    }
    if (!kIsWeb &&
        declared is String &&
        remembered == null &&
        !await prefs.setString(draftPrefKey, declared)) {
      throw StateError('Unable to persist Android note draft owner');
    }
    PlanMutationReceipt? append(List<Map<String, dynamic>> q) {
      final owned = _appendOwnedMutation(q, item,
        remembered: remembered, legacyDraftOwner: legacyDraftOwner,
        canMutateDraft: canMutateDraft);
      final next = coalesceQueue(q);
      return next.reversed
          .where(
            (candidate) =>
                _scope(candidate) == _scope(owned) &&
                candidate['kind'] == owned['kind'],
          )
          .map(receiptForItem)
          .firstOrNull;
    }

    if (kIsWeb) {
      await _ensureWebMigration(prefs);
      return WebRecordJournal.transactPlan<PlanMutationReceipt?>((
        raw,
        imported,
        put,
      ) async {
        final q = _decode(raw);
        final receipt = append(q);
        await put(jsonEncode(coalesceQueue(q)), imported);
        return receipt;
      });
    }
    final q = await _loadUnlocked(prefs);
    final receipt = append(q);
    await save(prefs, coalesceQueue(q));
    return receipt;
    });
  }

  /// An entire scalar schedule edit is one local transaction. The batch is
  /// all-or-none if ownership, a pending delete, decoding or persistence fails.
  /// Only update items are accepted; creation retains its separate draft contract.
  static Future<List<PlanMutationReceipt>> enqueueUpdatesAtomically(
    SharedPreferences prefs,
    List<Map<String, dynamic>> items, {
    required String owner,
    required bool Function(String owner) canMutateDraft,
    String? legacyDraftOwner,
  }) async {
    if (kIsWeb) WebRecordJournal.requirePlanStartupRecoveryComplete();
    return _withWriteLock(() async {
      if (kIsWeb) WebRecordJournal.requirePlanStartupRecoveryComplete();
    ({List<Map<String, dynamic>> queue, List<PlanMutationReceipt> receipts})
        appendBatch(List<Map<String, dynamic>> queue) {
      final keys = <String>{};
      for (final item in items) {
        final biz = _bizKey(item);
        if (!_isUpdateItem(item) || ownerOf(item) != owner ||
            biz.isEmpty || !keys.add(biz) || item[draftOwnerKey] != null) {
          throw StateError('Invalid plan update batch');
        }
        final remembered = kIsWeb ? null : prefs.getString('$_draftOwnerPrefPrefix$biz');
        _appendOwnedMutation(queue, item, remembered: remembered,
          legacyDraftOwner: legacyDraftOwner, canMutateDraft: canMutateDraft);
      }
      final next = coalesceQueue(queue);
      final receipts = next.where((entry) => ownerOf(entry) == owner &&
          keys.contains(_bizKey(entry)) && _isUpdateItem(entry))
          .map(receiptForItem).whereType<PlanMutationReceipt>().toList();
      if (receipts.length != keys.length || !canMutateDraft(owner)) {
        throw StateError('Plan update batch rejected');
      }
      return (queue: next, receipts: receipts);
    }

    if (kIsWeb) {
      await _ensureWebMigration(prefs);
      return WebRecordJournal.transactPlan<List<PlanMutationReceipt>>(
        (raw, imported, put) async {
          final result = appendBatch(_decode(raw));
          await put(jsonEncode(result.queue), imported);
          return result.receipts;
        },
      );
    }
    final result = appendBatch(await _loadUnlocked(prefs));
    await save(prefs, result.queue);
    return result.receipts;
    });
  }

  static Future<bool> acknowledge(
    SharedPreferences prefs,
    PlanMutationReceipt? receipt,
  ) => _withWriteLock(() async {
    if (receipt == null) return false;
    if (kIsWeb) {
      await _ensureWebMigration(prefs);
      return WebRecordJournal.transactPlan<bool>((raw, imported, put) async {
        final q = _decode(raw);
        final next = q
            .where((item) => !_matchesReceipt(item, receipt))
            .toList();
        if (next.length == q.length) return false;
        await put(jsonEncode(next), imported);
        return true;
      });
    }
    final q = await _loadUnlocked(prefs);
    final next = q.where((item) => !_matchesReceipt(item, receipt)).toList();
    if (next.length == q.length) return false;
    await save(prefs, next);
    return true;
  });

  /// Replay only owned, independent work. False means not acknowledged
  /// (including an in-flight create or an obsolete receipt); subsequent
  /// mutations of that row and explicit dependent parent relations must wait.
  static Future<void> replayIndependent(
    List<Map<String, dynamic>> snapshot, {
    required String owner,
    String? legacyDraftOwner,
    required bool Function() canContinue,
    required Future<bool> Function(Map<String, dynamic>) replay,
  }) async {
    final blocked = <String>{};
    Set<String> aliases(Map<String, dynamic> item) => {
      for (final key in ['businessId', 'pocketBaseId', 'originalQueryId'])
        if (item[key] is String && (item[key] as String).trim().isNotEmpty)
          (item[key] as String).trim(),
    };
    for (final item in snapshot) {
      if (!canContinue()) break;
      if (!visibleToOwner(item, owner, legacyDraftOwner: legacyDraftOwner))
        continue;
      final ids = aliases(item);
      final payload = item['payload'];
      final parent = payload is Map ? payload['parent_plan_id'] : null;
      if (ids.any(blocked.contains) ||
          (parent is String && blocked.contains(parent))) {
        blocked.addAll(ids);
        continue;
      }
      if (!await replay(item)) blocked.addAll(ids);
    }
  }

  static Future<bool> markRetryIfCurrent(
    SharedPreferences prefs,
    PlanMutationReceipt? receipt, {
    required String lastError,
    String? syncStatus,
  }) => _withWriteLock(() async {
    if (receipt == null) return false;
    Future<bool> update(
      List<Map<String, dynamic>> q,
      Future<void> Function(List<Map<String, dynamic>>) persist,
    ) async {
      var changed = false;
      for (final item in q) {
        if (!_matchesReceipt(item, receipt)) continue;
        item['retryCount'] = ((item['retryCount'] as num?)?.toInt() ?? 0) + 1;
        item['lastError'] = lastError;
        if (syncStatus != null) item['syncStatus'] = syncStatus;
        changed = true;
      }
      if (changed) await persist(q);
      return changed;
    }

    if (kIsWeb) {
      await _ensureWebMigration(prefs);
      return WebRecordJournal.transactPlan<bool>(
        (raw, imported, put) =>
            update(_decode(raw), (q) => put(jsonEncode(q), imported)),
      );
    }
    return update(await _loadUnlocked(prefs), (q) => save(prefs, q));
  });

  static Future<void> removePendingForBusinessId(
    SharedPreferences prefs,
    String businessId, {
    required String owner,
    String? legacyDraftOwner,
  }) => _withWriteLock(() async {
    final biz = businessId.trim();
    if (biz.isEmpty || owner.isEmpty) return;
    if (kIsWeb) {
      await _ensureWebMigration(prefs);
      await WebRecordJournal.transactPlan<void>((raw, imported, put) async {
        final q = _decode(raw);
        final next = q
            .where(
              (e) =>
                  _bizKey(e) != biz ||
                  !visibleToOwner(e, owner, legacyDraftOwner: legacyDraftOwner),
            )
            .toList();
        if (next.length != q.length) await put(jsonEncode(next), imported);
      });
      return;
    }
    final q = await _loadUnlocked(prefs);
    final next = q
        .where(
          (e) =>
              _bizKey(e) != biz ||
              !visibleToOwner(e, owner, legacyDraftOwner: legacyDraftOwner),
        )
        .toList();
    if (next.length != q.length) await save(prefs, next);
  });
}

// Coalescing two offline owner edits must not discard the earlier edit base.
// Otherwise a guest merge could mistake the first unsent edit for remote state.
Map<String, dynamic> mergePlanMutationPayloads(
  Map<String, dynamic> previous, Map<String, dynamic> next,
) {
  final oldDoc = previous['notes_delta'];
  final newDoc = next['notes_delta'];
  final merged = <String, dynamic>{...previous, ...next};
  // Legacy resolved link IDs and modern unresolved tag snapshots represent
  // the same field. New explicit tag intent replaces the old representation;
  // an unrelated scalar edit leaves the previous tag intent untouched.
  const link = PlanMutationOutbox.payloadTagsLinkKey;
  const snapshot = PlanMutationOutbox.payloadTagsSnapshotKey;
  if (next.containsKey(snapshot) && !next.containsKey(link)) {
    merged.remove(link);
  } else if (next.containsKey(link) && !next.containsKey(snapshot)) {
    merged.remove(snapshot);
  }
  const key = '_lifeosSharedEditBase';
  if (oldDoc is Map && newDoc is Map && oldDoc[key] is Map && newDoc[key] is Map) {
    final original = Map<String, dynamic>.from(oldDoc[key] as Map);
    final intermediate = Map<String, dynamic>.from(newDoc[key] as Map);
    final alternatives = <dynamic>[
      if (original['alternatives'] is List) ...original['alternatives'] as List,
      if (intermediate['alternatives'] is List) ...intermediate['alternatives'] as List,
      {'document': intermediate['document'], 'title': intermediate['title']},
    ];
    // A previous revision may have reached PocketBase while a newer local
    // edit was coalesced. Keep bounded intermediate bases for idempotent replay.
    final bounded = alternatives.length > 8
        ? alternatives.sublist(alternatives.length - 8) : alternatives;
    merged['notes_delta'] = <String, dynamic>{
      ...Map<String, dynamic>.from(newDoc),
      key: {...original, 'alternatives': bounded},
    };
  }
  return merged;
}
