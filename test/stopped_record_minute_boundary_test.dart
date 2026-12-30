import 'dart:convert';
import 'dart:async';

import 'package:connectivity_plus_platform_interface/connectivity_plus_platform_interface.dart';
import 'package:counter/core/app_snackbar.dart';
import 'package:counter/data/database_service.dart';
import 'package:counter/data/local_sync/sync_manager.dart';
import 'package:counter/data/local_sync/record_mutation_outbox.dart';
import 'package:counter/data/local_sync/plan_mutation_outbox.dart';
import 'package:counter/data/models.dart';
import 'package:counter/features/shared/activity_detail_sheet.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:counter/shared/categories/picker/category_picker_contracts.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:pocketbase/pocketbase.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  _stoppedEditorTests();
}

const _fixtureOwner = 'editminuteown01';
const _fixtureTarget = 'editminuterec01';
const _fixtureNeighbor = 'editminuterec02';
const _fixtureOther = 'editminuterec03';

Map<String, dynamic> _fixtureRow(
  String id, String title, DateTime start, DateTime? end, {
  String owner = _fixtureOwner, String? parent,
}) => {
  'id': id, '_pb_record_id': id, 'record_id': '$id-business',
  'user_id': owner, 'title': title, 'type': 'record',
  'status': end == null ? 'running' : 'stopped',
  'start_time': start.toIso8601String(), 'end_time': end?.toIso8601String(),
  'parent_id': parent,
};

class _EditorConnectivityFixture extends ConnectivityPlatform {
  @override
  Future<List<ConnectivityResult>> checkConnectivity() async =>
      [ConnectivityResult.wifi];

  @override
  Stream<List<ConnectivityResult>> get onConnectivityChanged =>
      Stream.value([ConnectivityResult.wifi]);
}

