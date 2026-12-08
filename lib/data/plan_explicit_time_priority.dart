/// Pure UTC scheduling policy for an explicitly timed new plan.
///
/// The requested interval is an immutable anchor. Only flexible plans hit
/// by that interval or its displaced chain move, always forward and with
/// their original elapsed duration. The caller must supply all relevant
/// occupied intervals and commit the resulting changes atomically.
/// No wall-clock conversion, storage or UI work belongs here.
class ExplicitPlanInterval {
  const ExplicitPlanInterval({
    required this.id,
    required this.startUtc,
    required this.endUtc,
    required this.fixed,
  });

  final String id;
  final DateTime startUtc;
  final DateTime endUtc;
  final bool fixed;

  Duration get duration => endUtc.difference(startUtc);

  bool overlaps(ExplicitPlanInterval other) =>
      startUtc.isBefore(other.endUtc) && other.startUtc.isBefore(endUtc);

  ExplicitPlanInterval moveTo(DateTime start) => ExplicitPlanInterval(
    id: id,
    startUtc: start,
    endUtc: start.add(duration),
    fixed: fixed,
  );
}

enum ExplicitPlanInsertionFailure { invalidInterval, fixedConflict, outsideWindow }

class ExplicitPlanInsertion {
  const ExplicitPlanInsertion._({
    this.failure,
    this.conflictingPlanId,
    this.moves = const [],
  });

  final ExplicitPlanInsertionFailure? failure;
  final String? conflictingPlanId;

  /// Only changed existing intervals; no edits to unrelated plans.
  final List<ExplicitPlanInterval> moves;
  bool get accepted => failure == null;
}

/// Returns a complete deterministic proposal, or a failure with no changes.
/// [windowEndUtc] is optional; when supplied the caller must explicitly
/// resolve overflow rather than silently dropping a plan or its duration.
ExplicitPlanInsertion resolveExplicitPlanInsertion({
  required ExplicitPlanInterval anchor,
  required Iterable<ExplicitPlanInterval> existing,
  DateTime? windowEndUtc,
}) {
  final rows = existing.toList();
  bool valid(ExplicitPlanInterval row) =>
      row.id.isNotEmpty &&
      row.startUtc.isUtc &&
      row.endUtc.isUtc &&
      row.endUtc.isAfter(row.startUtc);
  final ids = <String>{anchor.id};
  if (!valid(anchor) ||
      (windowEndUtc != null && !windowEndUtc.isUtc) ||
      rows.any((row) => !valid(row) || !ids.add(row.id))) {
    return const ExplicitPlanInsertion._(
      failure: ExplicitPlanInsertionFailure.invalidInterval,
    );
  }
  if (windowEndUtc != null && anchor.endUtc.isAfter(windowEndUtc)) {
    return const ExplicitPlanInsertion._(
      failure: ExplicitPlanInsertionFailure.outsideWindow,
    );
  }

  int byStart(ExplicitPlanInterval a, ExplicitPlanInterval b) {
    final cmp = a.startUtc.compareTo(b.startUtc);
    return cmp != 0 ? cmp : a.id.compareTo(b.id);
  }

  final fixed = rows.where((row) => row.fixed).toList()..sort(byStart);
  for (final row in fixed) {
    if (anchor.overlaps(row)) {
      return ExplicitPlanInsertion._(
        failure: ExplicitPlanInsertionFailure.fixedConflict,
        conflictingPlanId: row.id,
      );
    }
  }

  final flexible = rows.where((row) => !row.fixed).toList()..sort(byStart);
  final barriers = [...fixed, anchor]..sort(byStart);
  final moves = <ExplicitPlanInterval>[];
  DateTime? displacedUntil;

  for (final row in flexible) {
    final hitsAnchor = row.overlaps(anchor);
    final hitsChain = displacedUntil != null &&
        row.startUtc.isBefore(displacedUntil) &&
        row.endUtc.isAfter(anchor.startUtc);
    if (!hitsAnchor && !hitsChain) continue;

    var start = row.startUtc;
    if (hitsAnchor && start.isBefore(anchor.endUtc)) start = anchor.endUtc;
    if (displacedUntil != null && start.isBefore(displacedUntil)) {
      start = displacedUntil;
    }
    var moved = row.moveTo(start);
    for (final barrier in barriers) {
      if (moved.overlaps(barrier)) {
        moved = row.moveTo(barrier.endUtc);
      }
    }

    if (windowEndUtc != null && moved.endUtc.isAfter(windowEndUtc)) {
      return ExplicitPlanInsertion._(
        failure: ExplicitPlanInsertionFailure.outsideWindow,
        conflictingPlanId: row.id,
      );
    }
    if (moved.startUtc != row.startUtc) moves.add(moved);
    displacedUntil = moved.endUtc;
  }
  return ExplicitPlanInsertion._(
    moves: List<ExplicitPlanInterval>.unmodifiable(moves),
  );
}
