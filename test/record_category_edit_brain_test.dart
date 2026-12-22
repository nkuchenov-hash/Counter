import 'dart:async';
import 'dart:convert';

import 'package:counter/data/local_sync/record_mutation_outbox.dart';
import 'package:counter/data/local_sync/sync_manager.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocketbase/pocketbase.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:counter/data/database_service.dart';
import 'package:counter/data/models.dart';
import 'package:counter/features/shared/edit_sheet/category_edit_draft.dart';
import 'package:counter/features/shared/edit_sheet/record_edit_save_policy.dart';
import 'package:flutter_test/flutter_test.dart';

const _testUserId = 'testuserbrain01';
const _oldCatA = 101;
const _existingCatB = 202;
const _newCat = 777;
const _oldPbA = 'oldcategory00001';
const _existingPbB = 'existingcatb0001';
const _newPb = 'newcategory00001';
const _recordPbId = 'recpbrow0000001';
const _recordBizId = '11111111-2222-4333-8444-555555555555';

CategoryRule _cat(int id, String name, String pbId, {String? slug}) {
  return CategoryRule(
    id: id,
    name: name,
    backendRowId: pbId,
    normalizedId: slug ?? name.toLowerCase().replaceAll(' ', '_'),
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final db = DatabaseService.instance;

  tearDown(() {
    db.debugResetRecordBrainTestHarness();
  });

  test('stop is durable before conditional POST and reprojects after volatile state loss', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final start = DateTime.now().toUtc().subtract(const Duration(hours: 1));
    final row = <String, dynamic>{'id': _recordPbId, 'record_id': _recordBizId,
      'user_id': _testUserId, 'title': 'Running', 'status': 'running',
      'start_time': start.toIso8601String()};
    final token = 'fixture.${base64Url.encode(utf8.encode(jsonEncode({
      'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
    })))}.unused';
    final dispatched = Completer<Map<String, dynamic>>();
    final reply = Completer<http.Response>();
    var serverRow = Map<String, dynamic>.from(row);
    http.Response ok(Object body) => http.Response(jsonEncode(body), 200);
    addTearDown(() async {
      if (!reply.isCompleted) reply.complete(ok({'record': row, 'replayed': true}));
      await SyncManager.instance.dispose();
      db.clearLocalStateOnSignOut();
      debugDefaultTargetPlatformOverride = null;
    });
    await http.runWithClient(() async {
      await db.ensurePocketBaseReady(verifyReachability: false);
      db.pocketBase.authStore.save(token, RecordModel.fromJson({'id': _testUserId}));
      db.debugActivateRecordBrainTestHarness(userId: _testUserId, categories: []);
      db.debugSeedFlatRecordRowForTest(row);
      expect(db.resolveCanonicalPrimaryRunningBusinessId(), _recordBizId);
      // A damaged journal must not be overwritten or treated as an accepted stop.
      await prefs.setString('record_mutation_outbox_v1', '{broken');
      expect(await db.stopRecordByDocId(_recordPbId), isFalse);
      expect(db.resolveCanonicalPrimaryRunningBusinessId(), _recordBizId);
      expect(prefs.getString('record_mutation_outbox_v1'), '{broken');
      expect(dispatched.isCompleted, isFalse);
      await prefs.remove('record_mutation_outbox_v1');
      expect(await db.stopRecordByDocId(_recordPbId), isTrue);
      final patch = await dispatched.future.timeout(const Duration(seconds: 5));
      final pending = (await RecordMutationOutbox.load(prefs)).single;
      expect(pending['owner_id'], _testUserId);
      expect(pending['kind'], RecordMutationOutbox.kindStopPatch);
      expect((pending['payload'] as Map)['end_time'], patch['endTime']);
      expect(db.resolveCanonicalPrimaryRunningBusinessId(), isNull);
      db.clearOptimisticTimelineUi();
      await db.fetchRecords(forceNetwork: true);
      expect(db.resolveCanonicalPrimaryRunningBusinessId(), isNull);
      expect(db.debugFlatRecordRowForTestKey(_recordPbId)!['status'], 'stopped');
      final authoritativeEnd = start.add(const Duration(minutes: 30)).toIso8601String();
      serverRow = {...row, 'status': 'stopped', 'end_time': authoritativeEnd};
      reply.complete(ok({'record': serverRow, 'replayed': true}));
      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while ((await RecordMutationOutbox.load(prefs)).isNotEmpty &&
          DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(await RecordMutationOutbox.load(prefs), isEmpty);
      expect(db.debugFlatRecordRowForTestKey(_recordPbId)!['end_time'], authoritativeEnd);
    }, () => MockClient((req) async {
      if (req.url.path == '/api/health') return ok({'code': 200, 'message': 'ok'});
      if (req.method == 'POST' && req.url.path.endsWith('/record-handoff/stop')) {
        final patch = Map<String, dynamic>.from(jsonDecode(req.body) as Map);
        expect((await RecordMutationOutbox.load(prefs)).single['owner_id'], _testUserId);
        expect(patch['recordId'], _recordPbId);
        expect(patch['businessId'], _recordBizId);
        if (!dispatched.isCompleted) dispatched.complete(patch);
        return reply.future;
      }
      if (req.url.path.endsWith('/records/records')) {
        return ok({'items': [serverRow], 'page': 1, 'perPage': 100, 'totalItems': 1, 'totalPages': 1});
      }
      if (req.url.path == '/api/realtime') return http.Response('{}', 404);
      fail('Unexpected stop fixture request: ${req.method} ${req.url.path}');
    }));
  });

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
          await prefs.setString('record_mutation_outbox_v1', '{broken');
          expect(await db.deleteRecordByDocId(id), isFalse);
          expect(prefs.getString('record_mutation_outbox_v1'), '{broken');
          await prefs.remove('record_mutation_outbox_v1');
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
          if (req.method == 'POST' && req.url.path.endsWith('/record-handoff/stop')) {
            final body = jsonDecode(req.body) as Map<String, dynamic>;
            expect(body['recordId'], id);
            expect(body['businessId'], business);
            final response = <String, dynamic>{
              ...row, 'end_time': body['endTime'], 'status': 'stopped',
              'updated': '2026-12-20 10:01:00.000Z',
            };
            patched.complete(response);
            return ok({'record': response, 'replayed': false});
          }
          if (req.method == 'DELETE' && req.url.path.endsWith('/records/$id')) {
            final delete = (await RecordMutationOutbox.load(prefs)).single;
            expect(delete['kind'], RecordMutationOutbox.kindRecordDelete);
            expect(delete['owner_id'], owner);
            expect(delete['businessId'], business);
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

  test('completed record editor stages all fields before POST and restores pending record', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    const owner = _testUserId;
    const category = 'testcategory001';
    final rules = [_cat(101, 'Fixture', category)];
    final from = DateTime.utc(2026, 12, 19, 9);
    final to = from.add(const Duration(minutes: 25));
    final dispatched = Completer<Map<String, dynamic>>();
    final response = Completer<http.Response>();
    Map<String, dynamic>? stored;
    http.Response ok(Object value) => http.Response(jsonEncode(value), 200);
    final token = 'fixture.${base64Url.encode(utf8.encode(jsonEncode({
      'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
    })))}.unused';
    addTearDown(() async {
      if (!response.isCompleted) response.complete(http.Response('{}', 500));
      await SyncManager.instance.dispose();
      db.clearLocalStateOnSignOut();
      debugDefaultTargetPlatformOverride = null;
    });
    await http.runWithClient(() async {
      await db.ensurePocketBaseReady(verifyReachability: false);
      db.pocketBase.authStore.save(token, RecordModel.fromJson({'id': owner}));
      db.debugActivateRecordBrainTestHarness(userId: owner, categories: rules);
      const note = 'Editor note';
      const delta = '[{"insert":"Editor note"}]';
      final checklist = <Map<String, dynamic>>[{'text': 'Check', 'done': false}];
      await prefs.setString('record_mutation_outbox_v1', '{broken');
      expect(await db.writeCompletedRecord('Completed fixture', from, to,
          categoryId: 101, note: note, notesDeltaJson: delta, checklist: checklist), isFalse);
      expect(prefs.getString('record_mutation_outbox_v1'), '{broken');
      expect(dispatched.isCompleted, isFalse);
      await prefs.remove('record_mutation_outbox_v1');
      expect(await db.writeCompletedRecord('Completed fixture', from, to,
          categoryId: 101, note: note, notesDeltaJson: delta, checklist: checklist), isTrue);
      final post = await dispatched.future.timeout(const Duration(seconds: 5));
      final item = (await RecordMutationOutbox.load(prefs)).single;
      final fields = item['payload'] as Map;
      expect(item['kind'], RecordMutationOutbox.kindRecordCreate);
      expect(fields['user_id'], owner);
      expect(fields['note'], note);
      expect(fields['notes_delta'], jsonDecode(delta));
      expect(fields['checklist'], checklist);
      expect(fields['end_time'], to.toIso8601String());
      final business = fields['record_id'] as String;
      expect(post['record_id'], business);
      expect(db.debugFlatRecordRowForTestKey(business)?['title'], 'Completed fixture');
      db.debugResetRecordBrainTestHarness();
      db.debugActivateRecordBrainTestHarness(userId: owner, categories: rules);
      await db.fetchRecords(forceNetwork: true);
      expect(db.debugFlatRecordRowForTestKey(business)?['note'], note);
      stored = {...post, 'id': _recordPbId};
      response.complete(ok(stored!));
      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while ((await RecordMutationOutbox.load(prefs)).isNotEmpty &&
          DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(await RecordMutationOutbox.load(prefs), isEmpty);
      expect(db.debugFlatRecordRowForTestKey(_recordPbId)?['title'], 'Completed fixture');
    }, () => MockClient((req) async {
      if (req.url.path == '/api/health') return ok({'code': 200, 'message': 'ok'});
      if (req.url.path.endsWith('/records/records')) {
        if (req.method == 'POST') {
          final payload = Map<String, dynamic>.from(jsonDecode(req.body) as Map);
          expect((await RecordMutationOutbox.load(prefs)).single['kind'],
              RecordMutationOutbox.kindRecordCreate);
          dispatched.complete(payload);
          return response.future;
        }
        final rows = stored == null ? [] : [stored];
        return ok({'items': rows, 'totalItems': rows.length, 'totalPages': 1,
          'page': 1, 'perPage': 100});
      }
      if (req.url.path == '/api/realtime') return http.Response('{}', 404);
      fail('Unexpected completed fixture request: ${req.method} ${req.url.path}');
    }));
  });

  test('completed record linked to an uncached plan persists before category lookup', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    const plan = 'testplan0000001';
    const first = 'testcategory001';
    const inherited = 'testcategory002';
    final rules = [_cat(101, 'Initial', first), _cat(202, 'Inherited', inherited)];
    final lookup = Completer<void>();
    final planReply = Completer<http.Response>();
    final posted = Completer<Map<String, dynamic>>();
    Map<String, dynamic>? stored;
    http.Response ok(Object value) => http.Response(jsonEncode(value), 200);
    final token = 'fixture.${base64Url.encode(utf8.encode(jsonEncode({
      'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
    })))}.unused';
    addTearDown(() async {
      if (!planReply.isCompleted) planReply.complete(http.Response('{}', 500));
      await SyncManager.instance.dispose();
      db.clearLocalStateOnSignOut();
      debugDefaultTargetPlatformOverride = null;
    });
    await http.runWithClient(() async {
      await db.ensurePocketBaseReady(verifyReachability: false);
      db.pocketBase.authStore.save(token, RecordModel.fromJson({'id': _testUserId}));
      db.debugActivateRecordBrainTestHarness(userId: _testUserId, categories: rules);
      final from = DateTime.utc(2026, 12, 19, 9);
      final to = from.add(const Duration(minutes: 25));
      final id = await db.writeRecord('2026-12-19', 'Linked completion',
        categoryId: 101, explicitStartTime: from, explicitEndTime: to,
        sourcePlanPocketRecordId: plan).timeout(const Duration(seconds: 2));
      expect(id, isNotNull);
      await lookup.future.timeout(const Duration(seconds: 5));
      final payload = (await RecordMutationOutbox.load(prefs)).single['payload'] as Map;
      expect(payload['source_plan_id'], plan);
      expect(payload['record_id'], id);
      expect(payload['end_time'], to.toIso8601String());
      expect(db.debugFlatRecordRowForTestKey(id!)?['title'], 'Linked completion');
      expect(posted.isCompleted, isFalse);
      planReply.complete(ok({'id': plan, 'user_id': _testUserId, 'category_id': inherited}));
      final body = await posted.future.timeout(const Duration(seconds: 5));
      expect(body['category_id'], inherited);
      expect(body['category_link'], inherited);
      expect(body['record_id'], id);
      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while ((await RecordMutationOutbox.load(prefs)).isNotEmpty &&
          DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(await RecordMutationOutbox.load(prefs), isEmpty);
    }, () => MockClient((req) async {
      if (req.url.path == '/api/health') return ok({'code': 200, 'message': 'ok'});
      if (req.url.path.endsWith('/plans/records/$plan')) {
        expect((await RecordMutationOutbox.load(prefs)).single['kind'], RecordMutationOutbox.kindRecordCreate);
        lookup.complete();
        return planReply.future;
      }
      if (req.url.path.endsWith('/records/records')) {
        if (req.method == 'POST') {
          final body = Map<String, dynamic>.from(jsonDecode(req.body) as Map);
          posted.complete(body);
          stored = {...body, 'id': _recordPbId};
          return ok(stored!);
        }
        final rows = stored == null ? [] : [stored];
        return ok({'items': rows, 'totalItems': rows.length, 'totalPages': 1,
          'page': 1, 'perPage': 100});
      }
      if (req.url.path == '/api/realtime') return http.Response('{}', 404);
      fail('Unexpected linked fixture request: ${req.method} ${req.url.path}');
    }));
  });

  test('global stop distinguishes failed discovery and stages cached timer before GET', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final start = DateTime.now().toUtc().subtract(const Duration(minutes: 1));
    final row = <String, dynamic>{'id': _recordPbId, 'record_id': _recordBizId,
      'user_id': _testUserId, 'title': 'Running', 'status': 'running',
      'start_time': start.toIso8601String()};
    final futureRow = {...row, 'id': 'recpbrow0000002', 'record_id': 'future-timer',
      'start_time': start.add(const Duration(hours: 1)).toIso8601String()};
    final discovery = Completer<void>();
    final discoveryReply = Completer<http.Response>();
    final stopped = <Map<String, dynamic>>[];
    var failedDiscovery = true;
    String? capturedEnd;
    http.Response ok(Object value) => http.Response(jsonEncode(value), 200);
    final token = 'fixture.${base64Url.encode(utf8.encode(jsonEncode({
      'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
    })))}.unused';
    addTearDown(() async {
      if (!discoveryReply.isCompleted) discoveryReply.complete(http.Response('{}', 500));
      await SyncManager.instance.dispose();
      db.clearLocalStateOnSignOut();
      debugDefaultTargetPlatformOverride = null;
    });
    await http.runWithClient(() async {
      await db.ensurePocketBaseReady(verifyReachability: false);
      db.pocketBase.authStore.save(token, RecordModel.fromJson({'id': _testUserId}));
      db.debugActivateRecordBrainTestHarness(userId: _testUserId, categories: []);
      expect(await db.stopAllRunningRecords(), isFalse);
      expect(await RecordMutationOutbox.load(prefs), isEmpty);
      failedDiscovery = false;
      db.debugSeedFlatRecordRowForTest(row);
      final done = db.stopAllRunningRecords(onLocallyAccepted: () async {
        final queued = (await RecordMutationOutbox.load(prefs)).single;
        expect(queued['owner_id'], _testUserId);
        capturedEnd = (queued['payload'] as Map)['end_time'] as String;
        expect(db.resolveCanonicalPrimaryRunningBusinessId(), isNull);
      });
      await discovery.future.timeout(const Duration(seconds: 5));
      expect(capturedEnd, isNotNull);
      discoveryReply.complete(ok({'items': [row, futureRow], 'page': 1,
        'perPage': 500, 'totalPages': 1, 'totalItems': 2}));
      expect(await done.timeout(const Duration(seconds: 5)), isTrue);
      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while ((await RecordMutationOutbox.load(prefs)).isNotEmpty &&
          DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(await RecordMutationOutbox.load(prefs), isEmpty);
      expect(stopped, hasLength(1));
      expect(stopped.single['businessId'], _recordBizId);
      expect(stopped.single['endTime'], capturedEnd);
    }, () => MockClient((req) async {
      if (req.url.path == '/api/health') return ok({'code': 200, 'message': 'ok'});
      if (req.url.path.endsWith('/records/records')) {
        final filter = req.url.queryParameters['filter'] ?? '';
        if (filter.contains('status = "running"')) {
          expect(filter, contains(_testUserId));
          if (failedDiscovery) return http.Response('{}', 503);
          expect((await RecordMutationOutbox.load(prefs)).single['kind'], RecordMutationOutbox.kindStopPatch);
          discovery.complete();
          return discoveryReply.future;
        }
        return ok({'items': [], 'page': 1, 'perPage': 500, 'totalPages': 0, 'totalItems': 0});
      }
      if (req.url.path.endsWith('/record-handoff/stop') && req.method == 'POST') {
        final body = Map<String, dynamic>.from(jsonDecode(req.body) as Map);
        stopped.add(body);
        return ok({'record': {...row, 'status': 'stopped', 'end_time': body['endTime']}, 'replayed': false});
      }
      if (req.url.path == '/api/realtime') return http.Response('{}', 404);
      fail('Unexpected global stop fixture request: ${req.method} ${req.url.path}');
    }));
  });

  test('pending delete hides after a refresh clears volatile state', () async {
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final row = <String, dynamic>{'id': _recordPbId, 'record_id': _recordBizId,
      'user_id': _testUserId, 'title': 'Running', 'status': 'running',
      'start_time': DateTime.now().toUtc().subtract(const Duration(minutes: 2)).toIso8601String()};
    final request = Completer<void>();
    final reply = Completer<http.Response>();
    http.Response ok(Object value) => http.Response(jsonEncode(value), 200);
    final token = 'fixture.${base64Url.encode(utf8.encode(jsonEncode({
      'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
    })))}.unused';
    addTearDown(() async {
      if (!reply.isCompleted) reply.complete(http.Response('{}', 500));
      await SyncManager.instance.dispose(); db.clearLocalStateOnSignOut();
      debugDefaultTargetPlatformOverride = null;
    });
    await http.runWithClient(() async {
      await db.ensurePocketBaseReady(verifyReachability: false);
      db.pocketBase.authStore.save(token, RecordModel.fromJson({'id': _testUserId}));
      db.debugActivateRecordBrainTestHarness(userId: _testUserId, categories: []);
      db.debugSeedFlatRecordRowForTest(row);
      expect(await db.deleteRecordByDocId(_recordPbId), isTrue);
      await request.future.timeout(const Duration(seconds: 5));
      db.clearOptimisticTimelineUi();
      await db.fetchRecords(forceNetwork: true);
      expect(db.resolveCanonicalPrimaryRunningBusinessId(), isNull);
      expect((await RecordMutationOutbox.load(prefs)).single['kind'], RecordMutationOutbox.kindRecordDelete);
      reply.complete(http.Response('{}', 422));
      final deadline = DateTime.now().add(const Duration(seconds: 5));
      while ((await RecordMutationOutbox.load(prefs)).single['lastError'] != 'record_delete HTTP 422' && DateTime.now().isBefore(deadline)) {
        await Future<void>.delayed(const Duration(milliseconds: 10));
      }
      expect(db.resolveCanonicalPrimaryRunningBusinessId(), _recordBizId);
    }, () => MockClient((req) async {
      if (req.url.path == '/api/health') return ok({'code': 200, 'message': 'ok'});
      if (req.method == 'DELETE' && req.url.path.endsWith('/records/$_recordPbId')) {
        if (!request.isCompleted) request.complete(); return reply.future;
      }
      if (req.url.path.endsWith('/records/records')) return ok({'items': [row], 'page': 1, 'perPage': 100, 'totalPages': 1, 'totalItems': 1});
      if (req.url.path == '/api/realtime') return http.Response('{}', 404);
      fail('Unexpected delete fixture request: ${req.method} ${req.url.path}');
    }));
  });

  group('A — existing category B (pre-seeded, not create)', () {
    setUp(() {
      db.debugActivateRecordBrainTestHarness(
        userId: _testUserId,
        categories: [
          _cat(_oldCatA, 'Old Category A', _oldPbA),
          _cat(_existingCatB, 'Existing Category B', _existingPbB),
        ],
      );
      db.debugSeedFlatRecordRowForTest(<String, dynamic>{
        'id': _recordPbId,
        'record_id': _recordBizId,
        'user_id': _testUserId,
        'title': 'Running task',
        'status': 'running',
        'start_time': '2026-07-08T13:00:00.000Z',
        'category_id': _oldPbA,
        'category_link': _oldPbA,
        'categoryId': _oldCatA,
      });
    });

    test('select Existing B updates flat row and timeline read model immediately',
        () {
      final day = DateTime.utc(2026, 7, 8);
      final sigBefore = db.debugTimelineRecordsStreamSignatureForDay(day);
      expect(sigBefore, contains(_oldCatA.toString()));

      final result = db.applyOptimisticRecordRowEdit(
        recordId: _recordPbId,
        title: 'Running task',
        categoryId: _existingCatB,
      );
      expect(result.success, isTrue);
      expect(result.categoryApplied, isTrue);

      final sigAfter = db.debugTimelineRecordsStreamSignatureForDay(day);
      expect(sigAfter, isNot(sigBefore));
      expect(sigAfter, contains(_existingCatB.toString()));

      final path = db.categoryDisplayPathForRecordKeyOnDay(
        recordKey: _recordPbId,
        day: day,
      );
      expect(path, contains('Existing Category B'));
      expect(path, isNot(contains('Old Category A')));
    });
  });

  group('B — flat cache running record + newly-created category C', () {
    setUp(() {
      db.debugActivateRecordBrainTestHarness(
        userId: _testUserId,
        categories: [
          _cat(_oldCatA, 'Old Category A', _oldPbA),
          _cat(_newCat, 'New Created Category', _newPb),
        ],
      );
      db.debugSeedFlatRecordRowForTest(<String, dynamic>{
        'id': _recordPbId,
        'record_id': _recordBizId,
        'user_id': _testUserId,
        'title': 'Running task',
        'status': 'running',
        'start_time': '2026-07-08T13:00:00.000Z',
        'category_id': _oldPbA,
        'category_link': _oldPbA,
        'categoryId': _oldCatA,
      });
    });

    test('optimistic apply updates flat row and timeline read model', () {
      final result = db.applyOptimisticRecordRowEdit(
        recordId: _recordPbId,
        title: 'Running task',
        categoryId: _newCat,
      );
      expect(result.success, isTrue);
      expect(result.updatedFlatCache, isTrue);
      expect(result.categoryApplied, isTrue);

      final row = db.debugFlatRecordRowForTestKey(_recordPbId);
      expect(row, isNotNull);
      expect(row!['categoryId'], _newCat);
      expect(row['category_id'], _newPb);
      expect(row['category_link'], _newPb);
      expect(row['status'], 'running');
      expect(row['end_time'], isNull);

      final day = DateTime.utc(2026, 7, 8);
      final path = db.categoryDisplayPathForRecordKeyOnDay(
        recordKey: _recordPbId,
        day: day,
      );
      expect(path, contains('New Created Category'));
      expect(path, isNot(contains('Old Category A')));

      expect(db.visibleRecordCategoryLocalIdForKey(_recordPbId), _newCat);
    });

    test('Save outcome gate passes only after real apply', () {
      final apply = db.applyOptimisticRecordRowEdit(
        recordId: _recordPbId,
        categoryId: _newCat,
      );
      final visible = db.visibleRecordCategoryLocalIdForKey(_recordPbId);
      expect(
        recordCategorySaveUiOutcomeAfterApply(
          originalCategoryId: _oldCatA,
          requestedCategoryId: _newCat,
          categoryResolvableForPbPatch: true,
          applyResult: apply,
          visibleCategoryAfterApply: visible,
          patchDualFieldsAvailable: true,
        ),
        RunningRecordCategorySaveUiOutcome.saved,
      );
    });
  });

  group('C — picker create handoff then Save (category C added to tree)', () {
    setUp(() {
      db.debugActivateRecordBrainTestHarness(
        userId: _testUserId,
        categories: [
          _cat(_oldCatA, 'Old Category A', _oldPbA),
        ],
      );
      db.debugSeedFlatRecordRowForTest(<String, dynamic>{
        'id': _recordPbId,
        'record_id': _recordBizId,
        'user_id': _testUserId,
        'title': 'Running task',
        'status': 'running',
        'start_time': '2026-07-08T13:00:00.000Z',
        'category_id': _oldPbA,
        'category_link': _oldPbA,
        'categoryId': _oldCatA,
      });
    });

    test('after create POST, New Category C binds with dual PB PATCH fields', () {
      // Simulate successful picker create (category not in tree until POST returns).
      db.debugAddCategoryRuleForTest(
        _cat(_newCat, 'New Category C', _newPb, slug: 'new_category_c'),
      );
      expect(db.canResolveRecordCategoryForPbPatch(_newCat), isTrue);

      final dual = db.recordDualCategoryRelationFields(_newCat);
      expect(dual?.categoryId, _newPb);
      expect(dual?.categoryLink, _newPb);

      final result = db.applyOptimisticRecordRowEdit(
        recordId: _recordPbId,
        categoryId: _newCat,
      );
      expect(result.categoryApplied, isTrue);

      final path = db.categoryDisplayPathForRecordKeyOnDay(
        recordKey: _recordPbId,
        day: DateTime.utc(2026, 7, 8),
      );
      expect(path, contains('New Category C'));
      expect(
        recordCategorySaveUiOutcomeAfterApply(
          originalCategoryId: _oldCatA,
          requestedCategoryId: _newCat,
          categoryResolvableForPbPatch: true,
          applyResult: result,
          visibleCategoryAfterApply:
              db.visibleRecordCategoryLocalIdForKey(_recordPbId),
          patchDualFieldsAvailable: dual != null,
        ),
        RunningRecordCategorySaveUiOutcome.saved,
      );
    });

    test('blocks success when created category lacks PB row id', () {
      const orphanLocal = 999;
      db.debugAddCategoryRuleForTest(
        CategoryRule(
          id: orphanLocal,
          name: 'Orphan No PB',
          normalizedId: 'orphan_no_pb',
        ),
      );
      expect(db.canResolveRecordCategoryForPbPatch(orphanLocal), isFalse);
      expect(db.recordDualCategoryRelationFields(orphanLocal), isNull);
      expect(
        recordCategorySaveUiOutcomeAfterApply(
          originalCategoryId: _oldCatA,
          requestedCategoryId: orphanLocal,
          categoryResolvableForPbPatch: false,
          applyResult: const RecordOptimisticApplyResult(
            updatedFlatCache: false,
            updatedPendingMap: false,
            categoryApplied: false,
          ),
          visibleCategoryAfterApply: _oldCatA,
          patchDualFieldsAvailable: false,
        ),
        RunningRecordCategorySaveUiOutcome.categoryUnresolved,
      );
    });
  });

  test('late rejection restores only the matching unchanged record', () {
    db.debugActivateRecordBrainTestHarness(userId: _testUserId, categories: []);
    final other = <String, dynamic>{
      'id': 'otherrecord0001', 'user_id': _testUserId, 'title': 'Other record',
    };
    final before = <String, dynamic>{
      'id': _recordPbId, 'record_id': _recordBizId,
      'user_id': _testUserId, 'title': 'Accepted title',
    };
    final expected = <String, dynamic>{...before, 'title': 'Rejected edit'};
    // The target may have disappeared or moved behind another row during I/O.
    db.debugSeedFlatRecordRowForTest(other);
    db.debugRestoreRecordIfUnchangedForTest(before, expected);
    expect(db.debugFlatRecordRowForTestKey(other['id'] as String), other);
    expect(db.debugFlatRecordRowForTestKey(_recordPbId), isNull);
    db.debugSeedFlatRecordRowForTest(expected);
    db.debugRestoreRecordIfUnchangedForTest(before, expected);
    expect(db.debugFlatRecordRowForTestKey(_recordPbId), before);
    expect(db.debugFlatRecordRowForTestKey(other['id'] as String), other);
    db.applyOptimisticRecordRowEdit(recordId: _recordPbId, title: 'Newer edit');
    db.debugRestoreRecordIfUnchangedForTest(before, expected);
    expect(db.debugFlatRecordRowForTestKey(_recordPbId)!['title'], 'Newer edit');
  });

  group('D — pending optimistic start row + newly-created category', () {
    setUp(() {
      db.debugActivateRecordBrainTestHarness(
        userId: _testUserId,
        categories: [
          _cat(202, 'Old Category B', 'oldcategory00002'),
          _cat(_newCat, 'New Created Category', _newPb),
        ],
      );
      db.debugSeedPendingStartRecordForTest(<String, dynamic>{
        'id': 'optimistic-$_recordBizId',
        'backendRestPathId': 'optimistic-$_recordBizId',
        'record_id': _recordBizId,
        'title': 'Pending running',
        'type': 'record',
        'status': 'running',
        'startTime': DateTime.utc(2026, 7, 8, 14, 0),
        'endTime': null,
        'categoryId': 202,
        'calendarDayStr': '2026-07-08',
        '_optimisticPending': true,
      });
    });

    test('updates pending map when flat cache has no row', () {
      expect(db.debugFlatRecordRowForTestKey(_recordBizId), isNull);

      final result = db.applyOptimisticRecordRowEdit(
        recordId: _recordBizId,
        title: 'Pending running',
        categoryId: _newCat,
      );
      expect(result.success, isTrue);
      expect(result.updatedPendingMap, isTrue);
      expect(result.updatedFlatCache, isFalse);
      expect(result.categoryApplied, isTrue);

      final pend = db.debugPendingStartRecordForTest();
      expect(pend, isNotNull);
      expect(pend!['categoryId'], _newCat);
      expect(pend['endTime'], isNull);
      expect(pend['status'], 'running');

      expect(db.visibleRecordCategoryLocalIdForKey(_recordBizId), _newCat);

      final path = db.categoryDisplayPathForRecordKeyOnDay(
        recordKey: _recordBizId,
        day: DateTime.utc(2026, 7, 8),
      );
      expect(path, contains('New Created Category'));
    });

    test('partial edits preserve the end and status of a stopped pending row', () {
      final end = DateTime.utc(2026, 7, 8, 15);
      final start = DateTime.utc(2026, 7, 8, 14, 15);
      db.applyOptimisticRecordRowEdit(recordId: _recordBizId, endTime: end);
      db.applyOptimisticRecordRowEdit(recordId: _recordBizId, title: 'Edited');
      db.applyOptimisticRecordRowEdit(recordId: _recordBizId, startTime: start);
      final pending = db.debugPendingStartRecordForTest()!;
      expect(pending['title'], 'Edited');
      expect(pending['startTime'], start);
      expect(pending['endTime'], end);
      expect(pending['status'], 'stopped');
    });

    test('false success when pending row cannot be matched', () {
      final result = db.applyOptimisticRecordRowEdit(
        recordId: 'unknown-record-key',
        categoryId: _newCat,
      );
      expect(result.success, isFalse);
      expect(
        recordCategorySaveUiOutcomeAfterApply(
          originalCategoryId: 202,
          requestedCategoryId: _newCat,
          categoryResolvableForPbPatch: true,
          applyResult: result,
          visibleCategoryAfterApply: null,
          patchDualFieldsAvailable: true,
        ),
        RunningRecordCategorySaveUiOutcome.categoryUnresolved,
      );
    });
  });

  group('E — PATCH payload dual PB relation fields', () {
    setUp(() {
      db.debugActivateRecordBrainTestHarness(
        userId: _testUserId,
        categories: [
          _cat(_oldCatA, 'Old Category A', _oldPbA),
          _cat(_newCat, 'New Created Category', _newPb),
        ],
      );
    });

    test('start-only PATCH does not restart a completed record', () async {
      final start = DateTime.utc(2026, 7, 8, 14);
      final patch = await db.debugRecordPatchUpdatesForCategory(
        localCategoryId: _newCat, startTime: start,
      );
      expect(patch['start_time'], start.toIso8601String());
      expect(patch.containsKey('status'), isFalse);
      expect(patch.containsKey('end_time'), isFalse);
      final end = start.add(const Duration(hours: 1));
      final completed = await db.debugRecordPatchUpdatesForCategory(
        localCategoryId: _newCat, startTime: start, endTime: end,
      );
      expect(completed['status'], 'stopped');
      expect(completed['end_time'], end.toIso8601String());
    });

    test('explicit new category produces matching 15-char ids', () async {
      final dual = db.recordDualCategoryRelationFields(_newCat);
      expect(dual, isNotNull);
      expect(dual!.categoryId, _newPb);
      expect(dual.categoryLink, _newPb);
      expect(dual.categoryId, dual.categoryLink);
      expect(dual.categoryId, isNot(_oldPbA));

      final updates = await db.debugRecordPatchUpdatesForCategory(
        localCategoryId: _newCat,
      );
      expect(updates['category_id'], _newPb);
      expect(updates['category_link'], _newPb);
      expect(updates['category_id'], isNot(_oldPbA));
    });
  });

  group('F — Timeline cache invalidation after category edit', () {
    setUp(() {
      db.debugActivateRecordBrainTestHarness(
        userId: _testUserId,
        categories: [
          _cat(_oldCatA, 'Old Category A', _oldPbA),
          _cat(_newCat, 'New Created Category', _newPb),
        ],
      );
      db.debugSeedFlatRecordRowForTest(<String, dynamic>{
        'id': _recordPbId,
        'record_id': _recordBizId,
        'user_id': _testUserId,
        'title': 'Running task',
        'status': 'running',
        'start_time': '2026-07-08T13:00:00.000Z',
        'category_id': _oldPbA,
        'category_link': _oldPbA,
        'categoryId': _oldCatA,
      });
    });

    test('peekTimelineRecordsForDate no longer returns stale Old Category A', () {
      final day = DateTime.utc(2026, 7, 8);
      final before = db.categoryDisplayPathForRecordKeyOnDay(
        recordKey: _recordPbId,
        day: day,
      );
      expect(before, contains('Old Category A'));

      db.applyOptimisticRecordRowEdit(
        recordId: _recordPbId,
        categoryId: _newCat,
      );

      final after = db.categoryDisplayPathForRecordKeyOnDay(
        recordKey: _recordPbId,
        day: day,
      );
      expect(after, contains('New Created Category'));
      expect(after, isNot(contains('Old Category A')));
    });
  });

  group('G — Plans control (unchanged)', () {
    test('plan create→Save draft still uses new category id', () {
      const oldPlanCat = 42;
      const newPlanCat = 501;
      expect(
        resolvePlanningEditDraftCategoryId(
          draftCategoryId: newPlanCat,
          originalTaskCategoryId: oldPlanCat,
          existsInTree: true,
          knownPairIds: const [oldPlanCat],
        ),
        newPlanCat,
      );
      expect(
        planPatchShouldIncludeCategoryRelation(
          localCategoryId: newPlanCat,
          pocketBaseCategoryRowId: 'rghproductscat1',
        ),
        isTrue,
      );
    });
  });
}
