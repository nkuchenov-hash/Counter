import 'dart:io';
import 'dart:async';
import 'dart:convert';

import 'package:counter/data/database_service.dart';
import 'package:counter/data/models.dart';
import 'package:counter/data/local_sync/plan_mutation_outbox.dart';
import 'package:counter/data/local_sync/sync_manager.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocketbase/pocketbase.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_test/flutter_test.dart';

PlanningTask _task({
  required String title,
  required DateTime start,
  DateTime? end,
  int order = 0,
}) {
  return PlanningTask(
    id: order + 1,
    title: title,
    categoryId: 1,
    isDone: false,
    dateKey: '2026-07-30',
    order: order,
    startTime: start,
    endDateTime: end,
    checklist: const [],
    parentPlanId: null,
  );
}

void main() {
  test('Notes create opens after durable intent, never after failed staging', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = DatabaseService.instance;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    const owner = 'testowner000001', cat = 'testcategory001';
    final token = 'fixture.${base64Url.encode(utf8.encode(jsonEncode({
      'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
    })))}.unused';
    final held = Completer<http.Response>();
    final posted = Completer<void>();
    var posts = 0;
    addTearDown(() async {
      if (!held.isCompleted) held.complete(http.Response('{}', 503));
      await SyncManager.instance.dispose();
      db.clearLocalStateOnSignOut();
      db.debugResetRecordBrainTestHarness();
      debugDefaultTargetPlatformOverride = null;
    });
    await http.runWithClient(() async {
      await db.ensurePocketBaseReady(verifyReachability: false);
      db.pocketBase.authStore.save(token, RecordModel.fromJson({'id': owner}));
      db.debugActivateRecordBrainTestHarness(userId: owner, categories: [
        CategoryRule(id: 1, name: 'Notes', backendRowId: cat, normalizedId: 'notes'),
      ]);
      final id = await db.createEmptyNote(categoryId: 1, title: 'Local note')
          .timeout(const Duration(seconds: 2));
      expect(id, startsWith('optimistic-'));
      final pending = (await PlanMutationOutbox.load(prefs)).single;
      expect(pending['payload'], containsPair('title', 'Local note'));
      expect(pending['payload'], containsPair('user_id', owner));
      expect(pending['businessId'], id!.substring('optimistic-'.length));
      expect(db.getCachedPlanningTaskForEdit(id)?.title, 'Local note');
      await posted.future.timeout(const Duration(seconds: 2));
      expect(held.isCompleted, isFalse);
      await prefs.setString('plan_mutation_outbox_v1', '{invalid');
      expect(await db.createEmptyNote(categoryId: 1, title: 'Not accepted'), isNull);
      expect(db.getBacklogPlansSnapshot(categoryId: null).map((t) => t.title),
          isNot(contains('Not accepted')));
      expect(prefs.getString('plan_mutation_outbox_v1'), '{invalid');
      expect(posts, 1);
    }, () => MockClient((req) async {
      if (req.url.path == '/api/health') {
        return http.Response('{"code":200,"message":"ok"}', 200);
      }
      if (req.url.path.endsWith('/plans/records')) {
        if (req.method == 'POST') {
          posts++;
          posted.complete();
          return held.future;
        }
        return http.Response('{"items":[],"page":1,"perPage":200,"totalItems":0,"totalPages":0}', 200);
      }
      return http.Response('{}', 404);
    }));
  });

  test('Notes pending create survives visual cleanup and deletion journals intent', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = DatabaseService.instance;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    const owner = 'testowner000001', row = 'testplan0000001', cat = 'testcategory001';
    final token = 'fixture.${base64Url.encode(utf8.encode(jsonEncode({
      'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
    })))}.unused';
    final createReply = Completer<http.Response>();
    final sent = Completer<void>();
    final deleteReply = Completer<http.Response>();
    final deleteSent = Completer<void>();
    Map<String, dynamic>? stored;
    var materialized = false;
    var deletes = 0;
    http.Response ok(Object value) => http.Response(jsonEncode(value), 200);
    addTearDown(() async {
      if (!createReply.isCompleted) createReply.complete(http.Response('{}', 503));
      if (!deleteReply.isCompleted) deleteReply.complete(http.Response('{}', 503));
      await SyncManager.instance.dispose();
      db.clearLocalStateOnSignOut();
      db.debugResetRecordBrainTestHarness();
      debugDefaultTargetPlatformOverride = null;
    });
    await http.runWithClient(() async {
      await db.ensurePocketBaseReady(verifyReachability: false);
      db.pocketBase.authStore.save(token, RecordModel.fromJson({'id': owner}));
      db.debugActivateRecordBrainTestHarness(userId: owner, categories: [
        CategoryRule(id: 1, name: 'Notes', backendRowId: cat, normalizedId: 'notes'),
      ]);
      final id = (await db.createEmptyNote(categoryId: 1, title: 'Pending note'))!;
      await sent.future.timeout(const Duration(seconds: 2));
      db.clearOptimisticPlanningForPlanRow(id);
      expect((await PlanMutationOutbox.load(prefs)).single['kind'], PlanMutationOutbox.kindPlanCreate);
      expect(db.getBacklogPlansSnapshot(categoryId: null).map((t) => t.title), contains('Pending note'));
      expect(await db.deleteNote(id), isTrue);
      final deletion = (await PlanMutationOutbox.load(prefs)).single;
      expect(deletion['kind'], PlanMutationOutbox.kindPlanDelete);
      expect(deletion['businessId'], id.substring('optimistic-'.length));
      expect(PlanMutationOutbox.ownerOf(deletion), owner);
      expect(db.getBacklogPlansSnapshot(categoryId: null), isEmpty);
      expect(deletes, 0);
      materialized = true;
      createReply.complete(ok(stored!));
      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while (!deleteSent.isCompleted && DateTime.now().isBefore(deadline)) {
        unawaited(db.flushPendingPlanMutations());
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(deleteSent.isCompleted, isTrue);
      expect(db.getBacklogPlansSnapshot(categoryId: null), isEmpty);
      expect((await PlanMutationOutbox.load(prefs)).single['kind'], PlanMutationOutbox.kindPlanDelete);
      deleteReply.complete(http.Response('', 204));
      while ((await PlanMutationOutbox.load(prefs)).isNotEmpty && DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(await PlanMutationOutbox.load(prefs), isEmpty);
      expect(deletes, 1);
      expect(db.getBacklogPlansSnapshot(categoryId: null), isEmpty);
    }, () => MockClient((req) async {
      if (req.url.path == '/api/health') return ok({'code': 200, 'message': 'ok'});
      if (req.url.path.endsWith('/plans/records')) {
        if (req.method == 'POST') {
          stored = {...Map<String,dynamic>.from(jsonDecode(req.body) as Map), 'id': row};
          sent.complete();
          return createReply.future;
        }
        final rows = materialized ? [stored!] : [];
        return ok({'items': rows, 'page': 1, 'perPage': 2, 'totalPages': 1, 'totalItems': rows.length});
      }
      if (req.method == 'DELETE' && req.url.path.endsWith('/plans/records/$row')) {
        expect(req.headers['authorization'], token);
        deletes++;
        deleteSent.complete();
        return deleteReply.future;
      }
      if (req.method == 'GET' && req.url.path.endsWith('/plans/records/$row')) return ok(stored!);
      return ok({'items': [], 'page': 1, 'perPage': 200, 'totalPages': 0, 'totalItems': 0});
    }));
  });

  test('local plan creation and edits do not wait for held server POST', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = DatabaseService.instance;
    const owner = 'testowner000001', row = 'testplan0000001', cat = 'testcategory001';
    const biz = 'instant-plan-business';
    final token = 'fixture.${base64Url.encode(utf8.encode(jsonEncode({
      'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
    })))}.unused';
    final held = Completer<http.Response>(), sent = Completer<void>();
    Map<String, dynamic>? stored;
    var materialized = false;
    http.Response ok(Object value) => http.Response(jsonEncode(value), 200);
    addTearDown(() async {
      if (!held.isCompleted) held.complete(http.Response('{}', 503));
      await SyncManager.instance.dispose();
      db.clearLocalStateOnSignOut();
      db.debugResetRecordBrainTestHarness();
    });
    await http.runWithClient(() async {
      await db.ensurePocketBaseReady(verifyReachability: false);
      db.pocketBase.authStore.save(token, RecordModel.fromJson({'id': owner}));
      db.debugActivateRecordBrainTestHarness(userId: owner, categories: [
        CategoryRule(id: 1, name: 'Notes', backendRowId: cat, normalizedId: 'notes'),
      ]);
      final task = _task(title: 'New plan', start: DateTime(2026, 12, 24, 9));
      expect(db.canMutateLocallyCreatedPlan(task.copyWith(
        planRowId: biz, pocketRecordId: 'optimistic-$biz')), isFalse);
      expect(await db.addPlanningTask(task, clientPlanId: biz,
        returnAfterStaging: true).timeout(const Duration(seconds: 2)), isTrue);
      await sent.future.timeout(const Duration(seconds: 2));
      final id = 'optimistic-$biz';
      final local = db.getCachedPlanningTaskForEdit(id)!;
      expect(db.canMutateLocallyCreatedPlan(local), isTrue);
      expect(await db.updatePlanningTask(id, planBusinessId: biz, isDone: true), isTrue);
      final moved = DateTime(2026, 12, 24, 11);
      expect(await db.persistMaterializedTimeViewCascade([
        db.getCachedPlanningTaskForEdit(id)!.copyWith(startTime: moved),
      ]), isTrue);
      expect(db.getCachedPlanningTaskForEdit(id)?.isDone, isTrue);
      expect(db.getCachedPlanningTaskForEdit(id)?.startTime, moved);
      expect(held.isCompleted, isFalse);
      final pending = await PlanMutationOutbox.load(prefs);
      expect(pending.length, 2);
      expect(pending.last['payload'], containsPair('is_done', true));
      materialized = true;
      held.complete(ok(stored!));
      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while ((await PlanMutationOutbox.load(prefs)).isNotEmpty && DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(await PlanMutationOutbox.load(prefs), isEmpty);
      expect(stored!['is_done'], true);
      expect(db.getCachedPlanningTaskForEdit(row)?.startTime, moved);
    }, () => MockClient((req) async {
      if (req.url.path == '/api/health') return ok({'code': 200, 'message': 'ok'});
      if (req.url.path.endsWith('/plans/records')) {
        if (req.method == 'POST') {
          stored = {...Map<String,dynamic>.from(jsonDecode(req.body) as Map), 'id': row};
          sent.complete();
          return held.future;
        }
        final rows = materialized ? [stored!] : [];
        return ok({'items': rows, 'page': 1, 'perPage': 2, 'totalPages': 1, 'totalItems': rows.length});
      }
      if (req.url.path.endsWith('/plans/records/$row')) {
        if (req.method == 'PATCH') stored!.addAll(Map<String,dynamic>.from(jsonDecode(req.body) as Map));
        return ok(stored!);
      }
      return ok({'items': [], 'page': 1, 'perPage': 200, 'totalPages': 0, 'totalItems': 0});
    }));
  });

  test('offline plan acceptance preserves unresolved category and tag intent', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = DatabaseService.instance;
    const owner = 'testowner000001', biz = 'deferred-plan';
    final token = 'fixture.${base64Url.encode(utf8.encode(jsonEncode({
      'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
    })))}.unused';
    final relation = Completer<http.Response>(), requested = Completer<void>();
    var posts = 0;
    addTearDown(() async {
      if (!relation.isCompleted) relation.complete(http.Response('{}', 503));
      await SyncManager.instance.dispose();
      db.clearLocalStateOnSignOut();
      db.debugResetRecordBrainTestHarness();
    });
    await http.runWithClient(() async {
      await db.ensurePocketBaseReady(verifyReachability: false);
      db.pocketBase.authStore.save(token, RecordModel.fromJson({'id': owner}));
      db.debugActivateRecordBrainTestHarness(userId: owner, categories: [
        CategoryRule(id: 1, name: 'Pending category', normalizedId: 'draft-cat'),
      ]);
      final task = _task(title: 'Pending relations', start: DateTime(2026, 12, 24, 9))
          .copyWith(tags: const [Tag(tagId: 37, name: 'Pending tag')]);
      expect(await db.addPlanningTask(task, clientPlanId: biz,
        returnAfterStaging: true).timeout(const Duration(seconds: 2)), isTrue);
      final queued = (await PlanMutationOutbox.load(prefs)).single;
      final payload = queued['payload'] as Map;
      expect(payload['category_id'], isNotEmpty);
      expect(payload[PlanMutationOutbox.payloadTagsSnapshotKey], hasLength(1));
      expect(db.getCachedPlanningTaskForEdit('optimistic-$biz')?.tags.single.name, 'Pending tag');
      await requested.future.timeout(const Duration(seconds: 2));
      expect(posts, 0);
      expect(relation.isCompleted, isFalse);
      relation.complete(http.Response('{}', 503));
    }, () => MockClient((req) async {
      if (req.url.path == '/api/health') return http.Response('{"code":200}', 200);
      if (req.method == 'POST') posts++;
      if (req.url.path.contains('/categories/records') || req.url.path.contains('/tags/records')) {
        if (!requested.isCompleted) requested.complete();
        return relation.future;
      }
      return http.Response('{"items":[],"page":1,"perPage":2,"totalPages":0,"totalItems":0}', 200);
    }));
  });

  test('Notes restores only its owner pending delete after sign out', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = DatabaseService.instance;
    const a = 'testowner000001', b = 'testowner000002', row = 'testplan0000001', biz = 'shared-business';
    final token = 'fixture.${base64Url.encode(utf8.encode(jsonEncode({
      'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
    })))}.unused';
    addTearDown(() async {
      await SyncManager.instance.dispose();
      db.clearLocalStateOnSignOut();
      db.debugResetRecordBrainTestHarness();
    });
    void activate(String owner) {
      db.pocketBase.authStore.save(token, RecordModel.fromJson({'id': owner}));
      db.debugActivateRecordBrainTestHarness(userId: owner, categories: []);
      db.applyOptimisticPlanningTask(PlanningTask(id: 1, title: owner, categoryId: 1,
        isDone: false, dateKey: '', order: 0, planRowId: biz, pocketRecordId: row));
      db.clearOptimisticPlanningForPlanRow(row);
    }
    await http.runWithClient(() async {
      await db.ensurePocketBaseReady(verifyReachability: false);
      await PlanMutationOutbox.enqueue(prefs, PlanMutationOutbox.newPlanDeleteItem(
        businessId: biz, owner: a, pocketBaseId: row, originalQueryId: row,
      ));
      activate(a);
      await db.restorePendingPlanDeletionsAtBoot();
      expect(db.getBacklogPlansSnapshot(categoryId: null), isEmpty);
      db.clearLocalStateOnSignOut();
      activate(b);
      await db.restorePendingPlanDeletionsAtBoot();
      expect(db.getBacklogPlansSnapshot(categoryId: null).single.title, b);
      expect((await PlanMutationOutbox.load(prefs)).single['businessId'], biz);
    }, () => MockClient((req) async => http.Response('{}', 404)));
  });

  test('Notes timestamp refresh is isolated across in-flight account switch', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final db = DatabaseService.instance;
    const a = 'testowner000001', b = 'testowner000002', row = 'testplan0000001';
    String token(String name) => 'fixture.${base64Url.encode(utf8.encode(jsonEncode({
      'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
      'sub': name,
    })))}.unused';
    final first = Completer<http.Response>();
    final sent = Completer<void>();
    final stampA = DateTime.utc(2025, 1, 1);
    final stampB = DateTime.utc(2026, 1, 1);
    var bRequests = 0;
    http.Response stamps(String owner, DateTime stamp) => http.Response(jsonEncode({
      'items': [{'id': row, 'user_id': owner, 'created': stamp.toIso8601String(),
        'updated': stamp.toIso8601String()}],
      'page': 1, 'perPage': 200, 'totalPages': 1, 'totalItems': 1,
    }), 200);
    void activate(String owner) {
      db.pocketBase.authStore.save(token(owner), RecordModel.fromJson({'id': owner}));
      db.debugActivateRecordBrainTestHarness(userId: owner, categories: []);
      db.applyOptimisticPlanningTask(PlanningTask(id: 1, title: owner, categoryId: 1,
        isDone: false, dateKey: '', order: 0, planRowId: 'business-note', pocketRecordId: row));
      db.clearOptimisticPlanningForPlanRow(row);
    }
    addTearDown(() async {
      if (!first.isCompleted) first.complete(stamps(a, stampA));
      await SyncManager.instance.dispose();
      db.clearLocalStateOnSignOut();
      db.debugResetRecordBrainTestHarness();
    });
    await http.runWithClient(() async {
      await db.ensurePocketBaseReady(verifyReachability: false);
      activate(a);
      final aFlight = db.ensureNoteTimestampsHydrated();
      await sent.future.timeout(const Duration(seconds: 2));
      db.clearLocalStateOnSignOut();
      activate(b);
      await db.ensureNoteTimestampsHydrated().timeout(const Duration(seconds: 2));
      expect(db.getCachedPlanningTaskForEdit(row)?.createdAt, stampB);
      first.complete(stamps(a, stampA));
      await aFlight;
      expect(db.getCachedPlanningTaskForEdit(row)?.createdAt, stampB);
      await db.ensureNoteTimestampsHydrated();
      expect(bRequests, 1);
    }, () => MockClient((req) async {
      if (req.url.path.endsWith('/plans/records') &&
          req.url.queryParameters['fields'] == 'id,user_id,created,updated') {
        if (req.headers['authorization'] == token(a)) {
          sent.complete();
          return first.future;
        }
        expect(req.headers['authorization'], token(b));
        bRequests++;
        return stamps(b, stampB);
      }
      if (req.url.path == '/api/health') {
        return http.Response('{"code":200,"message":"ok"}', 200);
      }
      return http.Response('{}', 404);
    }));
  });

  test('plan updates serialize across a held PATCH and a durable bulk schedule', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = DatabaseService.instance;
    const owner = 'testowner000001', a = 'testplan0000001', b = 'testplan0000002';
    const bizA = 'business-a', bizB = 'business-b', cat = 'testcategory001';
    final token = 'fixture.${base64Url.encode(utf8.encode(jsonEncode({
      'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
    })))}.unused';
    final rows = <String, Map<String, dynamic>>{
      a: {'id': a, 'plan_id': bizA, 'user_id': owner, 'title': 'A',
        'category_id': cat, 'is_done': false, 'order': 0},
      b: {'id': b, 'plan_id': bizB, 'user_id': owner, 'title': 'B',
        'category_id': cat, 'is_done': false, 'order': 1},
    };
    final sent = Completer<void>();
    final first = Completer<void>();
    final calls = <Map<String, dynamic>>[];
    http.Response ok(Object value) => http.Response(jsonEncode(value), 200);
    addTearDown(() async {
      if (!first.isCompleted) first.complete();
      await SyncManager.instance.dispose();
      db.clearLocalStateOnSignOut();
      db.debugResetRecordBrainTestHarness();
    });
    await http.runWithClient(() async {
      await db.ensurePocketBaseReady(verifyReachability: false);
      db.pocketBase.authStore.save(token, RecordModel.fromJson({'id': owner}));
      db.debugActivateRecordBrainTestHarness(userId: owner, categories: [
        CategoryRule(id: 1, name: 'Notes', backendRowId: cat, normalizedId: 'notes'),
      ]);
      for (final row in rows.values) {
        final task = PlanningTask(id: 1, title: row['title'] as String,
          categoryId: 1, isDone: false, dateKey: '', order: row['order'] as int,
          planRowId: row['plan_id'] as String, pocketRecordId: row['id'] as String);
        db.applyOptimisticPlanningTask(task);
        db.clearOptimisticPlanningForPlanRow(task.planRowIdForBackend);
      }
      expect(await db.updatePlanningTask(a, title: 'First edit'), isTrue);
      await sent.future.timeout(const Duration(seconds: 2));
      expect(await db.updatePlanningTask(a, title: 'Latest edit'), isTrue);
      final start = DateTime(2026, 12, 23, 9);
      final beforeA = db.getCachedPlanningTaskForEdit(a)!;
      final beforeB = db.getCachedPlanningTaskForEdit(b)!;
      expect(await db.persistMaterializedTimeViewCascade([
        beforeA.copyWith(startTime: start, endDateTime: start.add(const Duration(minutes: 30))),
        beforeB.copyWith(startTime: start.add(const Duration(hours: 1)),
          endDateTime: start.add(const Duration(minutes: 90))),
      ]), isTrue);
      expect(db.getCachedPlanningTaskForEdit(a)?.startTime, start);
      expect(db.getCachedPlanningTaskForEdit(b)?.startTime, start.add(const Duration(hours: 1)));
      final pending = await PlanMutationOutbox.load(prefs);
      expect(pending.length, 2);
      expect(pending.firstWhere((e) => e['businessId'] == bizA)['payload'],
        containsPair('title', 'Latest edit'));
      expect(calls.length, 1);
      expect(db.getCachedPlanningTaskForEdit(a)?.title, 'Latest edit');
      first.complete();
      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while ((await PlanMutationOutbox.load(prefs)).isNotEmpty && DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(await PlanMutationOutbox.load(prefs), isEmpty);
      expect(calls.length, 3);
      expect(rows[a]!['title'], 'Latest edit');
      expect(rows[a]!['start_time'], isNotNull);
      expect(rows[b]!['start_time'], isNotNull);
      expect(db.getCachedPlanningTaskForEdit(a)?.title, 'Latest edit');
    }, () => MockClient((req) async {
      if (req.url.path == '/api/health') return ok({'code': 200, 'message': 'ok'});
      if (req.url.path.endsWith('/plans/records')) {
        final filter = req.url.queryParameters['filter'] ?? '';
        final selected = rows.values.where((r) => filter.contains(r['plan_id'] as String)).toList();
        return ok({'items': selected, 'page': 1, 'perPage': 2, 'totalPages': 1, 'totalItems': selected.length});
      }
      if (req.method == 'PATCH' && rows.containsKey(req.url.pathSegments.last)) {
        expect(req.headers['authorization'], token);
        final id = req.url.pathSegments.last;
        final fields = Map<String, dynamic>.from(jsonDecode(req.body) as Map);
        calls.add(fields);
        if (calls.length == 1) {
          sent.complete();
          await first.future;
        }
        rows[id]!.addAll(fields);
        return ok(rows[id]!);
      }
      return ok({'items': [], 'page': 1, 'perPage': 200, 'totalPages': 0, 'totalItems': 0});
    }));
  });

  test('time view journal rejection restores the complete previous schedule', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = DatabaseService.instance;
    const owner = 'testowner000001', a = 'testplan0000001', b = 'testplan0000002';
    final token = 'fixture.${base64Url.encode(utf8.encode(jsonEncode({
      'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
    })))}.unused';
    var writes = 0;
    addTearDown(() async {
      await SyncManager.instance.dispose();
      db.clearLocalStateOnSignOut();
      db.debugResetRecordBrainTestHarness();
    });
    await http.runWithClient(() async {
      await db.ensurePocketBaseReady(verifyReachability: false);
      db.pocketBase.authStore.save(token, RecordModel.fromJson({'id': owner}));
      db.debugActivateRecordBrainTestHarness(userId: owner, categories: []);
      final before = [
        for (final (row, hour) in [(a, 9), (b, 10)])
          PlanningTask(id: hour, title: row, categoryId: 1, dateKey: '2026-12-24',
            startTime: DateTime(2026, 12, 24, hour), endDateTime: DateTime(2026, 12, 24, hour, 30),
            planRowId: 'business-$row', pocketRecordId: row),
      ];
      for (final task in before) {
        db.applyOptimisticPlanningTask(task);
        db.clearOptimisticPlanningForPlanRow(task.planRowIdForBackend);
      }
      await prefs.setString('plan_mutation_outbox_v1', '{invalid');
      final after = [
        for (final task in before) task.copyWith(
          startTime: task.startTime!.add(const Duration(hours: 2)),
          endDateTime: task.endDateTime!.add(const Duration(hours: 2))),
      ];
      final accepted = db.persistMaterializedTimeViewCascade(after);
      for (final task in after) {
        expect(db.getCachedPlanningTaskForEdit(task.planRowIdForBackend)?.startTime, task.startTime);
      }
      expect(await accepted, isFalse);
      for (final task in before) {
        expect(db.getCachedPlanningTaskForEdit(task.planRowIdForBackend)?.startTime, task.startTime);
      }
      expect(writes, 0);
      expect(prefs.getString('plan_mutation_outbox_v1'), '{invalid');
    }, () => MockClient((req) async {
      if (req.method != 'GET') writes++;
      return http.Response('{}', 404);
    }));
  });

  test('atomic plan batch refuses a pending delete without partially changing other rows', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    const owner = 'testowner000001', other = 'testowner000002';
    await PlanMutationOutbox.enqueue(prefs, PlanMutationOutbox.newPlanDeleteItem(
      businessId: 'b', owner: owner, originalQueryId: 'b',
    ));
    await PlanMutationOutbox.enqueue(prefs, PlanMutationOutbox.newPlanUpdateItem(
      businessId: 'a', owner: other, originalQueryId: 'a', patchFields: {'order': 7},
    ));
    final before = await PlanMutationOutbox.load(prefs);
    final items = [
      for (final biz in ['a', 'b']) PlanMutationOutbox.newPlanUpdateItem(
        businessId: biz, owner: owner, originalQueryId: biz, patchFields: {'order': 2},
      ),
    ];
    await expectLater(PlanMutationOutbox.enqueueUpdatesAtomically(
      prefs, items, owner: owner, canMutateDraft: (id) => id == owner,
    ), throwsStateError);
    expect(await PlanMutationOutbox.load(prefs), before);
  });

  test('new plan moves after an overlapping task and preserves duration', () {
    final day = DateTime(2026, 7, 30);
    final result = DatabaseService.instance.resolvePlanningCreateCollision(
      task: _task(title: 'New', start: DateTime(2026, 7, 30, 10), order: 1),
      wallDay: day,
      existingDayPlans: [
        _task(
          title: 'Previous',
          start: DateTime(2026, 7, 30, 9),
          end: DateTime(2026, 7, 30, 10, 15),
        ),
      ],
    );

    expect(result.adjusted, isTrue);
    expect(result.task.startTime, DateTime(2026, 7, 30, 10, 15));
    expect(result.task.endDateTime, DateTime(2026, 7, 30, 10, 45));
  });

  test('touching interval boundaries are not treated as overlap', () {
    final day = DateTime(2026, 7, 30);
    final result = DatabaseService.instance.resolvePlanningCreateCollision(
      task: _task(
        title: 'New',
        start: DateTime(2026, 7, 30, 10, 15),
        end: DateTime(2026, 7, 30, 10, 45),
        order: 1,
      ),
      wallDay: day,
      existingDayPlans: [
        _task(
          title: 'Previous',
          start: DateTime(2026, 7, 30, 9),
          end: DateTime(2026, 7, 30, 10, 15),
        ),
      ],
    );

    expect(result.adjusted, isFalse);
    expect(result.task.startTime, DateTime(2026, 7, 30, 10, 15));
    expect(result.task.endDateTime, DateTime(2026, 7, 30, 10, 45));
  });

  test('planning edit title input does not own schedule parsing', () {
    final source = File(
      'lib/features/shared/planning_task_edit_sheet.dart',
    ).readAsStringSync();

    expect(source, isNot(contains('parseTitleForScheduledTime')));
    expect(source, isNot(contains('parseTitleForTimeRange')));
    expect(source, contains('Timer(const Duration(milliseconds: 450)'));
  });
}
