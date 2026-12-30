import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'indexed_journal_stub.dart'
    if (dart.library.js_interop) 'indexed_journal_web.dart';

/// Category durability is independent of the Web localStorage quota and of
/// record/plan queues. All IndexedDB updates use the existing replay-safe CAS.
abstract final class CategoryLocalJournal {
  static const _db = IndexedJournal('lifeos_category_journal_v1');
  static const _queueStore = 'category_mutations';
  static const _legacyStore = 'icon_preferences';
  static const _legacyKey = 'legacy';
  static const selectionPrefix = 'takto.category.icon_selection_item.v1.';
  static const selectionAggregate = 'takto.category.icon_selection.v1';
  static const quickKey = 'takto.category.icon_quick_collection.v1';

  static Future<T> webQueue<T>(
    String owner,
    String? legacyRaw,
    Future<T> Function(String? raw, Future<void> Function(String) put) action,
  ) => _db.transact<T>(_queueStore, owner, (row, write) async {
    if (row != null &&
        (row['legacy_imported'] != true || row['raw'] is! String)) {
      throw const FormatException('Invalid category IndexedDB queue');
    }
    var written = false;
    final result = await action((row?['raw'] as String?) ?? legacyRaw, (
      raw,
    ) async {
      written = true;
      await write({'legacy_imported': true, 'raw': raw});
    });
    // Do not write a marker until the caller has successfully parsed the
    // old journal. The original preference is never deleted or rewritten.
    if (row == null && !written) {
      await write({'legacy_imported': true, 'raw': legacyRaw ?? '[]'});
    }
    return result;
  });

