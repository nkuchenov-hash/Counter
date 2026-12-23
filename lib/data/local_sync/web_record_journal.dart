import 'dart:async';

import 'indexed_journal_stub.dart'
    if (dart.library.js_interop) 'indexed_journal_web.dart';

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
/// capture. Native IndexedDB revision transactions serialize writes across tabs.
///
/// Only call these methods on Flutter Web (kIsWeb); mobile/desktop continue to
/// use their established SharedPreferences outbox.
abstract final class WebRecordJournal {
  static const _store = 'record_mutations';
  static const _planStore = 'plan_mutations';
  static const _journal = IndexedJournal('lifeos_record_journal_v1');

  /// Open the original journal without loading unrelated display rows/drafts.
  static void warmOpen() {
    unawaited(_journal.warmOpen().then<void>((_) {}, onError: (Object _, StackTrace __) {}));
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
  /// read may be abandoned safely, but a write transaction is never timed out.
  static Future<T> readWithDeadline<T>(
    Future<T> Function() read, {
    Duration timeout = const Duration(seconds: 2),
  }) => Future<T>.sync(read).timeout(timeout);

  // Read-only cache in its own IndexedDB database, not just another store
  // in the mutation DB. A blocked or large mutation journal cannot hold the
  // next warm display hostage; a cache write cannot delay a capture.
  // Never delete or migrate the original journal or its legacy display rows.
  static const _recordsSnapshotStore = 'records_read_snapshot';
  static const _display = IndexedJournal('lifeos_records_display_v1');

  static Future<String?> readRecordsSnapshot(String scopedKey) async {
    try {
      final row = await _display.read(_recordsSnapshotStore, scopedKey);
      final raw = row?['json'] as String?;
      if (raw != null) return raw;
    } catch (_) {
      // Legacy owner-scoped snapshot remains a best-effort fallback.
    }
    try {
      final row = await _journal.read(_recordsSnapshotStore, scopedKey);
      return row?['json'] as String?;
    } catch (_) {
      return null;
    }
  }

  static Future<bool> writeRecordsSnapshot(String scopedKey, String json) async {
    try {
      await _display.transact<void>(_recordsSnapshotStore, scopedKey,
          (_, put) => put({'json': json}));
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
    String store,
    String queue,
  ) async {
    try {
      final row = await _journal.read(store, 'queue');
      return _queueState(row);
    } catch (error) {
      print('WEB_JOURNAL_READ queue=$queue stage=indexed_row error=${error.runtimeType}');
      rethrow;
    }
  }

  static ({bool migrated, String? raw}) _queueState(JournalValue? row) {
    if (row == null) return (migrated: false, raw: null);
    if (row['raw'] is! String || row['legacy_imported'] is! bool) {
      throw const FormatException('Invalid durable queue row');
    }
    return (migrated: row['legacy_imported'] as bool, raw: row['raw'] as String);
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
  ) => _transactQueue(_store, action);

  static Future<T> _transactQueue<T>(
    String store,
    Future<T> Function(
      String? current,
      bool legacyImported,
      Future<void> Function(String raw, bool legacyImported) put,
    ) action,
  ) => _journal.transact<T>(store, 'queue', (row, put) {
    final state = _queueState(row);
    return action(state.raw, state.migrated,
      (raw, imported) => put({'raw': raw, 'legacy_imported': imported}));
  });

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
  ) => _transactQueue(_planStore, action);

  /// A separate IndexedDB record, independent of the potentially full
  /// SharedPreferences localStorage. Null deletes the preference for tests or
  /// intentional reset; false is a first-class persisted value.
  static Future<bool?> readPreferenceBool(String key) async =>
      (await _journal.read(_store, 'preference:$key'))?['enabled'] as bool?;

  static Future<void> writePreferenceBool(String key, bool? enabled) =>
      _journal.transact<void>(_store, 'preference:$key',
          (_, put) => put(enabled == null ? null : {'enabled': enabled}));

  static Future<String?> readDraft(String key) async =>
      (await _journal.read(_store, 'draft:$key'))?['text'] as String?;

  static Future<bool> writeDraft(String key, String text) =>
      _journal.transact<bool>(_store, 'draft:$key', (_, put) async {
        await put(text.isEmpty ? null : {'text': text});
        return true;
      });
}
