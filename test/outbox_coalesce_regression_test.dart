import 'dart:async';
import 'dart:convert';
import 'package:counter/data/database_service.dart';
import 'package:counter/data/local_sync/sync_manager.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocketbase/pocketbase.dart';
import 'package:counter/data/local_sync/offline_sync_state.dart';

import 'package:counter/data/local_sync/plan_mutation_outbox.dart';
import 'package:counter/data/local_sync/record_mutation_outbox.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('PocketBase error diagnostics retain field codes but not account data', () {
    final result = DatabaseService.formatPocketBaseFailureForDiagnostics(
      operation: 'plan update',
      e: ClientException(statusCode: 400,
        url: Uri.parse('https://example.test/api/collections/plans/records?filter=private-owner'),
        response: {'message': 'private note', 'data': {
          'notes_delta': {'code': 'validation_required', 'message': 'private note'},
        }}),
      payload: {'notes_delta': 'private note', 'user_id': 'private-owner',
        'attachment': List.filled(100, 'private-media')},
    );
    expect(result, contains('status=400'));
    expect(result, contains('notes_delta:validation_required'));
    expect(result, isNot(contains('private')));
  });

  test(
    'late failed edit retains original owner and unknown legacy edit needs exact owned row',
    () async {
      const a = 'testuserbrain01';
      const b = 'testuserbrain02';
      const aId = 'recpbrow0000001';
      const bId = 'recpbrow0000002';
      const biz = '11111111-2222-4333-8444-555555555555';
      const otherBiz = '22222222-2222-4333-8444-555555555555';
      final db = DatabaseService.instance;
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      Map<String, dynamic> record(
        String owner,
        String id,
        String business,
        String title,
      ) => {
        'id': id,
        'record_id': business,
        'user_id': owner,
        'title': title,
        'status': 'stopped',
        'start_time': '2026-12-20T08:00:00Z',
        'end_time': '2026-12-20T09:00:00Z',
      };
      final aRow = record(a, aId, biz, 'A original');
      final bRow = record(b, bId, otherBiz, 'B original');
      final dispatched = Completer<void>();
      final reply = Completer<http.Response>();
      final token =
          'fixture.${base64Url.encode(utf8.encode(jsonEncode({'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000})))}.unused';
      var bPatches = 0;
      var legacyProofs = 0;
      http.Response ok(Object value) => http.Response(jsonEncode(value), 200);
      void activate(String owner, Map<String, dynamic> row) {
        db.pocketBase.authStore.save(
          token,
          RecordModel.fromJson({'id': owner}),
        );
        db.debugActivateRecordBrainTestHarness(userId: owner, categories: []);
        db.debugSeedFlatRecordRowForTest(row);
      }

      addTearDown(() async {
        if (!reply.isCompleted) reply.complete(http.Response('{}', 500));
        await SyncManager.instance.dispose();
        db.clearLocalStateOnSignOut();
        db.debugResetRecordBrainTestHarness();
        debugDefaultTargetPlatformOverride = null;
      });
      await http.runWithClient(
        () async {
          await db.ensurePocketBaseReady(verifyReachability: false);
          activate(a, aRow);
          expect(
            await db.updateRecord(recordId: aId, title: 'A new title'),
            isNotNull,
          );
          await dispatched.future.timeout(const Duration(seconds: 5));
          db.clearLocalStateOnSignOut();
          activate(b, bRow);
          reply.complete(http.Response('{}', 500));
          final deadline = DateTime.now().add(const Duration(seconds: 5));
          while (db.isSyncFlushInFlight && DateTime.now().isBefore(deadline)) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
          }
          final pending = (await RecordMutationOutbox.load(prefs)).single;
          expect(pending['owner_id'], a);
          expect(pending['payload'], containsPair('title', 'A new title'));
          expect(db.debugFlatRecordRowForTestKey(bId)!['title'], 'B original');
          await db.offlineSync.refreshPendingCount();
          expect(db.offlineSync.recordsOutboxCount, 0);
          expect(db.offlineSync.authPaused, isFalse);
          // A legacy mutation with an exact owned row can still recover. One
          // without that proof stays durable; it is never re-bound by UUID alone.
          final legacyOwned = RecordMutationOutbox.newRecordUpdateItem(
            businessId: otherBiz,
            pocketBaseId: bId,
            originalQueryId: otherBiz,
            patchFields: {'title': 'Recovered B'},
          );
          final legacyUnknown = RecordMutationOutbox.newRecordUpdateItem(
            businessId: biz,
            originalQueryId: biz,
            patchFields: {'title': 'Unknown'},
          );
          await RecordMutationOutbox.enqueueAll(prefs, [
            legacyOwned,
            legacyUnknown,
          ]);
          await db.flushPendingRecordMutations();
          final remaining = await RecordMutationOutbox.load(prefs);
          expect(remaining.map((item) => item['operationId']), [
            pending['operationId'],
            legacyUnknown['operationId'],
          ]);
          expect(bPatches, 1);
          expect(legacyProofs, 1);
          expect(db.offlineSync.lastError, 'record_legacy_owner_unverified');
        },
        () => MockClient((req) async {
          if (req.url.path == '/api/health')
            return ok({'code': 200, 'message': 'ok'});
          if (req.method == 'PATCH' && req.url.path.endsWith('/records/$aId')) {
            dispatched.complete();
            return reply.future;
          }
          if (req.method == 'GET' && req.url.path.endsWith('/records/$bId')) {
            legacyProofs++;
            return ok(bRow);
          }
          if (req.method == 'PATCH' && req.url.path.endsWith('/records/$bId')) {
            bPatches++;
            return ok({
              ...bRow,
              ...jsonDecode(req.body) as Map<String, dynamic>,
            });
          }
          if (req.url.path.endsWith('/records/records')) {
            return ok({
              'items': [bRow],
              'totalItems': 1,
              'totalPages': 1,
              'page': 1,
              'perPage': 100,
            });
          }
          if (req.url.path == '/api/realtime') return http.Response('{}', 404);
          fail('Unexpected fixture request: ${req.method} ${req.url.path}');
        }),
      );
    },
  );

  test('record edits stage before PATCH, preserve newer revisions and roll back failed local capture', () async {
    const owner = 'testuserbrain01';
    const id = 'recpbrow0000001';
    const biz = '11111111-2222-4333-8444-555555555555';
    const original = <String, dynamic>{
      'id': id, 'record_id': biz, 'user_id': owner,
      'title': 'Original', 'status': 'stopped',
      'start_time': '2026-12-20T08:00:00Z', 'end_time': '2026-12-20T09:00:00Z',
    };
    final db = DatabaseService.instance;
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final token = 'fixture.${base64Url.encode(utf8.encode(jsonEncode({
      'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
    })))}.unused';
    final firstStarted = Completer<void>();
    final secondStarted = Completer<void>();
    final releaseFirst = Completer<void>();
    final releaseSecond = Completer<void>();
    final sent = <Map<String, dynamic>>[];
    Map<String, dynamic> serverRow = Map.of(original);
    http.Response ok(Object value) => http.Response(jsonEncode(value), 200);
    void activate() {
      db.pocketBase.authStore.save(token, RecordModel.fromJson({'id': owner}));
      db.debugActivateRecordBrainTestHarness(userId: owner, categories: []);
      db.debugSeedFlatRecordRowForTest(original);
    }
    addTearDown(() async {
      if (!releaseFirst.isCompleted) releaseFirst.complete();
      if (!releaseSecond.isCompleted) releaseSecond.complete();
      await SyncManager.instance.dispose();
      db.clearLocalStateOnSignOut();
      db.debugResetRecordBrainTestHarness();
      debugDefaultTargetPlatformOverride = null;
    });
    await http.runWithClient(() async {
      await db.ensurePocketBaseReady(verifyReachability: false);
      activate();
      final first = db.updateRecord(recordId: id, title: 'First', note: 'Keep this');
      expect(db.debugFlatRecordRowForTestKey(id)!['title'], 'First');
      expect(await first, isNotNull);
      await firstStarted.future.timeout(const Duration(seconds: 5));
      final pendingFirst = (await RecordMutationOutbox.load(prefs)).single;
      expect(pendingFirst['payload'], containsPair('title', 'First'));
      expect(await db.updateRecord(recordId: id, title: 'Second'), isNotNull);
      final pendingSecond = (await RecordMutationOutbox.load(prefs)).single;
      expect(pendingSecond['operationId'], isNot(pendingFirst['operationId']));
      expect(pendingSecond['payload'], containsPair('note', 'Keep this'));
      // Refresh before the first acknowledgement must reproject the newest edit.
      await db.fetchRecords(forceNetwork: true);
      expect(db.debugFlatRecordRowForTestKey(id)!['title'], 'Second');
      releaseFirst.complete();
      await secondStarted.future.timeout(const Duration(seconds: 5));
      expect(db.debugFlatRecordRowForTestKey(id)!['title'], 'Second');
      expect((await RecordMutationOutbox.load(prefs)).single['operationId'],
          pendingSecond['operationId']);
      releaseSecond.complete();
      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while (db.isSyncFlushInFlight && DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(await RecordMutationOutbox.load(prefs), isEmpty);
      expect(sent.map((patch) => patch['title']), ['First', 'Second']);
      expect(serverRow['note'], 'Keep this');
      const key = 'record_mutation_outbox_v1';
      await prefs.setString(key, '{damaged');
      expect(await db.updateRecord(recordId: id, title: 'Rejected locally'), isNull);
      expect(db.debugFlatRecordRowForTestKey(id)!['title'], 'Second');
      expect(prefs.getString(key), '{damaged');
      expect(sent, hasLength(2));
    }, () => MockClient((req) async {
      if (req.url.path == '/api/health') return ok({'code': 200, 'message': 'ok'});
      if (req.method == 'PATCH' && req.url.path.endsWith('/records/$id')) {
        final patch = jsonDecode(req.body) as Map<String, dynamic>;
        sent.add(patch);
        if (sent.length == 1) {
          firstStarted.complete();
          await releaseFirst.future;
        } else if (sent.length == 2) {
          secondStarted.complete();
          await releaseSecond.future;
        } else {
          fail('Unexpected third PATCH');
        }
        serverRow = {...serverRow, ...patch};
        return ok(serverRow);
      }
      if (req.url.path.endsWith('/records/records')) {
        return ok({'items': [serverRow], 'totalItems': 1, 'totalPages': 1,
          'page': 1, 'perPage': 100});
      }
      if (req.url.path == '/api/realtime') return http.Response('{}', 404);
      fail('Unexpected fixture request: ${req.method} ${req.url.path}');
    }));
  });

  test('cold boot projects durable manual end and note after an earlier pending stop', () async {
    const owner = 'testuserbrain01';
    const id = 'recpbrow0000001';
    const biz = '11111111-2222-4333-8444-555555555555';
    final start = DateTime.utc(2026, 12, 20, 8);
    final stop = DateTime.utc(2026, 12, 20, 9);
    final manual = DateTime.utc(2026, 12, 20, 9, 15);
    final db = DatabaseService.instance;
    final row = {'id': id, 'record_id': biz, 'user_id': owner,
      'title': 'Existing', 'status': 'running', 'start_time': start.toIso8601String()};
    SharedPreferences.setMockInitialValues({
      'cache_records_flat_v1_$owner': jsonEncode([row]),
    });
    final prefs = await SharedPreferences.getInstance();
    db.debugResetRecordBrainTestHarness();
    db.debugActivateRecordBrainTestHarness(userId: owner, categories: []);
    addTearDown(() { db.clearOptimisticTimelineUi(); db.debugResetRecordBrainTestHarness(); });
    await RecordMutationOutbox.enqueue(prefs, RecordMutationOutbox.newStopPatchItem(
        owner: owner, businessId: biz, pocketBaseId: id, originalQueryId: id,
        endTimeIso: stop.toIso8601String()));
    final edit = RecordMutationOutbox.newRecordUpdateItem(owner: owner,
        businessId: biz, pocketBaseId: id, originalQueryId: id,
        patchFields: {'end_time': manual.toIso8601String(), 'status': 'stopped', 'note': 'Restored draft'});
    expect(await RecordMutationOutbox.enqueueEdit(prefs, edit), hasLength(2));
    await db.bootstrapTimelineRecordsCacheFromPrefsAtBoot(criticalOnly: true);
    final day = start.toLocal();
    final visible = db.peekTimelineRecordsForDate(day).single;
    expect(visible['endTime'], manual);
    expect(visible['note'], 'Restored draft');
    final oldSignature = db.debugTimelineRecordsStreamSignatureForDay(day);
    db.applyOptimisticRecordRowEdit(recordId: id, note: 'New note');
    expect(db.debugTimelineRecordsStreamSignatureForDay(day), isNot(oldSignature));
    expect(await RecordMutationOutbox.load(prefs), hasLength(2));
  });

  test(
    'corrupt plan journal is retained and other queue counts stay visible',
    () async {
      for (final damaged in ['{broken', '[{}, 2]', '']) {
        SharedPreferences.setMockInitialValues({
          'plan_mutation_outbox_v1': damaged,
        });
        final prefs = await SharedPreferences.getInstance();
        await expectLater(
          PlanMutationOutbox.enqueue(
            prefs,
            PlanMutationOutbox.newPlanCreateItem(
              owner: 'profile-a',
              businessId: 'plan-a',
              payload: {'plan_id': 'plan-a'},
            ),
          ),
          throwsFormatException,
        );
        expect(prefs.getString('plan_mutation_outbox_v1'), damaged);
        await RecordMutationOutbox.enqueue(prefs,
            RecordMutationOutbox.newRecordUpdateItem(
              businessId: 'independent-record',
              patchFields: {'title': 'still pending'},
              originalQueryId: 'independent-record'));
        final controller = OfflineSyncController()
          ..planOwnerResolver = () => 'profile-a';
        await controller.refreshPendingCount();
        expect(controller.hasBlockingSyncError, isTrue);
        expect(controller.isFullySynced, isFalse);
        expect(controller.recordsOutboxCount, 1);
        controller.dispose();
      }
    },
  );

  test('record count excludes known foreign captures but retains legacy edits', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final a = RecordMutationOutbox.newRecordCreateItem(
      businessId: 'capture-a', fields: {'user_id': 'a', 'record_id': 'capture-a'},
    );
    final b = RecordMutationOutbox.newRecordCreateItem(
      businessId: 'capture-b', fields: {'user_id': 'b', 'record_id': 'capture-b'},
    );
    final legacy = RecordMutationOutbox.newRecordUpdateItem(
      businessId: 'old', patchFields: {'title': 'keep'}, originalQueryId: 'old',
    );
    final malformed = RecordMutationOutbox.newRecordCreateItem(
      businessId: 'unknown', fields: {'record_id': 'unknown'},
    );
    await RecordMutationOutbox.enqueueAll(prefs, [a, b, legacy, malformed]);
    var owner = 'a';
    final sync = OfflineSyncController()..recordOwnerResolver = () => owner;
    addTearDown(sync.dispose);
    await sync.refreshPendingCount();
    expect(sync.recordsOutboxCount, 3);
    expect(sync.hasBlockingSyncError, isTrue);
    await RecordMutationOutbox.acknowledge(prefs, malformed['operationId'] as String);
    await RecordMutationOutbox.acknowledge(prefs, legacy['operationId'] as String);
    await RecordMutationOutbox.acknowledge(prefs, a['operationId'] as String);
    await sync.refreshPendingCount();
    expect(sync.isFullySynced, isTrue);
    expect(await RecordMutationOutbox.load(prefs), hasLength(1));
    owner = 'b';
    await sync.refreshPendingCount();
    expect(sync.recordsOutboxCount, 1);
    expect(sync.isFullySynced, isFalse);
  });

  test(
    'owner isolation preserves same-business mutations and unknown legacy rows',
    () async {
      final unknown = PlanMutationOutbox.newPlanUpdateItem(
        businessId: 'shared',
        originalQueryId: 'shared',
        patchFields: {'title': 'unverified'},
      );
      final legacy = PlanMutationOutbox.newPlanCreateItem(
        businessId: 'legacy',
        payload: {'user_id': 'profile-a', 'plan_id': 'legacy'},
      );
      SharedPreferences.setMockInitialValues({
        'plan_mutation_outbox_v1': jsonEncode([unknown, legacy]),
      });
      final prefs = await SharedPreferences.getInstance();
      for (final owner in ['profile-a', 'profile-b']) {
        await PlanMutationOutbox.enqueue(
          prefs,
          PlanMutationOutbox.newPlanUpdateItem(
            owner: owner,
            businessId: 'shared',
            originalQueryId: 'shared',
            patchFields: {'title': owner},
          ),
        );
      }
      final rows = await PlanMutationOutbox.load(prefs);
      expect(
        rows.where((r) => PlanMutationOutbox.visibleToOwner(r, 'profile-a')),
        hasLength(2),
      );
      expect(
        rows.where((r) => PlanMutationOutbox.visibleToOwner(r, 'profile-b')),
        hasLength(1),
      );
      expect(PlanMutationOutbox.ownerOf(rows.first), isNull);
      await PlanMutationOutbox.removePendingForBusinessId(
        prefs,
        'shared',
        owner: 'profile-b',
      );
      expect(await PlanMutationOutbox.load(prefs), hasLength(3));
      final legacyDraft = {
        ...unknown,
        PlanMutationOutbox.draftOwnerKey: 'old-profile-uuid',
      };
      expect(
        PlanMutationOutbox.visibleToOwner(legacyDraft, 'profile-a'),
        isFalse,
      );
      expect(
        PlanMutationOutbox.visibleToOwner(
          legacyDraft,
          'profile-a',
          legacyDraftOwner: 'old-profile-uuid',
        ),
        isTrue,
      );
      final conflicting = {...legacy, PlanMutationOutbox.ownerKey: 'profile-b'};
      expect(
        PlanMutationOutbox.visibleToOwner(conflicting, 'profile-b'),
        isFalse,
      );
    },
  );

  test(
    'failed plan replay preserves rejected revisions and advances independent plans',
    () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      for (final entry in [
        PlanMutationOutbox.newPlanCreateItem(
          owner: 'profile-a',
          businessId: 'blocked',
          payload: {'plan_id': 'blocked'},
        ),
        PlanMutationOutbox.newPlanUpdateItem(
          owner: 'profile-a',
          businessId: 'blocked',
          originalQueryId: 'blocked',
          patchFields: {'title': 'new title'},
        ),
        PlanMutationOutbox.newPlanCreateItem(
          owner: 'profile-a',
          businessId: 'child',
          payload: {'parent_plan_id': 'blocked'},
        ),
        PlanMutationOutbox.newPlanUpdateItem(
          owner: 'profile-a',
          businessId: 'rejected-edit',
          originalQueryId: 'rejected-edit',
          patchFields: {'title': 'keep'},
        ),
        PlanMutationOutbox.newPlanCreateItem(
          owner: 'profile-a',
          businessId: 'independent',
          payload: {'plan_id': 'independent'},
        ),
        PlanMutationOutbox.newPlanCreateItem(
          owner: 'profile-b',
          businessId: 'other-owner',
          payload: {'plan_id': 'other-owner'},
        ),
      ]) {
        await PlanMutationOutbox.enqueue(prefs, entry);
      }
      final attempted = <String>[];
      final snapshot = await PlanMutationOutbox.load(prefs);
      await PlanMutationOutbox.replayIndependent(
        snapshot,
        owner: 'profile-a',
        canContinue: () => true,
        replay: (row) async {
          final biz = row['businessId'] as String;
          attempted.add(biz);
          final receipt = PlanMutationOutbox.receiptForItem(row);
          if (biz == 'blocked' || biz == 'rejected-edit') {
            await PlanMutationOutbox.markRetryIfCurrent(
              prefs,
              receipt,
              lastError: biz == 'blocked' ? 'HTTP 400' : 'HTTP 422',
            );
            return false;
          }
          return PlanMutationOutbox.acknowledge(prefs, receipt);
        },
      );
      expect(attempted, ['blocked', 'rejected-edit', 'independent']);
      final remaining = await PlanMutationOutbox.load(prefs);
      expect(remaining.map((row) => row['businessId']), [
        'blocked',
        'blocked',
        'child',
        'rejected-edit',
        'other-owner',
      ]);
      expect(remaining.where((row) => row['retryCount'] == 1), hasLength(2));
      expect(remaining[3]['payload'], {'title': 'keep'});
    },
  );

  test('Android note draft and edits remain in original profile queue', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    const id = 'note-draft-a';
    final create = await PlanMutationOutbox.enqueue(prefs, {
      ...PlanMutationOutbox.newPlanCreateItem(
        businessId: id,
        payload: {'plan_id': id, 'notes_plain': ''},
      ),
      PlanMutationOutbox.draftOwnerKey: 'profile-a',
    });
    final edit = await PlanMutationOutbox.enqueue(
      prefs,
      PlanMutationOutbox.newPlanUpdateItem(
        businessId: id,
        originalQueryId: 'optimistic-$id',
        patchFields: {'notes_plain': 'latest'},
      ),
    );
    expect(edit?.draftOwner, 'profile-a');
    await prefs.reload();
    final pending = await PlanMutationOutbox.load(prefs);
    expect(pending.where((row) =>
        PlanMutationOutbox.visibleToOwner(row, 'profile-b')), isEmpty);
    expect(pending.where((row) =>
        PlanMutationOutbox.visibleToOwner(row, 'profile-a')), hasLength(2));
    expect(await PlanMutationOutbox.acknowledge(prefs, create), isTrue);
    expect(await PlanMutationOutbox.acknowledge(prefs, edit), isTrue);
    expect(await PlanMutationOutbox.load(prefs), isEmpty);
    final delete = await PlanMutationOutbox.enqueue(
      prefs,
      PlanMutationOutbox.newPlanDeleteItem(
        businessId: id,
        originalQueryId: 'optimistic-$id',
      ),
    );
    expect(delete?.draftOwner, 'profile-a');
    final remaining = (await PlanMutationOutbox.load(prefs)).single;
    expect(PlanMutationOutbox.visibleToOwner(remaining, 'profile-b'), isFalse);
    expect(PlanMutationOutbox.visibleToOwner(remaining, 'profile-a'), isTrue);
  });

  test('note edits survive late acknowledgement of the original create', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    const id = '11111111-2222-4333-8444-555555555555';
    final receipt = await PlanMutationOutbox.enqueue(
      prefs,
      PlanMutationOutbox.newPlanCreateItem(
        owner: 'profile-a',
        businessId: id,
        payload: {'plan_id': id, 'notes_plain': ''},
      ),
    );
    expect(receipt, isNotNull);
    final serverReply = Completer<void>();
    final acknowledgement = serverReply.future.then(
      (_) => PlanMutationOutbox.acknowledge(prefs, receipt),
    );

    for (final text in ['first edit', 'latest edit']) {
      await PlanMutationOutbox.enqueue(
        prefs,
        PlanMutationOutbox.newPlanUpdateItem(
          owner: 'profile-a',
          businessId: id,
          originalQueryId: 'optimistic-$id',
          patchFields: {'notes_plain': text},
        ),
      );
    }
    await prefs.reload();
    final pending = await PlanMutationOutbox.load(prefs);
    expect(pending.map((item) => item['kind']), [
      PlanMutationOutbox.kindPlanCreate,
      PlanMutationOutbox.kindPlanUpdate,
    ]);
    expect(pending.every((item) => item['businessId'] == id), isTrue);
    expect(pending.last['payload'], {'notes_plain': 'latest edit'});

    serverReply.complete();
    expect(await acknowledgement, isTrue);
    await prefs.reload();
    final remaining = (await PlanMutationOutbox.load(prefs)).single;
    expect(remaining['kind'], PlanMutationOutbox.kindPlanUpdate);
    expect(remaining['businessId'], id);
    expect(remaining['payload'], {'notes_plain': 'latest edit'});
  });

  test('acknowledging create preserves newer drag with equal revision', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    const id = 'dragged-client-plan';
    final create = await PlanMutationOutbox.enqueue(
      prefs,
      PlanMutationOutbox.newPlanCreateItem(
        owner: 'profile-a',
        businessId: id, payload: {'start_time': '09:00'},
      ),
    );
    final drag = await PlanMutationOutbox.enqueue(
      prefs,
      PlanMutationOutbox.newPlanUpdateItem(
        owner: 'profile-a',
        businessId: id, originalQueryId: id, patchFields: {'start_time': '10:00'},
      ),
    );
    expect(create?.revision, drag?.revision);
    expect(await PlanMutationOutbox.acknowledge(prefs, create), isTrue);
    final remaining = await PlanMutationOutbox.load(prefs);
    expect(remaining.single['payload'], containsPair('start_time', '10:00'));
  });
  group('outbox coalescing regressions', () {
    test('RecordMutationOutbox coalesceQueue rebuilds update indexes after delete shifts earlier items', () {
      final queue = <Map<String, dynamic>>[
        RecordMutationOutbox.newRecordUpdateItem(
          businessId: 'c',
          owner: 'fixture-owner',
          patchFields: const <String, dynamic>{'title': 'c1'},
          originalQueryId: 'c1',
        ),
        RecordMutationOutbox.newRecordUpdateItem(
          businessId: 'a',
          owner: 'fixture-owner',
          patchFields: const <String, dynamic>{'title': 'a1'},
          originalQueryId: 'a1',
        ),
        RecordMutationOutbox.newRecordDeleteItem(
          businessId: 'c',
          owner: 'fixture-owner',
          originalQueryId: 'c1',
        ),
        RecordMutationOutbox.newRecordUpdateItem(
          businessId: 'a',
          owner: 'fixture-owner',
          patchFields: const <String, dynamic>{'title': 'a2'},
          originalQueryId: 'a2',
        ),
      ];

      final result = RecordMutationOutbox.coalesceQueue(queue);

      expect(result, hasLength(2));
      expect(result[0]['businessId'], 'a');
      expect(result[0]['payload'], <String, dynamic>{'title': 'a2'});
      expect(result[1]['kind'], RecordMutationOutbox.kindRecordDelete);
      expect(result[1]['businessId'], 'c');
    });

    test('record journal never coalesces across owners or unknown legacy entries', () {
      Map<String, dynamic> edit(String? owner, String title) =>
          RecordMutationOutbox.newRecordUpdateItem(owner: owner,
            businessId: 'same', originalQueryId: 'same', patchFields: {'title': title});
      final unknown = edit(null, 'legacy');
      final b = edit('b', 'B');
      final a = edit('a', 'A');
      final aDelete = RecordMutationOutbox.newRecordDeleteItem(owner: 'a',
        businessId: 'same', originalQueryId: 'same');
      final result = RecordMutationOutbox.coalesceQueue([unknown, a, b, aDelete]);
      expect(result.map((x) => x['operationId']),
        [unknown['operationId'], b['operationId'], aDelete['operationId']]);
      final stop = RecordMutationOutbox.newStopPatchItem(owner: 'b',
        businessId: 'same', pocketBaseId: '', originalQueryId: 'same');
      final unrelatedDelete = RecordMutationOutbox.newRecordDeleteItem(owner: 'a',
        businessId: 'other', originalQueryId: 'other');
      final newer = edit('b', 'newer');
      final separate = RecordMutationOutbox.coalesceQueue([b, stop, unrelatedDelete, newer]);
      expect(separate, hasLength(4));
      expect(separate.first['operationId'], b['operationId']);
      expect(separate.last['operationId'], newer['operationId']);
    });

    test('PlanMutationOutbox coalesceQueue rebuilds update indexes after delete shifts earlier items', () {
      final queue = <Map<String, dynamic>>[
        PlanMutationOutbox.newPlanUpdateItem(
          owner: 'profile-a',
          businessId: 'c',
          patchFields: const <String, dynamic>{'title': 'c1'},
          originalQueryId: 'c1',
        ),
        PlanMutationOutbox.newPlanUpdateItem(
          owner: 'profile-a',
          businessId: 'a',
          patchFields: const <String, dynamic>{'title': 'a1'},
          originalQueryId: 'a1',
        ),
        PlanMutationOutbox.newPlanDeleteItem(
          owner: 'profile-a',
          businessId: 'c',
          originalQueryId: 'c1',
        ),
        PlanMutationOutbox.newPlanUpdateItem(
          owner: 'profile-a',
          businessId: 'a',
          patchFields: const <String, dynamic>{'title': 'a2'},
          originalQueryId: 'a2',
        ),
      ];

      final result = PlanMutationOutbox.coalesceQueue(queue);

      expect(result, hasLength(2));
      expect(result[0]['businessId'], 'a');
      expect(result[0]['payload'], <String, dynamic>{'title': 'a2'});
      expect(result[1]['kind'], PlanMutationOutbox.kindPlanDelete);
      expect(result[1]['businessId'], 'c');
    });
  });
}
