import 'dart:convert';
import 'dart:io';

import 'package:counter/data/pb_config.dart';
import 'package:counter/data/database_service.dart';
import 'package:pocketbase/pocketbase.dart';
import 'package:flutter_test/flutter_test.dart';

const _exportOwner = 'export-owner';

RecordModel _owned(String id, [Map<String, Object?> fields = const {}]) =>
    RecordModel({'id': id, 'user_id': _exportOwner, ...fields});

ResultList<RecordModel> _exportPage(
  List<RecordModel> rows, {
  int page = 1,
  int totalPages = 1,
  int? totalItems,
  int perPage = 200,
}) => ResultList<RecordModel>(
  page: page, perPage: perPage, totalPages: totalPages,
  totalItems: totalItems ?? rows.length, items: rows,
);

Future<Map<String, Object?>> _exportFixture(
  Future<ResultList<RecordModel>> Function(
    String, int, String, Map<String, dynamic>,
  ) fetchPage, {
  DateTime? from,
  DateTime? through,
  DateTime Function(DateTime)? wallToUtc,
  String? category,
  Set<String> collections = const {'categories'},
  void Function()? requireOwner,
}) => assembleOwnDataExport(
  owner: _exportOwner, collections: collections,
  fromDay: from, throughDay: through, categoryId: category,
  timezone: 'Europe/Moscow', now: DateTime.utc(2026, 12, 18),
  wallToUtc: wallToUtc ?? (wall) => wall.subtract(const Duration(hours: 3)),
  requireCurrentOwner: requireOwner ?? () {},
  fetchPage: fetchPage,
);

