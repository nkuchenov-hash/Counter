import 'package:counter/data/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('record adapter keeps source and event date', () {
    final note = PlanningTask(id: 0, planRowId: 'record-note:abc',
        title: 'Doctor', categoryId: 1, dateKey: '2026-12-07');
    expect(note.noteOrigin, 'record');
    expect(note.noteRecordId, 'abc');
    expect(note.noteEventDate, DateTime(2026, 12, 7));
    expect(note.isLinkedNote, isTrue);
  });
  test('date-only plan is linked, stale legacy date is not', () {
    final plan = PlanningTask(id: 1, title: 'Doctor', categoryId: 1,
        dateKey: '2026-12-07', initialDateKey: '2026-12-07');
    expect(plan.noteOrigin, 'plan');
    expect(plan.noteEventDate, DateTime(2026, 12, 7));
    final note = PlanningTask(id: 1, title: 'Note', categoryId: 1,
        dateKey: '2026-11-29');
    expect(note.noteOrigin, 'standalone');
    expect(note.noteEventDate, isNull);
  });
}
