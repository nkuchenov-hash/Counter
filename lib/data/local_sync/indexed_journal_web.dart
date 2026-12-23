// Compatible with the pinned Sembast Web JDB v2 on-disk contract.
// No whole-database materialization, migration, deletion or private package API.
import 'dart:async';
import 'dart:js_interop';

import 'package:web/web.dart' as web;

typedef JournalValue = Map<String, Object?>;

typedef _Snapshot = ({int revision, JSAny? primaryKey, JournalValue? value});

class IndexedJournal {
  const IndexedJournal(this.name);
  final String name;

  JSArray<JSString> get _stores => ['entry'.toJS, 'info'.toJS].toJS;

  Future<web.IDBDatabase> _open() {
    final done = Completer<web.IDBDatabase>();
    final request = web.window.indexedDB.open(name, 2);
    final timer = Timer(const Duration(seconds: 2), () {
      if (!done.isCompleted) {
        done.completeError(TimeoutException('IndexedDB open: $name'));
      }
    });
    request.onupgradeneeded = ((web.IDBVersionChangeEvent event) {
      // Only a genuinely new DB may be initialized. Unknown existing formats
      // fail closed; never upgrade or clear an unsent old journal.
      if (event.oldVersion != 0 || done.isCompleted) {
        request.transaction?.abort();
        return;
      }
      final db = request.result as web.IDBDatabase;
      final info = db.createObjectStore('info');
      final entry = db.createObjectStore(
        'entry', web.IDBObjectStoreParameters(autoIncrement: true),
      );
      entry.createIndex('record', ['store'.toJS, 'key'.toJS].toJS);
      entry.createIndex('deleted', 'deleted'.toJS,
          web.IDBIndexParameters(multiEntry: true));
      info.put({'version': 1, 'sembast': 1}.jsify(), 'meta'.toJS);
    }).toJS;
    request.onblocked = ((web.Event _) {
      if (!done.isCompleted) {
        timer.cancel();
        done.completeError(StateError('IndexedDB open blocked: $name'));
      }
    }).toJS;
    request.onerror = ((web.Event _) {
      if (!done.isCompleted) {
        timer.cancel();
        done.completeError(StateError('IndexedDB open failed: ${request.error?.name}'));
      }
    }).toJS;
    request.onsuccess = ((web.Event _) {
      final db = request.result as web.IDBDatabase;
      if (done.isCompleted) {
        db.close();
        return;
      }
      timer.cancel();
      db.onversionchange = ((web.Event _) => db.close()).toJS;
      if (db.version != 2 || !db.objectStoreNames.contains('info') ||
          !db.objectStoreNames.contains('entry')) {
        db.close();
        done.completeError(StateError('Unsupported journal stores'));
      } else {
        done.complete(db);
      }
    }).toJS;
    return done.future;
  }

  Future<void> warmOpen() async {
    final db = await _open();
    db.close();
  }

  JSArray<JSString> _key(String store, String key) =>
      [store.toJS, key.toJS].toJS;

  web.IDBIndex _index(web.IDBObjectStore entry) {
    final index = entry.index('record');
    final path = index.keyPath.dartify();
    if (!entry.autoIncrement || entry.keyPath.dartify() != null ||
        path is! List || path.length != 2 ||
        path[0] != 'store' || path[1] != 'key' || index.multiEntry) {
      throw StateError('Unsupported journal key encoding');
    }
    return index;
  }

  void _validateMeta(JSAny? raw) {
    final meta = raw.dartify();
    if (meta is! Map || meta['version'] != 1 || meta['sembast'] != 1 ||
        meta['codec'] != null) {
      throw StateError('Unsupported journal metadata');
    }
  }

  int _revision(JSAny? raw) {
    final value = raw.dartify();
    if (value == null) return 0;
    if (value is! num || value < 0 || value != value.truncate()) {
      throw StateError('Invalid journal revision');
    }
    return value.toInt();
  }

  JournalValue? _value(JSAny? raw, String store, String key) {
    final list = raw.dartify();
    if (list is! List || list.length > 1) {
      throw StateError('Ambiguous journal row');
    }
    if (list.isEmpty) return null;
    final row = list.single;
    if (row is! Map || row['store'] != store || row['key'] != key) {
      throw StateError('Invalid journal row');
    }
    if (row['deleted'] == 1) return null;
    if (row['deleted'] != null || row['value'] is! Map) {
      throw StateError('Unsupported journal value');
    }
    return Map<String, Object?>.from(row['value'] as Map);
  }

