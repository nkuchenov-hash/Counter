import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:counter/data/database_service.dart';
import 'package:counter/data/local_sync/record_mutation_outbox.dart';
import 'package:counter/data/local_sync/category_mutation_outbox.dart';
import 'package:counter/data/local_sync/sync_manager.dart';
import 'package:counter/data/local_sync/web_record_journal.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocketbase/pocketbase.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, dynamic> create(String id) =>
    RecordMutationOutbox.newHighlanderStartItem(
      businessId: id,
      runningFields: <String, dynamic>{
        'record_id': id,
        'title': 'Entry $id',
        'status': 'running',
      },
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() => SharedPreferences.setMockInitialValues(<String, Object>{}));

  test('rejected category PATCH remains durable while another category syncs', () async {
    final backend = _Backend()..rejectCategoryPatchId = 'testcategory001';
    await _withAndroidRecordSync(backend, (db, prefs) async {
      await SyncManager.instance.dispose();
      await CategoryMutationOutbox.enqueue(prefs, _owner,
          categoryId: 1, pocketBaseId: 'testcategory001', fields: {'name': 'Rejected'});
      await CategoryMutationOutbox.enqueue(prefs, _owner,
          categoryId: 2, pocketBaseId: 'testcategory002', fields: {'name': 'Accepted'});
      await db.offlineSync.refreshPendingCount();
      await db.flushPendingCategoryMutations();
      expect(backend.categoryPatchIds, ['testcategory001', 'testcategory002']);
      final queue = await CategoryMutationOutbox.load(prefs, _owner);
      expect(queue, hasLength(1));
      expect(queue.single['categoryId'], 1);
      expect(queue.single['fields'], {'name': 'Rejected'});
      expect(db.offlineSync.hasBlockingSyncError, isTrue);
      backend.rejectCategoryPatchId = null;
      await db.flushPendingCategoryMutations();
      expect(await CategoryMutationOutbox.load(prefs, _owner), isEmpty);
      expect(db.offlineSync.isFullySynced, isTrue);
    });
  });

  test('durable record dispatch does not depend on a health preflight', () {
    final outbox = File('lib/data/records/record_outbox_helpers.dart')
        .readAsStringSync();
    final bridge = File('lib/data/categories/category_record_bridge.dart')
        .readAsStringSync();
    for (final (source, signature) in [
      (outbox, 'Future<void> flushPendingRecordMutations('),
      (outbox, 'Future<int?> _runRecordCreateServerPhase('),
      (outbox, 'Future<int?> _runHighlanderStartServerPhase('),
      (bridge, 'Future<String?> _createRecordPb('),
    ]) {
      final start = source.indexOf(signature);
      expect(start, greaterThanOrEqualTo(0));
      final body = source.substring(start);
      final ready = body.indexOf('await ensurePocketBaseReady');
      expect(ready, greaterThanOrEqualTo(0));
      expect(
        body.substring(ready, body.indexOf(';', ready) + 1),
        'await ensurePocketBaseReady(verifyReachability: false);',
      );
      if (source == outbox) {
        expect(body.substring(ready, ready + 450),
            contains('_recordOutboxBackoffActive'));
      }
    }
  });

  test('record replay validates ownership after reads and before retargeting', () {
    final source = File('lib/data/records/record_outbox_helpers.dart')
        .readAsStringSync();
    final begin = source.indexOf('Future<RecordModel?> _existingRecordForCreate(');
    final end = source.indexOf('Future<int?> _runRecordCreateServerPhase(', begin);
    final identityRead = source.substring(begin, end);
    expect(identityRead, contains('if (!_isCurrentRecordCreateOwner(userId))'));
    expect(identityRead, contains('_pbRecordRowUserIdString(found) != userId'));
    final bridge = File('lib/data/categories/category_record_bridge.dart')
        .readAsStringSync();
    expect(bridge, contains('submittedOwner != authRowId'));
  });

  test('cold cache keeps the local start and uses server placement on replay', () {
    final crud = File('lib/data/records/record_crud.dart').readAsStringSync();
    final handoff = File('lib/data/records/record_outbox_helpers.dart')
        .readAsStringSync();
    expect(crud, contains('hasCapturedHandoff: predecessorStop.isNotEmpty'));
    expect(handoff, contains("'/api/lifeos/record-handoff/start'"));
    expect(handoff, contains("DatabaseService._isLikelyPocketBaseRowId(hint) ? hint : ''"));
  });

  test('all primary starts reconcile through one route without a fallback', () {
    final source = File('lib/data/records/record_outbox_helpers.dart')
        .readAsStringSync();
    final begin = source.indexOf('Future<int?> _runHighlanderStartServerPhase(');
    final end = source.indexOf('Future<void> _highlanderPrimaryServerSync(', begin);
    final startPhase = source.substring(begin, end);
    expect(startPhase, contains("'start_time': start.toUtc().toIso8601String()"));
    expect(startPhase, contains("'end_time': null"));
    expect(startPhase, contains("response['updatedRecords']"));
    expect(startPhase, contains("_pb.authStore.token != token"));
    expect(startPhase, isNot(contains('_createRecordPb')));
    expect(startPhase, isNot(contains('createBatch()')));
    expect(source, contains('endTimeIso: stopTimeIso'));
  });

  test('offline start preserves explicit handoff and original boundary', () async {
    final prefs = await SharedPreferences.getInstance();
    const boundary = '2026-12-20T21:02:00.000Z';
    final start = RecordMutationOutbox.newHighlanderStartItem(
      businessId: 'new-primary',
      hasCapturedHandoff: true,
      runningFields: {'record_id': 'new-primary', 'start_time': boundary},
      predecessorStop: {'businessId': 'previous-primary', 'end_time': boundary},
    );
    await RecordMutationOutbox.enqueue(prefs, start);
    final restored = (await RecordMutationOutbox.load(prefs)).single;
    expect(restored['handoffVersion'], 1);
    expect(restored['predecessorStop'], {
      'businessId': 'previous-primary', 'end_time': boundary,
    });
    expect((restored['payload'] as Map)['start_time'], boundary);
  });

  test('an atomic placement conflict retains its item but does not stop new records', () {
    final conflicting = create('unplaced-primary');
    final independent = create('new-primary');
    expect(recordOutboxFailureAllowsIndependentReplay('record_start HTTP 409'), isTrue);
    expect(recordOutboxCanReplayCreate(independent, [conflicting]), isFalse);
    expect(
      recordOutboxCanReplayCreate(
        independent, [conflicting], unplacedBusinessIds: {'unplaced-primary'},
      ),
      isTrue,
    );
    expect(
      recordOutboxCanReplayCreate(
        conflicting, [conflicting], unplacedBusinessIds: {'unplaced-primary'},
      ),
      isFalse,
    );
  });

  test('record replay acknowledges writes before one full refresh', () {
    final source = File(
      'lib/data/records/record_outbox_helpers.dart',
    ).readAsStringSync();
    String between(String start, String next) =>
        source.substring(source.indexOf(start), source.indexOf(next));
    const refresh = '_fetchRecordsIntoCache(forceNetwork: true)';
    final drain = between(
      'Future<void> flushPendingRecordMutations(',
      'Future<int> _replayRecordPatchWithBusinessIdRecovery(',
    );
    final batchRefresh = drain.indexOf('if (refreshAfterReplay &&');
    expect(
      batchRefresh,
      greaterThan(
        drain.indexOf(
          'await RecordMutationOutbox.acknowledge(prefs, operationId)',
        ),
      ),
    );
    expect(drain.substring(0, batchRefresh), isNot(contains(refresh)));
    expect(
      drain.substring(batchRefresh),
      contains('_pb.authStore.record?.id == ownerId'),
    );
    expect(refresh.allMatches(drain), hasLength(1));

    final createPhase = between(
      'Future<int?> _runRecordCreateServerPhase(',
      'Future<int?> _runHighlanderStartServerPhase(',
    );
    expect(createPhase, isNot(contains(refresh)));
    final startPhase = between(
      'Future<int?> _runHighlanderStartServerPhase(',
      'Future<void> _highlanderPrimaryServerSync(',
    );
    expect(startPhase, contains('bool refreshAfterCreate = true'));
    expect(startPhase, contains('if (refreshAfterCreate && _isCurrentRecordCreateOwner(capturedOwner))'));
    expect(source, contains('refreshAfterCreate: false'));
    expect(source, contains('_runHighlanderStartServerPhase(runningFields)'));
  });

  test('release record-create logs distinguish local and server rejection', () {
    final source = File('lib/data/categories/category_record_bridge.dart')
        .readAsStringSync();
    final start = source.indexOf('Future<String?> _createRecordPb(');
    final end = source.indexOf('bool _rowStartWallDayIsProjectedToday(', start);
    final body = source.substring(start, end);
    expect(body, contains("message: 'local_category_relation_unresolved"));
    expect(body, contains("'server_rejected_no_field_details'"));
    expect(body, contains("final data = e.response['data']"));
    expect(body, contains('validation_[a-z0-9_]'));
    expect(body.indexOf("message: 'local_category_relation_unresolved"),
        lessThan(body.indexOf('.create(body: merged)')));
    expect(body.indexOf("'server_rejected_no_field_details'"),
        greaterThan(body.indexOf('on ClientException catch (e)')));
  });

  test('child POST requires a verified owner-scoped parent relation', () {
    final source = File(
      'lib/data/categories/category_record_bridge.dart',
    ).readAsStringSync();
    final start = source.indexOf('Future<String?> _createRecordPb(');
    final end = source.indexOf('bool _rowStartWallDayIsProjectedToday(', start);
    final body = source.substring(start, end);
    final post = body.indexOf('.create(body: merged)');
    expect(body, contains('perPage: 2'));
    expect(body, contains('result.items.length != 1'));
    expect(
      body,
      contains('DatabaseService._pbRecordRowUserIdString(candidate)'),
    );
    expect(body, contains("isSystemId ? 'id' : 'record_id'"));
    expect(body, contains("findParent('record_id', cachedBusinessId)"));
    expect(body, contains('local_parent_relation_unresolved'));
    expect(body, contains("merged['parent_id'] = parentId"));
    expect(body.indexOf("merged['parent_id'] = parentId"), lessThan(post));
    expect(
      body.indexOf('_pb.authStore.record?.id != authRowId'),
      lessThan(post),
    );
    expect(body, isNot(contains("merged.remove('parent_id')")));
  });

  test(
    'a rejected child retains its parent identity across queue reload',
    () async {
      final prefs = await SharedPreferences.getInstance();
      const parentKey = '413df6dc-fb1b-47b6-bf60-29860bdb9df8';
      const childKey = '66fb8a73-e139-45ec-8d35-6684dc08f3dc';
      final child = RecordMutationOutbox.newRecordCreateItem(
        businessId: childKey,
        fields: <String, dynamic>{
          'record_id': childKey,
          'parent_id': parentKey,
          'title': 'Offline child',
          'status': 'completed',
        },
      );
      await RecordMutationOutbox.enqueue(prefs, child);
      await RecordMutationOutbox.markFailure(
        prefs,
        child['operationId'] as String,
        error: 'record_create HTTP 400',
      );
      final retained = (await RecordMutationOutbox.load(prefs)).single;
      expect(retained['operationId'], child['operationId']);
      expect(retained['payload'], child['payload']);
    },
  );

  test('only disjoint metadata edits qualify for child proof after a failure', () {
    final blocked = create('blocked-uuid');
    final keys = recordOutboxIdentityKeys(blocked);
    final edit = RecordMutationOutbox.newRecordUpdateItem(
      businessId: 'independent-uuid',
      pocketBaseId: 'abc123456789012',
      originalQueryId: 'independent-uuid',
      patchFields: {'note': 'Offline note'},
    );
    expect(recordOutboxCanBypassBlockedEntries(edit, keys), isTrue);
    expect(recordOutboxCanBypassBlockedEntries(create('next-start'), keys), isFalse);
    expect(recordOutboxCanBypassBlockedEntries({
      ...edit, 'originalQueryId': 'blocked-uuid',
    }, keys), isFalse);
    expect(recordOutboxCanBypassBlockedEntries({
      ...edit, 'payload': {'end_time': '2026-12-18T10:00:00Z'},
    }, keys), isFalse);
    expect(recordOutboxCanBypassBlockedEntries({
      ...edit, 'payload': {'parent_id': 'abc123456789013'},
    }, keys), isFalse);
    expect(recordOutboxCanBypassBlockedEntries({
      ...edit, 'pocketBaseId': '',
    }, keys), isFalse);
  });

  test('new activity can cross a blocked child but not an interval mutation', () {
    Map<String, dynamic> child(String record, String parent) =>
        RecordMutationOutbox.newRecordCreateItem(
          businessId: record,
          fields: {'record_id': record, 'parent_id': parent},
        );
    final waiting = child('waiting-child', 'queued-parent');
    final independent = child('independent-child', 'other-parent');
    final sameParent = child('same-parent-child', 'queued-parent');
    final dependent = child('dependent-child', 'waiting-child');
    final parent = create('queued-parent');
    final stop = RecordMutationOutbox.newStopPatchItem(
      businessId: 'waiting-child',
      pocketBaseId: '',
      originalQueryId: 'waiting-child',
    );
    expect(recordOutboxCanReplayCreate(independent, [waiting]), isTrue);
    expect(recordOutboxCanReplayCreate(parent, [waiting, stop]), isTrue);
    expect(recordOutboxCanReplayCreate(waiting, [waiting]), isFalse);
    expect(recordOutboxCanReplayCreate(sameParent, [waiting]), isFalse);
    expect(recordOutboxCanReplayCreate(dependent, [waiting]), isFalse);
    expect(recordOutboxCanReplayCreate(create('next'), [waiting, parent]), isFalse);
    expect(recordOutboxCanReplayCreate(waiting, const []), isTrue);
  });

  test('only classified item failures allow independent replay', () {
    for (final error in [
      'record_create_waiting_for_category',
      'record_update HTTP 400',
      'record_stop HTTP 404',
    ]) {
      expect(recordOutboxFailureAllowsIndependentReplay(error), isTrue);
    }
    for (final error in [
      'HTTP 401', 'HTTP 403', 'record_start HTTP 0', 'record_update HTTP 429',
      'record_create HTTP 503', 'record_outbox_unknown_kind', 'sync_failed',
    ]) {
      expect(recordOutboxFailureAllowsIndependentReplay(error), isFalse);
    }
  });

  test('independent acknowledgement preserves blocked start and stop', () async {
    final prefs = await SharedPreferences.getInstance();
    final start = create('blocked-uuid');
    final stop = RecordMutationOutbox.newStopPatchItem(
      businessId: 'blocked-uuid',
      pocketBaseId: '',
      originalQueryId: 'blocked-uuid',
      endTimeIso: '2026-12-18T10:00:00Z',
    );
    final edit = RecordMutationOutbox.newRecordUpdateItem(
      businessId: 'child-uuid',
      pocketBaseId: 'abc123456789012',
      originalQueryId: 'child-uuid',
      patchFields: {'note': 'Independent edit'},
    );
    await RecordMutationOutbox.enqueueAll(prefs, [start, stop, edit]);
    await RecordMutationOutbox.markFailure(
      prefs, start['operationId'] as String,
      error: 'record_create_waiting_for_category',
    );
    expect(await RecordMutationOutbox.acknowledge(
      prefs, edit['operationId'] as String,
    ), isTrue);
    final remaining = await RecordMutationOutbox.load(prefs);
    expect(remaining.map((item) => item['operationId']),
      [start['operationId'], stop['operationId']]);
    expect(remaining.first['payload'], start['payload']);
    expect(remaining.last['payload'], stop['payload']);
    expect(remaining.first['retryCount'], 1);
  });

  test('rapid consecutive record creates retain every distinct entry', () async {
    final prefs = await SharedPreferences.getInstance();
    final ids = List<String>.generate(50, (i) => 'record-$i');

    await Future.wait(
      ids.map((id) => RecordMutationOutbox.enqueue(prefs, create(id))),
    );
    final queue = await RecordMutationOutbox.load(prefs);
    expect(queue, hasLength(50));
    expect(
      queue.map((item) => item['businessId']).toList(),
      equals(ids),
    );
    expect(
      queue.map((item) => item['operationId']).toSet(),
      hasLength(50),
    );
  });

  test('retrying one capture UUID cannot enqueue a second create', () async {
    final prefs = await SharedPreferences.getInstance();
    await RecordMutationOutbox.enqueue(prefs, create('same-uuid'));
    await RecordMutationOutbox.enqueue(prefs, create('same-uuid'));
    final queue = await RecordMutationOutbox.load(prefs);
    expect(queue, hasLength(1));
    expect(queue.single['businessId'], 'same-uuid');
  });

  test('distinct capture UUIDs remain independent, even with same titles', () async {
    final prefs = await SharedPreferences.getInstance();
    await RecordMutationOutbox.enqueue(prefs, create('first-uuid'));
    await RecordMutationOutbox.enqueue(prefs, create('second-uuid'));
    expect(await RecordMutationOutbox.load(prefs), hasLength(2));
  });

  test('acknowledging an older POST does not delete a newer POST', () async {
    final prefs = await SharedPreferences.getInstance();
    final first = create('one');
    await RecordMutationOutbox.enqueue(prefs, first);
    final sentSnapshot = await RecordMutationOutbox.load(prefs);

    await RecordMutationOutbox.enqueue(prefs, create('two'));
    expect(
      await RecordMutationOutbox.acknowledge(
        prefs,
        sentSnapshot.first['operationId'] as String,
      ),
      isTrue,
    );
    final left = await RecordMutationOutbox.load(prefs);
    expect(left, hasLength(1));
    expect(left.single['businessId'], 'two');
  });

  test('a stale PATCH acknowledgement never discards a later edit', () async {
    final prefs = await SharedPreferences.getInstance();
    final earlier = RecordMutationOutbox.newRecordUpdateItem(
      businessId: 'record',
      originalQueryId: 'record',
      patchFields: <String, dynamic>{'title': 'Earlier'},
    );
    final later = RecordMutationOutbox.newRecordUpdateItem(
      businessId: 'record',
      originalQueryId: 'record',
      patchFields: <String, dynamic>{'title': 'Latest'},
    );
    await RecordMutationOutbox.enqueue(prefs, earlier);
    await RecordMutationOutbox.enqueue(prefs, later);
    expect(
      await RecordMutationOutbox.acknowledge(
        prefs,
        earlier['operationId'] as String,
      ),
      isFalse,
    );
    final queue = await RecordMutationOutbox.load(prefs);
    expect(queue, hasLength(1));
    expect(queue.single['operationId'], later['operationId']);
    expect((queue.single['payload'] as Map)['title'], 'Latest');
  });

  test('dependent child stop and create retain FIFO across a restart', () async {
    final prefs = await SharedPreferences.getInstance();
    final stop = RecordMutationOutbox.newStopPatchItem(
      businessId: 'old-child',
      pocketBaseId: '123456789012345',
      originalQueryId: 'old-child',
      endTimeIso: '2026-10-15T14:00:00.000Z',
    );
    final next = RecordMutationOutbox.newRecordCreateItem(
      businessId: 'new-child',
      fields: <String, dynamic>{
        'record_id': 'new-child',
        'title': 'Next child',
        'parent_id': 'parent',
      },
    );
    await RecordMutationOutbox.enqueueAll(prefs, [stop, next]);

    // SharedPreferences is reconstructed from the persisted mock store.
    final reloadedPrefs = await SharedPreferences.getInstance();
    final queue = await RecordMutationOutbox.load(reloadedPrefs);
    expect(
      queue.map((item) => item['kind']).toList(),
      <String>[
        RecordMutationOutbox.kindStopPatch,
        RecordMutationOutbox.kindRecordCreate,
      ],
    );
    expect((queue.first['payload'] as Map)['end_time'], stop['payload']['end_time']);
    expect((queue.last['payload'] as Map)['title'], 'Next child');
  });

  test('failed sync retains original payload and retry metadata', () async {
    final prefs = await SharedPreferences.getInstance();
    final item = create('offline-record');
    await RecordMutationOutbox.enqueue(prefs, item);
    await RecordMutationOutbox.markFailure(
      prefs,
      item['operationId'] as String,
      error: 'HTTP 503',
    );

    final queue = await RecordMutationOutbox.load(prefs);
    expect(queue, hasLength(1));
    expect(queue.first['retryCount'], 1);
    expect(queue.first['lastError'], 'HTTP 503');
    expect((queue.first['payload'] as Map)['title'], 'Entry offline-record');
  });

  test('a missing category stays in the journal for later resolution', () async {
    final prefs = await SharedPreferences.getInstance();
    final item = RecordMutationOutbox.newHighlanderStartItem(
      businessId: 'category-recovery',
      runningFields: <String, dynamic>{
        'record_id': 'category-recovery',
        'title': 'SNAP ADD SIN Questions',
        'category_id': '912345',
        'status': 'running',
        'start_time': '2026-10-16T18:00:00.000Z',
      },
    );
    await RecordMutationOutbox.enqueue(prefs, item);
    final pending = await RecordMutationOutbox.load(prefs);
    expect((pending.single['payload'] as Map)['category_id'], '912345');
    expect((pending.single['payload'] as Map)['title'], 'SNAP ADD SIN Questions');
  });

  test('malformed or blank journal is never treated as an empty queue', () async {
    for (final invalid in ['{invalid', '  ']) {
      SharedPreferences.setMockInitialValues(<String, Object>{
        'record_mutation_outbox_v1': invalid,
      });
      final prefs = await SharedPreferences.getInstance();
      await expectLater(RecordMutationOutbox.load(prefs), throwsFormatException);
      await expectLater(
        RecordMutationOutbox.enqueue(prefs, create('should-not-overwrite')),
        throwsFormatException,
      );
      expect(prefs.getString('record_mutation_outbox_v1'), invalid);
    }
  });

  test('journal opening retries failure and shares concurrent successful open',
      () async {
    final firstAttempt = Completer<int>();
    final secondAttempt = Completer<int>();
    var calls = 0;
    final opener = RetryableJournalOpen<int>(() {
      calls++;
      return calls == 1 ? firstAttempt.future : secondAttempt.future;
    });
    final first = opener.open();
    expect(opener.open(), same(first));
    final failed = expectLater(first, throwsStateError);
    firstAttempt.completeError(StateError('transient IndexedDB failure'));
    await failed;
    final second = opener.open();
    expect(second, isNot(same(first)));
    expect(opener.open(), same(second));
    secondAttempt.complete(7);
    expect(await second, 7);
    expect(await opener.open(), 7);
    expect(calls, 2);
  });

  test('unavailable category does not reject record before durable handoff', () {
    final crud = File('lib/data/records/record_crud.dart').readAsStringSync();
    final start = crud.indexOf('Future<String?> writeRecord(');
    final end = crud.indexOf('/// In-memory cache patch', start);
    final body = crud.substring(start, end);
    final catBridge = File('lib/data/categories/category_record_bridge.dart')
        .readAsStringSync();
    expect(body, isNot(contains('cold-start could not resolve category_id')));
    expect(body, contains('_recordCategoryKeyForDurableCreate(cid)'));
    expect(body, contains('_recordCategoryKeyForDurableCreate(cidForCompleted)'));
    expect(body, contains('await _enqueueHighlanderStartMutation('));
    expect(body, contains('hasCapturedHandoff: predecessorStop.isNotEmpty'));
    expect(body, contains('predecessorStop: predecessorStop.isEmpty ? null : predecessorStop'));
    expect(catBridge, contains('final requestedLocalId = int.tryParse('));
    final replay = File('lib/data/records/record_outbox_helpers.dart')
        .readAsStringSync();
    expect(replay, contains('await _loadRulesFromNoco(verifyReachability: !_androidSyncDiagnostics)'));
    expect(replay, contains('record_create_waiting_for_category'));
  });

  test('retry preserves identity and cannot stop the previous timer early', () {
    final shell = File('lib/app/shell/shared/shell_task_actions.dart')
        .readAsStringSync();
    final record = File('lib/data/records/record_crud.dart')
        .readAsStringSync();
    final start = shell.indexOf('Future<void> startTaskFromInput() async');
    final end = shell.indexOf('Future<void> planTaskFromInput()', start);
    final body = shell.substring(start, end);
    expect(body, contains('stableCreateBusinessId: attemptId'));
    expect(body, isNot(contains('unawaited(stopAnyActiveTask())')));
    expect(body, contains('createBusinessId: attemptId'));
    expect(body, contains('capturedStartTime: now'));
    expect(record, contains('stableCreateBusinessId ?? DatabaseService._newClientRecordUuid()'));
  });

  test('record queue on web is transactional and migrates legacy prefs', () {
    final journal = File('lib/data/local_sync/web_record_journal.dart')
        .readAsStringSync();
    final queue = File('lib/data/local_sync/record_mutation_outbox.dart')
        .readAsStringSync();
    expect(journal, contains('db.transaction<T>'));
    expect(queue, contains('await _ensureWebMigration(prefs)'));
    expect(queue, contains('WebRecordJournal.transact<void>'));
  });

  test('quick entry is journaled before submit and restored on reload', () {
    final actions = File('lib/app/shell/shared/shell_task_actions.dart')
        .readAsStringSync();
    final lifecycle = File('lib/app/shell/shared/shell_lifecycle.dart')
        .readAsStringSync();
    final shell = File('lib/app/shell/shared/shell_core.dart')
        .readAsStringSync();
    final start = actions.indexOf('Future<void> startTaskFromInput() async');
    final end = actions.indexOf('Future<void> planTaskFromInput()', start);
    final method = actions.substring(start, end);
    expect(
      method.indexOf('await persistQuickEntryDraft(title)'),
      lessThan(method.indexOf('await DatabaseService.instance.writeRecord(')),
    );
    expect(lifecycle, contains('unawaited(restoreQuickEntryDraft())'));
    expect(lifecycle, contains('titleController.addListener(scheduleQuickEntryDraftWrite)'));
    expect(shell, contains('quickEntryDraftWriteBarrier.then('));
  });

  test('quick entry retains draft until local persistence succeeds', () {
    final source = File('lib/app/shell/shared/shell_task_actions.dart')
        .readAsStringSync();
    final start = source.indexOf('Future<void> startTaskFromInput() async');
    final end = source.indexOf('Future<void> planTaskFromInput()', start);
    final method = source.substring(start, end);
    final write = method.indexOf('await DatabaseService.instance.writeRecord(');
    final clear = method.indexOf('titleController.clear()');
    expect(write, greaterThanOrEqualTo(0));
    expect(clear, greaterThan(write));
    expect(method, contains('if (titleController.text.trim() == title)'));
    expect(method, contains("'record_create_not_saved'"));
  });

  test('record create does not show generic error toast', () {
    final source = File('lib/data/records/record_crud.dart').readAsStringSync();
    final start = source.indexOf('Future<String?> writeRecord(');
    final end = source.indexOf('/// In-memory cache patch', start);
    expect(start, greaterThanOrEqualTo(0));
    expect(end, greaterThan(start));
    final method = source.substring(start, end);
    expect(method, isNot(contains('AppSnack.failed()')));
    expect(method, contains('_showRecordNotSavedError()'));
  });

  test('record write path saves before dispatch and never drops rapid input', () {
    final crud = File('lib/data/records/record_crud.dart').readAsStringSync();
    final sync = File('lib/data/records/record_outbox_helpers.dart')
        .readAsStringSync();
    final outbox = File('lib/data/local_sync/record_mutation_outbox.dart')
        .readAsStringSync();

    final createStart = crud.indexOf('Future<String?> writeRecord(');
    final createEnd = crud.indexOf('/// In-memory cache patch', createStart);
    final body = crud.substring(createStart, createEnd);
    expect(body, isNot(contains('if (_writeRecordMutationInFlight) return null;')));
    expect(body, contains('await _enqueueHighlanderStartMutation('));
    expect(body, contains('hasCapturedHandoff: predecessorStop.isNotEmpty'));
    expect(body, contains('predecessorStop: predecessorStop.isEmpty ? null : predecessorStop'));
    expect(body, contains('await _stageChildRecordHandoff('));
    expect(body, contains('await _enqueueRecordCreateMutation(completedFields)'));
    expect(
      body.indexOf('await _enqueueHighlanderStartMutation('),
      lessThan(body.indexOf('await flushPendingRecordMutations()')),
    );
    expect(sync, contains('await RecordMutationOutbox.enqueueAll(prefs, ['));
    expect(sync, contains('_existingRecordForCreate(businessId)'));
    expect(sync, contains('RecordMutationOutbox.acknowledge(prefs, operationId)'));
    expect(sync, isNot(contains('RecordMutationOutbox.replaceAll(prefs, [])')));
    expect(outbox, contains('static Future<void> enqueueAll('));
  });

  test(
    'Android durable starts/PATCH avoid slow read health and recover offline without duplicates',
    () async {
      final backend = _Backend();
      await _withAndroidRecordSync(backend, (db, prefs) async {
        await db.ensurePocketBaseReady();
        // Waited 3s for a 4.5s health endpoint: only reads may defer now.
        expect(db.pbHttpBackoffActive, isTrue);
        expect(backend.completedHealth, 0);
        backend.categoryAvailable = true;
        final first = _startItem('slow-health', fromPlan: true);
        await RecordMutationOutbox.enqueue(prefs, first);
        await db.flushPendingRecordMutations();
        await _until(
          () async => (await RecordMutationOutbox.load(prefs)).isEmpty,
          timeout: const Duration(milliseconds: 1400),
          observed: () async =>
              'pending=${await RecordMutationOutbox.load(prefs)}, '
              'POST=${backend.postIds}, plan reads=${backend.planReads}',
        );
        expect(backend.completedHealth, 0);
        expect(backend.postIds, ['slow-health']);
        expect(backend.categoryReads, 1);
        expect(backend.planReads, 1);
        expect(backend.stored['slow-health']!['category_id'], _category);
        expect(backend.stored['slow-health']!['category_link'], _category);
        expect(backend.stored['slow-health']!['source_plan_id'], _plan);

        await RecordMutationOutbox.enqueue(
          prefs,
          RecordMutationOutbox.newRecordUpdateItem(
            businessId: 'slow-health',
            pocketBaseId: 'testrecord00001',
            originalQueryId: 'slow-health',
            patchFields: {'title': 'Edited fixture'},
          ),
        );
        await db.flushPendingRecordMutations();
        await _until(
          () async => (await RecordMutationOutbox.load(prefs)).isEmpty,
          timeout: const Duration(milliseconds: 1400),
          observed: () async =>
              'pending=${await RecordMutationOutbox.load(prefs)}, '
              'POST=${backend.postIds}, plan reads=${backend.planReads}',
        );
        expect(backend.completedHealth, 0);
        expect(backend.patches, 1);

        backend.offline = true;
        final second = _startItem('offline-recovery');
        await RecordMutationOutbox.enqueue(prefs, second);
        await db.offlineSync.refreshPendingCount();
        await _until(
          () async =>
              (await RecordMutationOutbox.load(prefs)).single['retryCount'] ==
              1,
        );
        expect(
          (await RecordMutationOutbox.load(prefs)).single['payload'],
          second['payload'],
        );
        expect(backend.stored.containsKey('offline-recovery'), isFalse);

        backend.offline = false;
        backend.loseNextCommitReply = true;
        // No manual drain, no Wi-Fi toggle: the worker recovers and retries
        // the same business id even when the first server response was lost.
        await _until(
          () async => (await RecordMutationOutbox.load(prefs)).isEmpty,
          timeout: const Duration(seconds: 15),
        );
        expect(backend.inserts, 2);
        expect(backend.postIds, [
          'slow-health',
          'offline-recovery',
          'offline-recovery',
          'offline-recovery',
        ]);
        expect(backend.stored.length, 2);

        // Signed-in user cannot replay another profile's draft.
        final foreign = _startItem('not-my-record', owner: _foreign);
        await RecordMutationOutbox.enqueue(prefs, foreign);
        await db.flushPendingRecordMutations();
        expect(
          (await RecordMutationOutbox.load(prefs)).single['payload'],
          foreign['payload'],
        );
        expect(backend.postIds, isNot(contains('not-my-record')));
      });
    },
  );
  test(
    'Android hung handoff keeps the UUID, releases the drain, and replays once',
    () async {
      final backend = _Backend()..authDelay = Duration.zero;
      final acceptedButNoResponse = Completer<http.Response>();
      await _withAndroidRecordSync(backend, (db, prefs) async {
        backend.hangAfterCommit = acceptedButNoResponse;
        final entry = _startItem('hung-reply');
        await RecordMutationOutbox.enqueue(prefs, entry);
        await db.offlineSync.refreshPendingCount();
        await _until(() => backend.stored.containsKey('hung-reply'));
        expect(
          (await RecordMutationOutbox.load(prefs)).single['payload'],
          entry['payload'],
        );

        await _until(
          () async => (await RecordMutationOutbox.load(prefs)).isEmpty,
          timeout: const Duration(seconds: 21),
        );
        expect(acceptedButNoResponse.isCompleted, isFalse);
        expect(db.offlineSync.pendingCount, 0);
        expect(backend.postIds, ['hung-reply', 'hung-reply']);
        expect(backend.inserts, 1);
        acceptedButNoResponse.complete(
          backend.ok({
            'record': backend.stored['hung-reply'],
            'updatedRecords': [],
            'replayed': false,
          }),
        );
      });
    },
  );

  test(
    'Explicit Android HTTP and authorization failures still protect the queue',
    () async {
      final backend = _Backend()
        ..healthStatus = 429
        ..authDelay = Duration.zero;
      await _withAndroidRecordSync(backend, (db, prefs) async {
        await db.ensurePocketBaseReady();
        final entry = _startItem('auth-protected');
        await RecordMutationOutbox.enqueue(prefs, entry);
        await db.offlineSync.refreshPendingCount();
        await db.flushPendingRecordMutations();
        expect(db.pbHttpBackoffActive, isTrue);
        expect(backend.postIds, isEmpty);

        // Begin a new session (which clears the confirmed HTTP cooldown).
        // Reject the actual write and subsequent auth refresh; a locally
        // unexpired token does not count as server authorization.
        await SyncManager.instance.dispose();
        db.clearLocalStateOnSignOut();
        backend.healthStatus = 200;
        backend.authDelay = const Duration(milliseconds: 4500);
        db.pocketBase.authStore.save(
          backend.token,
          RecordModel.fromJson(_profile),
        );
        expect(await db.loadInitialData(_owner), isTrue);
        var invalidated = false;
        db.onSessionInvalid = () async {
          invalidated = true;
          db.pocketBase.authStore.clear();
        };
        backend.rejectAuth = true;
        await db.offlineSync.refreshPendingCount();
        await _until(() => db.offlineSync.authPaused);
        await _until(() => invalidated, timeout: const Duration(seconds: 12));
        expect(backend.postIds, ['auth-protected']);
        expect(backend.inserts, 0);
        expect(
          (await RecordMutationOutbox.load(prefs)).single['payload'],
          entry['payload'],
        );
      });
    },
  );
}

