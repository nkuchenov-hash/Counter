import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:counter/data/database_service.dart';
import 'package:counter/data/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:counter/features/planning/widgets/planning_quick_add_strip.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('Planning swipes use cache only for fresh complete catalog of same user', () {
    final now = DateTime(2026, 11, 10, 8, 0);
    const ttl = Duration(seconds: 30);
    bool fresh({String? active = 'userA', String? owner = 'userA',
        DateTime? fetched}) => hasFreshCompletePlanningCatalog(
      currentUser: active,
      fetchedOwner: owner,
      completedAt: fetched,
      now: now,
      ttl: ttl,
    );

    expect(fresh(fetched: now.subtract(const Duration(seconds: 5))), isTrue);
    expect(fresh(fetched: now.subtract(const Duration(seconds: 31))), isFalse);
    expect(fresh(fetched: now.add(const Duration(seconds: 1))), isFalse);
    expect(fresh(fetched: null), isFalse);
    expect(fresh(owner: 'userB', fetched: now), isFalse);
    expect(fresh(active: null, fetched: now), isFalse);
  });

  test('last complete catalog is owner-scoped and does not expire as data', () {
    final completed = DateTime(2026, 12, 1);
    expect(hasCompletePlanningCatalog(currentUser: 'a', fetchedOwner: 'a',
        completedAt: completed), isTrue);
    expect(hasCompletePlanningCatalog(currentUser: 'b', fetchedOwner: 'a',
        completedAt: completed), isFalse);
    expect(hasCompletePlanningCatalog(currentUser: 'a', fetchedOwner: 'a',
        completedAt: null), isFalse);
  });

  testWidgets('tag strip does not advertise an empty catalog on failed read',
      (tester) async {
    final loc = currentLocale.value;
    var retried = false;
    Widget strip({required bool confirmed, required bool failed}) => MaterialApp(
      home: Scaffold(body: PlanningQuickAddTagStrip(
        scheme: const ColorScheme.light(),
        tagsLoading: false,
        tagsConfirmed: confirmed,
        tagsLoadFailed: failed,
        availableTags: const [],
        selectedTags: const [],
        onToggleTag: (_) {},
        onOpenTagManager: () {},
        onRetry: () { retried = true; },
        onReorder: null,
      )),
    );
    await tester.pumpWidget(strip(confirmed: false, failed: true));
    expect(find.text(t(loc, 'plan_quick_add_no_tags')), findsNothing);
    final retry = find.text(t(loc, 'data_load_unavailable'));
    expect(retry, findsOneWidget);
    await tester.tap(retry);
    expect(retried, isTrue);
    await tester.pumpWidget(strip(confirmed: true, failed: false));
    expect(find.text(t(loc, 'plan_quick_add_no_tags')), findsOneWidget);
  });

  test('failed reads cannot write authoritative empty caches', () {
    final plan = File('lib/data/plan_service.dart').readAsStringSync();
    final tags = File('lib/data/profile/tag_catalog.dart').readAsStringSync();
    final warm = File('lib/data/plans/plan_snapshot_helpers.dart').readAsStringSync();
    expect(plan, contains('if (planningCatalogConfirmed && owner == currentProfileId)'));
    expect(tags, contains('fetchTags(requireSuccess: true)'));
    expect(tags, contains('cache_tags_catalog_v1_\$owner'));
    expect(warm, contains('if (!planningCatalogConfirmed) return;'));
    expect(warm, contains('snap.tasks.map(_planningTaskToDayCacheMap)'));
    expect(warm, isNot(contains('snap.tasks.map((t) => t.toJson())')));
  });

  test('concurrent swipe refreshes share a single complete-catalog GET', () async {
    final pending = Completer<List<PlanningTask>>();
    var calls = 0;
    Future<List<PlanningTask>> fetch() {
      calls++;
      return pending.future;
    }
    final first = singleFlightPlanningCatalogFetch('owner-1', fetch);
    final second = singleFlightPlanningCatalogFetch('owner-1', fetch);
    expect(identical(first, second), isTrue);
    expect(calls, 1);
    pending.complete(const <PlanningTask>[]);
    await Future.wait([first, second]);
    await Future<void>.delayed(Duration.zero);

    await singleFlightPlanningCatalogFetch('owner-1', () async {
      calls++;
      return <PlanningTask>[];
    });
    expect(calls, 2);
  });

  test('catalog fetch is never reused for a different signed-in owner', () async {
    final firstPending = Completer<List<PlanningTask>>();
    final nextPending = Completer<List<PlanningTask>>();
    var calls = 0;
    final first = singleFlightPlanningCatalogFetch('owner-A', () {
      calls++;
      return firstPending.future;
    });
    final next = singleFlightPlanningCatalogFetch('owner-B', () {
      calls++;
      return nextPending.future;
    });
    expect(identical(first, next), isFalse);
    expect(calls, 2);
    firstPending.complete(const <PlanningTask>[]);
    await first;
    // Finishing the old owner's request must not release owner B's flight.
    final reused = singleFlightPlanningCatalogFetch('owner-B', () async {
      calls++;
      return <PlanningTask>[];
    });
    expect(identical(next, reused), isTrue);
    expect(calls, 2);
    nextPending.complete(const <PlanningTask>[]);
    await Future.wait([next, reused]);
  });

  group('Planning snapshot / body cache pipeline', () {
    test('emergency day body is ready but an unverified empty day is unknown', () {
      final day = DateTime(2026, 7, 20);
      final entry = DatabaseService.instance.plansBodyEntryForDate(
        day,
        allowEmergencyBuild: true,
      );
      expect(entry.bodyReady, isTrue);
      expect(entry.source, 'emergencySyncBuild');
      expect(entry.dateKey, '2026-07-20');
      expect(entry.tasks, isEmpty);
      expect(entry.knownEmpty, isFalse);
    });

    test('plansBodyEntryForDate pending path stays not ready', () {
      final day = DateTime(2026, 8, 1);
      final entry = DatabaseService.instance.plansBodyEntryForDate(
        day,
        allowEmergencyBuild: false,
      );
      expect(entry.bodyReady, isFalse);
      expect(entry.source, 'pending');
      expect(entry.tasks, isEmpty);
      expect(entry.knownEmpty, isFalse);
    });

    test('Viktor readback survives later empty user-list snapshots', () {
      final verified = PlanningTask(
        id: 0,
        planRowId: 'verified-viktor-2026-11-02',
        pocketRecordId: '1234567890abcde',
        title: 'LS Screening remind John to sign the Cover Letter',
        categoryId: 3,
        dateKey: '2026-11-02',
      );
      final laterServerFetch = mergeVerifiedPlansIntoList([], [verified]);
      final visible = DatabaseService.instance.filterPlansForWallDayForTest(
        laterServerFetch, DateTime(2026, 11, 2));
      expect(visible, hasLength(1));
      expect(visible.single.title, verified.title);
      expect(visible.single.startTime, isNull);
      // An authoritative server row wins once it appears in the list.
      final returned = verified.copyWith(title: 'Server confirmed');
      expect(mergeVerifiedPlansIntoList([returned], [verified]).single.title,
        'Server confirmed');
    });

    test('date-only local commit survives a stale full-list snapshot', () {
      const dayKey = '2026-11-02';
      final confirmed = PlanningTask(
        id: 0,
        planRowId: 'viktor-server-confirmed-1',
        pocketRecordId: 'abcdefghijklmno',
        title: 'LS Screening remind John to sign the Cover Letter',
        categoryId: 1,
        dateKey: dayKey,
      );
      final unrelated = PlanningTask(
        id: 0, planRowId: 'older-existing-plan',
        title: 'Previously fetched plan', categoryId: 1,
        dateKey: '2026-11-01',
      );
      final reconciled = preserveLocalConfirmedPlansInSnapshot(
        [unrelated], [confirmed]);
      expect(reconciled, hasLength(2));
      expect(
        DatabaseService.instance.filterPlansForWallDayForTest(
          reconciled, DateTime(2026, 11, 2)),
        contains(confirmed),
      );
      // A fresh server result wins over the temporary commit.
      final fromServer = confirmed.copyWith(title: 'Server title');
      expect(preserveLocalConfirmedPlansInSnapshot(
        [fromServer], [confirmed]).single.title, 'Server title');
    });

    test('date-only Viktor plans belong to the intended day without time', () {
      final plan = PlanningTask(
        id: 12,
        title: 'LS Screening — remind John to sign the Cover Letter',
        categoryId: 1,
        dateKey: '2026-11-02',
      );
      expect(unscheduledPlanMatchesWallDay(plan, '2026-11-02'), isTrue);
      expect(unscheduledPlanMatchesWallDay(plan, '2026-11-01'), isFalse);
      expect(unscheduledPlanMatchesWallDay(plan, '2026-11-11'), isFalse);
      final timed = PlanningTask(
        id: 13,
        title: 'Scheduled',
        categoryId: 1,
        dateKey: '2026-11-02',
        startTime: DateTime(2026, 11, 2, 10),
      );
      expect(unscheduledPlanMatchesWallDay(timed, '2026-11-02'), isFalse);
    });

    test('PocketBase create does not synthesize midnight for a date-only plan', () {
      final source = File('lib/data/plan_service.dart').readAsStringSync();
      final start = source.indexOf(
        'Future<Map<String, dynamic>> _buildPocketPlanCreateBody(',
      );
      final end = source.indexOf('Future<bool> _addPlanningTaskPocket(', start);
      expect(start, greaterThanOrEqualTo(0));
      expect(end, greaterThan(start));
      final create = source.substring(start, end);
      expect(create, contains('final instants = _planUtcInstants(task);'));
      expect(create, contains('if (instants != null)'));
      expect(create, contains("body['start_time'] = instants.startUtc.toIso8601String()"));
      final projection = File('lib/data/plans/plan_projection_types.dart')
          .readAsStringSync();
      final projectStart = projection.indexOf('_planUtcInstants(PlanningTask t) {');
      final projectEnd = projection.indexOf('String _planLogWallIso', projectStart);
      expect(projectStart, greaterThanOrEqualTo(0));
      expect(projectEnd, greaterThan(projectStart));
      final project = projection.substring(projectStart, projectEnd);
      expect(project, contains('if (t.startUtcInstant != null)'));
      expect(project, contains('final st = t.startTime;'));
      expect(project, contains('if (st == null) return null;'));
      expect(create, contains("body['initial_date_key']"));
      expect(create, isNot(contains('_planStartUtcIsoFromDateKey')));
      expect(source, contains("final dateOnlyKey ="));
      expect(source, contains("d['is_postponed'] != true"));
    });

    test('real day projection preserves untimed plan only on November 2', () {
      final db = DatabaseService.instance;
      final plan = PlanningTask(
        id: 14,
        planRowId: 'nov2-date-only',
        title: 'LS Screening date-only',
        categoryId: 1,
        dateKey: '2026-11-02',
      );
      final other = PlanningTask(
        id: 15,
        planRowId: 'nov11-date-only',
        title: 'Other day',
        categoryId: 1,
        dateKey: '2026-11-11',
      );
      final all = [plan, other];
      final onNov2 = db.filterPlansForWallDayForTest(
        all,
        DateTime(2026, 11, 2),
      );
      expect(onNov2.map((t) => t.title), contains(plan.title));
      expect(onNov2, hasLength(1));
      expect(onNov2.single.startTime, isNull);
      expect(onNov2.single.startUtcInstant, isNull);
      expect(onNov2.single.dateKey, '2026-11-02');
      expect(
        db.filterPlansForWallDayForTest(all, DateTime(2026, 11, 1)),
        isEmpty,
      );
      expect(
        db.filterPlansForWallDayForTest(all, DateTime(2026, 11, 11))
            .map((t) => t.title),
        contains(other.title),
      );
    });

    test('restored day survives an unknown catalog and is isolated by owner',
        () async {
      final db = DatabaseService.instance;
      final previousOwner = db.currentProfileId;
      const owner = 'availability-fixture-owner';
      const key = '2026-12-03';
      final day = DateTime(2026, 12, 3);
      final saved = PlanningTask(
        id: 21,
        planRowId: 'availability-saved-plan',
        pocketRecordId: '1234567890abcde',
        title: 'Previously saved plan',
        categoryId: 0,
        dateKey: key,
        startTime: DateTime(2026, 12, 3, 10),
      );
      SharedPreferences.setMockInitialValues({
        'warm_plans_snapshots_v1_$owner': jsonEncode({
          key: {
            'knownEmpty': false,
            'cacheSignature': 1,
            'tasks': [{
              ...saved.toJson(),
              'plan_row_id': saved.planRowId,
              'pocketRecordId': saved.pocketRecordId,
              'dateKey': key,
              'start_wall': [2026, 12, 3, 10, 0],
              'tags': [{
                'tag_id': 3,
                'pocket_id': 'abcdefghijklmno',
                'name': 'Work',
                'color': '#336699',
                'icon': 'work',
                'sort_order': 2,
                'domain': 'plan',
                'default_plan_duration_minutes': 45,
              }],
            }],
          },
          '2026-12-04': {
            'knownEmpty': false,
            'cacheSignature': 1,
            // Legacy warm format omits stable IDs.
            'tasks': [saved.toJson()],
          },
        }),
      });
      try {
        db.currentProfileId = owner;
        await db.restorePlansWarmSnapshotsFromDiskAtBoot();
        expect(db.planningCatalogConfirmed, isFalse);
        final restored = db.planningDayTasksSnapshot(day).single;
        expect(restored.title, saved.title);
        expect(restored.planRowId, saved.planRowId);
        expect(restored.pocketRecordId, saved.pocketRecordId);
        expect(restored.tags.single.name, 'Work');
        expect(restored.tags.single.color, '#336699');
        expect(restored.tags.single.defaultPlanDurationMinutes, 45);
        expect(db.planningDayTasksSnapshot(DateTime(2026, 12, 4)), isEmpty);
        db.currentProfileId = 'different-availability-owner';
        expect(db.planningDayTasksSnapshot(day), isEmpty);
      } finally {
        db.currentProfileId = previousOwner;
      }
    });

    test('planningDayTasksSnapshot returns empty list with no cache', () {
      final day = DateTime(2026, 7, 22);
      final tasks = DatabaseService.instance.planningDayTasksSnapshot(day);
      expect(tasks, isEmpty);
    });
  });
}
