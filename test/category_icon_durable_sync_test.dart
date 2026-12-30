import 'dart:convert';

import 'package:counter/core/category_icon_system.dart';
import 'package:counter/data/database_service.dart';
import 'package:counter/data/models.dart';
import 'package:counter/data/local_sync/category_local_journal.dart';
import 'package:counter/data/local_sync/category_mutation_outbox.dart';
import 'package:counter/data/local_sync/sync_manager.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocketbase/pocketbase.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test(
    'real Brain captures and replays stable icons, preserving owner, revision and conflict',
    () async {
      const owner = 'iconowner000001';
      const rowId = 'iconcategory001';
      const profile = {
        'id': owner,
        'user_id': owner,
        'preferred_timezone': 'UTC',
      };
      final token =
          'fixture.${base64Url.encode(utf8.encode(jsonEncode({'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000})))}.unused';
      SharedPreferences.setMockInitialValues({});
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
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      addTearDown(() async {
        await SyncManager.instance.dispose();
        db.clearLocalStateOnSignOut();
        db.onSessionInvalid = null;
        debugDefaultTargetPlatformOverride = null;
      });
      final remote = <String, dynamic>{
        'key': '',
        'filled': false,
        'revision': 0,
        'operationId': '',
      };
      final sent = <Map<String, dynamic>>[];
      Map<String, dynamic> fixture() => {
        'id': rowId,
        'category_id': 'cat-toilet',
        'name': 'Toilet',
        'user_id': owner,
        'order': 0,
        'is_archived': false,
        'icon_code_point': 123,
        'icon_key': remote['key'],
        'icon_filled': remote['filled'],
        'icon_revision': remote['revision'],
        'icon_operation_id': remote['operationId'],
      };
      await http.runWithClient(
        () async {
          await db.ensurePocketBaseReady(verifyReachability: false);
          db.pocketBase.authStore.save(token, RecordModel.fromJson(profile));
          expect(await db.loadInitialData(owner), isTrue);
          await SyncManager.instance.dispose();
          await db.refreshCategoryRulesFromServer();
          final category = db.getCategoryRuleByBackendRowId(rowId)!;
          final prefs = await SharedPreferences.getInstance();
          db.offlineSync.setConnectivityOffline(true);
          await CategoryIconStore.instance.setSelection(
            category,
            const CategoryIconSelection('fluent__toilet', filled: true),
          );
          expect(
            CategoryIconStore.instance.explicitFor(category)?.key,
            'fluent__toilet',
          );
          expect(sent, isEmpty);
          final first = (await CategoryMutationOutbox.load(
            prefs,
            owner,
          )).single;
          final firstMeta =
              first['fields'][CategoryMutationOutbox.iconMutationField] as Map;
          expect(first['fields']['icon_filled'], isTrue);
          await CategoryIconStore.instance.setSelection(
            category,
            const CategoryIconSelection('dog', filled: false),
          );
          final second = (await CategoryMutationOutbox.load(
            prefs,
            owner,
          )).single;
          expect(
            second['fields'][CategoryMutationOutbox
                .iconMutationField]['ancestors'],
            contains(firstMeta['id']),
          );
          expect(
            await CategoryMutationOutbox.load(prefs, 'foreign-owner'),
            isEmpty,
          );
          db.offlineSync.setConnectivityOffline(false);
          await db.flushPendingCategoryMutations();
          expect(sent.single['key'], 'dog');
          expect(await CategoryMutationOutbox.load(prefs, owner), isEmpty);
          final confirmed = await CategoryLocalJournal.readConfirmed(
            prefs,
            owner,
          );
          expect(confirmed[rowId]['key'], 'dog');
          expect(confirmed[rowId]['revision'], 1);
          expect(
            await CategoryLocalJournal.readConfirmed(prefs, 'foreign-owner'),
            isEmpty,
          );
          await db.refreshCategoryRulesFromServer();
          expect(db.getCategoryRuleByBackendRowId(rowId)!.iconRevision, 1);
          db.offlineSync.setConnectivityOffline(true);
          await CategoryIconStore.instance.setSelection(
            category,
            const CategoryIconSelection('cat', filled: true),
          );
          // Another device commits while this one is offline.
          remote.addAll({
            'key': 'house',
            'filled': true,
            'revision': 2,
            'operationId': 'other-device',
          });
          db.offlineSync.setConnectivityOffline(false);
          await db.flushPendingCategoryMutations();
          expect(await CategoryMutationOutbox.load(prefs, owner), isEmpty);
          expect(
            CategoryIconStore.instance.explicitFor(category)?.key,
            'house',
          );
          final conflicts = await CategoryLocalJournal.readConflicts(
            prefs,
            owner,
          );
          expect(conflicts.values.single['local']['key'], 'cat');
          expect(conflicts.values.single['remote']['key'], 'house');
          expect(db.getCategoryRuleByBackendRowId(rowId)!.iconCodePoint, 123);
        },
        () => MockClient((req) async {
          http.Response ok(Object body) => http.Response(jsonEncode(body), 200);
          final path = req.url.path;
          if (path == '/api/health') return ok({'code': 200, 'message': 'ok'});
          if (path.endsWith('/profiles/auth-refresh'))
            return ok({'token': token, 'record': profile});
          if (path.endsWith('/profiles/records/$owner')) return ok(profile);
          if (path == '/api/lifeos/category-icon/$rowId') {
            expect(req.headers['authorization'], token);
            final body = Map<String, dynamic>.from(jsonDecode(req.body) as Map);
            sent.add(body);
            final apply = body['baseRevision'] == remote['revision'];
            if (apply)
              remote.addAll({
                'key': body['key'],
                'filled': body['filled'],
                'revision': (remote['revision'] as int) + 1,
                'operationId': body['operationId'],
              });
            return ok({...remote, 'applied': apply, 'conflict': !apply});
          }
          if (path.endsWith('/categories/records') && req.method == 'GET') {
            return ok({
              'items': [fixture()],
              'page': 1,
              'perPage': 100,
              'totalItems': 1,
              'totalPages': 1,
            });
          }
          if (path.contains('/categories/records/') && req.method == 'PATCH') {
            return ok({'id': rowId, ...jsonDecode(req.body) as Map});
          }
          if (path == '/api/realtime') return http.Response('{}', 404);
          if (path.startsWith('/api/collections/'))
            return ok({
              'items': [],
              'page': 1,
              'perPage': 100,
              'totalItems': 0,
              'totalPages': 0,
            });
          fail('Unexpected category fixture request: ${req.method} $path');
        }),
      );
    },
  );
}