void main() {
  group('Owner data export', () {
    test('inclusive profile-wall dates and category descendants', () async {
      final calls = <String, (String, Map<String, dynamic>)>{};
      final result = await _exportFixture((name, page, filter, values) async {
        calls[name] = (filter, values);
        expect(values['owner'], _exportOwner);
        return _exportPage(switch (name) {
          'categories' => [
            _owned('root', {'name': 'Work'}),
            _owned('child', {'name': 'Clients', 'parent_id': 'root'}),
            _owned('other', {'name': 'Personal'}),
          ],
          'records' => [
            _owned('record', {'category_link': 'child', 'expand': {'user_id': {'email': 'must not copy'}}}),
            _owned('personal', {'category_id': 'other'}),
          ],
          'plans' => [_owned('plan', {'category_id': 'root'})],
          _ => [_owned('tag')],
        });
      }, from: DateTime.utc(2026, 12, 17, 23), through: DateTime.utc(2026, 12, 17),
         category: 'root', collections: {'records', 'plans', 'tags'});
      expect(calls.keys, containsAll(['categories', 'records', 'plans', 'tags']));
      expect(calls['records']!.$1, contains('end_time > {:lower}'));
      expect(calls['records']!.$1, contains('start_time < {:upper}'));
      expect(calls['records']!.$2['lower'], '2026-12-16 21:00:00.000Z');
      expect(calls['records']!.$2['upper'], '2026-12-17 21:00:00.000Z');
      expect(calls['plans']!.$1, contains('start_time >= {:lower}'));
      expect(calls['tags']!.$2.keys, ['owner']);
      expect(result['counts'], {'records': 1, 'plans': 1, 'tags': 1});
      expect((result['category_paths'] as Map)['child'], 'Work / Clients');
      final rows = (result['collections'] as Map)['records'] as List;
      expect(rows.single, isNot(contains('expand')));
    });

    test('reads every category page and fails closed for wrong owner, duplicates, or changing totals', () async {
      final result = await _exportFixture((name, page, filter, values) async =>
          _exportPage([_owned('item$page')], page: page, perPage: 1,
              totalPages: 2, totalItems: 2));
      expect(result['counts'], {'categories': 2});
      for (final mode in ['owner', 'duplicate', 'changed']) {
        await expectLater(_exportFixture((name, page, filter, values) async {
          final total = mode == 'changed' && page == 2 ? 3 : 2;
          final row = _owned(
            mode == 'duplicate' ? 'same' : 'item$page',
            mode == 'owner' && page == 2 ? {'user_id': 'another-owner'} : {},
          );
          return _exportPage([row], page: page, perPage: 1,
              totalPages: total, totalItems: total);
        }), throwsStateError, reason: mode);
      }
    });

    test('account switch after a page cannot return data', () async {
      var active = true;
      await expectLater(_exportFixture((name, page, filter, values) async {
        active = false;
        return _exportPage([_owned('category')]);
      }, requireOwner: () {
        if (!active) throw StateError('owner changed');
      }), throwsStateError);
    });

    test('rejects unsupported collections before issuing a request', () async {
      await expectLater(_exportFixture((name, page, filter, values) async {
        fail('Unsupported collection must not hit the network.');
      }, collections: {'profiles'}), throwsArgumentError);
    });
  });

  test('Android and Web production use the same restored PocketBase', () {
    expect(kPocketBaseProductionUrl, kPocketBaseRecoveredWebUrl);
    expect(kPocketBaseProductionUrl, 'https://137-22-146-109.sslip.io');
    final uri = Uri.parse(kPocketBaseProductionUrl);
    expect(uri.scheme, 'https');
    expect(uri.path, isEmpty);
    expect(uri.hasPort, isFalse);
  });
  test('only explicit auth rejection invalidates an existing session', () {
    expect(isPocketBaseSessionRejected(401), isTrue);
    for (final code in [0, 400, 403, 404, 408, 425, 429, 500, 502, 503, 504]) {
      expect(isPocketBaseSessionRejected(code), isFalse, reason: 'HTTP $code');
    }
    for (final path in ['lib/data/db_core.dart', 'lib/data/auth_bridge.dart']) {
      final source = File(path).readAsStringSync();
      expect(source, contains('isPocketBaseSessionRejected(e.statusCode)'));
      expect(source, isNot(contains('e.statusCode >= 400 && e.statusCode < 500')));
    }
  });

  test('browser companion uses canonical PocketBase origin and permissions', () {
    final manifest = jsonDecode(
      File('browser_extension/manifest.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final worker = File('browser_extension/service_worker.js').readAsStringSync();
    expect(worker, contains("const POCKETBASE_BASE = '$kPocketBaseProductionUrl';"));
    expect(manifest['host_permissions'], contains('$kPocketBaseProductionUrl/*'));
    expect(manifest['content_security_policy']['extension_pages'],
        contains('connect-src \'self\' $kPocketBaseProductionUrl'));
    expect(worker, isNot(contains('217-114-0-201.sslip.io')));
    expect(jsonEncode(manifest), isNot(contains('217-114-0-201.sslip.io')));
  });

  test('Wear timer retains its subscription across visual ticks', () {
    final source = File('lib/features/wear/wear_timer_screen.dart').readAsStringSync();
    expect(source, contains('late final Stream<Map<String, dynamic>?> _activeRecordStream;'));
    expect(source, contains('_activeRecordStream = DatabaseService.instance.activeRecordStream;'));
    expect(source, contains('stream: _activeRecordStream,'));
    expect(source, isNot(contains('stream: DatabaseService.instance.activeRecordStream,')));
  });

  test('sleep catch-up does not force full history every thirty seconds', () {
    final source = File('lib/data/health/sleep_foreground_reconcile_service.dart')
        .readAsStringSync();
    final periodic = source.split('Future<void> _catchUpFromPocketBase()')[1]
        .split('Future<void> _syncDeviceSleep()')[0];
    expect(periodic, isNot(contains('forceNetwork: true')));
    expect(periodic, contains('service.loadStatus()'));
    expect(periodic, contains('_missingSleepPullInterval'));
    expect(source, contains('db.contextAwarenessCachedRecords()'));
  });

  test('Android contacts use bulk reads and Windows voice log uses async IO', () {
    final contacts = File('android/app/src/main/kotlin/com/example/counter/MainActivity.kt')
        .readAsStringSync();
    expect(contacts, isNot(contains('firstContactValue(')));
    expect(contacts, contains('readContactValues('));
    expect(contacts, contains('peopleContactsReadInProgress'));
    final voice = File('lib/shared/voice/diagnostics/desktop_voice_pipeline.dart')
        .readAsStringSync();
    expect(voice, isNot(contains('writeAsStringSync(')));
    expect(voice, contains('_fileTail.then('));
  });

  test('Viktor client budget covers server authentication and generation', () {
    final source = File('lib/data/ai/viktor_gateway.dart').readAsStringSync();
    final start = source.indexOf('/api/viktor/propose');
    expect(start, greaterThanOrEqualTo(0));
    expect(source.substring(start, start + 650),
        contains('Duration(seconds: 65)'));
  });
}
