import 'package:counter/core/app_ui_icons.dart';
import 'dart:async';

import 'package:counter/core/shell_adaptive.dart';
import 'package:counter/shared/diagnostics/performance/rebuild_metrics.dart';
import 'package:counter/shared/diagnostics/performance/runtime_flags.dart';
import 'package:counter/core/widgets/app_loading.dart';
import 'package:counter/core/widgets/app_state_views.dart';
import 'package:counter/data/database_service.dart';
import 'package:counter/data/models.dart';
import 'package:counter/features/shared/shared_widgets.dart';
import 'package:counter/features/stats/stats_view.dart';
import 'package:counter/features/timeline/timeline_helpers.dart';
import 'package:counter/features/timeline/timeline_record_card.dart';
import 'package:counter/features/timeline/timeline_sleep_details.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:flutter/material.dart';

class TimelineDayCardList extends StatefulWidget {
  const TimelineDayCardList({
    super.key,
    required this.date,
    required this.dateKey,
    required this.isFutureDate,
    required this.isActive,
    required this.showStatsView,
    required this.rules,
    this.liveRecordMaps,
    required this.onStop,
    required this.onDelete,
    required this.onEdit,
    this.onNavigateToDate,
    required this.titleFocus,
  });

  final DateTime date;
  final String dateKey;
  final bool isFutureDate;
  final bool isActive;
  final bool showStatsView;
  final List<CategoryRule> rules;
  final List<Map<String, dynamic>>? liveRecordMaps;
  final Future<void> Function(String systemRowId) onStop;
  final Future<void> Function(String systemRowId) onDelete;
  final void Function(Map<String, dynamic> data) onEdit;
  final void Function(DateTime date)? onNavigateToDate;
  final FocusNode titleFocus;

  @override
  State<TimelineDayCardList> createState() => TimelineDayCardListState();
}

class TimelineDayCardListState extends State<TimelineDayCardList>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => widget.isActive;

  @override
  void didUpdateWidget(covariant TimelineDayCardList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isActive != widget.isActive) updateKeepAlive();
  }

  List<Map<String, dynamic>> _recordMaps() {
    final db = DatabaseService.instance;
    final live = widget.liveRecordMaps;
    final startDayRecords =
        live ??
        (widget.isActive
            ? db.peekTimelineRecordsForDate(widget.date)
            : db.timelineBodyEntryForDate(widget.date).records);

    // The canonical Timeline index is start-time based for ordinary activity.
    // Sleep is a cross-midnight interval, so project it onto the wake date
    // without mutating its real timestamps. Two prior start-days safely cover
    // normal overnight sleep plus long recovery sessions.
    final priorStartDayRecords = <Map<String, dynamic>>[];
    for (var daysBack = 1; daysBack <= 2; daysBack++) {
      priorStartDayRecords.addAll(
        db.peekTimelineRecordsForDate(
          widget.date.subtract(Duration(days: daysBack)),
        ),
      );
    }
    return timelineProjectRecordsToWakeDay(
      targetDateKey: widget.dateKey,
      startDayRecords: startDayRecords,
      priorStartDayRecords: priorStartDayRecords,
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final db = DatabaseService.instance;
    final recordMaps = _recordMaps();

    // Online cold start is not an empty state. Until the first authoritative
    // records snapshot arrives, keep the active page in a stable loading state
    // instead of flashing "no records" and then replacing it moments later.
    if (recordMaps.isEmpty &&
        widget.isActive &&
        !db.recordsSnapshotReadyForDisplay) {
      return const AppLoading();
    }

    if (widget.showStatsView) {
      if (recordMaps.isEmpty) {
        return EmptyStatePlaceholder(
          icon: AppUiIcons.clock,
          titleL10nKey: 'empty_timeline_title',
          subtitleL10nKey: 'empty_timeline_subtitle',
          actionLabelL10nKey: 'empty_action_focus_search',
          onAction: () => widget.titleFocus.requestFocus(),
        );
      }
      return StatsView(
        records: recordMaps,
        rules: widget.rules,
        isFutureDate: widget.isFutureDate,
        selectedDate: widget.date,
        onDayChanged: widget.onNavigateToDate,
      );
    }

    if (recordMaps.isEmpty) {
      return EmptyStatePlaceholder(
        icon: AppUiIcons.clock,
        titleL10nKey: 'empty_timeline_title',
        subtitleL10nKey: 'empty_timeline_subtitle',
        actionLabelL10nKey: 'empty_action_focus_search',
        onAction: () => widget.titleFocus.requestFocus(),
      );
    }
    return TimelineLazyRecordList(
      recordMaps: recordMaps,
      dateKey: widget.dateKey,
      selectedDate: widget.date,
      selectedDateString: widget.dateKey,
      onStop: widget.onStop,
      onDelete: widget.onDelete,
      onEdit: widget.onEdit,
    );
  }
}

