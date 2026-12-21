import 'package:counter/core/app_snackbar.dart';
import 'package:counter/features/shared/activity_detail_sheet.dart';
import 'package:flutter/material.dart';
import 'package:counter/features/shared/shared_widgets.dart';
import 'package:counter/features/shared/edit_sheet/record_edit_save_policy.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('web feedback stays above stacked routes without taking taps', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const action = Key('edit-sheet-action');
    final navigator = GlobalKey<NavigatorState>();
    var hits = 0;
    await tester.pumpWidget(
      MaterialApp(
        navigatorKey: navigator,
        scaffoldMessengerKey: appSnackMessengerKey,
        builder: (_, child) => WebAppSnackLayer(child: child!),
        home: const Scaffold(),
      ),
    );
    final context = navigator.currentContext!;
    showDialog<void>(
      context: context,
      builder: (_) => const AlertDialog(title: Text('Dialog underneath')),
    );
    await tester.pumpAndSettle();
    showAppEditSheet<void>(
      context: context,
      builder: (_, scroll, __) => AppEditSheetSurface(
        child: ListView(
          controller: scroll,
          children: [
            SizedBox(
              height: MediaQuery.sizeOf(context).height * 0.88,
              child: Align(
                alignment: Alignment.bottomCenter,
                child: TextButton(
                  key: action,
                  onPressed: () => hits++,
                  child: const Text('Edit sheet action'),
                ),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    AppSnack.show('First feedback');
    await tester.pump();
    expect(find.text('First feedback'), findsOneWidget);
    expect(
      find.ancestor(
        of: find.text('First feedback'),
        matching: find.byType(Navigator),
      ),
      findsNothing,
    );
    final toast = find.ancestor(
      of: find.text('First feedback'),
      matching: find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.liveRegion == true,
      ),
    );
    final toastRect = tester.getRect(toast);
    final actionRect = tester.getRect(find.byKey(action));
    expect(toastRect.top, greaterThanOrEqualTo(0));
    expect(toastRect.center.dy, lessThan(640 / 4));
    expect(toastRect.overlaps(actionRect), isFalse);
    expect(
      find.ancestor(
        of: toast,
        matching: find.byWidgetPredicate((w) => w is IgnorePointer && w.ignoring),
      ),
      findsOneWidget,
    );
    await tester.tap(find.byKey(action));
    expect(hits, 1);
    AppSnack.warning('Replacement feedback');
    await tester.pump();
    expect(find.text('First feedback'), findsNothing);
    expect(find.text('Replacement feedback'), findsOneWidget);
    navigator.currentState!.pop();
    await tester.pumpAndSettle();
    expect(find.text('Dialog underneath'), findsOneWidget);
    expect(find.text('Replacement feedback'), findsOneWidget);
    await tester.pump(const Duration(seconds: 4));
    expect(find.text('Replacement feedback'), findsNothing);
    expect(find.text('Dialog underneath'), findsOneWidget);
  });

  group('EditSheetAutosaveGate', () {
    test('schedule debounces flush until timer fires', () async {
      final gate = EditSheetAutosaveGate(
        debounce: const Duration(milliseconds: 40),
      );
      var runs = 0;
      gate.schedule(() => runs++);
      expect(runs, 0);
      expect(gate.isDirty, isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 55));
      expect(runs, 1);
      expect(gate.isDirty, isFalse);
      gate.dispose();
    });

    test('flush runs immediately when dirty and clears dirty', () {
      final gate = EditSheetAutosaveGate();
      var runs = 0;
      gate.markDirty();
      gate.flush(() => runs++);
      expect(runs, 1);
      expect(gate.isDirty, isFalse);
      gate.dispose();
    });

    test('force flush runs even when clean (explicit Save)', () {
      final gate = EditSheetAutosaveGate();
      var runs = 0;
      gate.markClean();
      gate.flush(() => runs++, force: true);
      expect(runs, 1);
      expect(gate.isDirty, isFalse);
      gate.dispose();
    });

    test('non-force flush skips when clean', () {
      final gate = EditSheetAutosaveGate();
      var runs = 0;
      gate.markClean();
      gate.flush(() => runs++);
      expect(runs, 0);
      gate.dispose();
    });

    test('schedule coalesces rapid edits into one flush', () async {
      final gate = EditSheetAutosaveGate(
        debounce: const Duration(milliseconds: 50),
      );
      var runs = 0;
      gate.schedule(() => runs++);
      gate.schedule(() => runs++);
      gate.schedule(() => runs++);
      await Future<void>.delayed(const Duration(milliseconds: 70));
      expect(runs, 1);
      expect(gate.isDirty, isFalse);
      gate.dispose();
    });

    test('embedded Notes rapid typing coalesces 50 keypresses', () async {
      final gate = EditSheetAutosaveGate(
        debounce: const Duration(milliseconds: 25),
      );
      var publishes = 0;
      var publishedText = '';
      var latestText = '';
      for (var i = 0; i < 50; i++) {
        latestText += 'а';
        gate.schedule(() {
          publishes++;
          publishedText = latestText;
        });
      }
      expect(publishes, 0);
      expect(gate.isDirty, isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 45));
      expect(publishes, 1);
      expect(publishedText, latestText);
      gate.dispose();
    });

    test('embedded Notes close flushes the final edit exactly once', () async {
      final gate = EditSheetAutosaveGate(
        debounce: const Duration(milliseconds: 50),
      );
      var publishes = 0;
      var text = 'line one';
      var publishedText = '';
      gate.schedule(() {
        publishes++;
        publishedText = text;
      });
      text += '\nline two';
      gate.schedule(() {
        publishes++;
        publishedText = text;
      });
      gate.flush(() {
        publishes++;
        publishedText = text;
      }, force: true);
      expect(publishes, 1);
      expect(publishedText, text);
      await Future<void>.delayed(const Duration(milliseconds: 65));
      expect(publishes, 1);
      gate.dispose();
    });

    test('a new edit stays dirty after an earlier dispatch', () async {
      final gate = EditSheetAutosaveGate(
        debounce: const Duration(milliseconds: 35),
      );
      var runs = 0;
      gate.schedule(() => runs++);
      await Future<void>.delayed(const Duration(milliseconds: 45));
      expect(runs, 1);
      expect(gate.isDirty, isFalse);

      gate.schedule(() => runs++);
      expect(gate.isDirty, isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 45));
      expect(runs, 2);
      expect(gate.isDirty, isFalse);
      gate.dispose();
    });

    test('flush cancels pending debounced schedule', () async {
      final gate = EditSheetAutosaveGate(
        debounce: const Duration(milliseconds: 80),
      );
      var runs = 0;
      gate.schedule(() => runs++);
      gate.flush(() => runs++, force: true);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(runs, 1);
      gate.dispose();
    });

    test('flush with force supersedes pending debounced callback', () async {
      final gate = EditSheetAutosaveGate(
        debounce: const Duration(milliseconds: 80),
      );
      var scheduledRuns = 0;
      var flushRuns = 0;
      gate.schedule(() => scheduledRuns++);
      gate.flush(() => flushRuns++, force: true);
      expect(flushRuns, 1);
      await Future<void>.delayed(const Duration(milliseconds: 100));
      expect(scheduledRuns, 0);
      gate.dispose();
    });
  });

  group('Embedded record Notes autosave time safety', () {
    DateTime sameUtc(DateTime value) => value.toUtc();

    final start = DateTime.utc(2026, 11, 14, 10, 26);
    final end = DateTime.utc(2026, 11, 14, 10, 27);

    test('unchanged running record does not reassert running status', () {
      final patch = buildRecordAutosaveTimePatch(
        recordIsRunning: true,
        draftStartDisplay: start,
        draftEndDisplay: null,
        originalStartTimeUtc: start,
        displayToUtc: sameUtc,
      );
      expect(patch.startUtc, isNull);
      expect(patch.endUtc, isNull);
    });

    test('unchanged stopped interval is not patched during notes edit', () {
      final patch = buildRecordAutosaveTimePatch(
        recordIsRunning: false,
        draftStartDisplay: start,
        draftEndDisplay: end,
        originalStartTimeUtc: start,
        originalEndTimeUtc: end,
        displayToUtc: sameUtc,
      );
      expect(patch.startUtc, isNull);
      expect(patch.endUtc, isNull);
    });

    test('edited stopped interval writes both endpoints', () {
      final changedEnd = end.add(const Duration(minutes: 10));
      final patch = buildRecordAutosaveTimePatch(
        recordIsRunning: false,
        draftStartDisplay: start,
        draftEndDisplay: changedEnd,
        originalStartTimeUtc: start,
        originalEndTimeUtc: end,
        displayToUtc: sameUtc,
      );
      expect(patch.startUtc, start);
      expect(patch.endUtc, changedEnd);
    });

    test('invalid stopped interval is never autosaved', () {
      final patch = buildRecordAutosaveTimePatch(
        recordIsRunning: false,
        draftStartDisplay: end,
        draftEndDisplay: start,
        originalStartTimeUtc: start,
        originalEndTimeUtc: end,
        displayToUtc: sameUtc,
      );
      expect(patch.startUtc, isNull);
      expect(patch.endUtc, isNull);
    });
  });
}
