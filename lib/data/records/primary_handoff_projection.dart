/// Takes one intentional local start and projects only its adjacent intervals.
/// A durable replay can happen yesterday, or after a later record synced.
bool projectPrimaryHandoff(
  List<Map<String, dynamic>> rows,
  int incomingIndex, {
  required bool Function(Map<String, dynamic>) isPrimary,
  required bool Function(Map<String, dynamic>) isOpen,
}) {
  final incoming = rows[incomingIndex];
  final start = primaryHandoffStart(incoming);
  if (start == null || !isPrimary(incoming)) return false;
  int? preceding;
  DateTime? precedingStart;
  DateTime? followingStart;
  final incomingKey = _handoffOrderKey(incoming);
  for (var index = 0; index < rows.length; index++) {
    if (index == incomingIndex || !isPrimary(rows[index])) continue;
    final row = rows[index];
    final otherStart = primaryHandoffStart(row);
    if (otherStart == null) continue;
    final order = otherStart.compareTo(start);
    if (order < 0 ||
        order == 0 && _handoffOrderKey(row).compareTo(incomingKey) < 0) {
      final last = preceding;
      if (last == null ||
          otherStart.isAfter(precedingStart!) ||
          otherStart.isAtSameMomentAs(precedingStart) &&
              _handoffOrderKey(row).compareTo(_handoffOrderKey(rows[last])) >
                  0) {
        preceding = index;
        precedingStart = otherStart;
      }
    } else if (followingStart == null || otherStart.isBefore(followingStart)) {
      followingStart = otherStart;
    }
  }
  final newEnd = followingStart;
  // Empty intervals do not occupy time. For a real timer, only its open
  // predecessor may be shortened; don't overwrite a different saved range.
  if (newEnd == null || newEnd.isAfter(start)) {
    for (var index = 0; index < rows.length; index++) {
      if (index == incomingIndex || !isPrimary(rows[index])) continue;
      final other = rows[index];
      if (index == preceding && isOpen(other)) continue;
      final otherStart = primaryHandoffStart(other);
      if (otherStart == null ||
          (newEnd != null && !otherStart.isBefore(newEnd))) {
        continue;
      }
      final otherEnd = _primaryHandoffEnd(other);
      if (otherEnd != null) {
        if (!otherEnd.isAfter(otherStart) || !otherEnd.isAfter(start)) continue;
      } else if (!isOpen(other)) {
        continue;
      }
      return false;
    }
  }
  if (preceding != null) {
    _finishHandoffRow(
      rows,
      preceding,
      start,
      isOpen,
      successor: incoming['record_id']?.toString(),
    );
  }
  if (followingStart != null) {
    _finishHandoffRow(rows, incomingIndex, followingStart, isOpen);
  }
  return true;
}

/// One chronological pass after sorting, even if a cold start restores many
/// queued starts. Completed manual history and child intervals are untouched.
void projectPendingPrimaryHandoffs(
  List<Map<String, dynamic>> rows,
  Set<String> pendingBusinessIds, {
  required bool Function(Map<String, dynamic>) isPrimary,
  required bool Function(Map<String, dynamic>) isOpen,
}) {
  if (pendingBusinessIds.isEmpty) return;
  final ordered = <({int index, DateTime start, String key, bool pending})>[];
  for (var index = 0; index < rows.length; index++) {
    final row = rows[index];
    if (!isPrimary(row)) continue;
    final start = primaryHandoffStart(row);
    if (start == null) continue;
    ordered.add((
      index: index,
      start: start,
      key: _handoffOrderKey(row),
      pending: pendingBusinessIds.contains(row['record_id']),
    ));
  }
  ordered.sort((a, b) {
    final timeOrder = a.start.compareTo(b.start);
    return timeOrder == 0 ? a.key.compareTo(b.key) : timeOrder;
  });
  for (var i = 1; i < ordered.length; i++) {
    final before = ordered[i - 1];
    final after = ordered[i];
    if (before.pending || after.pending) {
      _finishHandoffRow(
        rows,
        before.index,
        after.start,
        isOpen,
        successor: rows[after.index]['record_id']?.toString(),
      );
    }
  }
}

void _finishHandoffRow(
  List<Map<String, dynamic>> rows,
  int index,
  DateTime end,
  bool Function(Map<String, dynamic>) isOpen, {
  String? successor,
}) {
  final row = rows[index];
  if (!isOpen(row)) return;
  rows[index] = {
    ...row,
    'status': 'stopped',
    'end_time': end.toUtc().toIso8601String(),
    if (successor != null) '_localHandoffSuccessor': successor,
  };
}

DateTime? primaryHandoffStart(Map<String, dynamic> record) {
  final raw = record['start_time'];
  if (raw is DateTime) return raw.toUtc();
  return DateTime.tryParse(raw?.toString() ?? '')?.toUtc();
}

String _handoffOrderKey(Map<String, dynamic> record) {
  final id = (record['id'] ?? '').toString();
  final business = (record['record_id'] ?? '').toString();
  return '$business\u0000$id';
}

DateTime? _primaryHandoffEnd(Map<String, dynamic> record) {
  final raw = record['end_time'];
  if (raw is DateTime) return raw.toUtc();
  return DateTime.tryParse(raw?.toString() ?? '')?.toUtc();
}
