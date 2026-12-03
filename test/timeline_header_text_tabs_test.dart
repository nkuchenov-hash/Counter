import 'package:counter/core/widgets/compact_nav_controls.dart';
import 'package:counter/features/timeline/timeline_header_controls.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final width in [390.0, 1440.0]) {
    testWidgets('Timeline uses shared text tabs at $width', (tester) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      var stats = false;
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => TimelineHeaderControls(
              showStatsView: stats,
              visibleDate: DateTime(2026, 6, 15),
              visibleIsFuture: false,
              titleController: controller,
              titleFocus: null,
              onShowStatsViewChanged: (value) => setState(() => stats = value),
              onStart: () {},
              onPlan: () {},
              onNewTaskForPastDate: () {},
            ),
          ),
        ),
      ));
      final tabs = find.byType(AppTextModeTab);
      expect(tabs, findsNWidgets(2));
      expect(find.byType(SegmentedButton<bool>), findsNothing);
      expect(tester.widget<AppTextModeTab>(tabs.first).selected, isTrue);
      expect(find.byType(AppQuickEntryRow), findsOneWidget);
      await tester.tap(find.text(t(currentLocale.value, 'stats')));
      await tester.pumpAndSettle();
      expect(stats, isTrue);
      expect(tester.widget<AppTextModeTab>(tabs.last).selected, isTrue);
      expect(find.byType(AppQuickEntryRow), findsNothing);
      await tester.tap(find.text(t(currentLocale.value, 'list')));
      await tester.pumpAndSettle();
      expect(stats, isFalse);
      expect(find.byType(AppQuickEntryRow), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  }
}
