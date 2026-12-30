import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'web_record_journal.dart';

/// Local-only queue for PocketBase **records** mutations when the network fails.
///
/// Bodies must be JSON-serializable (ISO strings, primitives, lists of strings).
///
/// ## O1 manual verification scenarios
/// - **Edit offline → restart → reconnect:** PATCH payload persists in prefs;
///   `flushPendingRecordMutations` replays; server row merges into cache.
/// - **Delete offline → restart → reconnect:** DELETE queued with `businessId`;
///   replay resolves PB id (or uses stored `pocketBaseId`) then deletes.
/// - **Delete already-deleted server row:** replay DELETE returns 404 → treated as
///   successful purge (ghost reconciliation).
/// - **Auth expired (401/403):** mutation enqueued with `syncStatus: paused_auth`;
///   `offlineSync.authPaused` blocks flush; mutation stays pending until re-auth.
///
/// ## Ordering / coalescing (`coalesceQueue`)
/// - FIFO preserved across distinct records.
/// - **Delete** drops all earlier pending ops for the same `businessId` (create,
///   update, stop) — local tombstone wins.
/// - **Update** merges into one pending update per `businessId` (payload union).
/// - **Start before stop** for the same record: distinct kinds are kept in order
///   unless superseded by delete.
abstract final class RecordMutationOutbox {
  static const String _prefsKey = 'record_mutation_outbox_v1';

  static const String kindHighlanderStart = 'highlander_start';
  static const String kindRecordCreate = 'record_create';
  static const String kindStopPatch = 'stop_patch';
  static const String kindRecordUpdate = 'record_update';
  static const String kindRecordDelete = 'record_delete';

  static const String syncStatusPending = 'pending';
  static const String syncStatusPausedAuth = 'paused_auth';

  static List<Map<String, dynamic>> _decode(String? raw) {
    if (raw == null) return [];
    // Corruption must never be interpreted as an empty queue. Doing so would
    // let the next enqueue overwrite outstanding user-created records.
    final decoded = jsonDecode(raw);
    if (decoded is! List || decoded.any((e) => e is! Map)) {
      throw const FormatException('Invalid record outbox journal');
    }
    return [for (final e in decoded) Map<String, dynamic>.from(e as Map)];
  }

  // Serialize all read-modify-write operations. A flush acknowledgement must
  // never overwrite a create enqueued while the network request was running.
  static Future<void>? _writeBarrier;

  static Future<T> _serializeWrite<T>(Future<T> Function() action) {
    final prior = _writeBarrier;
    final next = prior == null ? Future<T>.sync(action) : prior.then((_) => action());
    late final Future<void> tail;
    void release() {
      if (identical(_writeBarrier, tail)) _writeBarrier = null;
    }
    tail = next.then<void>((_) => release(), onError: (Object _, StackTrace __) => release());
    _writeBarrier = tail;
    return next;
  }

  static Future<void> _persist(
    SharedPreferences prefs,
    List<Map<String, dynamic>> items,
  ) async {
    final encoded = jsonEncode(items);
    if (!await prefs.setString(_prefsKey, encoded)) {
      throw StateError('Unable to persist record mutation outbox');
    }
  }

  /// One-time lossless migration: copy the existing localStorage queue into
  /// IndexedDB, then remove the old key only after the IndexedDB transaction
  /// commits. The migration marker is inside the same transaction as its data.
  static Future<void> _ensureWebMigration(SharedPreferences prefs) async {
    final legacy = prefs.getString(_prefsKey);
    final importedNow = await WebRecordJournal.transact<bool>(
      (raw, migrated, put) async {
        if (migrated) return false;
        final existing = _decode(raw);
        final previous = _decode(legacy);
        await put(jsonEncode(coalesceQueue([...existing, ...previous])), true);
        return true;
      },
    );
    if (importedNow && legacy != null) {
      // Only a key imported by this transaction may be cleaned up. A newer
      // value from an older tab must not be deleted because the marker is set.
      // Reload and compare before best-effort cleanup.
      try {
        await prefs.reload();
        if (prefs.getString(_prefsKey) == legacy) {
          await prefs.remove(_prefsKey);
        }
      } catch (_) {}
    }
  }

