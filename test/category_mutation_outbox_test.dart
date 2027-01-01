import 'dart:async';
import 'dart:convert';

import 'package:counter/core/category_color_palette.dart';
import 'package:counter/data/database_service.dart';
import 'package:counter/data/local_sync/sync_manager.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_platform_interface.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocketbase/pocketbase.dart';
import 'package:counter/data/local_sync/category_mutation_outbox.dart';
import 'package:counter/data/local_sync/offline_sync_state.dart';
import 'package:counter/data/local_sync/record_mutation_outbox.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));
  _categoryCacheOwnerTests();

  test('late count from old session cannot publish another owner queue', () async {
    final store = _HeldCategoryPreferences();
    SharedPreferencesStorePlatform.instance = store;
    final prefs = await SharedPreferences.getInstance();
    var owner = 'account-a';
    var generation = 1;
    final sync = OfflineSyncController()
      ..categoryOwnerResolver = (() => owner)
      ..sessionGenerationResolver = (() => generation);
    addTearDown(sync.dispose);
    await CategoryMutationOutbox.enqueue(prefs, owner, categoryId: 1,
        pocketBaseId: 'row-1', fields: {'name': 'A'});
    await CategoryMutationOutbox.enqueue(prefs, owner, categoryId: 2,
        pocketBaseId: 'row-2', fields: {'name': 'A'});
    await CategoryMutationOutbox.enqueue(prefs, 'account-b', categoryId: 3,
        pocketBaseId: 'row-3', fields: {'name': 'B'});
    await sync.refreshPendingCount();
    expect(sync.categoriesOutboxCount, 2);
    store.hold = true;
    final stage = CategoryMutationOutbox.enqueue(prefs, owner, categoryId: 4,
        pocketBaseId: 'row-4', fields: {'name': 'A'});
    await store.started.future;
    final old = sync.refreshPendingCount();
    await Future<void>.delayed(Duration.zero);
    owner = 'account-b';
    generation++;
    final visibleAfterSwitch = <int>[];
    sync.addListener(() => visibleAfterSwitch.add(sync.categoriesOutboxCount));
    sync.resetSession();
    final fresh = sync.refreshPendingCount();
    store.release.complete();
    await Future.wait([stage, old, fresh]);
    expect(sync.categoriesOutboxCount, 1);
    expect(visibleAfterSwitch, everyElement(anyOf(0, 1)));
    expect(await CategoryMutationOutbox.load(prefs, 'account-a'), hasLength(3));
  });

  test('late connectivity probe is ignored after session epoch resets', () async {
    final manager = SyncManager.instance;
    final db = DatabaseService.instance;
    await manager.dispose();
    final started = Completer<void>();
    final held = Completer<List<String>>();
    const channel = MethodChannel('dev.fluttercommunity.plus/connectivity');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method != 'check') return null;
      if (!started.isCompleted) started.complete();
      return held.future;
    });
    addTearDown(() async {
      if (!held.isCompleted) held.complete(['none']);
      await manager.dispose();
      db.offlineSync.resetSession();
      messenger.setMockMethodCallHandler(channel, null);
    });
    manager.attachIfNeeded();
    await started.future.timeout(const Duration(seconds: 2));
    manager.resetSession();
    db.offlineSync.setAuthPaused(true);
    db.offlineSync.setConnectivityOffline(false);
    held.complete(['none']);
    await Future<void>.delayed(const Duration(milliseconds: 25));
    expect(db.offlineSync.isOffline, isFalse);
  });

  test('unreadable journals stay visible without hiding healthy queue counts', () async {
    final prefs = await SharedPreferences.getInstance();
    final sync = OfflineSyncController()..categoryOwnerResolver = () => 'account-a';
    addTearDown(sync.dispose);
    await CategoryMutationOutbox.enqueue(prefs, 'account-a', categoryId: 7,
        pocketBaseId: 'row-7', fields: {'name': 'pending'});
    await prefs.setString('record_mutation_outbox_v1', '{broken');
    await sync.refreshPendingCount();
    expect(sync.categoriesOutboxCount, 1);
    expect(sync.pendingCount, 1);
    expect(sync.hasBlockingSyncError, isTrue);
    expect(sync.isFullySynced, isFalse);
    expect(prefs.getString('record_mutation_outbox_v1'), '{broken');
    await prefs.remove('record_mutation_outbox_v1');
    await RecordMutationOutbox.enqueue(prefs,
        RecordMutationOutbox.newRecordUpdateItem(businessId: 'record-a',
            originalQueryId: 'record-a', patchFields: {'title': 'pending'}));
    const categoryKey = 'category_mutation_outbox_v1_account-a';
    for (final damaged in ['', '[{}]']) {
      await prefs.setString(categoryKey, damaged);
      await sync.refreshPendingCount();
      expect(sync.recordsOutboxCount, 1);
      expect(sync.hasBlockingSyncError, isTrue);
      await expectLater(CategoryMutationOutbox.enqueue(prefs, 'account-a',
          categoryId: 8, pocketBaseId: 'row-8', fields: {'name': 'new'}),
          throwsFormatException);
      expect(prefs.getString(categoryKey), damaged);
    }
    // Synthetic repair proves the error clears only when the journal is readable.
    await prefs.remove(categoryKey);
    await prefs.remove('record_mutation_outbox_v1');
    await sync.refreshPendingCount();
    expect(sync.pendingCount, 0);
    expect(sync.isFullySynced, isTrue);
  });

  test('rejected category PATCH remains durable while another category syncs', () async {
    const owner = 'testowner000001';
    const profile = {'id': owner, 'user_id': owner, 'preferred_timezone': 'UTC'};
    final token = 'fixture.${base64Url.encode(utf8.encode(jsonEncode({
      'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
    })))}.unused';
    String? rejectId = 'testcategory001';
    bool staleReceipt = false;
    final sent = <String>[];
    Completer<void>? heldPatch;
    Completer<void>? patchStarted;
    final fixtures = <Map<String, dynamic>>[
      for (var i = 1; i <= 4; i++) {
        'id': 'testcategory00$i', 'category_id': 'fixture-category-$i',
        'name': 'Category $i', 'user_id': owner,
        'order': i <= 2 ? i - 1 : i - 3,
        'is_archived': false,
        if (i > 2) 'parent_id': 'testcategory001',
      },
    ];
    final db = DatabaseService.instance;
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    addTearDown(() async {
      await SyncManager.instance.dispose();
      db.clearLocalStateOnSignOut();
      db.onSessionInvalid = null;
      debugDefaultTargetPlatformOverride = null;
    });
    await http.runWithClient(() async {
      await db.ensurePocketBaseReady(verifyReachability: false);
      db.pocketBase.authStore.save(token, RecordModel.fromJson(profile));
      expect(await db.loadInitialData(owner), isTrue);
      await SyncManager.instance.dispose();
      final prefs = await SharedPreferences.getInstance();
      await CategoryMutationOutbox.enqueue(prefs, owner, categoryId: 1,
          pocketBaseId: 'testcategory001', fields: {'name': 'Rejected'});
      await CategoryMutationOutbox.enqueue(prefs, owner, categoryId: 2,
          pocketBaseId: 'testcategory002', fields: {'name': 'Accepted'});
      await db.offlineSync.refreshPendingCount();
      await db.flushPendingCategoryMutations();
      expect(sent, ['testcategory001', 'testcategory002']);
      final queue = await CategoryMutationOutbox.load(prefs, owner);
      expect(queue, hasLength(1));
      expect(queue.single['categoryId'], 1);
      expect(queue.single['fields'], {'name': 'Rejected'});
      expect(db.offlineSync.hasBlockingSyncError, isTrue);
      rejectId = null;
      await db.flushPendingCategoryMutations();
      expect(await CategoryMutationOutbox.load(prefs, owner), isEmpty);
      expect(db.offlineSync.isFullySynced, isTrue);

      // A 200 response with the right row but a stale field is not an ACK.
      staleReceipt = true;
      await CategoryMutationOutbox.enqueue(prefs, owner, categoryId: 2,
          pocketBaseId: 'testcategory002', fields: {'name': 'Newest'});
      await db.flushPendingCategoryMutations();
      expect((await CategoryMutationOutbox.load(prefs, owner)).single['fields'],
          {'name': 'Newest'});
      staleReceipt = false;
      await db.flushPendingCategoryMutations();
      expect(await CategoryMutationOutbox.load(prefs, owner), isEmpty);

      // A real Brain reorder must paint before awaiting local or network work.
      await db.refreshCategoryRulesFromServer();
      final parent = db.getCategoryRuleByBackendRowId('testcategory001')!;
      final roots = db.getChildrenOf(null);
      final children = db.getChildrenOf(parent.id);
      expect(roots, hasLength(2));
      expect(children, hasLength(2));
      heldPatch = Completer<void>();
      patchStarted = Completer<void>();
      try {
        final reversed = roots.reversed.toList();
        final capture = db.persistCategorySiblingOrder(null, reversed,
            baselineBeforeReorder: roots);
        expect(db.getChildrenOf(null).map((r) => r.id),
            reversed.map((r) => r.id));
        await capture;
        await patchStarted!.future.timeout(const Duration(seconds: 5));
        expect(await CategoryMutationOutbox.load(prefs, owner), hasLength(2));

        await db.persistCategorySiblingOrder(parent.id, children.reversed.toList(),
            baselineBeforeReorder: children);
        await db.persistCategorySiblingOrder(null, roots,
            baselineBeforeReorder: reversed);
        await db.flushCategoryOrderSyncNow();
        final pending = await CategoryMutationOutbox.load(prefs, owner);
        expect(pending, hasLength(4));
        final orders = {for (final row in pending)
          row['categoryId']: row['fields']['order']};
        expect(orders[roots.first.id], 0);
        expect(orders[roots.last.id], 1);
        expect(orders[children.first.id], 1);
        expect(orders[children.last.id], 0);
        // A stale catalog GET while the first PATCH is held must not undo the
        // pending sibling orders.
        await db.refreshCategoryRulesFromServer();
        expect(db.getChildrenOf(parent.id).map((r) => r.id),
            children.reversed.map((r) => r.id));
      } finally {
        heldPatch!.complete();
      }
      // The first acknowledgement cannot erase the reversal. A requested
      // drain pass sends newer revisions without waiting for a reconnect.
      for (var i = 0; i < 100 && db.isSyncFlushInFlight; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
      expect(await CategoryMutationOutbox.load(prefs, owner), isEmpty);
      expect(db.getChildrenOf(null).map((r) => r.id), roots.map((r) => r.id));
      // A restart from the local raw catalog after acknowledgements must
      // keep the new child ordering even with no fresh network response.
      await db.restoreCategoryRulesFromLocalCacheAtBoot();
      expect(db.getChildrenOf(parent.id).map((r) => r.id),
          children.reversed.map((r) => r.id));
    }, () => MockClient((request) async {
      http.Response ok(Object body) => http.Response(jsonEncode(body), 200);
      final path = request.url.path;
      if (path == '/api/health') return ok({'code': 200, 'message': 'ok'});
      if (path.endsWith('/profiles/auth-refresh')) return ok({'token': token, 'record': profile});
      if (path.endsWith('/profiles/records/$owner')) return ok(profile);
      if (request.method == 'PATCH' && path.contains('/categories/records/')) {
        expect(request.headers['authorization'], token);
        final id = path.split('/').last;
        sent.add(id);
        if (id == rejectId) return http.Response('{}', 400);
        if (heldPatch != null && !patchStarted!.isCompleted) {
          patchStarted!.complete();
          await heldPatch!.future;
        }
        final patch = Map<String, dynamic>.from(jsonDecode(request.body) as Map);
        final row = fixtures.singleWhere((r) => r['id'] == id);
        if (staleReceipt) return ok(row);
        row.addAll(patch);
        return ok(row);
      }
      if (path == '/api/realtime') return http.Response('{}', 404);
      if (path.endsWith('/categories/records') && request.method == 'GET') {
        return ok({'items': fixtures, 'page': 1, 'perPage': 100,
          'totalItems': fixtures.length, 'totalPages': 1});
      }
      if (path.startsWith('/api/collections/')) {
        return ok({'items': [], 'page': 1, 'perPage': 100, 'totalItems': 0, 'totalPages': 0});
      }
      fail('Unexpected category fixture request: ${request.method} $path');
    }));
  });

  test('verified business profile UUID keeps its existing journal readable',
      () async {
    final prefs = await SharedPreferences.getInstance();
    await CategoryMutationOutbox.enqueue(
      prefs, 'profile-business-a', categoryId: 7, pocketBaseId: 'row-7',
      fields: {'name': 'offline edit'},
    );
    final key = CategoryMutationOutbox.resolveOwnerKey(
      profileId: 'profile-business-a',
      authRecordId: 'pb-system-a',
      authBusinessId: 'profile-business-a',
    );
    expect(key, 'profile-business-a');
    final queued = await CategoryMutationOutbox.load(prefs, key!);
    expect(queued.single['fields'], {'name': 'offline edit'});
    final rejected = CategoryMutationOutbox.resolveOwnerKey(
      profileId: 'profile-business-a',
      authRecordId: 'pb-system-b',
      authBusinessId: 'profile-business-b',
    );
    expect(rejected, isNull);
    expect(await CategoryMutationOutbox.load(prefs, 'profile-business-a'),
        hasLength(1));
  });

  test('canonical auth ID and missing profile use the same verified key', () {
    for (final profile in [null, '', 'pb-system-a']) {
      expect(CategoryMutationOutbox.resolveOwnerKey(
        profileId: profile, authRecordId: 'pb-system-a',
        authBusinessId: 'profile-business-a',
      ), 'pb-system-a');
    }
    expect(CategoryMutationOutbox.resolveOwnerKey(
      profileId: 'profile-business-a', authRecordId: null,
      authBusinessId: 'profile-business-a',
    ), isNull);
  });

  test('edits are durable across load and isolated by owner', () async {
    final prefs = await SharedPreferences.getInstance();
    await CategoryMutationOutbox.enqueue(
      prefs, 'account-a', categoryId: 12, pocketBaseId: 'pb-category12',
      fields: {'color_value': kNordicWork[500]!.toARGB32()},
    );
    final reloaded = await CategoryMutationOutbox.load(prefs, 'account-a');
    expect(reloaded, hasLength(1));
    expect((reloaded.first['fields'] as Map)['color_value'],
        kNordicWork[500]!.toARGB32());
    expect(await CategoryMutationOutbox.load(prefs, 'account-b'), isEmpty);
  });

  test('newer offline color wins over older server acknowledgement', () async {
    final prefs = await SharedPreferences.getInstance();
    await CategoryMutationOutbox.enqueue(
      prefs, 'account-a', categoryId: 12, pocketBaseId: 'pb-category12',
      fields: {'color_value': kNordicWork[600]!.toARGB32()},
    );
    final oldRevision = (await CategoryMutationOutbox.load(
        prefs, 'account-a')).single['revision'] as int;
    await CategoryMutationOutbox.enqueue(
      prefs, 'account-a', categoryId: 12, pocketBaseId: 'pb-category12',
      fields: {'color_value': kNordicPeople[400]!.toARGB32()},
    );
    expect(await CategoryMutationOutbox.acknowledge(
      prefs, 'account-a', categoryId: 12, revision: oldRevision,
    ), isFalse);
    final pending = await CategoryMutationOutbox.load(prefs, 'account-a');
    expect(pending, hasLength(1));
    expect((pending.single['fields'] as Map)['color_value'],
        kNordicPeople[400]!.toARGB32());
    expect(await CategoryMutationOutbox.acknowledge(
      prefs, 'account-a', categoryId: 12,
      revision: pending.single['revision'] as int,
    ), isTrue);
    expect(await CategoryMutationOutbox.load(prefs, 'account-a'), isEmpty);
  });

  test('multiple edits coalesce without losing unrelated fields or categories',
      () async {
    final prefs = await SharedPreferences.getInstance();
    await CategoryMutationOutbox.enqueue(
      prefs, 'account-a', categoryId: 12, pocketBaseId: 'pb-category12',
      fields: {'name': 'Price Reporter'},
    );
    await CategoryMutationOutbox.enqueue(
      prefs, 'account-a', categoryId: 12, pocketBaseId: 'pb-category12',
      fields: {'color_value': kNordicWork[400]!.toARGB32()},
    );
    await CategoryMutationOutbox.enqueue(
      prefs, 'account-a', categoryId: 13, pocketBaseId: 'pb-category13',
      fields: {'icon_code_point': 42},
    );
    final pending = await CategoryMutationOutbox.load(prefs, 'account-a');
    expect(pending, hasLength(2));
    final fields = pending.first['fields'] as Map;
    expect(fields['name'], 'Price Reporter');
    expect(fields['color_value'], kNordicWork[400]!.toARGB32());
    expect((pending.last['fields'] as Map)['icon_code_point'], 42);
  });

  test('one reorder batch retains other groups and newer undo revisions', () async {
    final prefs = await SharedPreferences.getInstance();
    const owner = 'account-a';
    ({int categoryId, String pocketBaseId, Map<String, dynamic> fields})
        order(int id, int value) =>
          (categoryId: id, pocketBaseId: 'row-$id',
           fields: {'order': value});
    await CategoryMutationOutbox.enqueue(prefs, owner, categoryId: 1,
        pocketBaseId: 'row-1', fields: {'name': 'Edited'});
    await CategoryMutationOutbox.enqueueBatch(prefs, owner,
        [order(1, 1), order(2, 0)]);
    final first = await CategoryMutationOutbox.load(prefs, owner);
    expect(first, hasLength(2));
    expect(first.first['fields'], {'name': 'Edited', 'order': 1});
    final oldRevision = first.first['revision'] as int;
    await CategoryMutationOutbox.enqueueBatch(prefs, owner,
        [order(3, 1), order(4, 0)]);
    await CategoryMutationOutbox.enqueueBatch(prefs, owner,
        [order(1, 0), order(2, 1)]);
    expect(await CategoryMutationOutbox.acknowledge(prefs, owner,
        categoryId: 1, revision: oldRevision), isFalse);
    final queued = await CategoryMutationOutbox.load(prefs, owner);
    expect(queued.map((row) => row['categoryId']), [1, 2, 3, 4]);
    expect(queued.map((row) => row['fields']['order']), [0, 1, 1, 0]);
    expect(queued.first['fields']['name'], 'Edited');
    expect(await CategoryMutationOutbox.load(prefs, 'account-b'), isEmpty);

    const key = 'category_mutation_outbox_v1_account-a';
    final raw = prefs.getString(key);
    await expectLater(CategoryMutationOutbox.enqueueBatch(prefs, owner,
        [order(1, 1), order(1, 2)]), throwsStateError);
    expect(prefs.getString(key), raw);
    await prefs.setString(key, '{damaged');
    await expectLater(CategoryMutationOutbox.enqueueBatch(prefs, owner,
        [order(1, 1), order(2, 0)]), throwsFormatException);
    expect(prefs.getString(key), '{damaged');
  });

  test('neutral grey family is achromatic at every selectable intensity', () {
    for (final level in kCategorySelectableTones) {
      final color = kCategoryNeutral[level]!;
      expect(color.r, color.g);
      expect(color.g, color.b);
    }
    expect(kCategorySelectableTones, [400, 500, 600]);
  });
}

