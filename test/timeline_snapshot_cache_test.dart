import 'dart:convert';

import 'package:counter/data/database_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final db = DatabaseService.instance;
  const owner = 'timelineowner01';
  final day = DateTime(2026, 12, 20);
  final start = DateTime(2026, 12, 20, 12).toUtc();
  const id = 'timelinecache01';

  Map<String, dynamic> row(String key, DateTime time, String title) => {
    'id': key, 'record_id': '$key-business', 'user_id': owner,
    'title': title, 'type': 'record', 'status': 'stopped',
    'start_time': time.toIso8601String(),
    'end_time': time.add(const Duration(minutes: 5)).toIso8601String(),
  };

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    db.debugResetRecordBrainTestHarness();
    db.debugActivateRecordBrainTestHarness(userId: owner, categories: []);
    db.debugSeedFlatRecordRowForTest(row(id, start, 'Before'));
  });
  tearDown(db.debugResetRecordBrainTestHarness);

  test('same-count changes invalidate all rendered layers immediately', () {
    db.ensureTimelineWarmWindow(day);
    final first = db.timelineWarmSnapshotForDate(day);
    expect(first.records.single['title'], 'Before');
    db.ensureTimelineWarmWindow(day);
    expect(identical(first, db.timelineWarmSnapshotForDate(day)), isTrue);
    expect(db.timelineBodyEntryForDate(day).records.single['title'], 'Before');
    expect(db.buildTimelineDayRenderSnapshot(day).cards.single.title, 'Before');
    expect(db.peekTimelineRowVmsForDate(day).single.title, 'Before');
    expect(db.applyOptimisticRecordRowEdit(recordId: id, title: 'After').success, isTrue);
    expect(db.timelineRenderSnapshotForDate(day), isNull);
    expect(db.timelineBodyEntryForDate(day, allowEmergencyBuild: false).bodyReady, isFalse);
    expect(db.peekTimelineRowVmsForDate(day).single.title, 'After');
    expect(db.timelineWarmSnapshotForDate(day).records.single['title'], 'After');
    expect(db.timelineBodyEntryForDate(day).records.single['title'], 'After');
    expect(db.buildTimelineDayRenderSnapshot(day).cards.single.title, 'After');
  });

  test('move between days invalidates old and new projections', () {
    final next = day.add(const Duration(days: 1));
    expect(db.timelineWarmSnapshotForDate(day).records, hasLength(1));
    expect(db.timelineWarmSnapshotForDate(next).records, isEmpty);
    final shifted = start.add(const Duration(days: 1));
    expect(db.applyOptimisticRecordRowEdit(recordId: id, startTime: shifted,
      endTime: shifted.add(const Duration(minutes: 5))).success, isTrue);
    expect(db.timelineBodyEntryForDate(day).records, isEmpty);
    expect(db.timelineBodyEntryForDate(next).records.single['title'], 'Before');
  });

  test('large dirty history defers the wide warm range and reuses the visible day', () async {
    for (var i = 0; i < 490; i++) {
      db.debugSeedFlatRecordRowForTest(row('past$i', start.subtract(Duration(days: i+2)), 'Past'));
    }
    db.ensureTimelineWarmWindow(day);
    final visible = db.timelineWarmSnapshotForDate(day);
    expect(visible.records.single['title'], 'Before');
    expect(db.timelineWarmWindowRecordEstimate, 1);
    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(db.timelineWarmWindowRecordEstimate, greaterThan(1));
    expect(identical(visible, db.timelineWarmSnapshotForDate(day)), isTrue);
  });

  test('warm disk encoding accepts dates but restored snapshots are not live authority', () async {
    db.ensureTimelineWarmWindow(day);
    db.persistTimelineWarmSnapshotsToDisk();
    final prefs = await SharedPreferences.getInstance();
    const key = 'warm_timeline_snapshots_v1_$owner';
    for (var i=0; i<10 && prefs.getString(key)==null; i++) {
      await Future<void>.delayed(const Duration(milliseconds: 5));
    }
    final encoded = prefs.getString(key);
    expect(encoded, isNotNull);
    expect(jsonDecode(encoded!)['2026-12-20']['records'].single['title'], 'Before');
    db.debugResetRecordBrainTestHarness();
    db.debugActivateRecordBrainTestHarness(userId: owner, categories: []);
    await db.restoreTimelineWarmSnapshotsFromDiskAtBoot();
    expect(db.timelineBodyEntryForDate(day, allowEmergencyBuild: false).bodyReady, isFalse);
    expect(db.timelineWarmSnapshotForDate(day).records, isEmpty);
  });
}
