import 'package:counter/data/plan_explicit_time_priority.dart';
import 'package:counter/data/models.dart';
import 'package:counter/data/time_view_fixed_time_policy.dart';
import 'package:flutter_test/flutter_test.dart';

DateTime utc(int hour, [int minute = 0]) =>
    DateTime.utc(2026, 12, 8, hour, minute);

ExplicitPlanInterval slot(
  String id,
  DateTime start,
  DateTime end, {
  bool fixed = false,
}) => ExplicitPlanInterval(
  id: id,
  startUtc: start,
  endUtc: end,
  fixed: fixed,
);

void main() {
  test('manual time is persisted, copied and protected without a fixed tag', () {
    final task = PlanningTask(id: 1, title: 'Meeting', categoryId: 1,
      dateKey: '2026-12-08', isTimeFixed: true);
    expect(task.toJson()['is_time_fixed'], isTrue);
    expect(PlanningTask.fromJson(task.toJson()).isTimeFixed, isTrue);
    expect(task.copyWith(title: 'New title').isTimeFixed, isTrue);
    expect(isPlanFixedInTimeView(task, const {}), isTrue);
    expect(isPlanFixedInTimeView(task.copyWith(isTimeFixed: false), const {}), isFalse);
  });

  test('explicit 11:00 wins over an earlier overlapping flexible plan', () {
    final result = resolveExplicitPlanInsertion(
      anchor: slot('meeting', utc(11), utc(11, 30), fixed: true),
      existing: [
        slot('first', utc(9), utc(10, 15)),
        slot('displaced', utc(10, 15), utc(11, 15)),
      ],
    );
    expect(result.accepted, isTrue);
    expect(result.moves.map((row) => row.id), ['displaced']);
    expect(result.moves.single.startUtc, utc(11, 30));
    expect(result.moves.single.endUtc, utc(12, 30));
  });

  test('cascade skips a later fixed plan and preserves durations', () {
    final result = resolveExplicitPlanInsertion(
      anchor: slot('meeting', utc(11), utc(11, 30), fixed: true),
      existing: [
        slot('first', utc(10, 15), utc(11, 15)),
        slot('fixed', utc(12), utc(12, 45), fixed: true),
        slot('second', utc(12, 45), utc(13, 15)),
        slot('unrelated', utc(16), utc(17)),
      ],
    );
    expect(result.accepted, isTrue);
    expect(result.moves.map((row) => row.id), ['first', 'second']);
    expect(result.moves[0].startUtc, utc(12, 45));
    expect(result.moves[0].endUtc, utc(13, 45));
    expect(result.moves[1].startUtc, utc(13, 45));
    expect(result.moves[1].endUtc, utc(14, 15));
  });

  test('two fixed events produce an explicit conflict and no moves', () {
    final result = resolveExplicitPlanInsertion(
      anchor: slot('new', utc(11), utc(12), fixed: true),
      existing: [
        slot('movable', utc(10, 30), utc(11, 30)),
        slot('fixed', utc(11, 30), utc(12, 30), fixed: true),
      ],
    );
    expect(result.failure, ExplicitPlanInsertionFailure.fixedConflict);
    expect(result.conflictingPlanId, 'fixed');
    expect(result.moves, isEmpty);
  });

  test('adjacent intervals are not conflicts', () {
    final result = resolveExplicitPlanInsertion(
      anchor: slot('new', utc(11), utc(11, 30), fixed: true),
      existing: [
        slot('before', utc(10), utc(11), fixed: true),
        slot('after', utc(11, 30), utc(12)),
      ],
    );
    expect(result.accepted, isTrue);
    expect(result.moves, isEmpty);
  });

  test('overflow returns no partial moves', () {
    final result = resolveExplicitPlanInsertion(
      anchor: slot('new', utc(11), utc(11, 30), fixed: true),
      existing: [
        slot('first', utc(10, 30), utc(11, 30)),
        slot('second', utc(11, 30), utc(12, 30)),
      ],
      windowEndUtc: utc(13),
    );
    expect(result.failure, ExplicitPlanInsertionFailure.outsideWindow);
    expect(result.moves, isEmpty);
  });

  test('unrelated historical collisions are not silently repaired', () {
    final result = resolveExplicitPlanInsertion(
      anchor: slot('new', utc(11), utc(11, 30), fixed: true),
      existing: [
        slot('a', utc(8), utc(9)),
        slot('b', utc(8, 30), utc(9, 30)),
        slot('c', utc(14), utc(15)),
        slot('d', utc(14, 30), utc(15, 30)),
      ],
    );
    expect(result.accepted, isTrue);
    expect(result.moves, isEmpty);
  });

  test('duplicate identity is rejected before planning moves', () {
    final result = resolveExplicitPlanInsertion(
      anchor: slot('same', utc(11), utc(12)),
      existing: [slot('same', utc(10), utc(11))],
    );
    expect(result.failure, ExplicitPlanInsertionFailure.invalidInterval);
  });
}