const _owner = 'testowner000001';
const _foreign = 'testowner000002';
const _category = 'testcategory001';
const _plan = 'testplan0000001';
const _start = '2026-12-21T12:15:00.000Z';
const _profile = {'id': _owner, 'user_id': _owner, 'preferred_timezone': 'UTC'};
const _emptyList = {
  'items': [],
  'page': 1,
  'perPage': 100,
  'totalPages': 0,
  'totalItems': 0,
};

Map<String, dynamic> _startItem(
  String id, {
  String owner = _owner,
  bool fromPlan = false,
}) => RecordMutationOutbox.newHighlanderStartItem(
  businessId: id,
  runningFields: {
    'record_id': id,
    'user_id': owner,
    'title': 'Fixture',
    'start_time': _start,
    'status': 'running',
    if (fromPlan) ...{
      'category_id': 'fixture-category',
      'source_plan_id': _plan,
    },
  },
);

Future<void> _until(
  FutureOr<bool> Function() condition, {
  Duration timeout = const Duration(seconds: 2),
  Future<String> Function()? observed,
}) async {
  final end = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(end)) {
    if (await condition()) return;
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  final state = observed == null ? '' : ': ${await observed()}';
  fail('Expected sync condition did not arrive within $timeout$state');
}

class _Backend {
  final token =
      'fixture.${base64Url.encode(utf8.encode(jsonEncode({'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000})))}.unused';
  final stored = <String, Map<String, dynamic>>{};
  final postIds = <String>[];
  bool offline = false;
  bool categoryAvailable = false;
  bool rejectAuth = false;
  int planReads = 0;
  int categoryReads = 0;
  Duration authDelay = const Duration(milliseconds: 4500);
  Completer<http.Response>? hangAfterCommit;
  bool loseNextCommitReply = false;
  int healthStatus = 200;
  int completedHealth = 0;
  int inserts = 0;
  int patches = 0;
  String? rejectCategoryPatchId;
  final categoryPatchIds = <String>[];

  http.Response ok(Object body) => http.Response(jsonEncode(body), 200);

  Future<http.Response> respond(http.Request request) async {
    final path = request.url.path;
    if (path == '/api/health') {
      final status = healthStatus;
      final response = Future<http.Response>.delayed(
        status == 200 ? const Duration(milliseconds: 4500) : Duration.zero,
        () {
          completedHealth++;
          return status == 200
              ? ok({'code': 200, 'message': 'ok'})
              : http.Response('{"message":"fixture server rejection"}', status);
        },
      );
      return response;
    }
    if (path.endsWith('/profiles/auth-refresh')) {
      final reject = rejectAuth;
      await Future<void>.delayed(authDelay);
      return reject
          ? http.Response('{}', 401)
          : ok({'token': token, 'record': _profile});
    }
    if (path.endsWith('/plans/records/$_plan')) {
      planReads++;
      return ok({'id': _plan, 'user_id': _owner, 'category_id': _category});
    }
    if (path.endsWith('/categories/records') && categoryAvailable) {
      expect(request.url.queryParameters['filter'], contains(_owner));
      categoryReads++;
      return ok({
        ..._emptyList,
        'totalPages': 1,
        'totalItems': 1,
        'items': [
          {
            'id': _category,
            'user_id': _owner,
            'category_id': 'fixture-category',
            'name': 'Fixture category',
            'order': 0,
            'is_archived': false,
          },
        ],
      });
    }
    if (path.endsWith('/profiles/records/$_owner')) return ok(_profile);
    if (path == '/api/realtime') return http.Response('{}', 404);
    if (path == '/api/lifeos/record-handoff/start') {
      expect(request.headers['authorization'], token);
      final input = (jsonDecode(request.body) as Map)['record'] as Map;
      expect(input['user_id'], _owner);
      expect(input['start_time'], _start);
      final id = input['record_id'] as String;
      postIds.add(id);
      if (rejectAuth) return http.Response('{}', 401);
      if (offline) throw const SocketException('fixture Wi-Fi unavailable');
      final replayed = stored.containsKey(id);
      final row = stored.putIfAbsent(id, () {
        inserts++;
        return {
          ...Map<String, dynamic>.from(input),
          'id': 'testrecord${inserts.toString().padLeft(5, '0')}',
        };
      });
      final hung = hangAfterCommit;
      if (hung != null) {
        hangAfterCommit = null;
        return hung.future;
      }
      if (loseNextCommitReply) {
        loseNextCommitReply = false;
        throw const SocketException('fixture reply lost after commit');
      }
      return ok({'record': row, 'updatedRecords': [], 'replayed': replayed});
    }
    if (request.method == 'PATCH' &&
        path.endsWith('/records/testrecord00001')) {
      expect(request.headers['authorization'], token);
      patches++;
      return ok({
        ...stored['slow-health']!,
        ...jsonDecode(request.body) as Map,
      });
    }
    if (request.method == 'PATCH' && path.contains('/categories/records/')) {
      expect(request.headers['authorization'], token);
      final id = path.split('/').last;
      categoryPatchIds.add(id);
      if (id == rejectCategoryPatchId) return http.Response('{}', 400);
      return ok({'id': id, ...jsonDecode(request.body) as Map});
    }
    if (path.startsWith('/api/collections/')) {
      return ok(_emptyList);
    }
    fail('Unexpected fixture request: ${request.method} $path');
  }
}

Future<void> _withAndroidRecordSync(
  _Backend backend,
  Future<void> Function(DatabaseService, SharedPreferences) exercise,
) async {
  debugDefaultTargetPlatformOverride = TargetPlatform.android;
  final db = DatabaseService.instance;
  final prefs = await SharedPreferences.getInstance();
  addTearDown(() async {
    await SyncManager.instance.dispose();
    db.clearLocalStateOnSignOut();
    db.onSessionInvalid = null;
    debugDefaultTargetPlatformOverride = null;
  });
  await http.runWithClient(() async {
    await db.ensurePocketBaseReady(verifyReachability: false);
    db.pocketBase.authStore.save(backend.token, RecordModel.fromJson(_profile));
    expect(await db.loadInitialData(_owner), isTrue);
    await exercise(db, prefs);
  }, () => MockClient(backend.respond));
}
