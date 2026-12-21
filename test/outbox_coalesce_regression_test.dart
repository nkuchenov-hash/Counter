import 'dart:async';
import 'dart:convert';
import 'package:counter/data/local_sync/offline_sync_state.dart';

import 'package:counter/data/local_sync/plan_mutation_outbox.dart';
import 'package:counter/data/local_sync/record_mutation_outbox.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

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
          patchFields: const <String, dynamic>{'title': 'c1'},
          originalQueryId: 'c1',
        ),
        RecordMutationOutbox.newRecordUpdateItem(
          businessId: 'a',
          patchFields: const <String, dynamic>{'title': 'a1'},
          originalQueryId: 'a1',
        ),
        RecordMutationOutbox.newRecordDeleteItem(
          businessId: 'c',
          originalQueryId: 'c1',
        ),
        RecordMutationOutbox.newRecordUpdateItem(
          businessId: 'a',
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
