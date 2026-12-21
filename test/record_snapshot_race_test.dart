import 'dart:async';
import 'dart:convert';

import 'package:counter/data/database_service.dart';
import 'package:counter/data/local_sync/record_mutation_outbox.dart';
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
    'late record lists cannot undo confirmed stop or deletion without SSE',
    () async {
      const owner = 'testuserbrain01';
      const id = 'recpbrow0000001';
      const business = '11111111-2222-4333-8444-555555555555';
      final db = DatabaseService.instance;
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      debugDefaultTargetPlatformOverride = TargetPlatform.android;
      final row = <String, dynamic>{
        'id': id,
        'record_id': business,
        'user_id': owner,
        'title': 'Running',
        'status': 'running',
        'start_time': DateTime.now()
            .toUtc()
            .subtract(const Duration(hours: 1))
            .toIso8601String(),
        'updated': '2026-12-20 10:00:00.000Z',
      };
      final oldReadStarted = Completer<void>();
      final oldReadResponse = Completer<http.Response>();
      final patched = Completer<Map<String, dynamic>>();
      final afterStopReadStarted = Completer<void>();
      final afterStopReadResponse = Completer<http.Response>();
      final preDeleteReadStarted = Completer<void>();
      final preDeleteReadResponse = Completer<http.Response>();
      final postDeleteReadStarted = Completer<void>();
      final postDeleteReadResponse = Completer<http.Response>();
      var lists = 0;
      http.Response ok(Object value) => http.Response(jsonEncode(value), 200);
      http.Response listOf(Map<String, dynamic> record) => ok({
        'items': [record],
        'totalItems': 1,
        'totalPages': 1,
        'page': 1,
        'perPage': 100,
      });
      http.Response emptyList() => ok({
        'items': [],
        'totalItems': 0,
        'totalPages': 0,
        'page': 1,
        'perPage': 100,
      });
      final token =
          'fixture.${base64Url.encode(utf8.encode(jsonEncode({'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000})))}.unused';
      addTearDown(() async {
        if (!oldReadResponse.isCompleted) oldReadResponse.complete(listOf(row));
        if (!afterStopReadResponse.isCompleted)
          afterStopReadResponse.complete(emptyList());
        if (!preDeleteReadResponse.isCompleted)
          preDeleteReadResponse.complete(emptyList());
        if (!postDeleteReadResponse.isCompleted)
          postDeleteReadResponse.complete(emptyList());
        await SyncManager.instance.dispose();
        db.clearLocalStateOnSignOut();
        db.debugResetRecordBrainTestHarness();
        debugDefaultTargetPlatformOverride = null;
      });
      await http.runWithClient(
        () async {
          await db.ensurePocketBaseReady(verifyReachability: false);
          db.pocketBase.authStore.save(
            token,
            RecordModel.fromJson({'id': owner}),
          );
          db.debugActivateRecordBrainTestHarness(userId: owner, categories: []);
          db.debugSeedFlatRecordRowForTest(row);
          final stale = db.fetchRecords(forceNetwork: true);
          await oldReadStarted.future.timeout(const Duration(seconds: 5));
          expect(await db.stopRecordByDocId(id), isTrue);
          final confirmed = await patched.future.timeout(
            const Duration(seconds: 5),
          );
          final deadline = DateTime.now().add(const Duration(seconds: 5));
          while ((await RecordMutationOutbox.load(prefs)).isNotEmpty &&
              DateTime.now().isBefore(deadline)) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
          }
          expect(await RecordMutationOutbox.load(prefs), isEmpty);
          expect(db.debugFlatRecordRowForTestKey(id)!['status'], 'stopped');
          await afterStopReadStarted.future.timeout(const Duration(seconds: 5));
          oldReadResponse.complete(listOf(row));
          await stale;
          final visible = db.debugFlatRecordRowForTestKey(id)!;
          expect(visible['status'], 'stopped');
          expect(visible['end_time'], confirmed['end_time']);
          expect(db.resolveCanonicalPrimaryRunningBusinessId(), isNull);
          // A newer authoritative revision must still be allowed to replace a
          // previous acknowledgement on a later GET.
          afterStopReadResponse.complete(
            listOf({
              ...confirmed,
              'title': 'Edited elsewhere',
              'updated': '2026-12-20 10:02:00.000Z',
            }),
          );
          final revisionDeadline = DateTime.now().add(
            const Duration(seconds: 5),
          );
          while (db.debugFlatRecordRowForTestKey(id)?['title'] !=
                  'Edited elsewhere' &&
              DateTime.now().isBefore(revisionDeadline)) {
            await Future<void>.delayed(const Duration(milliseconds: 10));
          }
          expect(
            db.debugFlatRecordRowForTestKey(id)!['title'],
            'Edited elsewhere',
          );
          final preDelete = db.fetchRecords(forceNetwork: true);
          await preDeleteReadStarted.future.timeout(const Duration(seconds: 5));
          expect(await db.deleteRecordByDocId(id), isTrue);
          await postDeleteReadStarted.future.timeout(
            const Duration(seconds: 5),
          );
          // The follow-up GET has not completed; the stale pre-delete GET must
          // not revive the successfully deleted row in the canonical cache.
          preDeleteReadResponse.complete(listOf(confirmed));
          await preDelete;
          expect(db.debugFlatRecordRowForTestKey(id), isNull);
          postDeleteReadResponse.complete(emptyList());
        },
        () => MockClient((req) async {
          if (req.url.path == '/api/health')
            return ok({'code': 200, 'message': 'ok'});
          if (req.method == 'PATCH' && req.url.path.endsWith('/records/$id')) {
            final response = <String, dynamic>{
              ...row,
              ...jsonDecode(req.body) as Map<String, dynamic>,
              'updated': '2026-12-20 10:01:00.000Z',
            };
            patched.complete(response);
            return ok(response);
          }
          if (req.method == 'DELETE' && req.url.path.endsWith('/records/$id')) {
            return http.Response('', 204);
          }
          if (req.url.path.endsWith('/records/records')) {
            if (++lists == 1) {
              oldReadStarted.complete();
              return oldReadResponse.future;
            }
            if (lists == 2) {
              afterStopReadStarted.complete();
              return afterStopReadResponse.future;
            }
            if (lists == 3) {
              preDeleteReadStarted.complete();
              return preDeleteReadResponse.future;
            }
            if (lists == 4) {
              postDeleteReadStarted.complete();
              return postDeleteReadResponse.future;
            }
            final confirmed = await patched.future;
            return listOf({
              ...confirmed,
              'title': 'Edited elsewhere',
              'updated': '2026-12-20 10:02:00.000Z',
            });
          }
          if (req.url.path == '/api/realtime') return http.Response('{}', 404);
          fail('Unexpected fixture request: ${req.method} ${req.url.path}');
        }),
      );
    },
  );
}