void _stoppedEditorTests() {
  DateTime utc(int hour, int minute, [int sec = 0, int ms = 0]) =>
      DateTime.utc(2026, 12, 21, hour, minute, sec, ms);
  final start = utc(12, 37, 23, 250);
  final end = utc(15, 9);
  final earlierEnd = utc(12, 37, 40, 500);
  final db = DatabaseService.instance;

  group('existing shared Timeline minute boundaries', () {
    setUpAll(() async {
      await initializeDateFormatting();
      if (kIsWeb) {
        // IndexedDB opens on real browser events, not the widget fake clock.
        // Prepare the actual durable queues before the widget tests begin.
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        await RecordMutationOutbox.load(prefs);
        await PlanMutationOutbox.load(prefs);
      }
    });
    setUp(() {
      SharedPreferences.setMockInitialValues({});
      tz.initializeTimeZones();
      db.debugResetRecordBrainTestHarness();
      db.debugActivateRecordBrainTestHarness(userId: _fixtureOwner, categories: []);
    });
    tearDown(() {
      db.debugResetRecordBrainTestHarness();
    });

    test('end-only extension can repair a hidden overlap at the original start', () {
      db.debugSeedFlatRecordRowForTest(
        _fixtureRow(_fixtureTarget, 'Editing', start, end),
      );
      db.debugSeedFlatRecordRowForTest(
        _fixtureRow(_fixtureNeighbor, 'Previous', utc(12, 11), earlierEnd),
      );
      expect(db.resolveStoppedRecordEditInterval(_fixtureTarget, start, utc(16, 9)),
          (earlierEnd, utc(16, 9)));
    });

    test('only an unambiguous single cached primary edge is eligible', () {
      db.debugSeedFlatRecordRowForTest(
        _fixtureRow(_fixtureTarget, 'Editing', start, end),
      );
      // A child is deliberately allowed to run in parallel.
      db.debugSeedFlatRecordRowForTest(_fixtureRow(
        _fixtureOther, 'Child', utc(12, 0), utc(17, 0), parent: _fixtureTarget,
      ));
      final requested = utc(16, 9, 41, 500);
      final followingStart = utc(16, 9, 15, 125);
      db.debugSeedFlatRecordRowForTest(_fixtureRow(
        _fixtureNeighbor, 'Following', followingStart, null,
      ));
      expect(db.resolveStoppedRecordEditInterval(_fixtureTarget, start, requested),
          (start, followingStart));
      expect(db.resolveStoppedRecordEditInterval(_fixtureTarget, start, followingStart),
          (start, followingStart));
      expect(db.resolveStoppedRecordEditInterval(_fixtureTarget, start, utc(16, 10)), isNull);
      db.debugSeedFlatRecordRowForTest(_fixtureRow(
        'editminuteoth01', 'Second candidate', utc(16, 9, 31), utc(16, 11),
      ));
      expect(db.resolveStoppedRecordEditInterval(_fixtureTarget, start, requested), isNull);
      expect(db.resolveStoppedRecordEditInterval('absent row', start, requested),
          (start, requested));
    });

    test('a uniquely previous short activity inside the picked minute fits exactly', () {
      final originalStart = utc(19, 5, 23, 250);
      final originalEnd = utc(20, 9, 17, 125);
      final previousStart = utc(19, 2, 5);
      final previousEnd = utc(19, 2, 40, 500);
      db.debugSeedFlatRecordRowForTest(
        _fixtureRow(_fixtureTarget, 'Editing', originalStart, originalEnd),
      );
      db.debugSeedFlatRecordRowForTest(
        _fixtureRow(_fixtureNeighbor, 'Short previous', previousStart, previousEnd),
      );
      expect(db.resolveStoppedRecordEditInterval(_fixtureTarget, utc(19, 2), originalEnd),
          (previousEnd, originalEnd));
      expect(db.resolveStoppedRecordEditInterval(_fixtureTarget, utc(19, 1), originalEnd), isNull);
      expect(db.debugFlatRecordRowForTestKey(_fixtureNeighbor)?['end_time'],
          previousEnd.toIso8601String());
    });

    test('a uniquely following short activity inside the picked minute fits exactly', () {
      final originalStart = utc(18, 30, 13, 250);
      final originalEnd = utc(19, 1, 45, 125);
      final followingStart = utc(19, 2, 5, 500);
      final followingEnd = utc(19, 2, 40);
      db.debugSeedFlatRecordRowForTest(
        _fixtureRow(_fixtureTarget, 'Editing', originalStart, originalEnd),
      );
      db.debugSeedFlatRecordRowForTest(
        _fixtureRow(_fixtureNeighbor, 'Short following', followingStart, followingEnd),
      );
      expect(db.resolveStoppedRecordEditInterval(
          _fixtureTarget, originalStart, utc(19, 2, 55)), (originalStart, followingStart));
      expect(db.resolveStoppedRecordEditInterval(_fixtureTarget, originalStart, utc(19, 3)), isNull);
      expect(db.debugFlatRecordRowForTestKey(_fixtureNeighbor)?['start_time'],
          followingStart.toIso8601String());
    });

    for (final (overhang, useX, moveStart, corrupt) in [
      (false, false, false, false), (true, false, false, false), (true, true, false, false),
      (false, false, true, false), (true, false, true, false),
      if (!kIsWeb) (false, true, false, true),
    ]) {
      testWidgets(corrupt ? 'failed record time journal keeps X editor open and exact retry works' : overhang
          ? 'real editor rejects genuine ${moveStart ? 'start' : 'end'} overlaps via ${useX ? 'X' : 'Close'}'
          : 'real editor saves exact touching ${moveStart ? 'start' : 'end'} bounds through outgoing PATCH',
        (tester) async {
          debugDefaultTargetPlatformOverride = kIsWeb
              ? TargetPlatform.linux : TargetPlatform.android;
          addTearDown(() => debugDefaultTargetPlatformOverride = null);
          final previousConnectivity = ConnectivityPlatform.instance;
          ConnectivityPlatform.instance = _EditorConnectivityFixture();
          addTearDown(() async {
            await SyncManager.instance.dispose();
            ConnectivityPlatform.instance = previousConnectivity;
          });
          final previousExists = CategoryTreeSource.categoryExists;
          final previousPath = CategoryTreeSource.getCategoryPath;
          CategoryTreeSource.categoryExists = db.categoryExists;
          CategoryTreeSource.getCategoryPath = db.getCategoryPath;
          addTearDown(() {
            CategoryTreeSource.categoryExists = previousExists;
            CategoryTreeSource.getCategoryPath = previousPath;
          });
          final originalLocale = currentLocale.value;
          currentLocale.value = 'en';
          addTearDown(() => currentLocale.value = originalLocale);
          tester.view.physicalSize = kIsWeb
              ? const Size(1250, 900) : const Size(390, 844);
          tester.view.devicePixelRatio = 1;
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final targetStart = moveStart ? utc(19, 5, 23, 250) : start;
          final targetEnd = moveStart ? utc(20, 9, 17, 125) : end;
          final exactPreviousEnd = moveStart
              ? utc(19, 2, 40, 500) : earlierEnd;
          final target = _fixtureRow(
            _fixtureTarget, 'Editing activity', targetStart, targetEnd,
          );
          final neighbor = _fixtureRow(
            _fixtureNeighbor, 'Previous activity',
            moveStart ? utc(18, 30) : utc(12, 11),
            overhang
                ? exactPreviousEnd.add(const Duration(minutes: 1))
                : exactPreviousEnd,
          );
          db.debugSeedFlatRecordRowForTest(target);
          db.debugSeedFlatRecordRowForTest(neighbor);
          var storedTarget = Map<String, dynamic>.from(target);
          final requests = <({String path, Map<String, dynamic> body})>[];
          final saved = <TimelineRecord>[];
          final expiry = (DateTime.now().millisecondsSinceEpoch ~/ 1000) + 3600;
          final token = 'e30.${base64Url.encode(utf8.encode(jsonEncode({'exp': expiry}))).replaceAll('=', '')}.stub';
          await http.runWithClient(() async {
            await db.ensurePocketBaseReady(verifyReachability: false);
            db.pocketBase.authStore.save(token, RecordModel.fromJson({'id': _fixtureOwner}));
            addTearDown(db.pocketBase.authStore.clear);
            await tester.pumpWidget(MaterialApp(
              theme: ThemeData(dialogTheme: const DialogThemeData(
                constraints: BoxConstraints.tightFor(width: 650))),
              scaffoldMessengerKey: appSnackMessengerKey,
              builder: kIsWeb
                  ? (_, child) => WebAppSnackLayer(child: child!) : null,
              home: Scaffold(body: Builder(builder: (context) => TextButton(
                onPressed: () => showAppEditSheet<void>(
                  context: context,
                  builder: (_, scroll, sheet) => ActivityDetailSheet(
                    kind: ActivityDetailKind.timelineRecord,
                    timelineRecord: TimelineRecord(
                      id: _fixtureTarget, recordId: target['record_id'] as String,
                      title: target['title'] as String, status: 'stopped',
                      startTime: targetStart, endTime: targetEnd,
                    ),
                    scrollController: scroll,
                    onSaved: (row) {
                      saved.add(row as TimelineRecord);
                      Navigator.of(sheet).pop();
                    },
                    onDelete: () {}, onStop: () {},
                  ),
                ),
                child: const Text('Open activity'),
              ))),
            ));
            await tester.tap(find.text('Open activity'));
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 350));

            String clock(DateTime time) {
              final wall = db.applyUserOffset(time);
              return '${wall.hour.toString().padLeft(2, '0')}:${wall.minute.toString().padLeft(2, '0')}';
            }

            Future<void> pick(DateTime initial, {DateTime? wanted}) async {
              final control = find.text(clock(initial));
              expect(control, findsOneWidget);
              await tester.ensureVisible(control);
              await tester.tap(control);
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 400));
              final from = db.applyUserOffset(initial);
              final to = db.applyUserOffset(wanted ?? initial);
              final picker = find.byKey(const ValueKey('omni-picker-surface'));
              expect(picker, findsOneWidget);
              final time = find.descendant(of: find.byKey(const ValueKey('omni-time-input')),
                matching: find.byType(EditableText));
              expect(time, findsOneWidget);
              if (from.hour != to.hour || from.minute != to.minute) {
                await tester.enterText(time, '${to.hour.toString().padLeft(2, '0')}:${to.minute.toString().padLeft(2, '0')}');
                await tester.pump();
              }
              await tester.tap(find.byKey(const ValueKey('omni-picker-submit')));
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 400));
              expect(find.byType(ActivityDetailSheet), findsOneWidget);
            }

            await pick(targetStart);
            await pick(targetEnd);
            expect(requests, isEmpty, reason: 'accepting an unchanged minute is a no-op');
            expect(db.debugFlatRecordRowForTestKey(_fixtureTarget)?['start_time'], target['start_time']);
            expect(db.debugFlatRecordRowForTestKey(_fixtureTarget)?['end_time'], target['end_time']);

            final wanted = moveStart ? utc(19, 2) : utc(16, 9);
            final prefs = corrupt ? await SharedPreferences.getInstance() : null;
            if (corrupt) await prefs!.setString('record_mutation_outbox_v1', '{broken');
            await pick(moveStart ? targetStart : targetEnd, wanted: wanted);
            // IndexedDB completion is a real browser event, not fake widget
            // time. Allow that event to settle without bypassing the journal.
            if (kIsWeb && !overhang) {
              for (var i = 0; i < 80 && requests.isEmpty; i++) {
                await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
                await tester.pump(const Duration(milliseconds: 10));
              }
              expect(requests, isNotEmpty, reason: 'time edit must reach the actual Web replay lane');
            }
            final close = useX ? find.byTooltip('Close') : find.text('Close');
            expect(close, findsOneWidget);
            await tester.ensureVisible(close);
            if (corrupt) {
              final corruptPrefs = prefs!;
              expect(requests, isEmpty);
              expect(db.debugFlatRecordRowForTestKey(_fixtureTarget)?['start_time'], target['start_time']);
              await tester.tap(close);
              await tester.pump();
              await tester.pump(const Duration(milliseconds: 400));
              expect(find.byType(ActivityDetailSheet), findsOneWidget);
              expect(saved, isEmpty);
              expect(requests, isEmpty);
              expect(corruptPrefs.getString('record_mutation_outbox_v1'), '{broken');
              await corruptPrefs.remove('record_mutation_outbox_v1');
            }
            await tester.tap(close);
            await tester.pump();
            await tester.pump(const Duration(milliseconds: 200));
            await tester.pump(const Duration(milliseconds: 200));
            if (kIsWeb && !overhang) {
              for (var i = 0; i < 80 && find.byType(ActivityDetailSheet).evaluate().isNotEmpty; i++) {
                await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 10)));
                await tester.pump(const Duration(milliseconds: 16));
              }
            }
            expect(find.byType(ActivityDetailSheet), findsNothing);
            final timeWrites = requests.where((patch) =>
              patch.body.containsKey('start_time') || patch.body.containsKey('end_time'));
            if (overhang) {
              expect(find.textContaining('Previous activity'), findsOneWidget);
              expect(saved, isEmpty);
              expect(timeWrites, isEmpty);
              expect(db.debugFlatRecordRowForTestKey(_fixtureTarget)?['start_time'], target['start_time']);
              expect(db.debugFlatRecordRowForTestKey(_fixtureTarget)?['end_time'], target['end_time']);
              expect(requests, isEmpty, reason: 'a rejected time edit is not sent');
            } else {
              expect(timeWrites, hasLength(1));
              for (final patch in timeWrites) {
                expect(patch.path, endsWith('/$_fixtureTarget'));
                expect(patch.body['start_time'], exactPreviousEnd.toIso8601String(),
                    reason: 'PATCH carries the exact preceding end');
                expect(patch.body['end_time'],
                    (moveStart ? targetEnd : wanted).toIso8601String());
              }
              expect(saved.single.startTime, exactPreviousEnd);
              expect(saved.single.endTime, moveStart ? targetEnd : wanted);
              expect(db.debugFlatRecordRowForTestKey(_fixtureTarget)?['start_time'], exactPreviousEnd.toIso8601String(),
                  reason: 'subsequent metadata acknowledgement preserves the blended start');
              expect(find.textContaining('Previous activity'), findsNothing);
            }
            expect(db.debugFlatRecordRowForTestKey(_fixtureNeighbor)?['end_time'], neighbor['end_time']);
            expect(requests.every((patch) => patch.path.endsWith('/$_fixtureTarget')), isTrue);
            await tester.pumpWidget(const SizedBox.shrink());
            // Dispose the fixture's singleton before fake-clock invariants
            // are checked. Drain an already-started journal read deadline.
            // Cancel synchronously, but do not await a stream cancellation
            // inside Flutter's fake clock. addTearDown also disposes it.
            unawaited(SyncManager.instance.dispose());
            await tester.pump(const Duration(seconds: 12));
            debugDefaultTargetPlatformOverride = null;
          }, () => MockClient((req) async {
            if (req.method == 'PATCH') {
              final body = Map<String, dynamic>.from(jsonDecode(req.body) as Map);
              requests.add((path: req.url.path, body: body));
              storedTarget = {...storedTarget, ...body};
              return http.Response(jsonEncode(storedTarget), 200);
            }
            final body = req.url.path.endsWith('/health')
                ? {'code': 200, 'message': 'ok', 'data': {}}
                : req.url.path.endsWith('/records/records')
                    ? {'page': 1, 'perPage': 100, 'totalPages': 1, 'totalItems': 2,
                       'items': [storedTarget, neighbor]}
                    : {'page': 1, 'perPage': 100, 'totalPages': 1, 'totalItems': 0, 'items': []};
            return http.Response(jsonEncode(body), 200);
          }));
        },
      );
    }
  });
}
