import 'dart:async';

import 'package:sembast_web/sembast_web.dart';

/// Share one in-flight open across callers, but never cache a failed open.
class RetryableJournalOpen<T> {
  RetryableJournalOpen(this._open);

  final Future<T> Function() _open;
  Future<T>? _opening;

  Future<T> open() {
    final existing = _opening;
    if (existing != null) return existing;
    final attempt = Future<T>.sync(_open);
    _opening = attempt;
    unawaited(attempt.then<void>((_) {}, onError: (Object _, StackTrace __) {
      if (identical(_opening, attempt)) _opening = null;
    }));
    return attempt;
  }
}

/// Browser-only durable journal. IndexedDB is separate from SharedPreferences
/// (localStorage); a full settings/cache localStorage cannot reject record
/// capture. Sembast transactions serialize writes across multiple open tabs.
///
/// Only call these methods on Flutter Web (kIsWeb); mobile/desktop continue to
/// use their established SharedPreferences outbox.
abstract final class WebRecordJournal {
  static final _store = stringMapStoreFactory.store('record_mutations');
  static final _planStore = stringMapStoreFactory.store('plan_mutations');
  static final _opening = RetryableJournalOpen<Database>(
    () => databaseFactoryWeb.openDatabase('lifeos_record_journal_v1'),
  );

  static Future<Database> _database() => _opening.open();

  /// Start the original database's single-flight open while the authenticated
  /// profile loads. Nothing is written and no local data is exposed by open.
  /// A failure remains recoverable through the normal owner-scoped retry.
  static void warmOpen() {
    unawaited(_database().then<void>((_) {}, onError: (Object _, StackTrace __) {}));
  }

  // A failure in one mutation lane must not block a healthy independent
  // lane. Each flag stays true until that lane's original durable queue was
  // read and projected for the authenticated session.
  static bool recordStartupRecoveryPending = false;
  static bool planStartupRecoveryPending = false;

  static bool get startupRecoveryPending =>
      recordStartupRecoveryPending || planStartupRecoveryPending;

  static set startupRecoveryPending(bool pending) {
    recordStartupRecoveryPending = pending;
    planStartupRecoveryPending = pending;
  }

  static void requireStartupRecoveryComplete() {
    requireRecordStartupRecoveryComplete();
    requirePlanStartupRecoveryComplete();
  }

  static void requireRecordStartupRecoveryComplete() {
    if (recordStartupRecoveryPending) {
      throw StateError('Local record journal is still recovering; retry shortly.');
    }
  }

  static void requirePlanStartupRecoveryComplete() {
    if (planStartupRecoveryPending) {
      throw StateError('Local plan journal is still recovering; retry shortly.');
    }
  }

  /// Bound reads, never an already-started write transaction. The original
  /// database opening stays single-flight, even when a caller stops waiting.
  static Future<T> readWithDeadline<T>(
    Future<T> Function() read, {
    Duration timeout = const Duration(seconds: 2),
  }) => Future<T>.sync(read).timeout(timeout);

  // Read-only cache in its own IndexedDB database, not just another store
  // in the mutation DB. A blocked or large mutation journal cannot hold the
  // next warm display hostage; a cache write cannot delay a capture.
  // Never delete or migrate the original journal or its legacy display rows.
  static final _recordsSnapshotStore =
      stringMapStoreFactory.store('records_read_snapshot');
  static final _displayOpening = RetryableJournalOpen<Database>(
    () => databaseFactoryWeb.openDatabase('lifeos_records_display_v1'),
  );