/// Virtualized timeline record list — no [StreamBuilder] over full list; active overlay optional.
class TimelineLazyRecordList extends StatefulWidget {
  const TimelineLazyRecordList({
    required this.recordMaps,
    required this.dateKey,
    required this.selectedDate,
    required this.selectedDateString,
    required this.onStop,
    required this.onDelete,
    required this.onEdit,
  });

  final List<Map<String, dynamic>> recordMaps;
  final String dateKey;
  final DateTime selectedDate;
  final String selectedDateString;
  final Future<void> Function(String systemRowId) onStop;
  final Future<void> Function(String systemRowId) onDelete;
  final void Function(Map<String, dynamic> data) onEdit;

  @override
  State<TimelineLazyRecordList> createState() => TimelineLazyRecordListState();
}

class TimelineLazyRecordListState extends State<TimelineLazyRecordList> {
  StreamSubscription<Map<String, dynamic>?>? _activeSub;
  Map<String, dynamic>? _active;
  String? _activeOtherDayStr;

  bool _mapLooksRunning(Map<String, dynamic> data) {
    final type = (data['type'] as String? ?? 'record');
    if (type != 'record') return false;
    return CategoryServiceExtension.isRecordMapActuallyRunning(data);
  }

  bool get _needsActiveOverlay =>
      widget.recordMaps.any(_mapLooksRunning) ||
      timelineIsToday(widget.selectedDate);

  @override
  void initState() {
    super.initState();
    if (_needsActiveOverlay) {
      _activeSub = DatabaseService.instance.activeRecordLiveStream.listen((active) {
        if (!mounted) return;
        String? otherDay;
        if (active != null) {
          otherDay = active['calendarDayStr'] as String?;
          if ((otherDay == null || otherDay.isEmpty)) {
            final st = active['startTime'] as DateTime?;
            if (st != null) {
              otherDay = timelineWallCalendarDayKeyFromUtcInstant(st);
            }
          }
        }
        setState(() {
          _active = active;
          _activeOtherDayStr = otherDay;
        });
      });
    }
  }

  @override
  void dispose() {
    _activeSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final sw = Stopwatch()..start();
    final maps = widget.recordMaps;
    if (kRebuildMetricsEnabled) {
      RebuildMetrics.instance.logTimelineVisibleBuild(
        itemCount: maps.length,
        ms: sw.elapsedMilliseconds,
      );
    }
    final viewportWidth = MediaQuery.sizeOf(context).width;
    final desktop = shellUsesSideNavigation(viewportWidth);
    return ListView.builder(
      key: const ValueKey('timeline-full-width-scroll-viewport'),
      padding: EdgeInsets.symmetric(
        horizontal: desktop ? 0 : 12,
        vertical: 12,
      ).copyWith(
        // The feed extends under the dock. Extra scroll extent lets the
        // final record be positioned fully ABOVE the floating controls.
        bottom: desktop ? 12 : 116 + MediaQuery.viewPaddingOf(context).bottom,
      ),
      physics: const AlwaysScrollableScrollPhysics(),
      cacheExtent: 320,
      addAutomaticKeepAlives: false,
      addRepaintBoundaries: true,
      itemCount: maps.length,
      itemBuilder: (context, index) {
        RebuildMetrics.instance.logTimelineRowBuildTick();
        final data = maps[index];
        final vm = DatabaseService.instance.timelineRowVmForRecordMapOrNull(
          widget.dateKey,
          data,
        );
        final biz = (data['record_id'] ?? '').toString().trim();
        final tileKey = ValueKey<String>(
          biz.isNotEmpty ? biz : 'record-fallback-$index',
        );
        String? otherDayBanner;
        if (_active != null &&
            biz.isNotEmpty &&
            biz == (_active!['record_id'] ?? '').toString().trim() &&
            _activeOtherDayStr != null &&
            _activeOtherDayStr!.isNotEmpty &&
            _activeOtherDayStr != widget.selectedDateString) {
          otherDayBanner = _activeOtherDayStr;
        }
        final card = KeyedSubtree(
          key: tileKey,
          child: RepaintBoundary(
            child: TimelineRecordCard(
              vm: vm,
              currentActivityFromDate: otherDayBanner,
              onStop: widget.onStop,
              onDelete: widget.onDelete,
              onEdit: () => widget.onEdit(data),
            ),
          ),
        );
        return Padding(
          padding: EdgeInsets.only(bottom: index < maps.length - 1 ? 10 : 0),
          child: desktop
              ? Align(
                  alignment: Alignment.topCenter,
                  child: ConstrainedBox(
                    key: ValueKey<String>('timeline-record-content-frame-$index'),
                    constraints: BoxConstraints(
                      maxWidth: shellReadableContentMaxWidth(viewportWidth),
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: kShellDesktopContentHorizontalPadding,
                      ),
                      child: card,
                    ),
                  ),
                )
              : card,
        );
      },
    );
  }
}
