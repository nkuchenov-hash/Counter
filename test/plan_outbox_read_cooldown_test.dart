import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:connectivity_plus_platform_interface/connectivity_plus_platform_interface.dart';
import 'package:counter/data/database_service.dart';
import 'package:counter/data/models.dart';
import 'package:counter/data/local_sync/record_mutation_outbox.dart';
import 'package:counter/data/local_sync/plan_mutation_outbox.dart';
import 'package:counter/data/local_sync/sync_manager.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocketbase/pocketbase.dart';
import 'package:shared_preferences/shared_preferences.dart';

const owner = 'testowner000001';
const row = 'testplan0000001';
const category = 'testcategory001';
const business = '7d51aee3-7617-4e00-b734-3a886a472f01';
const remoteRecord = 'testrecord00001';

class RouteFixture extends ConnectivityPlatform {
  RouteFixture(this.current);
  List<ConnectivityResult> current;
  final events = StreamController<List<ConnectivityResult>>.broadcast(sync: true);
  @override
  Future<List<ConnectivityResult>> checkConnectivity() async => current;
  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged => events.stream;
  void emit(List<ConnectivityResult> value) { current = value; events.add(value); }
}

Future<void> waitForFixture(bool Function() done) async {
  final deadline = DateTime.now().add(const Duration(seconds: 5));
  while (!done() && DateTime.now().isBefore(deadline)) {
    await Future<void>.delayed(const Duration(milliseconds: 20));
  }
  expect(done(), isTrue, reason: 'Expected fixture event did not arrive');
}

class PlanFixture {
  final token = 'fixture.${base64Url.encode(utf8.encode(jsonEncode({
    'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
  })))}.unused';
  bool slowHealth = false, rejectHealth = false, brokenRead = false;
  bool foreground = false, failAuthTransport = false;
  bool mismatchedCreateReply = false, ambiguousCreateLookup = false;
  bool incompleteOccurrenceReceipt = false;
  final occurrenceRequests = <Map<String, dynamic>>[];
  final skipRequests = <Map<String, dynamic>>[];
  Map<String, dynamic>? storedOccurrence;
  Map<String, dynamic>? storedSeries;
  int authReads = 0, recordsReads = 0, authStatus = 200;
  int patches = 0, bulkReads = 0, inserts = 0, tagReads = 0, healthReads = 0;
  final catalogStall = Completer<http.Response>();
  Map<String, dynamic> plan = {
    'id': row, 'plan_id': business, 'user_id': owner,
    'title': 'Fixture', 'category_id': category,
    'is_done': false, 'start_time': '', 'end_time': '',
    'order': 0, 'created': '2026-12-24 10:00:00.000Z',
    'updated': '2026-12-24 10:00:00.000Z',
  };
  http.Response ok(Object data) => http.Response(jsonEncode(data),200);
  Map<String,dynamic> page(List<Map<String,dynamic>> items) => {
    'page':1,'perPage':100,'totalItems':items.length,
    'totalPages':items.isEmpty?0:1,'items':items,
  };
  Future<http.Response> respond(http.Request request) async {
    final path = request.url.path;
    if(path=='/api/health') {
      healthReads++;
      if(rejectHealth) return http.Response('{}',429);
      if(slowHealth) await Future<void>.delayed(const Duration(milliseconds:4500));
      return ok({'code':200,'message':'ok'});
    }
    if (path.endsWith('/profiles/auth-refresh')) {
      authReads++;
      if (failAuthTransport) throw const SocketException('auth fixture connection reset');
      if (authStatus != 200) return http.Response('{}', authStatus);
      return ok({'token': token, 'record': {'id': owner, 'user_id': owner}});
    }
    if (foreground && path.endsWith('/records/records')) {
      expect(request.url.queryParameters['filter'], contains(owner));
      recordsReads++;
      return ok(page([{'id': remoteRecord, 'record_id': 'remote-activity',
        'user_id': owner, 'title': 'Activity from another device',
        'type': 'record', 'status': 'running',
        'start_time': '2026-12-24 13:29:00.000Z', 'end_time': null}]));
    }
    if (path == '/api/plans/materialize' || path == '/api/plans/skip-occurrence') {
      expect(request.headers['authorization'], token);
      final body = Map<String, dynamic>.from(jsonDecode(request.body) as Map);
      final series = storedSeries!;
      final day = body['recurrence_instance_date_key'];
      final exceptions = (series['exception_dates'] as List).toSet()..add(day);
      series['exception_dates'] = exceptions.toList();
      if (path == '/api/plans/materialize') {
        occurrenceRequests.add(body);
        storedOccurrence ??= {...body, 'id': 'testchild000001'};
        return ok({'record': storedOccurrence,
          'parent': incompleteOccurrenceReceipt ? {...series, 'exception_dates': []} : series});
      }
      skipRequests.add(body);
      if (body['cancel_materialization'] == true) storedOccurrence = null;
      return ok({'parent': series, 'plan_id': body['plan_id'],
        'recurrence_instance_date_key': day});
    }
    if(path.endsWith('/plans/records')) {
      if(request.method=='POST') {
        inserts++;
        plan={...plan,...jsonDecode(request.body) as Map,'id':row};
        return ok(mismatchedCreateReply ? {...plan, 'user_id': 'testowner000002'} : plan);
      }
      final filter=request.url.queryParameters['filter'] ?? '';
      if(filter.contains('plan_id')) {
        expect(filter,contains(owner));
        if (ambiguousCreateLookup) return ok(page([plan, {...plan, 'id': 'testplan0000002'}]));
        if(filter.contains('create-fixture') && inserts==0) return ok(page([]));
        return ok(page([plan]));
      }
      bulkReads++;
      if(brokenRead) throw const SocketException('read fixture connection reset');
      return ok(page([plan]));
    }
    if(path.endsWith('/plans/records/$row') && request.method=='GET') return ok(plan);
    if(path.endsWith('/plans/records/$row') && request.method=='PATCH') {
      expect(request.headers['authorization'],token);
      patches++;
      plan={...plan,...jsonDecode(request.body) as Map};
      return ok(plan);
    }
    if(path.endsWith('/tags/records')) {
      tagReads++;
      return foreground ? ok(page([])) : catalogStall.future;
    }
    if(path=='/api/realtime')return http.Response('{}',404);
    return ok(page([]));
  }
}

