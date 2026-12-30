import 'dart:async';
import 'dart:convert';

import 'package:counter/data/database_service.dart';
import 'package:counter/data/local_sync/sync_manager.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocketbase/pocketbase.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final db = DatabaseService.instance;
  const a = 'categoryowner01', b = 'categoryowner02';
  const base = 'cache_categories_raw_v1';
  Map<String, dynamic> row(String owner, String name) => {
    'id': owner == a ? 'categoryrow0001' : 'categoryrow0002',
    'category_id': 'fixture-$owner', 'user_id': owner,
    'name': name, 'order': 0, 'is_archived': false,
  };
  String token() => 'fixture.${base64Url.encode(utf8.encode(jsonEncode({
    'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
  })))}.unused';
  void activate(String owner) {
    db.pocketBase.authStore.save(token(), RecordModel.fromJson({'id': owner}));
    db.debugActivateRecordBrainTestHarness(userId: owner, categories: []);
  }
  http.Response okList(List<Map<String, dynamic>> rows) => http.Response(jsonEncode({
    'items': rows, 'page': 1, 'perPage': 100, 'totalPages': 1, 'totalItems': rows.length,
  }), 200);

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    db.debugResetRecordBrainTestHarness();
  });
  tearDown(() async {
    await SyncManager.instance.dispose();
    db.clearLocalStateOnSignOut();
    db.debugResetRecordBrainTestHarness();
    debugDefaultTargetPlatformOverride = null;
  });

  test('legacy and wrongly scoped caches cannot expose a foreign or unowned category', () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('${base}_$b', jsonEncode([row(a, 'A only')]));
    await prefs.setString('${base}_anon', jsonEncode([
      row(a, 'A only'), {'id': 'unknownrow00001', 'name': 'Unowned'},
    ]));
    await prefs.setString(base, jsonEncode([row(a, 'A only'), row(b, 'B category')]));
    await http.runWithClient(() async {
      await db.ensurePocketBaseReady(verifyReachability: false);
      activate(b);
      await db.restoreCategoryRulesFromLocalCacheAtBoot();
      expect(db.getChildrenOf(null).map((r) => r.name), ['B category']);
      expect(prefs.getString('${base}_$b'), contains('A only'),
          reason: 'unsafe legacy data is not deleted or rewritten');
    }, () => MockClient((_) async => okList([])));
  });

  test('late previous-account and older same-account reads cannot replace the catalog', () async {
    final prefs = await SharedPreferences.getInstance();
    final oldStarted = Completer<void>();
    final oldResponse = Completer<http.Response>();
    final olderStarted = Completer<void>();
    final olderResponse = Completer<http.Response>();
    var reads = 0;
    addTearDown(() {
      if (!oldResponse.isCompleted) oldResponse.complete(okList([]));
      if (!olderResponse.isCompleted) olderResponse.complete(okList([]));
    });
    await http.runWithClient(() async {
      await db.ensurePocketBaseReady(verifyReachability: false);
      activate(a);
      final old = db.refreshCategoryRulesFromServer();
      await oldStarted.future.timeout(const Duration(seconds: 5));
      db.clearLocalStateOnSignOut();
      activate(b);
      await prefs.setString('${base}_$b', jsonEncode([row(b, 'Current B')]));
      await db.restoreCategoryRulesFromLocalCacheAtBoot();
      oldResponse.complete(okList([row(a, 'Late A')]));
      await old;
      expect(db.getChildrenOf(null).map((r) => r.name), ['Current B']);
      expect(prefs.getString('${base}_$b'), isNot(contains('Late A')));

      final older = db.refreshCategoryRulesFromServer();
      await olderStarted.future.timeout(const Duration(seconds: 5));
      await db.refreshCategoryRulesFromServer();
      olderResponse.complete(okList([row(b, 'Older B')]));
      await older;
      expect(db.getChildrenOf(null).map((r) => r.name), ['Fresh B']);
      expect(prefs.getString('${base}_$b'), contains('Fresh B'));
      expect(prefs.getString('${base}_$b'), isNot(contains('Older B')));
    }, () => MockClient((req) async {
      if (req.url.path == '/api/health') {
        return http.Response('{"code":200,"message":"ok"}', 200);
      }
      if (req.url.path.endsWith('/categories/records') && req.method == 'GET') {
        reads++;
        if (reads == 1) { oldStarted.complete(); return oldResponse.future; }
        if (reads == 2) { olderStarted.complete(); return olderResponse.future; }
        return okList([row(b, 'Fresh B')]);
      }
      return okList([]);
    }));
  });
}
