import 'dart:convert';

import 'package:counter/data/database_service.dart';
import 'package:counter/data/local_sync/sync_manager.dart';
import 'package:counter/data/records/unfilled_time_gap_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocketbase/pocketbase.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:counter/data/records/unfilled_time_gap_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('old gap cannot be filled under a different account', () async {
    SharedPreferences.setMockInitialValues({});
    final db = DatabaseService.instance;
    final service = UnfilledTimeGapService.instance;
    const a = 'testaccount0001', b = 'testaccount0002';
    final gap = TimelineGap(startUtc: DateTime.utc(2026, 12, 21, 12),
      endUtc: DateTime.utc(2026, 12, 21, 13), ownerId: a);
    final token = 'fixture.${base64Url.encode(utf8.encode(jsonEncode({
      'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
    })))}.unused';
    var writes = 0;
    addTearDown(() async {
      service.stopForSignOut();
      await SyncManager.instance.dispose();
      db.clearLocalStateOnSignOut();
      db.debugResetRecordBrainTestHarness();
    });
    await http.runWithClient(() async {
      await db.ensurePocketBaseReady(verifyReachability: false);
      void login(String id) {
        db.pocketBase.authStore.save(token, RecordModel.fromJson({'id': id, 'user_id': id}));
        db.debugActivateRecordBrainTestHarness(userId: id, categories: []);
      }
      login(a);
      service.currentGap.value = gap;
      service.stopForSignOut();
      expect(service.currentGap.value, isNull);
      db.clearLocalStateOnSignOut();
      login(b);
      expect(await service.fillGap(gap, 'Stale gap'), isFalse);
      expect(writes, 0);
      service.stopForSignOut();
    }, () => MockClient((req) async {
      if (req.method != 'GET') writes++;
      return http.Response(jsonEncode({'items': [], 'page': 1, 'perPage': 100,
        'totalItems': 0, 'totalPages': 0}), 200);
    }));
  });

  test('finds internal and trailing gaps without a leading gap', () {
    final gaps = findUnfilledTimeGaps(
      records: <Map<String, dynamic>>[
        <String, dynamic>{
          'start_time': DateTime.utc(2026, 7, 27, 7).toIso8601String(),
          'end_time': DateTime.utc(2026, 7, 27, 8).toIso8601String(),
        },
        <String, dynamic>{
          'start_time': DateTime.utc(2026, 7, 27, 8, 30).toIso8601String(),
          'end_time': DateTime.utc(2026, 7, 27, 9).toIso8601String(),
        },
      ],
      windowStartUtc: DateTime.utc(2026, 7, 27, 6),
      windowEndUtc: DateTime.utc(2026, 7, 27, 10),
      minimumDuration: const Duration(minutes: 10),
    );

    expect(gaps, hasLength(2));
    expect(gaps[0].startUtc, DateTime.utc(2026, 7, 27, 8));
    expect(gaps[0].endUtc, DateTime.utc(2026, 7, 27, 8, 30));
    expect(gaps[1].startUtc, DateTime.utc(2026, 7, 27, 9));
    expect(gaps[1].endUtc, DateTime.utc(2026, 7, 27, 10));
  });

  test('merges overlaps and treats an open record as covering until now', () {
    final gaps = findUnfilledTimeGaps(
      records: <Map<String, dynamic>>[
        <String, dynamic>{
          'start_time': DateTime.utc(2026, 7, 27, 7).toIso8601String(),
          'end_time': DateTime.utc(2026, 7, 27, 8).toIso8601String(),
        },
        <String, dynamic>{
          'start_time': DateTime.utc(2026, 7, 27, 7, 30).toIso8601String(),
          'end_time': DateTime.utc(2026, 7, 27, 9).toIso8601String(),
        },
        <String, dynamic>{
          'start_time': DateTime.utc(2026, 7, 27, 9, 30).toIso8601String(),
          'end_time': null,
        },
      ],
      windowStartUtc: DateTime.utc(2026, 7, 27, 6),
      windowEndUtc: DateTime.utc(2026, 7, 27, 10),
      minimumDuration: const Duration(minutes: 10),
    );

    expect(gaps, hasLength(1));
    expect(gaps.single.startUtc, DateTime.utc(2026, 7, 27, 9));
    expect(gaps.single.endUtc, DateTime.utc(2026, 7, 27, 9, 30));
  });
}
