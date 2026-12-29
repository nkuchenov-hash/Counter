import 'dart:async';
import 'dart:convert';

import 'package:counter/data/database_service.dart';
import 'package:counter/data/local_sync/plan_mutation_outbox.dart';
import 'package:counter/data/local_sync/sync_manager.dart';
import 'package:counter/data/models.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocketbase/pocketbase.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  test('each reorder is durably staged before a held remote PATCH', () async {
    TestWidgetsFlutterBinding.ensureInitialized();
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final db = DatabaseService.instance;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    const owner = 'testowner000001', a = 'testplan0000001', b = 'testplan0000002', cat = 'testcategory001';
    final token = 'fixture.${base64Url.encode(utf8.encode(jsonEncode({
      'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
    })))}.unused';
    final held = Completer<http.Response>();
    final sent = Completer<void>();
    final tasks = [
      for (final (id, order) in [(a, 0), (b, 1)])
        PlanningTask(id: order + 1, title: id, categoryId: 1, isDone: false,
          dateKey: '', order: order, planRowId: 'biz-$id', pocketRecordId: id),
    ];
    final rows = {
      for (final task in tasks) task.pocketRecordId!: <String, dynamic>{
        'id': task.pocketRecordId, 'plan_id': task.planRowId, 'user_id': owner,
        'title': task.title, 'category_id': cat, 'is_done': false, 'order': task.order,
      },
    };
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
        CategoryRule(id: 1, name: 'Work', backendRowId: cat, normalizedId: 'work'),
      ]);
      for (final task in tasks) {
        db.applyOptimisticPlanningTask(task);
        db.clearOptimisticPlanningForPlanRow(task.planRowIdForBackend);
      }
      final first = [tasks[0].copyWith(order: 1), tasks[1].copyWith(order: 0)];
      await db.persistPlanningTaskOrder(first, baselineBeforeReorder: tasks)
          .timeout(const Duration(seconds: 1));
      expect(db.getCachedPlanningTaskForEdit(a)?.order, 1);
      expect(db.getCachedPlanningTaskForEdit(b)?.order, 0);
      var pending = await PlanMutationOutbox.load(prefs);
      expect(pending.length, 2);
      expect(pending.firstWhere((e) => e['businessId'] == 'biz-$a')['payload'],
        containsPair('order', 1));
      await sent.future.timeout(const Duration(seconds: 2));
      await db.persistPlanningTaskOrder(tasks, baselineBeforeReorder: first)
          .timeout(const Duration(seconds: 1));
      expect(held.isCompleted, isFalse);
      pending = await PlanMutationOutbox.load(prefs);
      expect(pending.length, 2);
      expect(pending.firstWhere((e) => e['businessId'] == 'biz-$a')['payload'],
        containsPair('order', 0));
      expect(pending.firstWhere((e) => e['businessId'] == 'biz-$b')['payload'],
        containsPair('order', 1));
      await prefs.setString('plan_mutation_outbox_v1', '{invalid');
      await db.persistPlanningTaskOrder(first, baselineBeforeReorder: tasks);
      expect(db.getCachedPlanningTaskForEdit(a)?.order, 0);
      expect(db.getCachedPlanningTaskForEdit(b)?.order, 1);
      expect(prefs.getString('plan_mutation_outbox_v1'), '{invalid');
    }, () => MockClient((req) async {
      if (req.url.path == '/api/health') {
        return http.Response('{"code":200,"message":"ok"}', 200);
      }
      if (req.url.path.endsWith('/plans/records')) {
        final filter = req.url.queryParameters['filter'] ?? '';
        final items = rows.values.where((r) => filter.contains(r['plan_id'] as String)).toList();
        return http.Response(jsonEncode({'items': items, 'page': 1, 'perPage': 200,
          'totalPages': 1, 'totalItems': items.length}), 200);
      }
      if (req.method == 'GET' && rows.containsKey(req.url.pathSegments.last)) {
        return http.Response(jsonEncode(rows[req.url.pathSegments.last]), 200);
      }
      if (req.method == 'PATCH' && req.url.path.contains('/plans/records/')) {
        if (!sent.isCompleted) sent.complete();
        return held.future;
      }
      return http.Response('{"items":[],"page":1,"perPage":200,"totalItems":0,"totalPages":0}', 200);
    }));
  });
}
