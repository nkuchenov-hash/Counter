import 'dart:async';

import 'package:counter/data/local_sync/plan_mutation_outbox.dart';
import 'package:counter/data/local_sync/record_mutation_outbox.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();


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
        businessId: id, payload: {'start_time': '09:00'},
      ),
    );
    final drag = await PlanMutationOutbox.enqueue(
      prefs,
      PlanMutationOutbox.newPlanUpdateItem(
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
          businessId: 'c',
          patchFields: const <String, dynamic>{'title': 'c1'},
          originalQueryId: 'c1',
        ),
        PlanMutationOutbox.newPlanUpdateItem(
          businessId: 'a',
          patchFields: const <String, dynamic>{'title': 'a1'},
          originalQueryId: 'a1',
        ),
        PlanMutationOutbox.newPlanDeleteItem(
          businessId: 'c',
          originalQueryId: 'c1',
        ),
        PlanMutationOutbox.newPlanUpdateItem(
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