  static bool _validSelection(String raw) {
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map && decoded['key'] is String;
    } catch (_) {
      return false;
    }
  }

  /// Legacy values are kept intact; per-category valid values win over the
  /// old aggregate, exactly as they did in the previous application.
  static Map<String, String> _legacySelections(SharedPreferences prefs) {
    final values = <String, String>{};
    final aggregate = prefs.getString(selectionAggregate);
    if (aggregate != null) {
      try {
        final data = jsonDecode(aggregate);
        if (data is Map) {
          for (final entry in data.entries) {
            final raw = jsonEncode(entry.value);
            if (entry.key is String && _validSelection(raw)) {
              values[entry.key as String] = raw;
            }
          }
        }
      } on FormatException {
        /* Original malformed bytes remain untouched. */
      }
    }
    for (final key in prefs.getKeys()) {
      if (!key.startsWith(selectionPrefix)) continue;
      final raw = prefs.getString(key);
      if (raw != null && _validSelection(raw)) {
        values[key.substring(selectionPrefix.length)] = raw;
      }
    }
    return values;
  }

  static Future<({Map<String, String> selections, String? quick})>
  readIconPreferences(SharedPreferences prefs) async {
    if (!kIsWeb)
      return (
        selections: _legacySelections(prefs),
        quick: prefs.getString(quickKey),
      );
    return _db.transact(_legacyStore, _legacyKey, (row, put) async {
      if (row == null) {
        final migrated = _legacySelections(prefs);
        final quick = prefs.getString(quickKey);
        await put({
          'legacy_imported': true,
          'selections': migrated,
          if (quick != null) 'quick': quick,
        });
        return (selections: migrated, quick: quick);
      }
      if (row['legacy_imported'] != true ||
          row['selections'] is! Map ||
          (row['quick'] != null && row['quick'] is! String)) {
        throw const FormatException('Invalid icon preference journal');
      }
      return (
        selections: Map<String, String>.from(row['selections'] as Map),
        quick: row['quick'] as String?,
      );
    });
  }

  static Future<void> writeLocalSelection(
    SharedPreferences prefs,
    String key,
    String raw,
  ) async {
    if (!kIsWeb) {
      if (!await prefs.setString('$selectionPrefix$key', raw)) {
        throw StateError('Could not write category icon');
      }
      return;
    }
    await readIconPreferences(prefs);
    await _db.transact<void>(_legacyStore, _legacyKey, (row, put) {
      if (row == null) throw StateError('Missing migrated icon preferences');
      return put({
        ...row,
        'selections': {
          ...Map<String, String>.from(row['selections'] as Map),
          key: raw,
        },
      });
    });
  }

  static Future<void> writeQuick(SharedPreferences prefs, String raw) async {
    if (!kIsWeb) {
      if (!await prefs.setString(quickKey, raw)) {
        throw StateError('Could not write quick icon collection');
      }
      return;
    }
    await readIconPreferences(prefs);
    await _db.transact<void>(_legacyStore, _legacyKey, (row, put) {
      if (row == null) throw StateError('Missing migrated icon preferences');
      return put({...row, 'quick': raw});
    });
  }

  static Future<String?> readWebCatalog(String owner) async =>
      (await _db.read('category_catalog', owner))?['raw'] as String?;

  static Future<void> writeWebCatalog(String owner, String raw,
      {bool Function()? stillCurrent}) =>
      _db.transact<void>('category_catalog', owner, (_, put) async {
        if (stillCurrent?.call() == false) return;
        await put({'raw': raw});
      });

  // Confirmed remote icons are small and owner-scoped. Keep them separate
  // from the catalog snapshot so a lost response/reload or a full Web cache
  // cannot make an already acknowledged icon disappear.
  static Future<void> _nativeBarrier = Future<void>.value();
  static Future<T> _nativeSerialize<T>(Future<T> Function() action) {
    final next = _nativeBarrier.then((_) => action());
    _nativeBarrier = next.then<void>(
      (_) {},
      onError: (Object _, StackTrace __) {},
    );
    return next;
  }

  static String _nativeKey(String store, String owner) =>
      'category_${store}_v1_$owner';
  static Map<String, dynamic> _map(Object? raw) {
    if (raw == null) return {};
    if (raw is! Map) throw const FormatException('Invalid category state');
    return Map<String, dynamic>.from(raw);
  }

  static Future<Map<String, dynamic>> _readState(
    SharedPreferences prefs,
    String store,
    String owner,
  ) async {
    if (kIsWeb) return _map((await _db.read(store, owner))?['rows']);
    await _nativeBarrier;
    final raw = prefs.getString(_nativeKey(store, owner));
    return _map(raw == null ? null : jsonDecode(raw));
  }

  static Future<void> _updateState(
    SharedPreferences prefs,
    String store,
    String owner,
    bool Function(Map<String, dynamic>) change,
  ) {
    if (kIsWeb) {
      return _db.transact<void>(store, owner, (row, put) async {
        final rows = _map(row?['rows']);
        if (change(rows)) await put({'rows': rows});
      });
    }
    return _nativeSerialize(() async {
      final key = _nativeKey(store, owner);
      final raw = prefs.getString(key);
      final rows = _map(raw == null ? null : jsonDecode(raw));
      if (change(rows) && !await prefs.setString(key, jsonEncode(rows))) {
        throw StateError('Could not save category local state');
      }
    });
  }

  static Future<Map<String, dynamic>> readConfirmed(
    SharedPreferences prefs,
    String owner,
  ) => _readState(prefs, 'icon_confirmed', owner);

  static Future<void> putConfirmed(
    SharedPreferences prefs,
    String owner,
    String rowId,
    Map<String, dynamic> state,
  ) => _updateState(prefs, 'icon_confirmed', owner, (rows) {
    final old = rows[rowId];
    final revision = state['revision'] as int;
    if (old is Map && (old['revision'] as num).toInt() >= revision) {
      return false;
    }
    rows[rowId] = state;
    return true;
  });

  /// A stale offline edit must not erase a newer server selection; retain the
  /// exact displaced intent for recovery rather than silently deleting it.
  static Future<void> archiveConflict(
    SharedPreferences prefs,
    String owner,
    String mutationId,
    Map<String, dynamic> local,
    Map<String, dynamic> remote,
  ) => _updateState(prefs, 'icon_conflicts', owner, (rows) {
    if (rows.containsKey(mutationId)) return false;
    rows[mutationId] = {'local': local, 'remote': remote};
    return true;
  });

  @visibleForTesting
  static Future<Map<String, dynamic>> readConflicts(
    SharedPreferences prefs,
    String owner,
  ) => _readState(prefs, 'icon_conflicts', owner);
}