  static Future<String?> readRecordsSnapshot(String scopedKey) async {
    try {
      final db = await _displayOpening.open();
      final row = await _recordsSnapshotStore.record(scopedKey).get(db);
      final raw = row?['json'] as String?;
      if (raw != null) return raw;
    } catch (_) {
      // The old owner-scoped display cache remains a best-effort fallback.
    }
    try {
      final db = await _database();
      final row = await _recordsSnapshotStore.record(scopedKey).get(db);
      return row?['json'] as String?;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> writeRecordsSnapshot(String scopedKey, String json) async {
    try {
      // Bound waiting for a handle, never an already-started transaction.
      // If opening the display DB stalls, the caller can try its legacy cache.
      final db = await readWithDeadline(_displayOpening.open);
      await _recordsSnapshotStore.record(scopedKey).put(db, {'json': json});
      return true;
    } catch (_) {
      return false;
    }
  }

  /// Read the migration marker and current queue in one consistent snapshot.
  /// Once imported, cold starts do not need a read-write migration transaction.
  static Future<({bool migrated, String? raw})> readRecordQueueState() =>
      _readQueueState(_store, 'records');

  static Future<({bool migrated, String? raw})> _readQueueState(
    StoreRef<String, Map<String, Object?>> store,
    String queue,
  ) async {
    var stage = 'database_open';
    try {
      return await readWithDeadline(() async {
        final db = await _database();
        stage = 'queue_read';
        final row = await store.record('queue').get(db);
        return (migrated: row?['legacy_imported'] == true, raw: row?['raw'] as String?);
      });
    } catch (error) {
      print('WEB_JOURNAL_READ queue=$queue stage=$stage error=${error.runtimeType}');
      rethrow;
    }
  }

  static Future<String?> readRaw() async =>
      (await readRecordQueueState()).raw;

  /// Atomic read-modify-write on the full journal. A transaction may replay
  /// under cross-tab contention, so [action] must be free of outside effects.
  static Future<T> transact<T>(
    Future<T> Function(
      String? current,
      bool legacyImported,
      Future<void> Function(String raw, bool legacyImported) put,
    ) action,
  ) async {
    final db = await _database();
    return db.transaction<T>((txn) async {
      final ref = _store.record('queue');
      final row = await ref.get(txn);
      final raw = row?['raw'] as String?;
      final migrated = row?['legacy_imported'] == true;
      Future<void> put(String value, bool imported) async {
        await ref.put(txn, <String, Object?>{
          'raw': value,
          'legacy_imported': imported,
        });
      }
      return action(raw, migrated, put);
    });
  }

  /// Independent durable plan outbox, using the same cross-tab transaction
  /// guarantees as the records journal. Never store plan mutations in web
  /// localStorage, which may be full with cached application data.
  static Future<({bool migrated, String? raw})> readPlanQueueState() =>
      _readQueueState(_planStore, 'plans');

  static Future<String?> readPlanRaw() async =>
      (await readPlanQueueState()).raw;

  static Future<T> transactPlan<T>(
    Future<T> Function(
      String? current,
      bool legacyImported,
      Future<void> Function(String raw, bool legacyImported) put,
    ) action,
  ) async {
    final db = await _database();
    return db.transaction<T>((txn) async {
      final ref = _planStore.record('queue');
      final row = await ref.get(txn);
      final raw = row?['raw'] as String?;
      final migrated = row?['legacy_imported'] == true;
      Future<void> put(String value, bool imported) async {
        await ref.put(txn, <String, Object?>{
          'raw': value,
          'legacy_imported': imported,
        });
      }
      return action(raw, migrated, put);
    });
  }

  /// A separate IndexedDB record, independent of the potentially full
  /// SharedPreferences localStorage. Null deletes the preference for tests or
  /// intentional reset; false is a first-class persisted value.
  static Future<bool?> readPreferenceBool(String key) async {
    final db = await _database();
    final row = await _store.record('preference:$key').get(db);
    return row?['enabled'] as bool?;
  }

  static Future<void> writePreferenceBool(String key, bool? enabled) async {
    final db = await _database();
    await db.transaction<void>((txn) async {
      final ref = _store.record('preference:$key');
      if (enabled == null) {
        await ref.delete(txn);
      } else {
        await ref.put(txn, <String, Object?>{'enabled': enabled});
      }
    });
  }

  static Future<String?> readDraft(String key) async {
    final db = await _database();
    final row = await _store.record('draft:$key').get(db);
    return row?['text'] as String?;
  }

  static Future<bool> writeDraft(String key, String text) async {
    final db = await _database();
    return db.transaction<bool>((txn) async {
      final ref = _store.record('draft:$key');
      if (text.isEmpty) {
        await ref.delete(txn);
      } else {
        await ref.put(txn, <String, Object?>{'text': text});
      }
      return true;
    });
  }
}