  static Future<List<Map<String, dynamic>>> load(SharedPreferences prefs) async {
    await _writeBarrier;
    if (kIsWeb) {
      final snapshot = await WebRecordJournal.readRecordQueueState();
      if (snapshot.migrated) return _decode(snapshot.raw);
      await _ensureWebMigration(prefs);
      return _decode(await WebRecordJournal.readRaw());
    }
    return _decode(prefs.getString(_prefsKey));
  }

  static Future<void> save(
    SharedPreferences prefs,
    List<Map<String, dynamic>> items,
  ) => _serializeWrite(() async {
    if (kIsWeb) {
      await _ensureWebMigration(prefs);
      await WebRecordJournal.transact<void>((_, migrated, put) async {
        await put(jsonEncode(items), migrated);
      });
    } else {
      await _persist(prefs, items);
    }
  });

  static Future<void> replaceAll(
    SharedPreferences prefs,
    List<Map<String, dynamic>> items,
  ) => save(prefs, items);

  /// Acknowledgement cannot remove an entry added while a network operation
  /// was running. Read and write the latest queue in one IndexedDB transaction.
  static Future<bool> acknowledge(
    SharedPreferences prefs,
    String operationId,
  ) => _serializeWrite(() async {
    if (operationId.isEmpty) return false;
    if (kIsWeb) {
      await _ensureWebMigration(prefs);
      return WebRecordJournal.transact<bool>((raw, migrated, put) async {
        final items = _decode(raw);
        final before = items.length;
        items.removeWhere((item) => item['operationId'] == operationId);
        if (items.length == before) return false;
        await put(jsonEncode(items), migrated);
        return true;
      });
    }
    final items = _decode(prefs.getString(_prefsKey));
    final before = items.length;
    items.removeWhere((item) => item['operationId'] == operationId);
    if (before == items.length) return false;
    await _persist(prefs, items);
    return true;
  });

