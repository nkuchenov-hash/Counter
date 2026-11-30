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
    if (raw == null || raw.trim().isEmpty) return [];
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
  static Future<void> _writeBarrier = Future<void>.value();

  static Future<T> _serializeWrite<T>(Future<T> Function() action) {
    final next = _writeBarrier.then((_) => action());
    _writeBarrier = next.then<void>(
      (_) {},
      onError: (Object _, StackTrace __) {},
    );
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
    await WebRecordJournal.transact<void>((raw, migrated, put) async {
      if (migrated) return;
      final existing = _decode(raw);
      final previous = _decode(legacy);
      await put(jsonEncode(coalesceQueue([...existing, ...previous])), true);
    });
    if (legacy != null) {
      // This only frees scarce localStorage space. If remove fails, the
      // journal's imported marker prevents future re-import/duplicates.
      try {
        await prefs.remove(_prefsKey);
      } catch (_) {}
    }
  }

  static Future<List<Map<String, dynamic>>> load(SharedPreferences prefs) async {
    await _writeBarrier;
    if (kIsWeb) {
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

  /// Collapse redundant pending work per record while preserving global FIFO order.
  ///
  /// Ordering rules (O1.4):
  /// - **highlander_start → stop_patch:** both kept in order for the same `businessId`
  ///   (Singleton Timeline: server stops old primaries on start replay, then stop PATCH).
  /// - **record_update:** merges payloads per `businessId` (edits after start in queue order).
  /// - **record_delete:** drops all earlier pending ops for the same `businessId`.
  /// - Non-retriable HTTP codes drop the item on flush (no infinite retry loop).
  static List<Map<String, dynamic>> coalesceQueue(List<Map<String, dynamic>> q) {
    final out = <Map<String, dynamic>>[];
    final updateIndexByBiz = <String, int>{};

    for (final raw in q) {
      final item = Map<String, dynamic>.from(raw);
      final biz = _bizKey(item);
      final kind = (item['kind'] ?? '').toString();

      if (_isDeleteItem(item)) {
        if (biz.isNotEmpty) {
          out.removeWhere((e) => _bizKey(e) == biz);
          updateIndexByBiz.clear();
          for (var i = 0; i < out.length; i++) {
            final candidate = out[i];
            if (_isRecordUpdateItem(candidate)) {
              updateIndexByBiz[_bizKey(candidate)] = i;
            }
          }
        }
        out.add(item);
        continue;
      }

      if (biz.isNotEmpty &&
          out.any((e) => _bizKey(e) == biz && _isDeleteItem(e))) {
        continue;
      }

      // A retry of the same capture cannot enqueue another create.
      if ((kind == kindHighlanderStart || kind == kindRecordCreate) &&
          biz.isNotEmpty &&
          out.any((e) => _bizKey(e) == biz &&
              (e['kind'] == kindHighlanderStart ||
                  e['kind'] == kindRecordCreate))) {
        continue;
      }

      if (_isRecordUpdateItem(item)) {
        if (biz.isNotEmpty && updateIndexByBiz.containsKey(biz)) {
          final idx = updateIndexByBiz[biz]!;
          final existing = Map<String, dynamic>.from(out[idx]);
          final prevPayload = existing['payload'] is Map
              ? Map<String, dynamic>.from(existing['payload'] as Map)
              : <String, dynamic>{};
          final nextPayload = item['payload'] is Map
              ? Map<String, dynamic>.from(item['payload'] as Map)
              : <String, dynamic>{};
          existing['payload'] = <String, dynamic>{...prevPayload, ...nextPayload};
          // A newer update must invalidate a stale in-flight acknowledgement.
          existing['operationId'] = item['operationId'];
          final pb = (item['pocketBaseId'] ?? '').toString().trim();
          if (pb.isNotEmpty) existing['pocketBaseId'] = pb;
          out[idx] = existing;
          continue;
        }
        if (biz.isNotEmpty) updateIndexByBiz[biz] = out.length;
        out.add(item);
        continue;
      }

      if (kind == kindStopPatch && biz.isNotEmpty) {
        updateIndexByBiz.remove(biz);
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
    Object? error,
    String syncStatus = syncStatusPending,
  }) =>
      _baseItem(
        operationType: 'create',
        businessId: businessId,
        kind: kindHighlanderStart,
        payload: runningFields,
        error: error,
        syncStatus: syncStatus,
      );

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

  /// Project already authorized durable actions; never use the processing clock.
  /// Does not write to the server or modify closed authoritative intervals.
  static void projectPendingTimelineHandoffs(
    List<Map<String, dynamic>> rows,
    List<Map<String, dynamic>> queue,
    String userId,
  ) {
    if (queue.isEmpty) return;
    final byId = <String, int>{};
    final active = <int>{};
    bool primaryOpen(Map<String, dynamic> r) =>
        (r['parent_id'] ?? '').toString().trim().isEmpty &&
        r['status'] == 'running' &&
        (r['end_time'] ?? '').toString().trim().isEmpty;
    DateTime? startOf(Map<String, dynamic> r) =>
        DateTime.tryParse((r['start_time'] ?? '').toString());
    for (var i = 0; i < rows.length; i++) {
      final r = rows[i];
      if ((r['user_id'] ?? '').toString() != userId) continue;
      final id = (r['record_id'] ?? '').toString();
      if (id.isNotEmpty) byId[id] = i;
      if (primaryOpen(r)) active.add(i);
    }
    void close(int index, DateTime end) {
      final r = rows[index];
      final start = startOf(r);
      if (start == null || end.isBefore(start)) return;
      if (r['status'] != 'running' ||
          (r['end_time'] ?? '').toString().trim().isNotEmpty) return;
      rows[index] = <String, dynamic>{
        ...r,
        'status': 'stopped',
        'end_time': end.toUtc().toIso8601String(),
        '_localHighlanderEnd': end.toUtc().toIso8601String(),
      };
      active.remove(index);
    }
    for (final item in queue) {
      final raw = item['payload'];
      if (raw is! Map) continue;
      final index = byId[_bizKey(item)];
      if (index == null) continue;
      final kind = item['kind'];
      if (kind == kindStopPatch) {
        if (item['ownerId'] != null && item['ownerId'] != userId) continue;
        final end = DateTime.tryParse((raw['end_time'] ?? '').toString());
        if (end != null) close(index, end);
        continue;
      }
      final isStart = kind == kindHighlanderStart;
      final completedPrimary = kind == kindRecordCreate && raw['status'] == 'completed' &&
          (raw['parent_id'] ?? '').toString().isEmpty;
      if ((!isStart && !completedPrimary) || raw['user_id'] != userId) continue;
      final start = DateTime.tryParse((raw['start_time'] ?? '').toString());
      if (start == null) continue;
      final previous = active.where((i) {
        final prior = startOf(rows[i]);
        return i != index && prior != null && prior.isBefore(start);
      }).toList();
      if (previous.length == 1) close(previous.single, start);
      if (isStart && primaryOpen(rows[index])) active.add(index);
    }
  }

  static Map<String, dynamic> newStopPatchItem({
    required String businessId,
    required String pocketBaseId,
    required String originalQueryId,
    String? endTimeIso,
    String? expectedStartIso,
    String? ownerId,
    Object? error,
    String syncStatus = syncStatusPending,
  }) =>
      <String, dynamic>{..._baseItem(
        operationType: 'update',
        businessId: businessId,
        pocketBaseId: pocketBaseId,
        originalQueryId: originalQueryId,
        kind: kindStopPatch,
        payload: <String, dynamic>{
          'status': 'stopped',
          if (endTimeIso != null) 'end_time': endTimeIso,
          if (expectedStartIso != null) 'expected_start': expectedStartIso,
        },
        error: error,
        syncStatus: syncStatus,
      ), if (ownerId != null && ownerId.isNotEmpty) 'ownerId': ownerId};

  static Map<String, dynamic> newRecordUpdateItem({
    required String businessId,
    required Map<String, dynamic> patchFields,
    String? pocketBaseId,
    required String originalQueryId,
    Object? error,
    String syncStatus = syncStatusPending,
  }) =>
      _baseItem(
        operationType: 'update',
        businessId: businessId,
        pocketBaseId: pocketBaseId,
        originalQueryId: originalQueryId,
        kind: kindRecordUpdate,
        payload: patchFields,
        error: error,
        syncStatus: syncStatus,
      );

  static Map<String, dynamic> newRecordDeleteItem({
    required String businessId,
    String? pocketBaseId,
    required String originalQueryId,
    Object? error,
    String syncStatus = syncStatusPending,
  }) =>
      _baseItem(
        operationType: 'delete',
        businessId: businessId,
        pocketBaseId: pocketBaseId,
        originalQueryId: originalQueryId,
        kind: kindRecordDelete,
        payload: const <String, dynamic>{},
        error: error,
        syncStatus: syncStatus,
      );

  static Future<void> enqueue(
    SharedPreferences prefs,
    Map<String, dynamic> item,
  ) => enqueueAll(prefs, [item]);

  /// Atomically stage dependent operations (e.g. stop old child + create new).
  static Future<void> enqueueAll(
    SharedPreferences prefs,
    List<Map<String, dynamic>> items,
  ) => _serializeWrite(() async {
    if (kIsWeb) {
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
