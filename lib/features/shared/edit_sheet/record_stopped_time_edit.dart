part of '../timeline_record_edit_sheet.dart';

/// Resolve the exact draft through the Brain's single interval policy before
/// the shared editor applies anything locally or submits a network patch.
RecordAutosaveTimePatch? _resolveStoppedTime(
  TimelineRecordSheetContentState state,
) {
  final time = state._stoppedTime!;
  final result = time.resolve(
    (start, end) => DatabaseService.instance.resolveStoppedRecordEditInterval(
      state._recordUpdateKey, start, end,
    ),
  );
  if (result?.startUtc != null) {
    state._startDisplay = utcToDisplay(time.startUtc);
    state._endDisplay = utcToDisplay(time.endUtc);
  }
  return result;
}

/// Validate the optimistic interval. Only its durable journal receipt can
/// mark the draft as applied.
bool _acknowledgeStoppedTimePatch(
  TimelineRecordSheetContentState state,
  RecordOptimisticApplyResult applied,
  RecordAutosaveTimePatch patch,
) {
  final time = state._stoppedTime;
  if (time == null || patch.startUtc == null) return true;
  if (!applied.success ||
      !DatabaseService.instance.recordEditIntervalMatchesCache(
        state._recordUpdateKey, patch.startUtc!, patch.endUtc!,
      )) {
    AppSnack.failed();
    return false;
  }
  return true;
}