  static Future<void> markFailure(
    SharedPreferences prefs,
    String operationId, {
    required String error,
  }) => _serializeWrite(() async {
    if (kIsWeb) {
      await _ensureWebMigration(prefs);
      await WebRecordJournal.transact<void>((raw, migrated, put) async {
        final items = _decode(raw);
        for (final item in items) {
          if (item['operationId'] != operationId) continue;
          item['retryCount'] = ((item['retryCount'] as num?)?.toInt() ?? 0) + 1;
          item['lastError'] = error;
          await put(jsonEncode(items), migrated);
          break;
        }
      });
      return;
    }
    final items = _decode(prefs.getString(_prefsKey));
    for (final item in items) {
      if (item['operationId'] != operationId) continue;
      item['retryCount'] = ((item['retryCount'] as num?)?.toInt() ?? 0) + 1;
      item['lastError'] = error;
      await _persist(prefs, items);
      break;
    }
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
    return kind == kindRecordDelete || op == 'delete';
  }

  static bool _isRecordUpdateItem(Map<String, dynamic> item) {
    final kind = (item['kind'] ?? '').toString();
    return kind == kindRecordUpdate;
  }

  /// Captured PocketBase auth row, never a business profile ID.
  static String? ownerOf(Map<String, dynamic> item) {
    final recorded = (item['owner_id'] ?? '').toString().trim();
    final kind = item['kind'];
    if (kind == kindRecordCreate || kind == kindHighlanderStart) {
      final payload = item['payload'];
      final captured = payload is Map ? (payload['user_id'] ?? '').toString().trim() : '';
      if (captured.isEmpty || (recorded.isNotEmpty && recorded != captured)) return null;
      return captured;
    }
    if (kind != kindStopPatch && kind != kindRecordUpdate && kind != kindRecordDelete) return null;
    return recorded.isEmpty ? null : recorded;
  }

  static (String, String)? _ownedKey(Map<String, dynamic> item) {
    final owner = ownerOf(item);
    final business = _bizKey(item);
    return owner == null || business.isEmpty ? null : (owner, business);
  }

  /// Collapse redundant work only for a proven owner/business pair.
  /// Unknown legacy entries are retained independently, without destructive
  /// merging, including during IndexedDB migration.
  static List<Map<String, dynamic>> coalesceQueue(List<Map<String, dynamic>> q) {
    final out = <Map<String, dynamic>>[];
    final updateIndexByKey = <(String, String), int>{};

    for (final raw in q) {
      final item = Map<String, dynamic>.from(raw);
      final key = _ownedKey(item);
      final kind = item['kind'];
      if (key == null) {
        final biz = _bizKey(item);
        updateIndexByKey.removeWhere((owned, _) => owned.$2 == biz);
        out.add(item);
        continue;
      }

      if (_isDeleteItem(item)) {
        out.removeWhere((e) => _ownedKey(e) == key);
        updateIndexByKey.clear();
        for (var i = 0; i < out.length; i++) {
          final candidate = out[i];
          final candidateKey = _ownedKey(candidate);
          if (candidateKey == null) {
            final biz = _bizKey(candidate);
            updateIndexByKey.removeWhere((owned, _) => owned.$2 == biz);
          } else if (_isRecordUpdateItem(candidate)) {
            updateIndexByKey[candidateKey] = i;
          } else if (candidate['kind'] == kindStopPatch || _isDeleteItem(candidate)) {
            updateIndexByKey.remove(candidateKey);
          }
        }
        out.add(item);
        continue;
      }

      if (out.any((e) => _ownedKey(e) == key && _isDeleteItem(e))) continue;

      if ((kind == kindHighlanderStart || kind == kindRecordCreate) &&
          out.any((e) => _ownedKey(e) == key &&
              (e['kind'] == kindHighlanderStart || e['kind'] == kindRecordCreate))) {
        continue;
      }

      if (_isRecordUpdateItem(item)) {
        final idx = updateIndexByKey[key];
        if (idx != null) {
          final existing = Map<String, dynamic>.from(out[idx]);
          final prevPayload = existing['payload'] is Map
              ? Map<String, dynamic>.from(existing['payload'] as Map)
              : <String, dynamic>{};
          final nextPayload = item['payload'] is Map
              ? Map<String, dynamic>.from(item['payload'] as Map)
              : <String, dynamic>{};
          existing['payload'] = <String, dynamic>{...prevPayload, ...nextPayload};
          // A newer revision invalidates stale in-flight acknowledgements.
          existing['operationId'] = item['operationId'];
          existing['retryCount'] = item['retryCount'] ?? 0;
          existing['syncStatus'] = item['syncStatus'];
          existing.remove('lastError');
          if (item['lastError'] != null) existing['lastError'] = item['lastError'];
          final pb = (item['pocketBaseId'] ?? '').toString().trim();
          if (pb.isNotEmpty) existing['pocketBaseId'] = pb;
          out[idx] = existing;
          continue;
        }
        updateIndexByKey[key] = out.length;
        out.add(item);
        continue;
      }

      if (kind == kindStopPatch) updateIndexByKey.remove(key);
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
    Object? error,
    String syncStatus = syncStatusPending,
  }) {
    return <String, dynamic>{
      'operationId': _newOperationId(),
      'collection': 'records',
      'operationType': operationType,
      'businessId': businessId,
      if (pocketBaseId != null && pocketBaseId.isNotEmpty)
        'pocketBaseId': pocketBaseId,
      'kind': kind,
      'payload': payload,
      if (originalQueryId != null && originalQueryId.isNotEmpty)
        'originalQueryId': originalQueryId,
      'createdAt': DateTime.now().millisecondsSinceEpoch,
      'retryCount': 0,
      if (error != null) 'lastError': error.toString(),
      'syncStatus': syncStatus,
    };
  }

  static Map<String, dynamic> newHighlanderStartItem({
    required String businessId,
    required Map<String, dynamic> runningFields,
    Map<String, String>? predecessorStop,
    bool hasCapturedHandoff = false,
    Object? error,
    String syncStatus = syncStatusPending,
  }) => {
    ..._baseItem(
      operationType: 'create',
      businessId: businessId,
      kind: kindHighlanderStart,
      payload: runningFields,
      error: error,
      syncStatus: syncStatus,
    ),
    if (hasCapturedHandoff) 'handoffVersion': 1,
    if (predecessorStop != null) 'predecessorStop': predecessorStop,
  };

  static Map<String, dynamic> newRecordCreateItem({
    required String businessId,
    required Map<String, dynamic> fields,
    Object? error,
    String syncStatus = syncStatusPending,
  }) =>
      _baseItem(
        operationType: 'create',
        businessId: businessId,
        kind: kindRecordCreate,
        payload: fields,
        error: error,
        syncStatus: syncStatus,
      );

  static Map<String, dynamic> newStopPatchItem({
    required String businessId,
    required String pocketBaseId,
    required String originalQueryId,
    String? endTimeIso,
    String? owner,
    Object? error,
    String syncStatus = syncStatusPending,
  }) => {
      ..._baseItem(
        operationType: 'update',
        businessId: businessId,
        pocketBaseId: pocketBaseId,
        originalQueryId: originalQueryId,
        kind: kindStopPatch,
        payload: <String, dynamic>{
          'status': 'stopped',
          if (endTimeIso != null) 'end_time': endTimeIso,
        },
        error: error,
        syncStatus: syncStatus,
      ),
      if (owner != null && owner.isNotEmpty) 'owner_id': owner,
    };

  static Map<String, dynamic> newRecordUpdateItem({
    required String businessId,
    required Map<String, dynamic> patchFields,
    String? pocketBaseId,
    required String originalQueryId,
    String? owner,
    Object? error,
    String syncStatus = syncStatusPending,
  }) => {
      ..._baseItem(
        operationType: 'update',
        businessId: businessId,
        pocketBaseId: pocketBaseId,
        originalQueryId: originalQueryId,
        kind: kindRecordUpdate,
        payload: patchFields,
        error: error,
        syncStatus: syncStatus,
      ),
      if (owner != null && owner.isNotEmpty) 'owner_id': owner,
  };

  static Map<String, dynamic> newRecordDeleteItem({
    required String businessId,
    String? pocketBaseId,
    required String originalQueryId,
    String? owner,
    Object? error,
    String syncStatus = syncStatusPending,
  }) => {
      ..._baseItem(
        operationType: 'delete',
        businessId: businessId,
        pocketBaseId: pocketBaseId,
        originalQueryId: originalQueryId,
        kind: kindRecordDelete,
        payload: const <String, dynamic>{},
        error: error,
        syncStatus: syncStatus,
      ),
      if (owner != null && owner.isNotEmpty) 'owner_id': owner,
  };

  static Future<void> enqueue(
    SharedPreferences prefs,
    Map<String, dynamic> item,
  ) => enqueueAll(prefs, [item]);

  /// Strict edit acceptance: the coalesced receipt must exist inside the
  /// transaction. A pending delete cannot silently swallow an accepted edit.
  static Future<List<Map<String, dynamic>>?> enqueueEdit(
    SharedPreferences prefs, Map<String, dynamic> item,
  ) async {
    if (kIsWeb) WebRecordJournal.requireRecordStartupRecoveryComplete();
    return _serializeWrite(() async {
      List<Map<String, dynamic>>? merge(String? raw) {
        final next = coalesceQueue(_decode(raw)..add(item));
        if (!next.any((e) => e['operationId'] == item['operationId'])) {
          return null;
        }
        return next;
      }
      if (kIsWeb) {
        WebRecordJournal.requireRecordStartupRecoveryComplete();
        await _ensureWebMigration(prefs);
        return WebRecordJournal.transact<List<Map<String, dynamic>>?>(
          (raw, migrated, put) async {
            final next = merge(raw);
            if (next != null) await put(jsonEncode(next), migrated);
            return next;
          },
        );
      }
      final next = merge(prefs.getString(_prefsKey));
      if (next != null) await _persist(prefs, next);
      return next;
    });
  }

  /// Atomically stage dependent operations (e.g. stop old child + create new).
  static Future<void> enqueueAll(
    SharedPreferences prefs,
    List<Map<String, dynamic>> items,
  ) async {
    if (kIsWeb) WebRecordJournal.requireRecordStartupRecoveryComplete();
    await _serializeWrite(() async {
      if (kIsWeb) {
        WebRecordJournal.requireRecordStartupRecoveryComplete();
        await _ensureWebMigration(prefs);
        await WebRecordJournal.transact<void>((raw, migrated, put) async {
          final q = _decode(raw)..addAll(items);
          await put(jsonEncode(coalesceQueue(q)), migrated);
        });
        return;
      }
      final q = _decode(prefs.getString(_prefsKey))..addAll(items);
      await _persist(prefs, coalesceQueue(q));
    });
  }
}