void _categoryCacheOwnerTests() {
  group('category cache owner isolation', () {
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

    test('parent move captures both sibling groups, restores after reboot, and rolls back rejected local capture', () async {
      final prefs = await SharedPreferences.getInstance();
      final rows = [
        row(a, 'A root'),
        {...row(a, 'B root'), 'id': 'categoryrow0010', 'category_id': 'fixture-b', 'order': 1},
        {...row(a, 'Existing child'), 'id': 'categoryrow0011', 'category_id': 'fixture-c',
          'parent_id': 'categoryrow0010', 'order': 0},
      ];
      await prefs.setString('${base}_$a', jsonEncode(rows));
      await http.runWithClient(() async {
        await db.ensurePocketBaseReady(verifyReachability: false);
        await SyncManager.instance.dispose();
        activate(a);
        db.offlineSync.setAuthPaused(true);
        addTearDown(() => db.offlineSync.setAuthPaused(false));
        await db.restoreCategoryRulesFromLocalCacheAtBoot();
        final moving = db.getCategoryRuleByBackendRowId('categoryrow0001')!.id;
        final destination = db.getCategoryRuleByBackendRowId('categoryrow0010')!.id;
        final child = db.getCategoryRuleByBackendRowId('categoryrow0011')!.id;
        final capture = db.updateCategoryParent(moving, destination, insertionIndex: 0);
        expect(db.getChildrenOf(destination).map((r) => r.id), [moving, child]);
        expect(await capture, isTrue);
        final pending = await CategoryMutationOutbox.load(prefs, a);
        final fields = {for (final e in pending) e['categoryId']: e['fields']};
        expect(fields[moving], {'parent_id': 'categoryrow0010', 'order': 0});
        expect(fields[destination], {'order': 0});
        expect(fields[child], {'order': 1});
        expect(await db.updateCategoryParent(destination, child), isFalse);
        db.clearLocalStateOnSignOut();
        activate(a);
        db.offlineSync.setAuthPaused(true);
        await db.restoreCategoryRulesFromLocalCacheAtBoot();
        expect(db.getChildrenOf(destination).map((r) => r.id), [moving, child]);
        expect(await db.updateCategoryParent(moving, null, insertionIndex: 0), isTrue);
        expect(db.getChildrenOf(null).map((r) => r.id), [moving, destination]);
        final undo = await CategoryMutationOutbox.load(prefs, a);
        expect(undo.singleWhere((e) => e['categoryId'] == moving)['fields']['parent_id'], '');
        // A corrupt journal must neither be overwritten nor be reported as a
        // successful move. The accepted hierarchy is restored locally.
        final key = 'category_mutation_outbox_v1_$a';
        await prefs.setString(key, '{broken');
        expect(await db.updateCategoryParent(moving, destination), isFalse);
        expect(db.getChildrenOf(null).map((r) => r.id), [moving, destination]);
        expect(prefs.getString(key), '{broken');
      }, () => MockClient((_) async => okList([])));
    });

    test('category metadata and planning clock are accepted locally, restored, and rolled back on journal failure', () async {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString('${base}_$a', jsonEncode([row(a, 'A root')]));
      await http.runWithClient(() async {
        await db.ensurePocketBaseReady(verifyReachability: false);
        await SyncManager.instance.dispose();
        activate(a);
        db.offlineSync.setAuthPaused(true);
        addTearDown(() => db.offlineSync.setAuthPaused(false));
        await db.restoreCategoryRulesFromLocalCacheAtBoot();
        final id = db.getChildrenOf(null).single.id;
        final local = db.stageCategoryDelta(id, {'name': 'New name', 'color_value': 42});
        expect(db.getCategoryRuleById(id)!.name, 'New name');
        await local;
        final clock = db.updateCategoryDefaultPlanSchedule(id, '09:00', 'America/New_York');
        expect(db.getCategoryRuleById(id)!.defaultPlanTime, '09:00');
        expect((await clock).ok, isTrue);
        expect((await db.updateCategoryDefaultPlanTime(id, '10:00')).ok, isTrue);
        expect(db.getCategoryRuleById(id)!.defaultPlanTimezone, 'America/New_York');
        final pending = await CategoryMutationOutbox.load(prefs, a);
        expect(pending.single['fields'], {'name': 'New name', 'color_value': 42,
          'default_plan_time': '10:00', 'default_plan_timezone': 'America/New_York'});
        db.clearLocalStateOnSignOut();
        activate(a);
        db.offlineSync.setAuthPaused(true);
        await db.restoreCategoryRulesFromLocalCacheAtBoot();
        expect(db.getCategoryRuleById(id)!.name, 'New name');
        expect(db.getCategoryRuleById(id)!.defaultPlanTime, '10:00');
        expect(db.getCategoryRuleById(id)!.defaultPlanTimezone, 'America/New_York');
        final key = 'category_mutation_outbox_v1_$a';
        await prefs.setString(key, '{broken');
        await expectLater(db.stageCategoryDelta(id, {'name': 'Rejected', 'color_value': 84}), throwsFormatException);
        expect(db.getCategoryRuleById(id)!.name, 'New name');
        expect(db.getCategoryRuleById(id)!.colorValue, 42);
        expect((await db.updateCategoryDefaultPlanSchedule(id, '13:00', 'profile')).ok, isFalse);
        expect(db.getCategoryRuleById(id)!.defaultPlanTime, '10:00');
        expect(db.getCategoryRuleById(id)!.defaultPlanTimezone, 'America/New_York');
        expect(prefs.getString(key), '{broken');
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
  });
}

class _HeldCategoryPreferences extends InMemorySharedPreferencesStore {
  _HeldCategoryPreferences() : super.empty();
  bool hold = false;
  final started = Completer<void>();
  final release = Completer<void>();

  @override
  Future<bool> setValue(String valueType, String key, Object value) async {
    if (hold && key.endsWith('category_mutation_outbox_v1_account-a')) {
      hold = false;
      started.complete();
      await release.future;
    }
    return super.setValue(valueType, key, value);
  }
}
