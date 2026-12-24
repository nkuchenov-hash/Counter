import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:counter/data/database_service.dart';
import 'package:counter/data/local_sync/offline_sync_state.dart';
import 'package:counter/features/profile/menu/life_os_sync_status_page.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:counter/data/local_sync/plan_mutation_outbox.dart';
import 'package:counter/data/pb_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:pocketbase/pocketbase.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_data;

void main() {
  test('late tag creation cannot contaminate the next account catalog', () async {
    SharedPreferences.setMockInitialValues({});
    final db = DatabaseService.instance;
    const a = 'testaccount0001', b = 'testaccount0002';
    Map<String, dynamic> profile(String id) => {'id': id, 'user_id': id};
    String token(String id) => '$id.${base64Url.encode(utf8.encode(jsonEncode({
      'exp': DateTime.now().add(const Duration(hours: 1)).millisecondsSinceEpoch ~/ 1000,
    })))}.unused';
    final dispatched = Completer<void>();
    final reply = Completer<http.Response>();
    http.Response ok(Object body) => http.Response(jsonEncode(body), 200);
    addTearDown(() { db.clearLocalStateOnSignOut(); db.debugResetRecordBrainTestHarness(); });
    await http.runWithClient(() async {
      await db.ensurePocketBaseReady(verifyReachability: false);
      void login(String id) {
        db.pocketBase.authStore.save(token(id), RecordModel.fromJson(profile(id)));
        db.debugActivateRecordBrainTestHarness(userId: id, categories: []);
      }
      login(a);
      await db.refreshTagCatalog();
      final pending = db.createTagForCurrentUser(name: 'A only', colorHex: '', iconKey: '');
      await dispatched.future;
      db.clearLocalStateOnSignOut();
      login(b);
      await db.refreshTagCatalog();
      expect(db.cachedUserTagsCatalog.map((tag) => tag.name), ['B only']);
      reply.complete(ok({'id': 'testtag00000001', 'tag_id': 1, 'name': 'A only', 'user_id': a}));
      expect(await pending, isNull);
      expect(db.cachedUserTagsCatalog.map((tag) => tag.name), ['B only']);
    }, () => MockClient((req) async {
      if (req.url.path == '/api/health') return ok({'code': 200, 'message': 'ok'});
      if (req.method == 'POST' && req.url.path.endsWith('/tags/records')) {
        expect((jsonDecode(req.body) as Map)['user_id'], a);
        dispatched.complete();
        return reply.future;
      }
      if (req.url.path.endsWith('/tags/records')) {
        final isB = req.url.queryParameters['filter']!.contains(b);
        final rows = isB ? [{'id': 'testtag00000002', 'tag_id': 1, 'name': 'B only', 'user_id': b}] : [];
        return ok({'items': rows, 'page': 1, 'perPage': 100, 'totalItems': rows.length, 'totalPages': 1});
      }
      fail('Unexpected tag fixture request: ${req.method} ${req.url.path}');
    }));
  });

  test('Android and Web Plans read can finish while Timeline history is held', () async {
    final records = Completer<void>();
    final shown = Completer<void>();
    final run = lifeOsReadForegroundRecordsAndPlans(
      readRecords: () => records.future,
      readPlans: () async { shown.complete(); },
    );
    await shown.future.timeout(const Duration(seconds: 1));
    expect(records.isCompleted, isFalse);
    records.complete();
    await run;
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
    final plans = File('lib/data/plan_service.dart').readAsStringSync();
    final start = plans.substring(plans.indexOf('Future<void> _startPlansRealtimeSubscriptionBody()'));
    expect(start, contains('if (_pbHttpBackoffActive) {\n        _schedulePlansRealtimeReconnectAfterFailure();'));
    expect(start, contains('unawaited(_catchUpPlansAfterSubscription(stillCurrent));'));
    expect(start, contains('await lifeOsReadPlansAfterSubscription('));
    expect(start, contains('_plansLastAppliedFetchSequence == previousSequence'));
    expect(start, contains('immediateLocal: true'));
    expect(start, isNot(contains('_fetchRecordsIntoCache')));
  });

  test('selected-day bounds include 23:59:59.500 even across a DST change', () {
    tz_data.initializeTimeZones();
    for (final (day, hours) in [(8, 23), (1, 25)]) {
      final month = hours == 23 ? 3 : 11;
      final (from, through) = planningDayUtcReadBounds(
        DateTime(2026, month, day), -5, 'America/New_York',
      );
      expect(through.difference(from).inHours, hours);
      final finalHalfSecond = DateTime.utc(2026, month, day + 1, hours == 23 ? 3 : 4, 59, 59, 500);
      expect(finalHalfSecond.isBefore(through), isTrue);
      expect(through.difference(finalHalfSecond), const Duration(milliseconds: 500));
    }
  });

  test('browser day distinguishes unknown, cached and verified empty', () {
    List<String>? visible(List<String>? result, List<String> warm) =>
        planningBrowserDayDisplay(
          scoped: result, canonical: const <String>[], warm: warm,
          fullVerified: false,
        );
    expect(visible(null, []), isNull); // cold day, stalled or failed GET
    expect(visible(null, ['stored today']), ['stored today']); // warm/error
    expect(visible(['confirmed today'], []), ['confirmed today']);
    expect(visible([], ['deleted remotely']), isEmpty); // authoritative zero
  });

  TestWidgetsFlutterBinding.ensureInitialized();

  test('diagnostics do not report synthetic failures as HTTP codes', () {
    final capture = SyncHttpFailureCapture();
    expect(capture.forOutcome(400), isNull);
    expect(capture.forOutcome(500), isNull);
    capture.observe(404);
    expect(capture.forOutcome(500), isNull);
    expect(capture.forOutcome(200), isNull);
    capture.observe(403);
    expect(capture.forOutcome(403), 403);
  });

  test('diagnostics retain actual failure through cooldown; reset invalidates old reporter', () {
    final diagnostics = SyncDiagnostics();
    addTearDown(diagnostics.dispose);
    var sameOwner = true;
    final report = diagnostics.reporter(() => sameOwner);
    report(SyncDiagnosticOperation.recordCreate, 400);
    final failure = diagnostics.latest;
    expect(failure?.operation.isRead, isFalse);
    expect(failure?.httpStatus, 400);
    diagnostics.updateCooldown(DateTime.now().add(const Duration(minutes: 2)));
    expect(diagnostics.latest, same(failure));
    sameOwner = false;
    report(SyncDiagnosticOperation.plansRead, 503);
    expect(diagnostics.latest, same(failure));
    diagnostics.resetSession();
    sameOwner = true;
    report(SyncDiagnosticOperation.plansRead, 503);
    expect(diagnostics.latest, isNull);
    expect(diagnostics.remainingCooldown, Duration.zero);
    diagnostics.reporter(() => true)(SyncDiagnosticOperation.plansRead, 0);
    expect(diagnostics.latest?.operation.isRead, isTrue);
    expect(diagnostics.latest?.httpStatus, isNull);
  });

  testWidgets('Android admin sync diagnostics page copies only allowed fields',
      (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.android;
    try {
      final locale = currentLocale.value;
      currentLocale.value = 'en';
      addTearDown(() => currentLocale.value = locale);
      final sync = OfflineSyncController()
        ..pendingCount = 85
        ..lastError = 'private text id=xyz';
      final diagnostics = SyncDiagnostics(clock: tester.binding.clock.now);
      addTearDown(sync.dispose);
      addTearDown(diagnostics.dispose);
      String? copied;
      final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
        if (call.method == 'Clipboard.setData') copied = call.arguments['text'] as String;
        return null;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(SystemChannels.platform, null));
      const baseKey = ValueKey('status');
      await tester.pumpWidget(MaterialApp(
        home: LifeOsSyncStatusPage(
          key: baseKey,
          testSync: sync,
          testDiagnostics: diagnostics,
          testAdmin: () => true,
        ),
      ));
      expect(find.text('No error observed this session.'), findsOneWidget);
      diagnostics.reporter(() => true)(SyncDiagnosticOperation.recordCreate, 400);
      await tester.pump();
      expect(find.text('Sync error'), findsOneWidget);
      final copy = find.text('Copy diagnostics');
      await tester.ensureVisible(copy);
      await tester.tap(copy);
      await tester.pump();
      expect(copied, matches(RegExp(
        r'^Phase: Sending\nOperation: Create record\nHTTP code: 400\nError time: [0-9:-]+ [0-9:]+ UTC$',
      )));
      expect(sync.pendingCount, 85);
      expect(sync.lastError, 'private text id=xyz');

      diagnostics.updateCooldown(tester.binding.clock.now().add(
        const Duration(seconds: 2),
      ));
      await tester.pump();
      expect(find.text('Retry cooldown remaining'), findsOneWidget);
      expect(find.text('2 s'), findsOneWidget);
      await tester.pump(const Duration(seconds: 3));
      expect(find.text('Retry cooldown remaining'), findsNothing);
      expect(find.text('400'), findsOneWidget);

      // Normal users and desktop must not receive the new card or a copy action.
      for (final (platform, admin) in [
        (TargetPlatform.android, false),
        (TargetPlatform.windows, true),
      ]) {
        debugDefaultTargetPlatformOverride = platform;
        await tester.pumpWidget(MaterialApp(
          home: LifeOsSyncStatusPage(
            key: ValueKey(platform.name + admin.toString()),
            testSync: sync,
            testDiagnostics: diagnostics,
            testAdmin: () => admin,
          ),
        ));
        expect(copy, findsNothing);
        expect(find.text('Last error'), findsNothing);
        expect(find.text('Pending changes'), findsOneWidget);
      }
      await tester.pumpWidget(const SizedBox.shrink());
    } finally {
      // Flutter checks this global before package:test's addTearDown callbacks.
      debugDefaultTargetPlatformOverride = null;
    }
  });

  test('pending Plans and Categories make progress while Records waits', () async {
    final records = Completer<void>();
    final plans = Completer<void>();
    final categories = Completer<void>();
    final drain = lifeOsDrainIndependentOutboxes(
      records: () => records.future,
      plans: () async { plans.complete(); },
      categories: () async { categories.complete(); },
    );
    await Future.wait([plans.future, categories.future])
        .timeout(const Duration(seconds: 1));
    expect(records.isCompleted, isFalse);
    records.complete();
    await drain;
  });

  test('a failed Records lane still starts the other lanes', () async {
    final calls = <String>[];
    await expectLater(lifeOsDrainIndependentOutboxes(
      records: () => throw StateError('records failure'),
      plans: () async { calls.add('plans'); },
      categories: () async { calls.add('categories'); },
    ), throwsStateError);
    expect(calls, ['plans', 'categories']);
  });

  test('foreground read bypasses a stalled handshake and write queue', () async {
    final handshake = Completer<void>();
    final pendingWrites = Completer<void>();
    final events = <String>[];
    await lifeOsPrioritizeForegroundSnapshot(
      realtimeGrace: Duration.zero,
      connectRealtime: () {
        events.add('realtime');
        return handshake.future;
      },
      pullSnapshot: () async => events.add('snapshot'),
      drainOutbox: () {
        events.add('outbox');
        return pendingWrites.future;
      },
    );
    expect(events, ['realtime', 'snapshot', 'outbox']);
    expect(handshake.isCompleted, isFalse);
    expect(pendingWrites.isCompleted, isFalse);
    handshake.complete();
    pendingWrites.complete();
  });

  test('foreground snapshot failure does not discard the outgoing queue', () async {
    var drainStarted = false;
    await expectLater(lifeOsPrioritizeForegroundSnapshot(
      connectRealtime: () async {},
      pullSnapshot: () async => throw StateError('read offline'),
      drainOutbox: () async { drainStarted = true; },
    ), throwsStateError);
    expect(drainStarted, isTrue);
  });

  test('stale acknowledgement cannot delete a newer plan edit', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final prefs = await SharedPreferences.getInstance();
    final first = await PlanMutationOutbox.enqueue(
      prefs,
      PlanMutationOutbox.newPlanUpdateItem(
        owner: 'profile-a',
        businessId: 'plan-1',
        originalQueryId: 'plan-1',
        patchFields: <String, dynamic>{'title': 'First'},
      ),
    );
    final latest = await PlanMutationOutbox.enqueue(
      prefs,
      PlanMutationOutbox.newPlanUpdateItem(
        owner: 'profile-a',
        businessId: 'plan-1',
        originalQueryId: 'plan-1',
        patchFields: <String, dynamic>{'title': 'Latest'},
      ),
    );

    expect(await PlanMutationOutbox.acknowledge(prefs, first), isFalse);
    var queue = await PlanMutationOutbox.load(prefs);
    expect(queue, hasLength(1));
    expect((queue.single['payload'] as Map)['title'], 'Latest');

    expect(await PlanMutationOutbox.acknowledge(prefs, latest), isTrue);
    queue = await PlanMutationOutbox.load(prefs);
    expect(queue, isEmpty);
  });

  test('plan create and update stage outbox before PocketBase network', () {
    final service = File('lib/data/plan_service.dart').readAsStringSync();
    final outbox = File(
      'lib/data/plans/plan_outbox_helpers.dart',
    ).readAsStringSync();
    final createStart = service.indexOf('Future<bool> _addPlanningTaskPocket');
    final createStage = service.indexOf(
      'await _enqueuePlanCreateMutation(',
      createStart,
    );
    final createPost = service.indexOf('.create(body: body)', createStart);
    expect(createStage, greaterThan(createStart));
    expect(createStage, lessThan(createPost));

    final updateStart = service.indexOf('Future<bool> updatePlanningTask(');
    final updateStage = service.indexOf(
      'await _stagePlanUpdateWriteAhead(',
      updateStart,
    );
    final updateDispatch = service.indexOf(
      '_requestPlanMutationDrain()',
      updateStage,
    );
    expect(updateStage, greaterThan(updateStart));
    expect(updateStage, lessThan(updateDispatch));
    expect(
      File('lib/data/plans/plan_outbox_drain.dart').readAsStringSync(),
      contains('await _acknowledgePlanMutation(receipt)'),
    );
    expect(outbox, isNot(contains('await _pbTagRecordIdsFromTags(tags);')));
  });

  test('Notes blank create remains durable without weakening Plans validation', () {
    final notesSource = File(
      'lib/data/plans/notes_brain_helpers.dart',
    ).readAsStringSync();
    final planSource = File('lib/data/plan_service.dart').readAsStringSync();

    expect(
      notesSource,
      contains(
        "const String _notesBlankTitlePersistenceSentinel = '\\u2060';",
      ),
    );
    expect(
      notesSource,
      contains('title: _notesPersistenceTitle(trimmedTitle),'),
    );
    expect(
      notesSource,
      contains('onCreateStaged: () {'),
    );

    expect(planSource, contains('if (titleTrimmed.isEmpty)'));
    expect(planSource, contains('ADD_PLAN: blocked — empty title'));
  });

  test('Notes reconcile optimistic ids and never project title sentinel', () {
    final source = File(
      'lib/data/plans/notes_brain_helpers.dart',
    ).readAsStringSync();

    expect(source, contains('_findCachedNoteTaskForEdit'));
    expect(source, contains("key.startsWith('optimistic-')"));
    expect(
      source,
      contains('planBusinessId: businessId.isEmpty ? null : businessId,'),
    );
    expect(source, contains('final visibleTitle = _notesVisibleTitle('));
    expect(
      source,
      contains('notesPlain: doc.toPlainText(title: visibleTitle),'),
    );
    expect(
      source,
      contains('title: _notesPersistenceTitle(visibleTitle),'),
    );
    expect(
      source,
      contains('staged.complete(sameSession() ? optimisticId : null)'),
    );
  });

  test(
    'realtime is push-first and plan events do not perform tag HTTP fetch',
    () {
      final service =
          File('lib/data/plans/plan_stream_helpers.dart').readAsStringSync();
      final handlerStart = service.indexOf('void _onPbPlansSubscriptionEvent(');
      final handlerEnd = service.indexOf(
        'int beginNotesEditorSession()',
        handlerStart,
      );
      final handler = service.substring(handlerStart, handlerEnd);
      expect(handler, isNot(contains('_fetchPlanAndListTagCatalog')));
      expect(handler, contains('pocketTagCatalog: _userTagsCatalogCache'));

      final core = File('lib/data/db_core.dart').readAsStringSync().replaceAll('\r\n', '\n');
      final foregroundStart = core.indexOf(
        'Future<void> refreshForegroundData()',
      );
      final foregroundEnd = core.indexOf(
        'Future<void> flushPendingLocalMutations()',
        foregroundStart,
      );
      final foreground = core.substring(foregroundStart, foregroundEnd);
      expect(
        foreground.indexOf('_startRecordsRealtimeSubscription()'),
        lessThan(
          foreground.indexOf('_fetchRecordsIntoCache(forceNetwork: true)'),
        ),
      );
      expect(foreground, isNot(contains('Timer.periodic')));
      // The unrecovered Web journal may permit an authenticated read-only
      // catch-up, but must return before establishing the mutating
      // reconciliation and outbox-drain path.
      expect(foreground, contains('await _refreshWebWhileJournalRecovers(sameOwner);\n      return;'));
      final recovery = File('lib/data/web_startup_recovery.dart').readAsStringSync().replaceAll('\r\n', '\n');
      expect(recovery, allOf(contains('await _readWebRecordsDuringJournalRecovery(sameOwner);\n      return;'),
        contains('WebRecordJournal.recordStartupRecoveryPending &&'), contains('WebRecordJournal.planStartupRecoveryPending'),
        contains('if (sameOwner()) await flushPendingRecordMutations()'), contains('if (sameOwner()) await flushPendingPlanMutations()')));
      final readOnly = recovery.substring(
        recovery.indexOf('Future<void> _readWebRecordsDuringJournalRecovery('),
        recovery.indexOf('void _publishWebReadOnlyRecords('),
      );
      expect(readOnly, allOf(contains('_fetchRecordsIntoCache(forceNetwork: true)'), contains('_startRecordsRealtimeSubscription()'), contains('drainOutbox: () async {}')));
      expect(readOnly, isNot(contains('flushPendingLocalMutations')));
      expect(readOnly, isNot(contains('_reconcileDuplicatePrimaryRunningRecords')));

      final catalogs = File(
        'lib/data/realtime/catalog_realtime.dart',
      ).readAsStringSync();
      expect(catalogs, contains('PbCollections.categories'));
      expect(catalogs, contains('PbCollections.tags'));
      expect(catalogs, contains('PbCollections.profiles'));
      expect(catalogs, isNot(contains('Timer.periodic')));
    },
  );

  test('realtime keeps registered bridges across SDK reconnects', () {
    final core = File('lib/data/db_core.dart').readAsStringSync();
    final guardStart = core.indexOf('void _attachPocketBaseRealtimeGuards()');
    final guardEnd = core.indexOf(
      'bool _isRealtimeEndpointUnavailableError',
      guardStart,
    );
    final guard = core.substring(guardStart, guardEnd);
    expect(guard, contains('sdk autoreconnect active'));
    expect(guard, isNot(contains('_scheduleRecordsRealtimeReconnectAfterFailure')));
    expect(guard, isNot(contains('_schedulePlansRealtimeReconnectAfterFailure')));
    expect(guard, isNot(contains('_scheduleCatalogRealtimeReconnectAfterFailure')));

    final foregroundStart = core.indexOf('Future<void> _refreshForegroundDataBody()');
    final foregroundEnd = core.indexOf(
      'Future<void> flushPendingLocalMutations()',
      foregroundStart,
    );
    final foreground = core.substring(foregroundStart, foregroundEnd);
    expect(foreground, contains('final realtimeBridgesRegistered ='));
    expect(foreground, contains('_recordsRealtimeUnsubscribe != null'));
    expect(foreground, contains('_plansRealtimeUnsubscribe != null'));
    expect(foreground, contains('_categoriesRealtimeUnsubscribe != null'));
    expect(foreground, contains('_tagsRealtimeUnsubscribe != null'));
    expect(foreground, contains('_profileRealtimeUnsubscribe != null'));
    expect(foreground, contains('if (!realtimeBridgesRegistered)'));

    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('pocketbase: ^0.23.3'));
  });

  test('realtime transport gaps converge through PB_CONNECT without polling', () {
    final realtime = File(
      'lib/data/records/record_realtime.dart',
    ).readAsStringSync();
    final core = File('lib/data/db_core.dart').readAsStringSync();

    expect(realtime, contains("'PB_CONNECT'"));
    expect(realtime, contains('_realtimeTransportGapDetected = true;'));
    expect(realtime, contains('_onPocketBaseRealtimeConnect'));
    expect(realtime, contains('_scheduleRealtimeGapCatchUp()'));
    expect(realtime, contains('refreshForegroundData()'));
    expect(realtime, contains('authoritative catch-up armed'));
    expect(realtime, isNot(contains('Timer.periodic')));

    final refreshStart = core.indexOf(
      'Future<void> _refreshForegroundDataBody() async',
    );
    final refreshEnd = core.indexOf(
      'Future<void> flushPendingLocalMutations()',
      refreshStart,
    );
    expect(refreshStart, greaterThanOrEqualTo(0));
    expect(refreshEnd, greaterThan(refreshStart));
    final refresh = core.substring(refreshStart, refreshEnd);

    expect(refresh, contains('_fetchRecordsIntoCache(forceNetwork: true)'));
    expect(refresh, contains('_reconcileDuplicatePrimaryRunningRecords()'));
    expect(refresh, contains('_ensureAllPlansUserCacheFresh(force: true)'));
    expect(refresh, contains('_loadPlanningTasksForToday()'));
    expect(refresh, contains('_loadRulesFromNoco()'));
    expect(refresh, contains('flushPendingLocalMutations()'));
    expect(refresh, isNot(contains('Timer.periodic')));
  });

  test('late plans full-list response preserves newer SSE changes', () {
    final plans =
        File('lib/data/plans/plan_stream_helpers.dart').readAsStringSync();
    final cache = File('lib/data/plans/plan_cache_helpers.dart')
        .readAsStringSync();
    expect(cache, contains('_plansFullFetchesInFlight++'));
    expect(plans, contains('_plansRealtimeDuringFullFetch[task.planRowIdForBackend] = task;'));
    expect(plans, contains('_plansRealtimeDuringFullFetch[id] = null;'));
    expect(cache, contains('for (final change in _plansRealtimeDuringFullFetch.entries)'));
    expect(cache, contains('_upsertPlanInUserCache(change.value!)'));
    expect(cache, contains('_removePlanFromUserCache(change.key)'));
    expect(cache, contains('_plansFullFetchesInFlight--'));
    expect(cache, contains('_plansRealtimeDuringFullFetch.clear()'));
  });

  test('overlapping REST responses cannot roll back newer snapshots', () {
    final records = File('lib/data/record_service.dart').readAsStringSync();
    final recordRealtime =
        File('lib/data/records/record_realtime.dart').readAsStringSync();
    final plans = File('lib/data/plans/plan_cache_helpers.dart')
        .readAsStringSync();

    expect(recordRealtime, contains('int _recordsNetworkFetchSequence = 0;'));
    expect(recordRealtime, contains('int _recordsLastAppliedFetchSequence = 0;'));
    expect(records, contains('requestSequence = ++_recordsNetworkFetchSequence'));
    expect(records, contains('requestSequence < _recordsLastAppliedFetchSequence'));
    expect(records, contains('_recordsLastAppliedFetchSequence = requestSequence'));
    expect(records, contains('currentProfileId != pid'));
    // A valid authenticated empty REST list must remove remote-deleted rows.
    expect(records, contains('!_pb.authStore.isValid'));

    expect(plans, contains('int _plansNetworkFetchSequence = 0;'));
    expect(plans, contains('int _plansLastAppliedFetchSequence = 0;'));
    expect(plans, contains('requestSequence = ++_plansNetworkFetchSequence'));
    expect(plans, contains('requestSequence < _plansLastAppliedFetchSequence'));
    expect(plans, contains('_plansLastAppliedFetchSequence = requestSequence'));
    expect(plans, contains('currentProfileId == fetchProfileId'));
    expect(plans, contains('_recordsSessionGeneration == sessionGeneration'));
    expect(plans, contains('if (!stillCurrent() ||'));
  });

  test('timeline stream observes record metadata revisions', () {
    final source = File('lib/data/records/record_cache_helpers.dart')
        .readAsStringSync();
    final start = source.indexOf(
      'String _timelineRecordsStreamDistinctSignature(',
    );
    final end = source.indexOf('debugTimelineRecordsStreamSignatureForDay(', start);
    expect(start, greaterThanOrEqualTo(0));
    expect(end, greaterThan(start));
    expect(source.substring(start, end), contains("r['updated']"));
  });

  test('visible Timeline repaints directly on PocketBase cache mutation', () {
    final timeline = File('lib/features/timeline/timeline_view.dart')
        .readAsStringSync();
    final brain = File('lib/data/database_service.dart').readAsStringSync();
    final pageStart = timeline.indexOf('class _TimelinePageState');
    final page = timeline.substring(pageStart);

    expect(page, contains('DatabaseService.instance.timeUpdates.listen'));
    expect(page, contains('_attachLiveTimelineUpdates();'));
    expect(page, contains('if (mounted && widget.isActivePage) setState(() {});'));
    expect(page, contains('DatabaseService.instance.peekTimelineRecordsForDate'));
    expect(page, isNot(contains('_lastCoalescedRecords')));
    expect(page, isNot(contains('recordsStream(_visibleDate)')));
    expect(page, isNot(contains('addPostFrameCallback')));

    // Same-count edit updates and live inserts must also invalidate the
    // cached per-record display VM before notifying an already-open page.
    final emitStart = brain.indexOf('void _emitTimelineRefreshRaw()');
    final emitEnd = brain.indexOf('Future<T> _runBatchedRecordCacheTimelineNotify', emitStart);
    expect(emitStart, greaterThanOrEqualTo(0));
    expect(emitEnd, greaterThan(emitStart));
    expect(brain.substring(emitStart, emitEnd),
        contains('_markTimelineDayIndexDirty();'));
    expect(brain.substring(emitStart, emitEnd),
        contains('_timeUpdateController.add(null);'));
  });

  test('late records full-list response preserves newer SSE changes', () {
    final records = File('lib/data/record_service.dart').readAsStringSync();
    final realtime =
        File('lib/data/records/record_realtime.dart').readAsStringSync();
    expect(records, contains('_recordsFullFetchesInFlight++'));
    expect(records, contains('_replayRecordRealtimeOverFetchedSnapshot(changeSequence, fetchOwner)'));
    expect(records, contains('_recordsFullFetchesInFlight--'));
    expect(records, contains('_recordsRealtimeDuringFullFetch.clear()'));
    expect(realtime, contains('_recordsRealtimeDuringFullFetch[id] = ('));
    expect(realtime, contains('_rememberConfirmedRecordChange(id, null);'));
    expect(realtime, contains('suppressTimelineNotify: true'));
  });

  test('repeated reconnects queue a second authoritative pull after in-flight refresh', () {
    final realtime =
        File('lib/data/records/record_realtime.dart').readAsStringSync();
    expect(realtime, contains('_realtimeGapCatchUpInFlight'));
    expect(realtime, contains('final earlierRefresh = _foregroundDataRefreshFuture;'));
    expect(realtime, contains('await earlierRefresh;'));
    expect(realtime, contains('await refreshForegroundData();'));
    expect(realtime, contains('if (_realtimeTransportGapDetected && _isInitialized'));
    expect(realtime, contains('delay: const Duration(seconds: 5)'));
    expect(realtime, isNot(contains('Timer.periodic')));
  });

  test('realtime gap guard ignores intentional PB_CONNECT-only transport', () {
    final realtime = File(
      'lib/data/records/record_realtime.dart',
    ).readAsStringSync();

    expect(realtime, contains("entry.key != 'PB_CONNECT'"));
    expect(realtime, contains('entry.value.isNotEmpty'));
    expect(realtime, contains('_cancelRealtimeRecoverySubscription()'));
    expect(realtime, contains('!_hasAuthenticatedUserId || isPbRealtimeUnavailable'));
  });

  test('open Timeline stays live without navigation, polling, or false empty', () {
    final cache = File(
      'lib/data/records/record_cache_helpers.dart',
    ).readAsStringSync();
    final timeline = File(
      'lib/features/timeline/timeline_day_page.dart',
    ).readAsStringSync();

    expect(cache, contains('if (!isReady()) return null;'));
    expect(cache, contains('await for (final _ in timeUpdates)'));
    expect(cache, contains('if (next == null)'));
    expect(cache, contains('continue;'));

    final activeStart = cache.indexOf(
      'Stream<Map<String, dynamic>?> get activeRecordLiveStream async*',
    );
    expect(activeStart, greaterThanOrEqualTo(0));
    final activeBody = cache.substring(activeStart);
    expect(activeBody, contains('await for (final _ in timeUpdates)'));
    expect(activeBody, isNot(contains('Future.delayed')));
    expect(activeBody, isNot(contains('Timer.periodic')));
    expect(timeline, contains('activeRecordLiveStream.listen'));
    expect(timeline, isNot(contains('activeRecordStream.listen')));

    expect(timeline, contains('!db.recordsSnapshotReadyForDisplay'));
    expect(timeline, contains('return const AppLoading();'));
  });

  test('browser companion uses PocketBase realtime instead of 15-second polling', () {
    final popup = File('browser_extension/popup.js').readAsStringSync();
    final worker = File(
      'browser_extension/service_worker.js',
    ).readAsStringSync();
    final manifest = File('browser_extension/manifest.json').readAsStringSync();

    expect(popup, contains("const RECORDS_REALTIME_TOPIC = 'records/*';"));
    expect(popup, contains(r'new EventSource(`${config.baseUrl}/api/realtime`)'));
    expect(popup, contains("source.addEventListener('PB_CONNECT'"));
    expect(popup, contains('applyRecordRealtimeEvent'));
    expect(popup, isNot(contains('refreshHandle = setInterval')));

    expect(worker, contains("type === 'getLifeOsRealtimeConfig'"));
    expect(worker, contains("auth: readBySuffix('pb_auth')"));
    expect(worker, contains("const POCKETBASE_BASE = '$kPocketBaseProductionUrl';"));

    expect(manifest, contains('"$kPocketBaseProductionUrl/*"'));
    expect(manifest, contains('connect-src \'self\' $kPocketBaseProductionUrl'));
  });

  test('Plan create cannot POST without a durable recovery receipt', () {
    final source = File('lib/data/plan_service.dart').readAsStringSync();
    final create = source.substring(
      source.indexOf('Future<bool> _addPlanningTaskPocket('),
      source.indexOf('Future<bool> addPlanningTask(',
          source.indexOf('Future<bool> _addPlanningTaskPocket(')),
    );
    final stage = create.indexOf('final writeAheadReceipt =');
    final guard = create.indexOf('if (writeAheadReceipt == null)');
    final post = create.indexOf('.create(body: body)');
    expect(stage, greaterThanOrEqualTo(0));
    expect(guard, greaterThan(stage));
    expect(post, greaterThan(guard));
    expect(create.substring(guard, post),
        contains('_rejectUnstagedPlanCreate(optimisticId)'));
    final helper = File('lib/data/plans/plan_outbox_helpers.dart')
        .readAsStringSync();
    expect(helper, contains('bool _rejectUnstagedPlanCreate('));
    expect(helper, contains('clearOptimisticPlanningForPlanRow(optimisticId)'));
    expect(helper, contains('return false;'));
  });

  test('Rejected queued plan create remains durable instead of vanishing', () {
    final source = File('lib/data/plans/plan_outbox_helpers.dart')
        .readAsStringSync();
    final start = source.indexOf(
        'if (kind == PlanMutationOutbox.kindPlanCreate)');
    final end = source.indexOf(
        'if (kind == PlanMutationOutbox.kindPlanUpdate)', start);
    expect(start, greaterThanOrEqualTo(0));
    expect(end, greaterThan(start));
    final createReplay = source.substring(start, end);
    final clientCatch = createReplay.substring(
      createReplay.lastIndexOf('on ClientException catch'),
      createReplay.indexOf('} catch (e) {',
          createReplay.lastIndexOf('on ClientException catch')),
    );
    expect(clientCatch, contains('fail('));
    final errorHandler = source.substring(
      source.indexOf('void fail(String error) {'),
      source.indexOf('bool active()'),
    );
    expect(errorHandler, contains('onFailure(error)'));
    expect(errorHandler, contains('offlineSync.setLastError(error)'));
    final drain = File('lib/data/plans/plan_outbox_drain.dart').readAsStringSync();
    expect(drain, contains('PlanMutationOutbox.markRetryIfCurrent('));
    expect(drain, contains("lastError: replayError ?? 'sync_failed'"));
    expect(clientCatch, contains('return false;'));
    expect(clientCatch, isNot(contains('return true;')));
  });

  test('Pending writes retry automatically and Viktor hides storage details', () {
    final shell = File('lib/app/shell/shared/shell_lifecycle.dart')
        .readAsStringSync();
    final manager = File('lib/data/local_sync/sync_manager.dart')
        .readAsStringSync();
    final executor = File('lib/data/ai/viktor_executor.dart')
        .readAsStringSync();
    final status = executor.substring(
        executor.indexOf('String _creationReceipt('),
        executor.indexOf('Future<ViktorBulkPreview> _planBulk('));
    expect(shell, contains('SyncManager.instance.attachIfNeeded()'));
    expect(manager, contains('_stalledDrainAttempts'));
    expect(manager, contains('db.flushPendingLocalMutations()'));
    expect(manager, contains('_schedulePendingDrain(delay: stalled'));
    expect(status, contains('отображение пока не подтверждено'));
    expect(status, contains(r'План «$name» добавлен на $day.'));
    expect(status, isNot(contains('PocketBase')));
  });



  test('Viktor only POSTs valid category relations; queues legacy keys', () {
    final source = File('lib/data/plan_service.dart').readAsStringSync();
    final method = source.substring(
      source.indexOf('Future<bool> addPlanningTask('),
      source.indexOf('Map<String, dynamic> _scalarPatchBodyForPlanningRow('),
    );
    expect(method, contains('resolvePlanCategoryRelationForCreate(catRule)'));
    final categoryLookup = File('lib/data/categories/category_lookup.dart')
        .readAsStringSync();
    expect(categoryLookup, contains('_resolveCategoryRowIdForPb(rule)'));
    expect(categoryLookup, contains('_fetchPbCategorySysIdByCategoryIdField('));
    expect(categoryLookup, contains('resolveQueuedPlanCreateCategory('));
    final replay = File('lib/data/plans/plan_outbox_helpers.dart')
        .readAsStringSync();
    expect(replay, contains('resolveQueuedPlanCreateCategory('));
    expect(replay, contains("body['category_id'] = category;"));
    expect(method, isNot(contains('catNocoSys')));
    expect(method, contains('allowDeferredCategoryRelation'));
    final create = source.substring(
        source.indexOf('Future<bool> _addPlanningTaskPocket('),
        source.indexOf('Future<bool> addPlanningTask('));
    expect(create, contains('if (!categoryRelationReady) return true;'));
    final resolver = File('lib/data/ai/viktor_executor.dart')
        .readAsStringSync();
    expect(resolver, contains('db.refreshCategoryRulesFromServer()'));
    expect(resolver, contains('createSingleDateOnlyPlan('));
  });

  test('Failed initial plan POST keeps durable write and honest receipt', () {
    final source = File('lib/data/plan_service.dart').readAsStringSync();
    final method = source.substring(
      source.indexOf('Future<bool> _addPlanningTaskPocket('),
      source.indexOf('Future<bool> addPlanningTask('),
    );
    final failure = method.substring(
      method.indexOf('on ClientException catch'),
      method.indexOf('} catch (e, st) {',
          method.indexOf('on ClientException catch')),
    );
    expect(failure, contains('offlineSync.setLastError('));
    expect(failure, contains('return false;'));
    expect(failure, isNot(contains('_acknowledgePlanMutation(')));
    final outbox = File('lib/data/local_sync/plan_mutation_outbox.dart')
        .readAsStringSync();
    expect(outbox, contains('if (!saved) {'));
    final receipts = File('lib/data/plans/plan_outbox_helpers.dart')
        .readAsStringSync();
    expect(receipts, contains('final queued = _hasPendingPlanMutationForBusinessId(clientPlanId)'));
    expect(receipts, contains('pendingSync: queued || (accepted && !confirmed)'));
    final executor = File('lib/data/ai/viktor_executor.dart')
        .readAsStringSync();
    expect(executor, contains(
        'if (!created.accepted && !created.pendingSync)'));
  });

  test('Selected day has independent owned-plan fallback and list errors surface', () {
    final plans = File('lib/data/plan_service.dart').readAsStringSync();
    final cache = File('lib/data/plans/plan_cache_helpers.dart')
        .readAsStringSync();
    final fetch = plans.substring(
      plans.indexOf('Future<List<PlanningTask>> _fetchPlanningTasksForDate('),
      plans.indexOf('/// Audit anchor:'));
    expect(fetch, contains('_fetchOwnedUntimedPlansForDay(targetDayStr)'));
    expect(cache, contains("initial_date_key = \"\$day\""));
    expect(cache, contains('PLANS_FULL_EXPAND_RETRY'));
    expect(cache, contains('PLANS_FULL_LIST_FETCH'));
    expect(cache, contains('_plansVerifiedAwaitingList.values'));
    expect(plans, contains('_rememberVerifiedPlanUntilListed(fromServer)'));
  });

  test('Viktor requires owned server readback and visible day before success', () {
    final outbox = File('lib/data/plans/plan_outbox_helpers.dart')
        .readAsStringSync();
    final cache = File('lib/data/plans/plan_cache_helpers.dart')
        .readAsStringSync();
    final dialogue = File('lib/data/ai/viktor_executor.dart')
        .readAsStringSync();
    expect(outbox, contains('_confirmAgentPlanOnRequestedDay(task, clientPlanId,'));
    expect(outbox, contains('verifyExactTime: preserveExplicitSchedule'));
    expect(outbox, contains('expected.startUtc != actual.startUtc'));
    expect(outbox, contains('expected.endUtc != actual.endUtc'));
    expect(outbox, contains('getFirstListItem(\'plan_id = "\$id" && user_id = "\$uid"\')'));
    expect(outbox, contains('planningDayTasksSnapshot(day)'));
    expect(outbox, contains("'initial_date_key': targetDay"));
    expect(cache, contains('preserveLocalConfirmedPlansInSnapshot('));
    expect(cache, contains('_plansLocalCommitsDuringFullFetch.values'));
    expect(cache, contains('_plansVerifiedAwaitingList.values'));
    expect(dialogue, contains('отображение пока не подтверждено'));
  });

  test('Viktor direct POST and queued replay never race for a new plan', () {
    final plan = File('lib/data/plan_service.dart').readAsStringSync();
    final replay = File('lib/data/plans/plan_outbox_drain.dart')
        .readAsStringSync();
    final direct = plan.substring(
      plan.indexOf('Future<bool> _addPlanningTaskPocket('),
      plan.indexOf('Future<bool> addPlanningTask('),
    );
    final lock = direct.indexOf('_directPlanCreatesInFlight.add(inFlightKey)');
    final enqueue = direct.indexOf('final writeAheadReceipt =');
    final release = direct.indexOf('_directPlanCreatesInFlight.remove(inFlightKey)');
    expect(lock, greaterThanOrEqualTo(0));
    expect(enqueue, greaterThan(lock));
    expect(release, greaterThan(enqueue));
    expect(replay, contains('_directPlanCreatesInFlight.contains((sessionOwner, receipt.businessId))'));
    final barrier = replay.indexOf('_directPlanCreatesInFlight.contains((sessionOwner, receipt.businessId))');
    expect(replay.substring(barrier, replay.indexOf('String? replayError', barrier)),
        contains('return false;'));
    expect(replay, contains('PlanMutationOutbox.replayIndependent('));
    final chat = File('lib/features/viktor/viktor_chat_page.dart')
        .readAsStringSync();
    final send = chat.substring(chat.indexOf('Future<void> _send() async {'));
    expect(send.indexOf('structuredChores == null && !_settingsReady'),
        greaterThan(send.indexOf('independentDateOnlyPlan(input, profileToday)')));
    expect(send, contains('carryForward == null'));
    expect(send, contains('ViktorDateScope.narratedChoreBatch('));
    final composer = File('lib/features/viktor/viktor_composer.dart')
        .readAsStringSync();
    expect(composer, contains('bool _canSubmitWithoutAiSettings('));
    expect(composer, contains('!_canSubmitWithoutAiSettings(_controller.text)'));
    expect(composer, contains('_canSubmitWithoutAiSettings(value.text)'));
  });

  test('Viktor one-date plan does not double preview or reload the day', () {
    final ui = File('lib/features/viktor/viktor_dialogue_ui_state.dart')
        .readAsStringSync();
    final start = ui.indexOf(
        'Future<void> _createIndependentDateOnlyPlan(');
    final end = ui.indexOf('bool _showCorrectedScheduleDraft(', start);
    expect(start, greaterThanOrEqualTo(0));
    expect(end, greaterThan(start));
    final fastUi = ui.substring(start, end);
    expect(fastUi, contains('executor.createSingleDateOnlyPlan('));
    expect(fastUi, isNot(contains('executor.describe(')));
    expect(fastUi, isNot(contains('executor.apply(')));

    final executor = File('lib/data/ai/viktor_executor.dart')
        .readAsStringSync();
    final begin = executor.indexOf('Future<String> createSingleDateOnlyPlan(');
    final finish = executor.indexOf('Future<String> apply(', begin);
    expect(begin, greaterThanOrEqualTo(0));
    expect(finish, greaterThan(begin));
    final direct = executor.substring(begin, finish);
    expect(direct, contains('_checkScope(batch, day)'));
    expect(direct, contains('_existingPlan(action)'));
    expect(direct, contains('_createPlan(action, null)'));
    expect(direct, isNot(contains('describe(batch,')));
    expect(direct, isNot(contains('apply(batch,')));
    expect(direct, isNot(contains('getPlanningTasksForWallDate(')));
    expect(executor, isNot(contains('canSave: (rule) =>')));
  });


  test('Agent safely queues unresolved category without invalid POST', () {
    final plans = File('lib/data/plan_service.dart').readAsStringSync();
    final create = plans.substring(
        plans.indexOf('Future<bool> _addPlanningTaskPocket('),
        plans.indexOf('Future<bool> addPlanningTask('));
    final enqueue = create.indexOf('_enqueuePlanCreateMutation(');
    final staged = create.indexOf('if (!categoryRelationReady) return true;');
    final post = create.indexOf('.create(body: body)');
    expect(enqueue, greaterThanOrEqualTo(0));
    expect(staged, greaterThan(enqueue));
    expect(post, greaterThan(staged),
        reason: 'Cannot POST a category business slug as a PB relation');
    final add = plans.substring(plans.indexOf('Future<bool> addPlanningTask('),
        plans.indexOf('/// Flat `plans` scalar PATCH map'));
    expect(add, contains('allowDeferredCategoryRelation = false'));
    expect(add, contains('categoryRelationIdForPlanCreate(catRule.id)'));
    expect(add, contains('categoryRelationReady: categoryRelation != null'));
    final receipt = File('lib/data/plans/plan_outbox_helpers.dart')
        .readAsStringSync();
    expect(receipt, contains('allowDeferredCategoryRelation: true'));
    expect(receipt, contains('final queued = _hasPendingPlanMutationForBusinessId(clientPlanId)'));
    expect(receipt, contains('pendingSync: queued || (accepted && !confirmed)'));
  });


  test('pending writes retry after silent server recovery without Wi-Fi change', () {
    final manager =
        File('lib/data/local_sync/sync_manager.dart').readAsStringSync();
    expect(manager, contains('Timer? _offlineRecoveryTimer;'));
    expect(manager, contains('void _scheduleOfflineRecovery()'));
    expect(manager, contains('Future<void> _probeOfflineRecovery() async'));
    expect(manager, contains('Connectivity().checkConnectivity()'));
    expect(manager, contains('sync.setConnectivityOffline(false);'));
    expect(manager, contains('sync.pendingCount <= 0 || !sync.isOffline'));
    expect(manager, contains('sync.authPaused'));
    expect(manager, contains('Duration(seconds: 2 * (1 << step))'));
    expect(manager, contains('_offlineRecoveryTimer?.cancel();'));
    expect(manager, isNot(contains('Timer.periodic(')));
  });

  test('write-paused queue revalidates server auth without app resume', () {
    final manager =
        File('lib/data/local_sync/sync_manager.dart').readAsStringSync();
    final core = File('lib/data/db_core.dart').readAsStringSync();
    final begin = core.indexOf('Future<void> retryAuthPausedOutgoingSync()');
    final end = core.indexOf('Future<void> flushPendingLocalMutations()', begin);
    final recovery = core.substring(begin, end);
    expect(manager, contains('await db.retryAuthPausedOutgoingSync()'));
    expect(manager, contains('final stalled = sync.authPaused ||'));
    expect(manager, contains('_schedulePendingDrain(delay: const Duration(seconds: 5))'));
    expect(recovery, contains('authRefresh()'));
    expect(recovery, contains('isPocketBaseSessionRejected(e.statusCode)'));
    expect(recovery, contains("(_pb.authStore.record?.id ?? '').trim() != owner"));
    expect(recovery.indexOf('authRefresh()'),
        lessThan(recovery.indexOf('offlineSync.resumeAfterAuthIfNeeded()')));
    expect(recovery, contains('await flushPendingLocalMutations()'));
    expect(recovery, isNot(contains('refreshForegroundData()')));
    expect(recovery, isNot(contains('clearLocalStateOnSignOut()')));
  });

  test('realtime events paint immediately and recover malformed payloads', () {
    final plans =
        File('lib/data/plans/plan_stream_helpers.dart').readAsStringSync();
    final planStart = plans.indexOf('void _onPbPlansSubscriptionEvent(');
    final planEnd = plans.indexOf(
      'int beginNotesEditorSession()',
      planStart,
    );
    final planHandler = plans.substring(planStart, planEnd);
    expect(planHandler, contains('immediateLocal: true'));
    expect(planHandler, contains('scheduleNetworkRefresh: false'));
    expect(planHandler, contains("_recoverDroppedRealtimeEvent('plans_apply_failed')"));
    expect(planHandler, contains("_recoverDroppedRealtimeEvent('plans_missing_payload')"));
    expect(planHandler, isNot(contains('_ensureAllPlansUserCacheFresh(')));

    final realtime =
        File('lib/data/records/record_realtime.dart').readAsStringSync();
    final recStart = realtime.indexOf('void _recoverDroppedRealtimeEvent(');
    final recEnd = realtime.indexOf('// Only versions confirmed', recStart);
    final recordHandler = realtime.substring(recStart, recEnd);
    expect(recordHandler, contains('final applied = _upsertFlatRecordFromPbModel('));
    expect(recordHandler, contains("records_invalid_payload"));
    expect(recordHandler, contains("records_missing_payload"));
    expect(recordHandler, contains('_scheduleRealtimeGapCatchUp(delay: Duration.zero)'));
    expect(recordHandler, isNot(contains('_fetchRecordsIntoCache(')));

    final recordCache = File('lib/data/record_service.dart').readAsStringSync();
    final mergeStart = recordCache.indexOf('bool _upsertFlatRecordFromPbModel(');
    final mergeEnd =
        recordCache.indexOf('void _removeCachedFlatRecordByPk(', mergeStart);
    final merge = recordCache.substring(mergeStart, mergeEnd);
    expect(merge, contains('if (pk.isEmpty) return false;'));
    expect(merge, contains('return true;'));
    expect(merge, contains('return false;'));
  });
}
