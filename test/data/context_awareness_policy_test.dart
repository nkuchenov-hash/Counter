import 'dart:async';
import 'dart:convert';

import 'package:counter/data/context/context_awareness_coordinator.dart';
import 'package:counter/data/database_service.dart';
import 'package:counter/data/local_sync/sync_manager.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocketbase/pocketbase.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:counter/data/context/context_awareness_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('native event returned after account switch cannot touch next timeline', () async {
    SharedPreferences.setMockInitialValues({});
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    final db = DatabaseService.instance;
    final engine = ContextAwarenessCoordinator.instance;
    const channel = MethodChannel('counter/context_awareness');
    final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    final initialStatus = Completer<void>();
    final entered = Completer<void>();
    final events = Completer<String>();
    var enabled = false;
    var acknowledgements = 0;
    var requests = 0;
    messenger.setMockMethodCallHandler(channel, (call) async {
      switch (call.method) {
        case 'status':
          if (!initialStatus.isCompleted) initialStatus.complete();
          return {'enabled': enabled};
        case 'events':
          entered.complete();
          return events.future;
        case 'acknowledge':
          acknowledgements++;
          return null;
        case 'disable': return null;
      }
      fail('Unexpected context fixture method: ${call.method}');
    });
    const a = 'testaccount0001', b = 'testaccount0002';
    final token = 'fixture.${base64Url.encode(utf8.encode(jsonEncode({
      'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
    })))}.unused';
    addTearDown(() async {
      await engine.disable();
      await SyncManager.instance.dispose();
      db.clearLocalStateOnSignOut();
      db.debugResetRecordBrainTestHarness();
      messenger.setMockMethodCallHandler(channel, null);
      debugDefaultTargetPlatformOverride = null;
    });
    await http.runWithClient(() async {
      await db.ensurePocketBaseReady(verifyReachability: false);
      void login(String id) {
        db.pocketBase.authStore.save(token, RecordModel.fromJson({'id': id, 'user_id': id}));
        db.debugActivateRecordBrainTestHarness(userId: id, categories: []);
      }
      login(a);
      engine.attach(a);
      await initialStatus.future;
      await Future<void>.delayed(Duration.zero);
      enabled = true;
      final pending = engine.poll();
      await entered.future;
      await engine.disable();
      db.clearLocalStateOnSignOut();
      login(b);
      events.complete(jsonEncode([{'id': 'old-owner-event', 'kind': 'left_home',
        'at': DateTime.now().toUtc().toIso8601String()}]));
      await pending;
      expect(requests, 0);
      expect(acknowledgements, 0);
      expect(db.contextAwarenessCachedRecords(), isEmpty);
    }, () => MockClient((req) async {
      requests++;
      return http.Response(jsonEncode({'items': [], 'page': 1, 'perPage': 100,
        'totalItems': 0, 'totalPages': 0}), 200);
    }));
  });

  test('native events are ordered and invalid entries discarded', () {
    final list = ContextAwarenessEvent.decode(
      '[{"id":"late","kind":"arrived_home","at":"2026-11-10T13:30:00Z"},'
      '{"id":"early","kind":"left_home","at":"2026-11-10T13:00:00Z"},'
      '{"id":"","kind":"moving","at":"bad"}]',
    );
    expect(list.map((e) => e.id), ['early', 'late']);
    expect(list.first.latitude, isNull);
  });

  test('stop coordinates are optional and parsed without inventing place names', () {
    final events = ContextAwarenessEvent.decode(
      '[{"id":"stop","kind":"stationary_away",'
      '"at":"2026-11-10T13:30:00Z","latitude":59.9,'
      '"longitude":30.3,"accuracy":45}]',
    );
    expect(events.single.latitude, 59.9);
    expect(events.single.longitude, 30.3);
    expect(events.single.accuracy, 45);
  });

  test('home-bound explicit titles only', () {
    expect(ContextTimelinePolicy.isHomeBoundTitle('Reading a book at home'), true);
    expect(ContextTimelinePolicy.isHomeBoundTitle('Читаю книгу дома'), true);
    expect(ContextTimelinePolicy.isHomeBoundTitle('Читаю книгу'), false);
    expect(ContextTimelinePolicy.isHomeBoundTitle('Working from a cafe'), false);
    expect(ContextTimelinePolicy.isHomeBoundTitle('Домашние дела'), false);
  });

  test('departure closes any running record, regardless of title', () {
    final departed = DateTime.utc(2026, 11, 10, 13, 0);
    Map<String, dynamic> row(String title) => {
      'title': title,
      'status': 'running',
      'start_time': DateTime.utc(2026, 11, 10, 12, 30).toIso8601String(),
      'end_time': null,
    };
    expect(ContextTimelinePolicy.canEndOnDeparture(row('Reading at home'), departed), true);
    expect(ContextTimelinePolicy.canEndOnDeparture(row('Reading'), departed), true);
    expect(ContextTimelinePolicy.canEndOnDeparture(row('Work on project'), departed), true);
    expect(ContextTimelinePolicy.canEndOnDeparture(row('Reading at home'), departed.subtract(const Duration(hours: 1))), false);
    expect(ContextTimelinePolicy.canEndOnDeparture({...row('Reading at home'), 'end_time': departed.toIso8601String()}, departed), false);
  });

  test('travel inference does not claim bus, metro or restaurant', () {
    expect(ContextTimelinePolicy.titleForTravel('vehicle', russian: false), 'Vehicle trip');
    expect(ContextTimelinePolicy.titleForTravel('walking', russian: true), 'Пешком');
    expect(ContextTimelinePolicy.isAutoTravelTitle('Метро'), true);
    expect(ContextTimelinePolicy.isAutoTravelTitle('Bus'), true);
    expect(ContextTimelinePolicy.transportTitles(russian: true), contains('Автобус'));
    expect(ContextTimelinePolicy.visitTitle(russian: true), 'Вне дома');
  });
}
