import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:counter/data/database_service.dart';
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

class PlanFixture {
  final token = 'fixture.${base64Url.encode(utf8.encode(jsonEncode({
    'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
  })))}.unused';
  bool slowHealth = false, rejectHealth = false, brokenRead = false;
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
    if(path.endsWith('/plans/records')) {
      if(request.method=='POST') {
        inserts++;
        plan={...plan,...jsonDecode(request.body) as Map,'id':row};
        return ok(plan);
      }
      final filter=request.url.queryParameters['filter'] ?? '';
      if(filter.contains('plan_id')) {
        expect(filter,contains(owner));
        if(filter.contains('create-fixture') && inserts==0) return ok(page([]));
        return ok(page([plan]));
      }
      bulkReads++;
      if(brokenRead) throw const SocketException('read fixture connection reset');
      return ok(page([plan]));
    }
    if(path.endsWith('/plans/records/$row') && request.method=='PATCH') {
      expect(request.headers['authorization'],token);
      patches++;
      plan={...plan,...jsonDecode(request.body) as Map};
      return ok(plan);
    }
    if(path.endsWith('/tags/records')) {
      tagReads++;
      return catalogStall.future;
    }
    if(path=='/api/realtime')return http.Response('{}',404);
    return ok(page([]));
  }
}

Future<void> withFixture(PlanFixture fixture,
  Future<void> Function(DatabaseService,SharedPreferences) body) async {
  debugDefaultTargetPlatformOverride=TargetPlatform.android;
  SharedPreferences.setMockInitialValues({});
  final db=DatabaseService.instance;
  final prefs=await SharedPreferences.getInstance();
  addTearDown(() async {
    if(!fixture.catalogStall.isCompleted)fixture.catalogStall.complete(fixture.ok(fixture.page([])));
    await SyncManager.instance.dispose();
    db.clearLocalStateOnSignOut();
    db.debugResetRecordBrainTestHarness();
    debugDefaultTargetPlatformOverride=null;
  });
  await http.runWithClient(() async {
    await db.ensurePocketBaseReady(verifyReachability:false);
    db.pocketBase.authStore.save(fixture.token,RecordModel.fromJson({'id':owner,'user_id':owner}));
    db.debugActivateRecordBrainTestHarness(userId:owner,categories:[]);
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
