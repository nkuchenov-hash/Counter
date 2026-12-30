@TestOn('browser')
library;

import 'dart:convert';

import 'package:counter/core/category_icon_system.dart';
import 'package:counter/data/database_service.dart';
import 'package:counter/data/local_sync/category_local_journal.dart';
import 'package:counter/data/local_sync/category_mutation_outbox.dart';
import 'package:counter/data/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:pocketbase/pocketbase.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:web/web.dart' as web;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'Chrome full localStorage: durable icon and favorites, cold owner restoration',
    () async {
      const owner = 'quotaowner00001';
      const rowId = 'quotacategory01';
      const oldFavorite = '["dog","house"]';
      const oldSelection = '{"key":"fridge","filled":true}';
      final legacyKey = '${CategoryLocalJournal.selectionPrefix}pb:$rowId';
      final rawQueue = jsonEncode([
        {
          'categoryId': 17,
          'pocketBaseId': rowId,
          'fields': {'name': 'Toilet'},
          'revision': 1,
        },
      ]);
      SharedPreferences.setMockInitialValues({
        CategoryLocalJournal.quickKey: oldFavorite,
        legacyKey: oldSelection,
        'category_mutation_outbox_v1_$owner': rawQueue,
      });
      final prefs = await SharedPreferences.getInstance();
      final storage = web.window.localStorage;
      final created = <String>[];
      addTearDown(() {
        for (final k in created) {
          storage.removeItem(k);
        }
      });
      // Fill this isolated browser-origin's actual quota, not an in-memory
      // mock. No unrelated keys are removed, even on failure.
      var n = 0;
      for (final size in [262144, 4096, 128, 1]) {
        final chunk = List.filled(size, 'x').join();
        while (n < 40000) {
          final key = 'lifeos-category-quota-fixture-${n++}';
          try {
            storage.setItem(key, chunk);
            created.add(key);
          } catch (_) {
            break;
          }
        }
      }
      const probe = 'lifeos-category-quota-fixture-probe';
      created.add(probe);
      expect(() => storage.setItem(probe, oldSelection), throwsA(anything));
      final saved = await CategoryLocalJournal.readIconPreferences(prefs);
      expect(saved.quick, oldFavorite);
      expect(saved.selections['pb:$rowId'], oldSelection);
      expect(await CategoryMutationOutbox.load(prefs, owner), hasLength(1));
      expect(prefs.getString('category_mutation_outbox_v1_$owner'), rawQueue);
      final db = DatabaseService.instance;
      CategoryIconStore.instance.bindAccountSource(
        CategoryIconAccountSource(
          owner: () => db.categoryIconOwner,
          profile: () => db.currentProfileId,
          roots: () => db.categoryRules,
          changes: () => db.categoryStream,
          stage: db.stageCategoryIcon,
        ),
      );
      addTearDown(() => CategoryIconStore.instance.bindAccountSource(null));
      final pb = PocketBase('http://127.0.0.1:9');
      final previous = db.debugSwapPocketBaseForJournalTest(pb);
      final token =
          'fixture.${base64Url.encode(utf8.encode(jsonEncode({'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000})))}.unused';
      pb.authStore.save(
        token,
        RecordModel.fromJson({'id': owner, 'user_id': owner}),
      );
      final offline = db.offlineSync.isOffline;
      db.offlineSync.setConnectivityOffline(true);
      addTearDown(() {
        db.debugResetRecordBrainTestHarness();
        db.debugSwapPocketBaseForJournalTest(previous);
        db.offlineSync.setConnectivityOffline(offline);
      });
      CategoryRule rule() => CategoryRule(
        id: 17,
        name: 'Toilet',
        backendRowId: rowId,
        normalizedId: 'cat-toilet',
        iconCodePoint: 123,
      );
      db.debugActivateRecordBrainTestHarness(
        userId: owner,
        categories: [rule()],
      );
      final store = CategoryIconStore.instance;
      await store.ensureLoaded();
      final category = db.getCategoryRuleByBackendRowId(rowId)!;
      await store.setSelection(
        category,
        const CategoryIconSelection('fluent__toilet', filled: true),
      );
      await store.setQuickKeys(['dog', 'house', 'fluent__toilet']);
      expect(store.explicitFor(category)?.key, 'fluent__toilet');
      expect(store.quickKeys, ['dog', 'house', 'fluent__toilet']);
      expect(prefs.getString(legacyKey), oldSelection);
      expect(prefs.getString(CategoryLocalJournal.quickKey), oldFavorite);
      SharedPreferences.setMockInitialValues({});
      final reopened = await SharedPreferences.getInstance();
      final stillThere = await CategoryLocalJournal.readIconPreferences(
        reopened,
      );
      expect(jsonDecode(stillThere.quick!), ['dog', 'house', 'fluent__toilet']);
      final queue = await CategoryMutationOutbox.load(reopened, owner);
      expect(queue.single['fields']['icon_key'], 'fluent__toilet');
      expect(queue.single['fields']['icon_filled'], isTrue);
      expect(queue.single['fields']['name'], 'Toilet');
      expect(
        await CategoryMutationOutbox.load(reopened, 'different-quota-owner'),
        isEmpty,
      );
      // Cold category model, with the old cache and preferences gone, reads its
      // captured pending icon from the independently reopened IndexedDB.
      db.clearLocalStateOnSignOut();
      pb.authStore.save(
        token,
        RecordModel.fromJson({'id': owner, 'user_id': owner}),
      );
      db.debugResetRecordBrainTestHarness();
      db.debugActivateRecordBrainTestHarness(
        userId: owner,
        categories: [rule()],
      );
      await db.restoreCategoryRulesFromLocalCacheAtBoot();
      expect(
        db.getCategoryRuleByBackendRowId(rowId)!.iconKey,
        'fluent__toilet',
      );
      expect(db.getCategoryRuleByBackendRowId(rowId)!.iconFilled, isTrue);
      await store.setQuickKeys(['dog', 'house']);
      expect(
        jsonDecode(
          (await CategoryLocalJournal.readIconPreferences(reopened)).quick!,
        ),
        ['dog', 'house'],
      );
    },
  );
  test('Web category catalog rejects foreign rows and stale session writes', () async {
    const ownerA = 'cacheowner00001';
    const ownerB = 'cacheowner00002';
    final db = DatabaseService.instance;
    final pb = PocketBase('http://127.0.0.1:9');
    final prior = db.debugSwapPocketBaseForJournalTest(pb);
    final token = 'fixture.${base64Url.encode(utf8.encode(jsonEncode({
      'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
    })))}.unused';
    Map<String, dynamic> row(String owner, String id, String label) => {
      'id': id, 'category_id': 'fixture-$id', 'user_id': owner,
      'name': label, 'order': 0, 'is_archived': false,
    };
    void activate(String owner) {
      pb.authStore.save(token, RecordModel.fromJson({'id':owner,'user_id':owner}));
      db.debugActivateRecordBrainTestHarness(userId:owner,categories:[]);
      db.offlineSync.setConnectivityOffline(true);
    }
    final oldOffline = db.offlineSync.isOffline;
    addTearDown(() {
      db.clearLocalStateOnSignOut();
      db.debugResetRecordBrainTestHarness();
      db.debugSwapPocketBaseForJournalTest(prior);
      db.offlineSync.setConnectivityOffline(oldOffline);
    });
    final broken = jsonEncode([
      row(ownerA,'foreigncat00001','Foreign A'),
      {'id':'unownedcat00001','name':'Unowned'},
      row(ownerB,'ownedcat0000001','B only'),
    ]);
    await CategoryLocalJournal.writeWebCatalog(ownerB, broken);
    activate(ownerB);
    await db.restoreCategoryRulesFromLocalCacheAtBoot();
    expect(db.getChildrenOf(null).map((rule)=>rule.name), ['B only']);
    // Owner-scoped storage must still verify every row, and malformed
    // old snapshots are never deleted or rewritten during the safe read.
    expect(await CategoryLocalJournal.readWebCatalog(ownerB), broken);
    await CategoryLocalJournal.writeWebCatalog(ownerB, '[]', stillCurrent:()=>false);
    expect(await CategoryLocalJournal.readWebCatalog(ownerB), broken);
    await CategoryLocalJournal.writeWebCatalog(ownerA, jsonEncode([
      row(ownerA,'foreigncat00001','A only'),
    ]));
    final priorRead = db.restoreCategoryRulesFromLocalCacheAtBoot();
    db.clearLocalStateOnSignOut();
    activate(ownerA);
    await db.restoreCategoryRulesFromLocalCacheAtBoot();
    await priorRead;
    expect(db.getChildrenOf(null).map((rule)=>rule.name), ['A only']);
  });

}