  Future<_Snapshot> _snapshot(String store, String key) async {
    final db = await _open();
    try {
      final tx = db.transaction(_stores, 'readonly');
      final done = Completer<_Snapshot>();
      final timer = Timer(const Duration(seconds: 2), () {
        if (!done.isCompleted) {
          done.completeError(TimeoutException('IndexedDB row read'));
          try { tx.abort(); } catch (_) {}
        }
      });
      tx.onabort = ((web.Event _) {
        if (!done.isCompleted) done.completeError(StateError('Journal read aborted'));
      }).toJS;
      try {
        final index = _index(tx.objectStore('entry'));
        final info = tx.objectStore('info');
        // Queue only four indexed requests in one consistent native snapshot.
        final meta = info.get('meta'.toJS);
        final revision = info.get('revision'.toJS);
        final values = index.getAll(_key(store, key), 2);
        final id = index.getKey(_key(store, key));
        tx.oncomplete = ((web.Event _) {
          if (done.isCompleted) return;
          try {
            _validateMeta(meta.result);
            done.complete((revision: _revision(revision.result),
              primaryKey: id.result, value: _value(values.result, store, key)));
          } catch (e, st) { done.completeError(e, st); }
        }).toJS;
      } catch (e, st) {
        try { tx.abort(); } catch (_) {}
        if (!done.isCompleted) done.completeError(e, st);
      }
      try { return await done.future; } finally { timer.cancel(); }
    } finally { db.close(); }
  }

  Future<JournalValue?> read(String store, String key) async =>
      (await _snapshot(store, key)).value;

  // CAS against the exact JDB global revision, not just this row's revision:
  // old Sembast tabs and native tabs serialize through the same two stores.
  // All IDB mutation requests are issued in native request success callbacks,
  // never after awaiting application futures inside a live transaction.
  Future<int?> _commit(String store, String key, _Snapshot base,
      JournalValue? value) async {
    final db = await _open();
    try {
      final tx = db.transaction(_stores, 'readwrite');
      final done = Completer<int?>();
      int? committedRevision;
      void fail(Object e, StackTrace st) {
        try { tx.abort(); } catch (_) {}
        if (!done.isCompleted) done.completeError(e, st);
      }
      tx.onabort = ((web.Event _) {
        if (!done.isCompleted) done.completeError(StateError('Journal write aborted'));
      }).toJS;
      tx.oncomplete = ((web.Event _) {
        if (!done.isCompleted) done.complete(committedRevision);
      }).toJS;
      try {
        final entry = tx.objectStore('entry');
        _index(entry);
        final info = tx.objectStore('info');
        final revision = info.get('revision'.toJS);
        revision.onsuccess = ((web.Event _) {
          try {
            if (_revision(revision.result) != base.revision) return;
            final priorId = base.primaryKey;
            if (priorId != null) entry.delete(priorId);
            final added = entry.add(<String, Object?>{
              'store': store, 'key': key,
              if (value != null) 'value': value else 'deleted': 1,
            }.jsify());
            added.onsuccess = ((web.Event _) {
              try {
                committedRevision = _revision(added.result);
                info.put(committedRevision!.toJS, 'revision'.toJS);
              } catch (e, st) { fail(e, st); }
            }).toJS;
          } catch (e, st) { fail(e, st); }
        }).toJS;
      } catch (e, st) { fail(e, st); }
      // Never abandon an in-flight write transaction. Commit or abort first.
      final result = await done.future;
      if (result != null) {
        // Sembast's pinned BroadcastChannel revision protocol, after commit.
        // Notification failure must not make a committed write look failed.
        try {
          final bc = web.BroadcastChannel('sembast_web_storage_revision');
          bc.postMessage(<JSAny>[name.toJS, result.toJS].toJS);
          bc.close();
        } catch (_) {}
      }
      return result;
    } finally { db.close(); }
  }

  Future<T> transact<T>(String store, String key,
      Future<T> Function(JournalValue? current,
          Future<void> Function(JournalValue?) put) action) async {
    for (var attempt = 0; attempt < 32; attempt++) {
      final base = await _snapshot(store, key);
      JournalValue? next;
      var dirty = false;
      final result = await action(base.value, (value) async {
        dirty = true;
        next = value;
      });
      if (!dirty) return result;
      if (await _commit(store, key, base, next) != null) return result;
      // The action's existing journal contract is replayable/pure. Retry
      // against a fresh snapshot after another tab won the revision CAS.
    }
    throw StateError('Journal revision contention; retry capture');
  }
}
