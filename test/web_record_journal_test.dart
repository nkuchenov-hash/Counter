@TestOn('browser')
import 'dart:async';
import 'dart:convert';

import 'package:counter/data/local_sync/record_mutation_outbox.dart';
import 'package:counter/data/local_sync/plan_mutation_outbox.dart';
import 'package:counter/data/local_sync/web_record_journal.dart';
import 'package:counter/data/database_service.dart';
import 'package:counter/data/models.dart';
import 'package:counter/core/shell_layout_state.dart';
import 'package:counter/core/widgets/app_loading.dart';
import 'package:counter/core/widgets/app_state_views.dart';
import 'package:counter/features/planning/planning_view.dart';
import 'package:counter/features/planning/widgets/planning_empty_states.dart';
import 'package:counter/features/timeline/timeline_day_page.dart';
import 'package:counter/features/timeline/timeline_header_controls.dart';
import 'package:counter/features/timeline/timeline_helpers.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:pocketbase/pocketbase.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('real Planning page keeps its rows on read failure and confirms empty only on data', (tester) async {
    SharedPreferences.setMockInitialValues({});
    tester.view.physicalSize = const Size(900, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    // StreamBuilder subscribes in the mounted widget. Synchronous fixture
    // delivery makes the final transition independent of browser microtasks.
    final read = StreamController<List<PlanningTask>>(sync: true);
    final layout = ShellLayoutController();
    addTearDown(layout.dispose);
    final day = DateTime(2026, 6, 20);
    const dayKey = '2026-06-20';
    layout.applyShellFrame(1);
    await tester.pumpWidget(MaterialApp(
      home: ShellLayoutScope(
        controller: layout,
        child: PlanningPage(
          selectedDateString: dayKey,
          selectedDate: day,
          isActivePlanningDay: true,
          selectedCategoryId: null,
          onCategoryChanged: (_) {},
          onStartRecordFromTask:
              (_, __, ___, {String? sourcePlanPocketRecordId}) async {},
          onEditTask: (_) {},
          planningDayStream: (selected) {
            expect(selected, day);
            return read.stream;
          },
        ),
      ),
    ));
    await tester.pump();
    expect(find.byType(AppLoading), findsOneWidget);
    expect(find.byType(PlanningDayEmptyState), findsNothing);
    read.addError(StateError('synthetic cold GET failure'));
    await tester.pump();
    expect(find.byType(AppErrorState), findsOneWidget);
    expect(find.byType(PlanningDayEmptyState), findsNothing);

    read.add([PlanningTask(
      id: 71, title: 'Selected day fixture', categoryId: 1, isDone: false,
      dateKey: dayKey, order: 0, planRowId: 'web-planning-read-fixture',
      pocketRecordId: 'abcdefghijklmno',
      startTime: DateTime(2026, 6, 20, 10),
      endDateTime: DateTime(2026, 6, 20, 11),
    )]);
    await tester.pump();
    expect(find.text('Selected day fixture'), findsWidgets);
    read.addError(StateError('synthetic warm GET failure'));
    await tester.pump();
    expect(find.text('Selected day fixture'), findsWidgets);
    expect(find.byType(AppErrorState), findsNothing);

    read.add(const <PlanningTask>[]);
    await tester.pump();
    // Inspect the consumed snapshot before checking the visual tree: this
    // separates a stale stream/body state from deferred viewport paint.
    final dynamic planningState = tester.state(find.byType(PlanningPage));
    expect(planningState.latestPlanningDayTasksSnapshot(), isEmpty);
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.text('Selected day fixture'), findsNothing);
    expect(find.byType(PlanningDayEmptyState), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
    // Disposing the widget has already canceled its subscription. Do not
    // await the controller's completion inside the browser test's fake clock.
    unawaited(read.close());
    await tester.pump(const Duration(seconds: 1));
    expect(tester.takeException(), isNull);
  });

  test('slow Web restoration waits for real completion without false success', () async {
    final restore = Completer<void>();
    var timeoutCalled = false;
    var finished = false;
    final waiting = lifeOsAwaitLocalCacheRestore(
      restore.future,
      isWeb: true,
      nativeTimeout: const Duration(milliseconds: 5),
      onNativeTimeout: () => timeoutCalled = true,
    ).then((_) => finished = true);
    await Future<void>.delayed(const Duration(milliseconds: 30));
    expect(finished, isFalse);
    expect(timeoutCalled, isFalse);
    restore.complete();
    await waiting;
    expect(finished, isTrue);
  });

  test('a stalled journal read times out, never masquerades as an empty queue', () async {
    final blocked = Completer<String>();
    await expectLater(
      WebRecordJournal.readWithDeadline(
        () => blocked.future,
        timeout: const Duration(milliseconds: 20),
      ),
      throwsA(isA<TimeoutException>()),
    );
    expect(blocked.isCompleted, isFalse);
    blocked.complete('durable data');
    expect(await blocked.future, 'durable data');
  });

  test('early shell cannot accept new records or plans before recovered journal', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    WebRecordJournal.startupRecoveryPending = true;
    addTearDown(() => WebRecordJournal.startupRecoveryPending = false);
    await expectLater(
      RecordMutationOutbox.enqueue(prefs,
        RecordMutationOutbox.newRecordCreateItem(
          businessId: 'blocked-boot-record',
          fields: {'record_id': 'blocked-boot-record', 'user_id': 'test-owner'},
        )),
      throwsA(isA<StateError>()),
    );
    await expectLater(
      PlanMutationOutbox.enqueue(prefs,
        PlanMutationOutbox.newPlanCreateItem(
          owner: 'test-owner',
          businessId: 'blocked-boot-plan',
          payload: {'plan_id': 'blocked-boot-plan', 'title': 'blocked'},
        )),
      throwsA(isA<StateError>()),
    );
    WebRecordJournal.startupRecoveryPending = false;
  });

  test('server rows can reach the timeline with an unrecovered journal', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final db = DatabaseService.instance;
    const owner = 'server-read-during-recovery';
    final day = DateTime(2026, 12, 23);
    final raw = await WebRecordJournal.readRaw();
    db.debugResetRecordBrainTestHarness();
    db.debugActivateRecordBrainTestHarness(userId: owner, categories: []);
    WebRecordJournal.startupRecoveryPending = true;
    addTearDown(() {
      WebRecordJournal.startupRecoveryPending = false;
      db.debugResetRecordBrainTestHarness();
    });
    expect(await db.debugApplyJournalOverlayForRecordRead([], prefs), isFalse);
    expect(db.recordsSnapshotReadyForDisplay, isFalse);
    final serverRow = <String, dynamic>{
      'id': 'serverrow000001',
      'record_id': 'server-visible-record',
      'user_id': owner,
      'title': 'Existing server activity',
      'start_time': day.add(const Duration(hours: 12)).toUtc().toIso8601String(),
      'end_time': day.add(const Duration(hours: 13)).toUtc().toIso8601String(),
      'status': 'stopped',
    };
    expect(await db.debugApplyJournalOverlayForRecordRead([serverRow], prefs), isFalse);
    expect(db.peekTimelineRecordsForDate(day).map((r) => r['title']),
        contains('Existing server activity'));
    expect(await db.debugApplyJournalOverlayForRecordRead([], prefs), isFalse);
    expect(db.peekTimelineRecordsForDate(day), isNotEmpty);
    expect(await WebRecordJournal.readRaw(), raw);
    expect(WebRecordJournal.startupRecoveryPending, isTrue);
    // Persisted remote rows are display-only and must survive the next reload,
    // while still leaving the original mutation queue untouched.
    const cacheKey = 'cache_records_flat_v1_$owner';
    String? displayRaw;
    for (var attempt = 0; attempt < 30 && displayRaw == null; attempt++) {
      displayRaw = await WebRecordJournal.readRecordsSnapshot(cacheKey);
      if (displayRaw == null) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
      }
    }
    expect(displayRaw, contains('Existing server activity'));
    expect(await WebRecordJournal.readRaw(), raw);
    db.debugResetRecordBrainTestHarness();
    db.debugActivateRecordBrainTestHarness(userId: owner, categories: []);
    await db.bootstrapTimelineRecordsCacheFromPrefsAtBoot(
      criticalOnly: true, restorePending: false,
    );
    expect(db.peekTimelineRecordsForDate(day).map((r) => r['title']),
      contains('Existing server activity'));
  });


  test('boot records cache survives web reload without crossing accounts', () async {
    const accountA = 'cache_records_flat_v1_test-account-a';
    const accountB = 'cache_records_flat_v1_test-account-b';
    const snapshot = '[{"record_id":"cached-only-fixture"}]';
    SharedPreferences.setMockInitialValues(<String, Object>{});
    expect(await WebRecordJournal.writeRecordsSnapshot(accountA, snapshot), isTrue);
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(accountA), isNull);
    expect(await WebRecordJournal.readRecordsSnapshot(accountA), snapshot);
    expect(await WebRecordJournal.readRecordsSnapshot(accountB), isNull);
  });

  test('plans migrate to IndexedDB and save without localStorage writes', () async {
    final legacy = PlanMutationOutbox.newPlanCreateItem(
      owner: 'profile-a',
      businessId: 'viktor-migrated-plan',
      payload: {'plan_id': 'viktor-migrated-plan', 'title': 'Old plan'},
    );
    SharedPreferences.setMockInitialValues(<String, Object>{
      'plan_mutation_outbox_v1': jsonEncode([legacy]),
    });
    final prefs = await SharedPreferences.getInstance();
    final initial = await PlanMutationOutbox.load(prefs);
    expect(initial.map((e) => e['businessId']), contains('viktor-migrated-plan'));
    expect(prefs.getString('plan_mutation_outbox_v1'), isNull);

    final fresh = PlanMutationOutbox.newPlanCreateItem(
      owner: 'profile-a',
      businessId: 'viktor-plan-with-full-local-storage',
      payload: {'plan_id': 'viktor-plan-with-full-local-storage',
        'title': 'LS Screening remind John to sign the Cover Letter',
        'initial_date_key': '2026-11-02'},
    );
    final receipt = await PlanMutationOutbox.enqueue(prefs, fresh);
    expect(receipt, isNotNull);
    expect(prefs.getString('plan_mutation_outbox_v1'), isNull,
        reason: 'Web must never write to localStorage for plan mutations');
    final durableState = await WebRecordJournal.readPlanQueueState();
    expect(durableState.migrated, isTrue);
    final raw = durableState.raw;
    expect(raw, isNotNull);
    expect(jsonDecode(raw!) as List, hasLength(2));

    final reopened = await SharedPreferences.getInstance();
    expect((await PlanMutationOutbox.load(reopened)).length, 2);
    expect(await PlanMutationOutbox.markRetryIfCurrent(reopened, receipt,
      lastError: 'offline'), isTrue);
    final afterRetry = await PlanMutationOutbox.load(reopened);
    expect(afterRetry.any((e) => e['businessId'] == receipt!.businessId &&
      e['retryCount'] == 1), isTrue);
    expect(await PlanMutationOutbox.acknowledge(reopened, receipt), isTrue);
    expect((await PlanMutationOutbox.load(reopened)).length, 1);
    await PlanMutationOutbox.removePendingForBusinessId(reopened,
      'viktor-migrated-plan', owner: 'profile-a');
    expect(await PlanMutationOutbox.load(reopened), isEmpty);
  });

  test('web IndexedDB migrates existing captures and survives reload', () async {
    final legacy = RecordMutationOutbox.newHighlanderStartItem(
      businessId: 'web-legacy-capture',
      runningFields: <String, dynamic>{
        'record_id': 'web-legacy-capture',
        'title': 'SNAP ADD SIN Questions',
        'status': 'running',
      },
    );
    SharedPreferences.setMockInitialValues(<String, Object>{
      'record_mutation_outbox_v1': jsonEncode([legacy]),
    });
    final prefs = await SharedPreferences.getInstance();

    final first = await RecordMutationOutbox.load(prefs);
    expect(first, hasLength(1));
    expect(first.single['businessId'], 'web-legacy-capture');
    // Legacy data may only be removed after IndexedDB has committed.
    expect(prefs.getString('record_mutation_outbox_v1'), isNull);

    await RecordMutationOutbox.enqueue(
      prefs,
      RecordMutationOutbox.newHighlanderStartItem(
        businessId: 'web-new-capture',
        runningFields: <String, dynamic>{
          'record_id': 'web-new-capture',
          'user_id': 'web-owner-fixture',
          'title': 'AGE Solutions SRP Help',
          'status': 'running',
        },
      ),
    );
    await RecordMutationOutbox.enqueue(
      prefs,
      RecordMutationOutbox.newHighlanderStartItem(
        businessId: 'web-new-capture',
        runningFields: <String, dynamic>{
          'record_id': 'web-new-capture',
          'user_id': 'web-owner-fixture',
          'title': 'AGE Solutions SRP Help',
          'status': 'running',
        },
      ),
    );

    final durableState = await WebRecordJournal.readRecordQueueState();
    expect(durableState.migrated, isTrue);
    final durableRaw = durableState.raw;
    expect(durableRaw, isNotNull);
    expect((jsonDecode(durableRaw!) as List), hasLength(2));
    final reopenedPrefs = await SharedPreferences.getInstance();
    final after = await RecordMutationOutbox.load(reopenedPrefs);
    expect(after.map((e) => e['businessId']), [
      'web-legacy-capture',
      'web-new-capture',
    ]);

    const draftKey = 'test-record-journal-draft';
    expect(await WebRecordJournal.writeDraft(draftKey, 'AGE Solutions SRP Help'), isTrue);
    expect(await WebRecordJournal.readDraft(draftKey), 'AGE Solutions SRP Help');
    expect(await WebRecordJournal.writeDraft(draftKey, ''), isTrue);
    expect(await WebRecordJournal.readDraft(draftKey), isNull);

    // An earlier-tab version can write another legacy value after migration.
    // The marker is not a receipt for this new value. Never silently delete it.
    final laterLegacy = jsonEncode([RecordMutationOutbox.newRecordCreateItem(
      businessId: 'legacy-after-marker',
      fields: {'record_id': 'legacy-after-marker', 'title': 'Recovery fixture'},
    )]);
    await prefs.setString('record_mutation_outbox_v1', laterLegacy);
    final stillActive = await RecordMutationOutbox.load(prefs);
    expect(stillActive, hasLength(2));
    expect(prefs.getString('record_mutation_outbox_v1'), laterLegacy);
    await prefs.remove('record_mutation_outbox_v1');
  });
  testWidgets('timeline paints the restored owner snapshot before network reply',
      (tester) async {
    const owner = 'visual-reload-fixture';
    const title = 'Saved timeline entry';
    final day = DateTime(2026, 12, 18);
    final start = DateTime(2026, 12, 18, 12).toUtc();
    final pendingRead = Completer<void>();
    final db = DatabaseService.instance;
    final focus = FocusNode();
    addTearDown(() {
      focus.dispose();
      if (!pendingRead.isCompleted) pendingRead.complete();
      db.debugResetRecordBrainTestHarness();
    });

    await tester.runAsync(() async {
      SharedPreferences.setMockInitialValues(<String, Object>{});
      final raw = jsonEncode([{
        'id': 'reloadrow000001',
        'record_id': 'reload-record-visible',
        'user_id': owner,
        'title': title,
        'start_time': start.toIso8601String(),
        'end_time': start.add(const Duration(minutes: 15)).toIso8601String(),
        'status': 'completed',
      }]);
      expect(await WebRecordJournal.writeRecordsSnapshot(
        'cache_records_flat_v1_$owner', raw,
      ), isTrue);
      db.debugResetRecordBrainTestHarness();
      db.debugActivateRecordBrainTestHarness(userId: owner, categories: []);
      unawaited(lifeOsPrioritizeForegroundSnapshot(
        connectRealtime: () async {},
        pullSnapshot: () => pendingRead.future,
        drainOutbox: () async {},
      ));
      // Exercise the real early display path before durable mutation restore.
      WebRecordJournal.startupRecoveryPending = true;
      addTearDown(() => WebRecordJournal.startupRecoveryPending = false);
      await db.bootstrapTimelineRecordsCacheFromPrefsAtBoot(
        criticalOnly: true, restorePending: false,
      );
    });

    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: TimelineDayCardList(
          date: day,
          dateKey: '2026-12-18',
          isFutureDate: false,
          isActive: true,
          showStatsView: false,
          rules: const [],
          onStop: (_) async {},
          onDelete: (_) async {},
          onEdit: (_) {},
          titleFocus: focus,
        ),
      ),
    ));
    await tester.pump();
    expect(pendingRead.isCompleted, isFalse);
    expect(find.text(title), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  test('morning check-in OFF persists in IndexedDB without localStorage writes', () async {
    final key = MorningStartPreference.deviceKey;
    await WebRecordJournal.writePreferenceBool(key, null);
    SharedPreferences.setMockInitialValues(<String, Object>{});

    expect(await MorningStartPreference.isEnabled(null), isTrue);
    await MorningStartPreference.setEnabled(null, false);
    expect(await WebRecordJournal.readPreferenceBool(key), isFalse);
    expect(await MorningStartPreference.isEnabled(null), isFalse);
    // Simulate fresh browser session with a new SharedPreferences instance.
    SharedPreferences.setMockInitialValues(<String, Object>{});
    expect(await MorningStartPreference.isEnabled('another-account'), isFalse);
    await MorningStartPreference.setEnabled(null, true);
    expect(await WebRecordJournal.readPreferenceBool(key), isTrue);
    await WebRecordJournal.writePreferenceBool(key, null);
  });

  test('morning prompt migrates legacy OFF then no longer depends on localStorage', () async {
    final key = MorningStartPreference.deviceKey;
    await WebRecordJournal.writePreferenceBool(key, null);
    SharedPreferences.setMockInitialValues(<String, Object>{
      'lifeos.morning_start.old-profile.enabled': false,
    });
    expect(await MorningStartPreference.isEnabled('new-profile'), isFalse);
    expect(await WebRecordJournal.readPreferenceBool(key), isFalse);

    // A stale or malformed browser cache cannot turn a persisted OFF back ON.
    SharedPreferences.setMockInitialValues(<String, Object>{
      'lifeos.morning_start.enabled.v2': 'corrupted-not-bool',
    });
    expect(await MorningStartPreference.isEnabled(null), isFalse);
    await MorningStartPreference.setEnabled(null, true);
    expect(await MorningStartPreference.isEnabled(null), isTrue);
    await WebRecordJournal.writePreferenceBool(key, null);
  });

  testWidgets('real Start button durably closes predecessor while only plan recovery is pending',
      (tester) async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = (await tester.runAsync(() async {
      // Open actual IndexedDB outside Flutter's fake clock; startup tests
      // must not introduce their own artificial journal-open timeout.
      await WebRecordJournal.readRaw();
      await WebRecordJournal.readPlanRaw();
      return SharedPreferences.getInstance();
    }))!;
    final db = DatabaseService.instance;
    const owner = 'web-start-lane-owner';
    const predecessor = 'web-start-lane-predecessor';
    const successor = 'web-start-lane-successor';
    final boundary = DateTime.utc(2026, 12, 23, 16, 2, 14, 321);
    db.debugResetRecordBrainTestHarness();
    db.debugActivateRecordBrainTestHarness(userId: owner, categories: []);
    // All network dispatch is deliberately disabled in this browser test.
    final previousAuthPaused = db.offlineSync.authPaused;
    db.offlineSync.authPaused = true;
    WebRecordJournal.startupRecoveryPending = true;
    addTearDown(() {
      WebRecordJournal.startupRecoveryPending = false;
      db.offlineSync.authPaused = previousAuthPaused;
      db.debugResetRecordBrainTestHarness();
    });
    db.debugSeedFlatRecordRowForTest({
      'id': 'startrow0000001',
      'record_id': predecessor,
      'user_id': owner,
      'title': 'Previous activity',
      'start_time': boundary.subtract(const Duration(minutes: 10)).toIso8601String(),
      'end_time': null,
      'status': 'running',
      'type': 'record',
    });
    // The records queue has recovered; the independent plan lane has not.
    WebRecordJournal.recordStartupRecoveryPending = false;
    final titleController = TextEditingController(text: 'Start lane fixture');
    final titleFocus = FocusNode();
    addTearDown(titleController.dispose);
    addTearDown(titleFocus.dispose);
    Future<String?> Function()? dispatchStart;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: TimelineHeaderControls(
        showStatsView: false,
        visibleDate: timelineLocalToday(),
        visibleIsFuture: false,
        titleController: titleController,
        titleFocus: titleFocus,
        onShowStatsViewChanged: (_) {},
        onStart: () {
          // Capture the actual Start dispatch. Execute it in runAsync
          // below so real IndexedDB callbacks are never driven by fake time.
          final title = titleController.text;
          dispatchStart = () => db.writeRecord('2026-12-23', title,
            explicitStartTime: boundary, stableCreateBusinessId: successor);
        },
        onPlan: () => fail('Start must not route to a plan'),
        onNewTaskForPastDate: () => fail('Start must not route to a past record'),
      )),
    ));
    await tester.tap(find.text(t(currentLocale.value, 'start_timer')));
    expect(dispatchStart, isNotNull);
    await tester.runAsync(() async {
      final start = dispatchStart!();
      // No disk or network round-trip is needed to project the handoff.
      expect(db.debugFlatRecordRowForTestKey(predecessor)?['end_time'],
          boundary.toIso8601String());
      expect(db.debugFlatRecordRowForTestKey(successor)?['status'], 'running');
      expect(await start.timeout(const Duration(seconds: 8)), successor);
      expect((await RecordMutationOutbox.load(prefs)).map((row) => row['businessId']),
          contains(successor));
      expect(WebRecordJournal.planStartupRecoveryPending, isTrue);
      await expectLater(
        PlanMutationOutbox.enqueue(prefs,
          PlanMutationOutbox.newPlanCreateItem(owner: owner,
            businessId: 'blocked-plan-lane',
            payload: {'plan_id': 'blocked-plan-lane', 'title': 'Not saved'})),
        throwsA(isA<StateError>()),
      );
      // A failure in the records journal still must roll back, not claim
      // success or stop the existing active record permanently.
      WebRecordJournal.recordStartupRecoveryPending = true;
      final blocked = await db.writeRecord('2026-12-23', 'Unsafe start',
          explicitStartTime: boundary.add(const Duration(minutes: 1)),
          stableCreateBusinessId: 'blocked-record-lane');
      expect(blocked, isNull);
      expect(db.debugFlatRecordRowForTestKey('blocked-record-lane'), isNull);
      expect(db.debugFlatRecordRowForTestKey(successor)?['status'], 'running');
      expect((await RecordMutationOutbox.load(prefs)).map((row) => row['businessId']),
          isNot(contains('blocked-record-lane')));
      for (final item in await RecordMutationOutbox.load(prefs)) {
        if (item['businessId'] == successor) {
          await RecordMutationOutbox.acknowledge(prefs, item['operationId'] as String);
        }
      }
    });
    await tester.pumpWidget(const SizedBox.shrink());
    expect(tester.takeException(), isNull);
  });

  test('actual plan journal recovery survives same-owner token rotation, not account change', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final db = DatabaseService.instance;
    const owner = 'webplanowner001';
    const otherOwner = 'webplanowner002';
    final pb = PocketBase('http://127.0.0.1:9');
    final previousPb = db.debugSwapPocketBaseForJournalTest(pb);
    String encode(Object value) =>
        base64Url.encode(utf8.encode(jsonEncode(value))).replaceAll('=', '');
    void saveAuth(String id, int revision) {
      final token = '${encode({'alg': 'HS256', 'typ': 'JWT'})}.'
          '${encode({'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000, 'revision': revision})}.fixture';
      pb.authStore.save(token, RecordModel.fromJson({'id': id}));
      expect(pb.authStore.isValid, isTrue);
    }
    db.debugResetRecordBrainTestHarness();
    db.debugActivateRecordBrainTestHarness(userId: owner, categories: []);
    // Exercise the real auth record ID, not the synthetic Brain owner bypass.
    DatabaseService.debugAuthUserIdForTests = null;
    WebRecordJournal.startupRecoveryPending = true;
    saveAuth(owner, 1);
    addTearDown(() {
      WebRecordJournal.startupRecoveryPending = false;
      pb.authStore.clear();
      db.debugSwapPocketBaseForJournalTest(previousPb);
      db.debugResetRecordBrainTestHarness();
    });
    final recovering = db.restorePendingPlanDeletionsAtBoot(reportJournalFailure: true);
    // Rotate after recovery captured its identity, before IndexedDB resolves.
    saveAuth(owner, 2);
    await recovering;
    final wrongOwner = db.restorePendingPlanDeletionsAtBoot(reportJournalFailure: true);
    saveAuth(otherOwner, 3);
    await expectLater(wrongOwner, throwsA(isA<StateError>()));
  });

}
