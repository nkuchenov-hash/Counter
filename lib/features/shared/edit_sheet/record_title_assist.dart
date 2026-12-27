part of '../timeline_record_edit_sheet.dart';

/// Apply the same title clock parser as Plans to a new completed record.
/// Stored/running records keep their existing interval semantics. The chosen
/// wall day and exact minute values remain unchanged; overlap checks still
/// run through the normal record save path.
void _applyRecordTitleSchedule(
  TimelineRecordSheetContentState state,
  String raw, {
  required bool normalize,
}) {
  if (state._isPersistedRecord || state.widget.record.endTime == null) return;
  if (state._recordTimeTitleRaw != raw) {
    state._recordTimeTitleRaw = raw;
    state._recordTimeTitleClean = null;
    final range = SmartInputParser.parseTitleForTimeRange(raw);
    final single = range == null
        ? SmartInputParser.parseTitleForScheduledTime(raw)
        : null;
    final cleaned = range?.cleanedTitle ?? single?.cleanedTitle;
    if (cleaned == null ||
        cleaned.trim().isEmpty ||
        !RegExp(r'[^\s:.,–—-]').hasMatch(cleaned))
      return;
    final day = state._wallDayForRecord();
    final oldStart = state._startDisplay;
    final oldEnd = state._endDisplay;
    final duration =
        oldStart != null && oldEnd != null && oldEnd.isAfter(oldStart)
        ? oldEnd.difference(oldStart)
        : const Duration(hours: 1);
    final start = range?.startWallOn(day) ?? single!.wallDateTimeOn(day);
    final end = range?.endWallOn(day) ?? start.add(duration);
    state._startDisplay = start;
    state._endDisplay = end;
    state._plansForLink = [];
    state._recordTimeTitleClean = SmartInputParser.titleForScheduledInput(
      raw,
      range: range,
      single: single,
    );
  }
  final clean = state._recordTimeTitleClean;
  if (normalize && clean != null && clean != raw) {
    state._titleController.value = TextEditingValue(
      text: clean,
      selection: TextSelection.collapsed(offset: clean.length),
    );
    state._recordTimeTitleRaw = clean;
    state._recordTimeTitleClean = null;
  }
}

/// Debounce category matching instead of scanning the tree on each key event.
void _handleRecordTitleInput(
  TimelineRecordSheetContentState state,
  String raw,
) {
  state._titleAssistDebounce?.cancel();
  state._titleAssistDebounce = Timer(const Duration(milliseconds: 450), () {
    if (!state.mounted || state._titleController.text != raw) return;
    state._applyFuzzyCategoryFromRecordTitle(raw);
  });
  state._onRecordFieldChanged();
}