Future<void> withFixture(PlanFixture fixture,
  Future<void> Function(DatabaseService,SharedPreferences) body, {
  RouteFixture? route,
  List<CategoryRule> categories = const [],
  Future<void> Function(DatabaseService, SharedPreferences)? beforeAuth,
}) async {
  debugDefaultTargetPlatformOverride=TargetPlatform.android;
  SharedPreferences.setMockInitialValues({});
  final db=DatabaseService.instance;
  final prefs=await SharedPreferences.getInstance();
  final previousConnectivity = ConnectivityPlatform.instance;
  if (route != null) ConnectivityPlatform.instance = route;
  addTearDown(() async {
    if(!fixture.catalogStall.isCompleted)fixture.catalogStall.complete(fixture.ok(fixture.page([])));
    await SyncManager.instance.dispose();
    if (route != null) {
      ConnectivityPlatform.instance = previousConnectivity;
      await route.events.close();
    }
    db.clearLocalStateOnSignOut();
    db.debugResetRecordBrainTestHarness();
    debugDefaultTargetPlatformOverride=null;
  });
  await http.runWithClient(() async {
    await db.ensurePocketBaseReady(verifyReachability:false);
    if (beforeAuth != null) await beforeAuth(db, prefs);
    db.pocketBase.authStore.save(fixture.token,RecordModel.fromJson({'id':owner,'user_id':owner}));
    db.debugActivateRecordBrainTestHarness(userId:owner,categories:categories);
    await body(db,prefs);
  },()=>MockClient(fixture.respond));
}
Future<void> queueUpdate(SharedPreferences prefs) => PlanMutationOutbox.enqueue(
  prefs, PlanMutationOutbox.newPlanUpdateItem(
    owner:owner,businessId:business,originalQueryId:row,pocketBaseId:row,
    patchFields:{'title':'Edited on phone'},
  )).then((_) {});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('Android plan reads and PATCH drain during optional health timeout', () async {
    final fixture=PlanFixture()..slowHealth=true;
    await withFixture(fixture,(db,prefs) async {
      await db.ensurePocketBaseReady();
      expect(db.pbHttpBackoffActive,isFalse);
      expect((await db.fetchPlans()).single['title'],'Fixture');
      expect(fixture.healthReads,1);
      await queueUpdate(prefs);
      await db.flushPendingPlanMutations();
      expect(fixture.patches,1);
      expect(fixture.plan['title'],'Edited on phone');
      expect(await PlanMutationOutbox.load(prefs),isEmpty);
      expect(db.pbHttpBackoffActive,isFalse);
    });
  });
  test('Android failed bulk plan GET does not block owned plan PATCH', () async {
    final fixture=PlanFixture()..brokenRead=true;
    await withFixture(fixture,(db,prefs) async {
      expect(await db.fetchPlans(),isEmpty);
      expect(db.pbHttpBackoffActive,isTrue);
      expect(fixture.bulkReads,1);
      await queueUpdate(prefs);
      await db.flushPendingPlanMutations();
      expect(fixture.patches,1);
      expect(await PlanMutationOutbox.load(prefs),isEmpty);
    });
  });
  test('Android confirmed HTTP 429 still retains the outgoing plan', () async {
    final fixture=PlanFixture()..rejectHealth=true;
    await withFixture(fixture,(db,prefs) async {
      await db.ensurePocketBaseReady();
      expect(db.pbHttpBackoffActive,isTrue);
      final item=PlanMutationOutbox.newPlanUpdateItem(
        owner:owner,businessId:business,originalQueryId:row,pocketBaseId:row,
        patchFields:{'title':'Not sent during throttle'});
      await PlanMutationOutbox.enqueue(prefs,item);
      await db.flushPendingPlanMutations();
      expect(fixture.patches,0);
      expect((await PlanMutationOutbox.load(prefs)).single['payload'],item['payload']);
    });
  });
  test('confirmed plan create acknowledges without waiting for passive tags', () async {
    final fixture=PlanFixture();
    await withFixture(fixture,(db,prefs) async {
      const id='create-fixture';
      await PlanMutationOutbox.enqueue(prefs,PlanMutationOutbox.newPlanCreateItem(
        owner:owner,businessId:id,payload:{
          'plan_id':id,'user_id':owner,'title':'New note','category_id':category,
          'is_done':false,'order':0,
        }));
      await db.flushPendingPlanMutations().timeout(const Duration(seconds:2));
      expect(fixture.inserts,1);
      expect(await PlanMutationOutbox.load(prefs),isEmpty);
      expect(fixture.catalogStall.isCompleted,isFalse);
      expect(fixture.tagReads,0);
    });
  });
  test('create ACK must prove identity, and ambiguous lookup must not POST or ACK', () async {
    final fixture = PlanFixture()..mismatchedCreateReply = true;
    await withFixture(fixture, (db, prefs) async {
      const id = 'create-fixture';
      await PlanMutationOutbox.enqueue(prefs, PlanMutationOutbox.newPlanCreateItem(
        owner: owner, businessId: id, payload: {
          'plan_id': id, 'user_id': owner, 'title': 'Durable plan',
          'category_id': category, 'is_done': false, 'order': 0,
        }));
      await db.flushPendingPlanMutations();
      expect(fixture.inserts, 1);
      expect(await PlanMutationOutbox.load(prefs), hasLength(1));
      fixture.ambiguousCreateLookup = true;
      await db.flushPendingPlanMutations();
      expect(fixture.inserts, 1);
      expect(await PlanMutationOutbox.load(prefs), hasLength(1));
      fixture.ambiguousCreateLookup = false;
      fixture.mismatchedCreateReply = false;
      await db.flushPendingPlanMutations();
      expect(fixture.inserts, 1, reason: 'recover existing exact business ID, never duplicate POST');
      expect(await PlanMutationOutbox.load(prefs), isEmpty);
    });
  });
  test('restart restores owned pending create plus its later edit without HTTP', () async {
    final fixture = PlanFixture();
    await withFixture(fixture, (db, prefs) async {
      const id = 'pending-offline';
      const other = 'testowner000002';
      for (final account in [owner, other]) {
        await PlanMutationOutbox.enqueue(prefs, PlanMutationOutbox.newPlanCreateItem(
          owner: account, businessId: account == owner ? id : 'not-mine',
          payload: {
            'plan_id': account == owner ? id : 'not-mine', 'user_id': account,
            'title': 'Initial note', 'category_id': category,
            'initial_date_key': '2026-12-24', 'order': 0, 'is_done': false,
          }));
      }
      await PlanMutationOutbox.enqueue(prefs, PlanMutationOutbox.newPlanUpdateItem(
        owner: owner, businessId: id, originalQueryId: 'optimistic-$id',
        patchFields: {'title': 'Edited offline', 'order': 2},
      ));
      await db.restorePendingPlanDeletionsAtBoot();
      final restored = db.planningDayTasksSnapshot(DateTime(2026, 12, 24)).single;
      expect(restored.title, 'Edited offline');
      expect(restored.planRowId, id);
      expect(restored.order, 2);
      expect(restored.isSynced, isFalse);
      expect(db.canMutateLocallyCreatedPlan(restored), isTrue);
      expect(fixture.inserts + fixture.bulkReads + fixture.patches + fixture.tagReads, 0);
      expect(await PlanMutationOutbox.load(prefs), hasLength(3));
      await db.restorePendingPlanDeletionsAtBoot();
      expect(db.planningDayTasksSnapshot(DateTime(2026, 12, 24)), hasLength(1));
      // A stale confirmed row for the same business id must not win or
      // reappear on a different day while the local intent is still pending.
      db.applyOptimisticPlanningTask(restored.copyWith(
        pocketRecordId: row, dateKey: '2026-12-23',
        title: 'Stale server copy', isSynced: true,
      ));
      db.clearOptimisticPlanningForPlanRow(row);
      expect(db.planningDayTasksSnapshot(DateTime(2026, 12, 23)), isEmpty);
      expect(db.planningDayTasksSnapshot(DateTime(2026, 12, 24)).single.title,
          'Edited offline');

    });
  });
  test('coalescing tag edits replaces the old representation, including an explicit clear', () {
    const link = PlanMutationOutbox.payloadTagsLinkKey;
    const snapshot = PlanMutationOutbox.payloadTagsSnapshotKey;
    final old = {link: ['oldtag000000001'], 'title': 'Keep title'};
    final clear = mergePlanMutationPayloads(old, {snapshot: []});
    expect(clear.containsKey(link), isFalse);
    expect(clear[snapshot], isEmpty);
    expect(clear['title'], 'Keep title');
    final unrelated = mergePlanMutationPayloads(clear, {'order': 4});
    expect(unrelated[snapshot], isEmpty);
    final resolved = mergePlanMutationPayloads(unrelated, {link: ['newtag000000001']});
    expect(resolved.containsKey(snapshot), isFalse);
    expect(resolved[link], ['newtag000000001']);
  });
  test('existing plan edits survive journal-only restart and drag cleanup', () async {
    final fixture = PlanFixture();
    await withFixture(fixture, (db, prefs) async {
      db.offlineSync.setAuthPaused(true);
      final original = PlanningTask(id: 0, pocketRecordId: row, planRowId: business,
        title: 'Before', categoryId: 1, dateKey: '2026-12-24',
        initialDateKey: '2026-12-24', notesPlain: 'Keep notes',
        startTime: DateTime(2026, 12, 24, 9), endDateTime: DateTime(2026, 12, 24, 10),
        createdAt: DateTime.utc(2026,12,23));
      db.applyOptimisticPlanningTask(original);
      db.clearOptimisticPlanningForPlanRow(row);
      expect(await db.updatePlanningTask(row, planBusinessId: business,
        title: 'First edit', suppressAppSnack: true), isTrue);
      expect(await db.updatePlanningTask(row, planBusinessId: business,
        startTimeDisplay: DateTime(2026,12,25,11), clearEnd: true,
        suppressAppSnack: true), isTrue);
      final queued = (await PlanMutationOutbox.load(prefs)).single;
      final projection = queued[PlanMutationOutbox.recoveryProjectionKey] as Map;
      expect(projection['title'], 'First edit');
      expect((queued['payload'] as Map).containsKey(PlanMutationOutbox.recoveryProjectionKey), isFalse);
      final beforeRestart = db.getCachedPlanningTaskForEdit(row)!;
      expect(beforeRestart.startTime!.day, 25);
      db.clearOptimisticPlanningForPlanRow(row);
      // A stale response on another day cannot override the local edit.
      db.applyOptimisticPlanningTask(original.copyWith(pocketRecordId: 'staleplan000001'));
      db.clearOptimisticPlanningForPlanRow('staleplan000001');
      expect(db.planningDayTasksSnapshot(DateTime(2026,12,24)), isEmpty);

      // Simulate process death: no warm day, plan or overlay cache survives.
      db.clearLocalStateOnSignOut();
      db.pocketBase.authStore.save(fixture.token, RecordModel.fromJson({'id':owner,'user_id':owner}));
      db.debugActivateRecordBrainTestHarness(userId: owner, categories: const []);
      db.offlineSync.setAuthPaused(true);
      expect(db.planningDayTasksSnapshot(DateTime(2026,12,25)), isEmpty);
      await db.restorePendingPlanDeletionsAtBoot();
      final restored = db.planningDayTasksSnapshot(DateTime(2026,12,25)).single;
      expect(restored.title, 'First edit');
      expect(restored.notesPlain, 'Keep notes');
      expect(restored.startUtcInstant, beforeRestart.startUtcInstant);
      expect(restored.endUtcInstant, isNull);
      expect(restored.createdAt, original.createdAt);
      expect(restored.isSynced, isFalse);
      expect(restored.pocketRecordId, row);
      expect(fixture.inserts + fixture.bulkReads + fixture.patches + fixture.tagReads, 0);
      // Recovery cannot overwrite a subsequent in-memory edit or leak a foreign row.
      await PlanMutationOutbox.enqueue(prefs, PlanMutationOutbox.newPlanUpdateItem(
        owner: 'testowner000002', businessId: 'foreign-plan', originalQueryId: 'foreignplan0001',
        pocketBaseId: 'foreignplan0001', patchFields: {'title': 'Foreign'},
        recoveryProjection: {...projection, 'plan_row_id': 'foreign-plan', 'pocketRecordId': 'foreignplan0001'}));
      db.applyOptimisticPlanningTask(restored.copyWith(title: 'New live edit'));
      await db.restorePendingPlanDeletionsAtBoot();
      expect(db.planningDayTasksSnapshot(DateTime(2026,12,25)).single.title, 'New live edit');
    });
  });
  test('recurring edit stages locally and requires atomic parent+child receipt; skip stays durable', () async {
    final fixture = PlanFixture()..incompleteOccurrenceReceipt = true;
    const series = 'testseries00001';
    const day = '2026-12-24';
    await withFixture(fixture, (db, prefs) async {
      final start = DateTime(2026, 12, 23, 9);
      final end = start.add(const Duration(minutes: 30));
      final parent = PlanningTask(id: 0, planRowId: 'series-business', pocketRecordId: series,
        title: 'Daily', categoryId: 1, dateKey: '2026-12-23',
        startTime: start, endDateTime: end, rrule: 'FREQ=DAILY');
      db.applyOptimisticPlanningTask(parent);
      db.clearOptimisticPlanningForPlanRow(series);
      final original = db.planningDayTasksSnapshot(DateTime(2026,12,24))
          .singleWhere((task) => task.planRowIdForBackend.startsWith('virt-'));
      fixture.storedSeries = {'id': series, 'plan_id': 'series-business',
        'user_id': owner, 'category_id': category, 'title': 'Daily',
        'rrule': 'FREQ=DAILY', 'exception_dates': <String>[],
        'start_time': db.getCachedPlanningTaskForEdit(series)!.startUtcInstant!.toIso8601String(),
        'end_time': db.getCachedPlanningTaskForEdit(series)!.endUtcInstant!.toIso8601String()};
      db.offlineSync.setAuthPaused(true);
      expect(await db.updatePlanningTask(original.planRowIdForBackend, title: 'Edited locally',
        suppressAppSnack: true), isTrue);
      final queued = (await PlanMutationOutbox.load(prefs)).single;
      final businessId = queued['businessId'];
      expect(queued['payload'], containsPair('recurrence_instance_date_key', day));
      expect(queued['payload'], containsPair('parent_plan_id', series));
      final visible = db.planningDayTasksSnapshot(DateTime(2026,12,24)).single;
      expect(visible.title, 'Edited locally');
      expect(visible.startTime, original.startTime);
      expect(fixture.occurrenceRequests, isEmpty);
      db.offlineSync.setAuthPaused(false);
      await db.flushPendingPlanMutations();
      expect(fixture.occurrenceRequests, hasLength(1));
      expect(await PlanMutationOutbox.load(prefs), hasLength(1));
      fixture.incompleteOccurrenceReceipt = false;
      await db.flushPendingPlanMutations();
      expect(fixture.occurrenceRequests.map((r) => r['plan_id']), [businessId, businessId]);
      expect(await PlanMutationOutbox.load(prefs), isEmpty);
      expect(fixture.inserts, 0);
      db.offlineSync.setAuthPaused(true);
      final next = db.planningDayTasksSnapshot(DateTime(2026,12,25))
          .singleWhere((task) => task.planRowIdForBackend.startsWith('virt-'));
      expect(await db.deletePlanningTasksBulk([next.planRowIdForBackend]), isTrue);
      expect((await PlanMutationOutbox.load(prefs)).single['kind'], PlanMutationOutbox.kindPlanRecurrenceSkip);
      expect(db.planningDayTasksSnapshot(DateTime(2026,12,25)), isEmpty);
      db.offlineSync.setAuthPaused(false);
      await db.flushPendingPlanMutations();
      expect(fixture.skipRequests, hasLength(1));
      expect(await PlanMutationOutbox.load(prefs), isEmpty);
      expect(db.planningDayTasksSnapshot(DateTime(2026,12,25)), isEmpty);
      expect(fixture.inserts + fixture.patches, 0);
    }, categories: [CategoryRule(id: 1, name: 'Work', backendRowId: category, normalizedId: 'work')]);
  });
  test('local session recovery counts only owned durable work before any auth refresh', () async {
    final fixture = PlanFixture();
    final route = RouteFixture([ConnectivityResult.none]);
    const foreign = 'testowner000002';
    await withFixture(fixture, (db, prefs) async {
      expect(db.offlineSync.pendingCount, 0);
      await SyncManager.instance.localSessionReady();
      expect(db.offlineSync.recordsOutboxCount, 1);
      expect(db.offlineSync.plansOutboxCount, 1);
      expect(db.offlineSync.pendingCount, 2);
      expect(db.offlineSync.isOffline, isTrue);
      expect(db.offlineSync.isFullySynced, isFalse);
      expect(fixture.authReads, 0);
      expect(await RecordMutationOutbox.load(prefs), hasLength(2));
      expect(await PlanMutationOutbox.load(prefs), hasLength(2));
    }, route: route, beforeAuth: (db, prefs) async {
      for (final (index, account) in [(1, owner), (2, foreign)]) {
        await RecordMutationOutbox.enqueue(prefs, RecordMutationOutbox.newRecordUpdateItem(
          businessId: 'offline-record-$index', originalQueryId: 'offline-record-$index',
          owner: account, patchFields: {'title': 'Offline record $index'},
        ));
        await PlanMutationOutbox.enqueue(prefs, PlanMutationOutbox.newPlanUpdateItem(
          owner: account, businessId: 'offline-plan-$index',
          originalQueryId: 'offline-plan-$index', patchFields: {'title': 'Offline plan $index'},
        ));
      }
      await db.offlineSync.refreshPendingCount();
      expect(db.offlineSync.pendingCount, 0);
    });
  });

  test('real route change recovers authenticated incoming record with empty outbox after transport loss', () async {
    final fixture = PlanFixture()..foreground = true..failAuthTransport = true;
    final route = RouteFixture([ConnectivityResult.wifi]);
    await withFixture(fixture, (db, prefs) async {
      await SyncManager.instance.localSessionReady();
      expect(db.offlineSync.pendingCount, 0);
      await db.refreshForegroundData();
      expect(fixture.authReads, 1);
      expect(fixture.recordsReads, 0);
      expect(db.pbHttpBackoffActive, isTrue);
      fixture.failAuthTransport = false;
      route.emit([ConnectivityResult.wifi, ConnectivityResult.vpn]);
      await waitForFixture(() => db.debugFlatRecordRowForTestKey(remoteRecord)?['title'] ==
          'Activity from another device');
      expect(fixture.authReads, 2);
      expect(fixture.recordsReads, greaterThan(0));
      expect(db.offlineSync.pendingCount, 0);
      route.emit([ConnectivityResult.vpn, ConnectivityResult.wifi, ConnectivityResult.wifi]);
      await Future<void>.delayed(const Duration(milliseconds: 450));
      expect(fixture.authReads, 2, reason: 'Duplicate/reordered route must not trigger a pull');
    }, route: route);
  });

  test('route change never clears confirmed server throttle', () async {
    final fixture = PlanFixture()..foreground = true..authStatus = 429;
    final route = RouteFixture([ConnectivityResult.wifi]);
    await withFixture(fixture, (db, prefs) async {
      await db.refreshForegroundData();
      expect(fixture.authReads, 1);
      expect(db.pbHttpBackoffActive, isTrue);
      route.emit([ConnectivityResult.mobile]);
      await Future<void>.delayed(const Duration(milliseconds: 450));
      expect(db.pbHttpBackoffActive, isTrue);
      expect(fixture.authReads, 1);
      expect(fixture.recordsReads, 0);
    }, route: route);
  });

  test('route signature ignores order and duplicates, but detects online return', () {
    final wifi = lifeOsNetworkRouteSignature([ConnectivityResult.wifi]);
    expect(lifeOsNetworkRouteNeedsCatchUp(null, [ConnectivityResult.wifi]), isFalse);
    expect(lifeOsNetworkRouteNeedsCatchUp(wifi, [ConnectivityResult.wifi, ConnectivityResult.wifi]), isFalse);
    expect(lifeOsNetworkRouteNeedsCatchUp(wifi, [ConnectivityResult.none]), isFalse);
    expect(lifeOsNetworkRouteNeedsCatchUp('none', [ConnectivityResult.wifi]), isTrue);
    expect(lifeOsNetworkRouteNeedsCatchUp(wifi, [ConnectivityResult.wifi, ConnectivityResult.vpn]), isTrue);
  });

  test('transient transport retry stays bounded while real conflicts and auth keep their backoff', () {
    expect(lifeOsOutgoingRetryCapSeconds('HTTP 0',authPaused:false),15);
    expect(lifeOsOutgoingRetryCapSeconds('TimeoutException after 0:00:12.000000',authPaused:false),15);
    expect(lifeOsOutgoingRetryCapSeconds('record_start HTTP 409',authPaused:false),300);
    expect(lifeOsOutgoingRetryCapSeconds('HTTP 429',authPaused:false),300);
    expect(lifeOsOutgoingRetryCapSeconds('HTTP 0',authPaused:true),300);
  });
  test('retry requested by a failed read waits for the active pull and checks ownership', () async {
    final active=Completer<void>();
    var calls=0;
    var ownerCurrent=true;
    final retry=lifeOsRetryAfterActiveRefresh(active.future,()=>ownerCurrent,() async {calls++;});
    await Future<void>.delayed(Duration.zero);
    expect(calls,0);
    active.complete();
    await retry;
    expect(calls,1);
    final stale=Completer<void>();
    final rejected=lifeOsRetryAfterActiveRefresh(stale.future,()=>ownerCurrent,() async {calls++;});
    ownerCurrent=false;
    stale.complete();
    await rejected;
    expect(calls,1);
  });
  test('foreground writes start after read dispatch, before stalled snapshot completes', () async {
    final held=Completer<void>(), drain=Completer<void>(), recordDrain=Completer<void>();
    final running=lifeOsPrioritizeForegroundSnapshot(
      connectRealtime:() async {},
      pullSnapshot:()=>held.future,
      drainIndependentOutboxes:() async {drain.complete();},
      drainOutbox:() async {recordDrain.complete();},
    );
    await drain.future.timeout(const Duration(seconds:1));
    expect(held.isCompleted,isFalse);
    expect(recordDrain.isCompleted,isFalse);
    held.complete();
    await running;
    await recordDrain.future;
  });
}
