import 'dart:async';
import 'dart:io';

import 'package:counter/data/database_service.dart';
import 'package:counter/data/models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('late Plans registration catches the Web plan missed by an earlier read', () async {
    final oldSnapshot = Completer<List<String>>();
    final visible = <String>[];
    final server = <String>['old'];
    final previous = oldSnapshot.future.then((rows) {
      visible..clear()..addAll(rows);
      return rows;
    });
    final earlierRows = List<String>.of(server);
    server.add('created from Web while Android subscription was offline');
    var reads = 0;
    final run = lifeOsReadPlansAfterSubscription(
      earlierRead: previous,
      stillCurrent: () => true,
      read: () async {
        reads++;
        visible..clear()..addAll(server);
      },
    );
    expect(reads, 0);
    oldSnapshot.complete(earlierRows);
    await run;
    expect(visible, server);
    expect(reads, 1);
  });

  test('failed old Plans read cannot block catch-up, but sign-out must', () async {
    final oldRead = Completer<Object?>();
    var reads = 0;
    var active = true;
    final run = lifeOsReadPlansAfterSubscription(
      earlierRead: oldRead.future,
      stillCurrent: () => active,
      read: () async { reads++; },
    );
    oldRead.completeError(StateError('offline'));
    await run;
    expect(reads, 1);

    final held = Completer<Object?>();
    final cancelled = lifeOsReadPlansAfterSubscription(
      earlierRead: held.future,
      stillCurrent: () => active,
      read: () async { reads++; },
    );
    active = false;
    held.complete(null);
    await cancelled;
    expect(reads, 1);
  });

  test('plan bridge retries at the end of HTTP cooldown', () {
    final now = DateTime.utc(2026, 12, 24);
    const retry = Duration(seconds: 5);
    expect(lifeOsPlansReconnectDelay(retry, null, now), retry);
    expect(lifeOsPlansReconnectDelay(retry, now.subtract(retry), now), retry);
    expect(lifeOsPlansReconnectDelay(retry, now.add(const Duration(seconds: 15)), now),
      const Duration(milliseconds: 15250));
  });

  test('native foreground and plan-only reconnect use the tested production paths', () {
    final core = File('lib/data/db_core.dart').readAsStringSync();
    final foreground = core.substring(
      core.indexOf('Future<void> _refreshForegroundDataBody()'),
      core.indexOf('Future<void> retryAuthPausedOutgoingSync()'),
    );
    expect(foreground, contains('await lifeOsReadForegroundRecordsAndPlans('));
    expect(foreground, isNot(contains('await pullPlanningCatalog();')));
    expect(foreground, isNot(contains('if (kIsWeb) {')));
    final plans = File('lib/data/plans/plan_stream_helpers.dart').readAsStringSync().replaceAll('\r\n', '\n');
    final start = plans.substring(plans.indexOf('Future<void> _startPlansRealtimeSubscriptionBody()'));
    expect(start, contains('if (_pbHttpBackoffActive) {\n        _schedulePlansRealtimeReconnectAfterFailure();'));
    expect(start, contains('unawaited(_catchUpPlansAfterSubscription(stillCurrent));'));
    expect(start, contains('await lifeOsReadPlansAfterSubscription('));
    expect(start, contains('_plansLastAppliedFetchSequence == previousSequence'));
    expect(start, contains('immediateLocal: true'));
    expect(start, isNot(contains('_fetchRecordsIntoCache')));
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
    test('plansBodyEntryForDate emergency build is bodyReady with source', () {
      final day = DateTime(2026, 7, 20);
      final entry = DatabaseService.instance.plansBodyEntryForDate(
        day,
        allowEmergencyBuild: true,
      );
      expect(entry.bodyReady, isTrue);
      expect(entry.source, 'emergencySyncBuild');
      expect(entry.dateKey, '2026-07-20');
      expect(entry.tasks, isEmpty);
      expect(entry.knownEmpty, isTrue);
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
      expect(entry.knownEmpty, isTrue);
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

    test('canonical timed day reuses projection and same-count edits invalidate it', () {
      final db = DatabaseService.instance;
      db.clearLocalStateOnSignOut();
      addTearDown(db.clearLocalStateOnSignOut);
      final task = PlanningTask(
        id: 33, planRowId: 'snapshot-revision-test',
        pocketRecordId: 'snapshotrow0001', title: 'Initial',
        categoryId: 1, dateKey: '2026-07-22',
        startTime: DateTime(2026, 7, 22, 12),
        endDateTime: DateTime(2026, 7, 22, 13),
      );
      db.applyOptimisticPlanningTask(task);
      db.clearOptimisticPlanningForPlanRow(task.planRowIdForBackend);
      final day = DateTime.parse(db.planningWallScheduleDateKey(task));
      final first = db.planningDayTasksSnapshot(day).single;
      final second = db.planningDayTasksSnapshot(day).single;
      expect(identical(first, second), isTrue,
          reason: 'repeat local day read must reuse the timed projection');
      db.applyOptimisticPlanningTask(first.copyWith(title: 'Edited', isDone: true));
      db.clearOptimisticPlanningForPlanRow(task.planRowIdForBackend);
      final changed = db.planningDayTasksSnapshot(day).single;
      expect(changed.title, 'Edited');
      expect(changed.isDone, isTrue);
      expect(identical(first, changed), isFalse);
      db.clearLocalStateOnSignOut();
      expect(db.planningDayTasksSnapshot(day), isEmpty);
    });

    test('planningDayTasksSnapshot returns empty list with no cache', () {
      final day = DateTime(2026, 7, 22);
      final tasks = DatabaseService.instance.planningDayTasksSnapshot(day);
      expect(tasks, isEmpty);
    });
  });
}
