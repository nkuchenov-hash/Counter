import 'package:counter/features/planning/widgets/planning_day_swipe_region.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Planning changes day after a slow 30% swipe', (tester) async {
    await tester.binding.setSurfaceSize(const Size(1000, 600));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final changes = <int>[];
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: PlanningDaySwipeRegion(
            onDayChange: changes.add,
            child: const ColoredBox(color: Colors.white),
          ),
        ),
      ),
    );
    await tester.pump();
    final gesture = await tester.startGesture(const Offset(800, 300));
    await gesture.moveBy(const Offset(-300, 0));
    await tester.pump(const Duration(seconds: 1));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(changes, [1]);
  });
}
