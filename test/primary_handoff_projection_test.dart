import 'package:counter/data/records/primary_handoff_projection.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> row(
  String id,
  String start, {
  String? end,
  String? parent,
}) => {
  'record_id': id,
  'start_time': start,
  'status': end == null ? 'running' : 'stopped',
  'end_time': end,
  'parent_id': parent,
};

bool primary(Map<String, dynamic> r) => r['parent_id'] == null;
bool open(Map<String, dynamic> r) => r['status'] == 'running';
DateTime? end(Map<String, dynamic> r) =>
    DateTime.tryParse(r['end_time']?.toString() ?? '');
DateTime utc(String time) => DateTime.parse(time).toUtc();

void main() {
  test(
    'only the direct predecessor ends at the next start across midnight',
    () {
      final stale = row(
        'old',
        '2026-12-19T13:02:00+03:00',
        end: '2026-12-19T14:00:00+03:00',
      );
      final child = row('child', '2026-12-20T23:59:59+03:00', parent: 'a');
      final rows = [
        stale,
        row('a', '2026-12-20T23:58:00+03:00'),
        child,
        row('b', '2026-12-21T00:02:00+03:00'),
      ];
      projectPrimaryHandoff(rows, 3, isPrimary: primary, isOpen: open);
      expect(identical(rows[0], stale), isTrue);
      expect(identical(rows[2], child), isTrue);
      expect(end(rows[1]), utc('2026-12-21T00:02:00+03:00'));
      expect(open(rows[3]), isTrue);
    },
  );

  test('cold restart replays durable starts at their original timestamps', () {
    final a = row('a', '2026-12-20T13:02:00+03:00');
    final b = row('b', '2026-12-20T15:14:00+03:00');
    final c = row('c', '2026-12-20T17:12:00+03:00');
    final rows = [c, a, b];
    projectPendingPrimaryHandoffs(
      rows,
      {'c', 'b'},
      isPrimary: primary,
      isOpen: open,
    );
    expect(end(rows[1]), utc('2026-12-20T15:14:00+03:00'));
    expect(end(rows[2]), utc('2026-12-20T17:12:00+03:00'));
    expect(rows.where(open).single['record_id'], 'c');
  });

  test(
    'late old start does not stop the newer active or edit saved history',
    () {
      final manual = row(
        'a',
        '2026-12-20T13:02:00+03:00',
        end: '2026-12-20T15:00:00+03:00',
      );
      final current = row('c', '2026-12-20T17:12:00+03:00');
      final rows = [manual, current, row('b', '2026-12-20T15:14:00+03:00')];
      projectPrimaryHandoff(rows, 2, isPrimary: primary, isOpen: open);
      expect(identical(rows[0], manual), isTrue);
      expect(identical(rows[1], current), isTrue);
      expect(end(rows[2]), utc('2026-12-20T17:12:00+03:00'));
    },
  );

  test('local new start immediately shortens a closed overlapping predecessor', () {
    final prior = row('a', '2026-12-22T14:50:00+03:00',
        end: '2026-12-22T20:46:00+03:00');
    final rows = [prior, row('b', '2026-12-22T14:54:00+03:00')];
    expect(projectPrimaryHandoff(rows, 1, isPrimary: primary, isOpen: open), isTrue);
    expect(end(rows[0]), utc('2026-12-22T14:54:00+03:00'));
    expect(open(rows[1]), isTrue);
  });

  test('local start refuses a legacy overlap without modifying either row', () {
    final older = row('old', '2026-12-19T13:02:00+03:00');
    final previous = row('a', '2026-12-20T15:00:00+03:00');
    final rows = [older, previous, row('b', '2026-12-20T15:14:00+03:00')];
    expect(
      projectPrimaryHandoff(rows, 2, isPrimary: primary, isOpen: open),
      false,
    );
    expect(identical(rows[0], older), isTrue);
    expect(identical(rows[1], previous), isTrue);
  });

  test('global stop caps every old open record at its own next start', () {
    final rows = [
      row('a', '2026-12-22T14:50:00+03:00'),
      row('b', '2026-12-22T14:54:00+03:00'),
      row('c', '2026-12-22T15:10:00+03:00'),
      row('child', '2026-12-22T14:51:00+03:00', parent: 'a'),
    ];
    final caps = primaryStopBoundaries(rows.reversed, isPrimary: primary);
    final stop = utc('2026-12-22T20:46:00+03:00');
    expect(capPrimaryStop(stop, caps['a']), utc('2026-12-22T14:54:00+03:00'));
    expect(capPrimaryStop(stop, caps['b']), utc('2026-12-22T15:10:00+03:00'));
    expect(capPrimaryStop(stop, caps['c']), stop);
  });

  test('equal starts pick a stable winner independent of delivery order', () {
    const same = '2026-12-20T15:14:00+03:00';
    for (final ids in [
      ['a', 'b'],
      ['b', 'a'],
    ]) {
      final rows = [for (final id in ids) row(id, same)];
      projectPendingPrimaryHandoffs(
        rows,
        {'a', 'b'},
        isPrimary: primary,
        isOpen: open,
      );
      expect(rows.where(open).single['record_id'], 'b');
      expect(end(rows.singleWhere((r) => r['record_id'] == 'a')), utc(same));
    }
  });
}
