import 'package:counter/core/app_icon_sizes.dart';
import 'package:counter/core/widgets/plan_time_task_card/plan_card_controls.dart';
import 'package:counter/core/widgets/plan_time_task_card/plan_card_geometry.dart';
import 'package:counter/core/widgets/plan_time_task_card/plan_card_progress.dart';
import 'package:counter/core/widgets/plan_time_task_card/plan_card_density.dart';
import 'package:counter/core/widgets/plan_time_task_card/plan_card_tags.dart';
import 'package:counter/core/widgets/plan_time_task_card/plan_card_sections.dart';
import 'package:counter/data/models.dart';
import 'package:flutter/material.dart';

// --- Time View explicit CardPlan density layouts --------------------------------

/// Routes Time View blocks to explicit CardPlan layouts (tags always visible).
class TimeViewDensityBody extends StatelessWidget {
  const TimeViewDensityBody({
    required this.visual,
    required this.heightPx,
    required this.task,
    required this.timeLabel,
    required this.categoryTrail,
    required this.categoryColor,
    required this.displayIsDone,
    required this.selectMode,
    required this.isSelected,
    required this.hasRepeat,
    required this.showPlay,
    required this.visibleTags,
    required this.scheduleConflict,
    required this.toggleDoneEnabled,
    required this.metaIcons,
    required this.showProgressBar,
    required this.metricsBlock,
    required this.spacing,
    this.onToggleDone,
    this.onSelectToggle,
    this.onPlay,
    this.onOpenMenu,
    this.onBodyTap,
    this.onBodyLongPress,
  });

  final PlanTimeCardVisualDensity visual;
  final double heightPx;
  final PlanningTask task;
  final String timeLabel;
  final String categoryTrail;
  final Color categoryColor;
  final bool displayIsDone;
  final bool selectMode;
  final bool isSelected;
  final bool hasRepeat;
  final bool showPlay;
  final List<Tag> visibleTags;
  final bool scheduleConflict;
  final bool toggleDoneEnabled;
  final List<Widget> metaIcons;
  final bool showProgressBar;
  final PlanCardProgressSlot? metricsBlock;
  final PlanCardVerticalSpacing spacing;
  final VoidCallback? onToggleDone;
  final VoidCallback? onSelectToggle;
  final VoidCallback? onPlay;
  final void Function(BuildContext)? onOpenMenu;
  final VoidCallback? onBodyTap;
  final VoidCallback? onBodyLongPress;

  @override
  Widget build(BuildContext context) {
    final common = TimeViewCardCommon(
      task: task,
      timeLabel: timeLabel,
      categoryTrail: categoryTrail,
      categoryColor: categoryColor,
      displayIsDone: displayIsDone,
      selectMode: selectMode,
      isSelected: isSelected,
      hasRepeat: hasRepeat,
      showPlay: showPlay,
      visibleTags: visibleTags,
      scheduleConflict: scheduleConflict,
      toggleDoneEnabled: toggleDoneEnabled,
      metaIcons: metaIcons,
      showProgressBar: showProgressBar,
      metricsBlock: metricsBlock,
      spacing: spacing,
      onToggleDone: onToggleDone,
      onSelectToggle: onSelectToggle,
      onPlay: onPlay,
      onOpenMenu: onOpenMenu,
      onBodyTap: onBodyTap,
      onBodyLongPress: onBodyLongPress,
    );
    return switch (visual) {
      PlanTimeCardVisualDensity.verySmall => TimeViewVerySmallLayout(
        common: common,
        heightPx: heightPx,
      ),
      PlanTimeCardVisualDensity.small => TimeViewSmallLayout(
        common: common,
        heightPx: heightPx,
      ),
      PlanTimeCardVisualDensity.moreCompact => TimeViewMoreCompactLayout(
        common: common,
        heightPx: heightPx,
      ),
      PlanTimeCardVisualDensity.compact => TimeViewCompactLayout(
        common: common,
        heightPx: heightPx,
      ),
      PlanTimeCardVisualDensity.medium => TimeViewMediumLayout(
        common: common,
        heightPx: heightPx,
      ),
    };
  }
}

class TimeViewCardCommon {
  const TimeViewCardCommon({
    required this.task,
    required this.timeLabel,
    required this.categoryTrail,
    required this.categoryColor,
    required this.displayIsDone,
    required this.selectMode,
    required this.isSelected,
    required this.hasRepeat,
    required this.showPlay,
    required this.visibleTags,
    required this.scheduleConflict,
    required this.toggleDoneEnabled,
    required this.metaIcons,
    required this.showProgressBar,
    required this.metricsBlock,
    required this.spacing,
    this.onToggleDone,
    this.onSelectToggle,
    this.onPlay,
    this.onOpenMenu,
    this.onBodyTap,
    this.onBodyLongPress,
  });

  final PlanningTask task;
  final String timeLabel;
  final String categoryTrail;
  final Color categoryColor;
  final bool displayIsDone;
  final bool selectMode;
  final bool isSelected;
  final bool hasRepeat;
  final bool showPlay;
  final List<Tag> visibleTags;
  final bool scheduleConflict;
  final bool toggleDoneEnabled;
  final List<Widget> metaIcons;
  final bool showProgressBar;
  final PlanCardProgressSlot? metricsBlock;
  final PlanCardVerticalSpacing spacing;
  final VoidCallback? onToggleDone;
  final VoidCallback? onSelectToggle;
  final VoidCallback? onPlay;
  final void Function(BuildContext)? onOpenMenu;
  final VoidCallback? onBodyTap;
  final VoidCallback? onBodyLongPress;
}

class TimeViewLeftControls extends StatelessWidget {
  const TimeViewLeftControls({required this.common, this.inlinePlay = true});

  final TimeViewCardCommon common;
  final bool inlinePlay;

  @override
  Widget build(BuildContext context) {
    if (inlinePlay) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          PlanCardCheckbox(
            selectMode: common.selectMode,
            isSelected: common.isSelected,
            displayIsDone: common.displayIsDone,
            toggleDoneEnabled: common.toggleDoneEnabled,
            onToggleDone: common.onToggleDone,
            onSelectToggle: common.onSelectToggle,
          ),
          if (common.showPlay) ...[
            const SizedBox(width: PlanCardGeom.playAfterCheckboxGap),
            PlanCardPlayButton(onPlay: common.onPlay),
          ],
        ],
      );
    }
    return PlanCardControlRail(
      showPlay: common.showPlay,
      selectMode: common.selectMode,
      isSelected: common.isSelected,
      displayIsDone: common.displayIsDone,
      toggleDoneEnabled: common.toggleDoneEnabled,
      onToggleDone: common.onToggleDone,
      onSelectToggle: common.onSelectToggle,
      onPlay: common.onPlay,
    );
  }
}

/// Responsive CardPlan shell with one invariant edge inset.
class TimeViewResponsiveShell extends StatelessWidget {
  const TimeViewResponsiveShell({
    required this.heightPx,
    required this.leftControls,
    required this.center,
    this.menu,
    this.padVertical = PlanCardGeom.padTopSmall,
    this.horizontalPadLeft = PlanCardGeom.padLeft,
    this.horizontalPadRight = PlanCardGeom.padRight,
  });

  final double heightPx;
  final Widget leftControls;
  final Widget center;
  final Widget? menu;
  final double padVertical;
  final double horizontalPadLeft;
  final double horizontalPadRight;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: heightPx,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          horizontalPadLeft,
          padVertical,
          horizontalPadRight,
          padVertical,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            leftControls,
            const SizedBox(width: PlanCardGeom.timeViewRailToContentGap),
            Expanded(child: center),
            ?menu,
          ],
        ),
      ),
    );
  }
}

/// Vertical-rail CardPlan shell for Compact / Medium densities.
class TimeViewVerticalShell extends StatelessWidget {
  const TimeViewVerticalShell({
    required this.heightPx,
    required this.common,
    required this.body,
    this.padTop = PlanCardGeom.padTopMediumLarge,
    this.padBottom = PlanCardGeom.footerBottomPad,
  });

  final double heightPx;
  final TimeViewCardCommon common;
  final Widget body;
  final double padTop;
  final double padBottom;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: heightPx,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          PlanCardGeom.padLeft,
          padTop,
          PlanCardGeom.padRight,
          padBottom,
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TimeViewLeftControls(common: common, inlinePlay: false),
            const SizedBox(width: PlanCardGeom.timeViewRailToContentGap),
            Expanded(child: body),
          ],
        ),
      ),
    );
  }
}

/// VerySmall — title + tags fit beside the canonical checkbox.
/// Trailing Play / Options are owned by [PlanTimeTaskCard].
class TimeViewVerySmallLayout extends StatelessWidget {
  const TimeViewVerySmallLayout({
    required this.common,
    required this.heightPx,
  });

  final TimeViewCardCommon common;
  final double heightPx;

  @override
  Widget build(BuildContext context) {
    return _TimeViewShortStackLayout(common: common, heightPx: heightPx);
  }
}

/// Small — first footer/progress tier (30-minute reference is 75px).
class TimeViewSmallLayout extends StatelessWidget {
  const TimeViewSmallLayout({required this.common, required this.heightPx});

  final TimeViewCardCommon common;
  final double heightPx;

  @override
  Widget build(BuildContext context) {
    return _TimeViewFooterStackLayout(
      common: common,
      heightPx: heightPx,
      tight: true,
      fullProgressSlot: false,
    );
  }
}

/// MoreCompact — same hierarchy as Small with additional vertical air.
class TimeViewMoreCompactLayout extends StatelessWidget {
  const TimeViewMoreCompactLayout({
    required this.common,
    required this.heightPx,
  });

  final TimeViewCardCommon common;
  final double heightPx;

  @override
  Widget build(BuildContext context) {
    return _TimeViewFooterStackLayout(
      common: common,
      heightPx: heightPx,
      tight: false,
      fullProgressSlot: false,
    );
  }
}

/// Compact — footer/progress hierarchy for mid-height Time View cards.
class TimeViewCompactLayout extends StatelessWidget {
  const TimeViewCompactLayout({required this.common, required this.heightPx});

  final TimeViewCardCommon common;
  final double heightPx;

  @override
  Widget build(BuildContext context) {
    return _TimeViewFooterStackLayout(
      common: common,
      heightPx: heightPx,
      tight: false,
      fullProgressSlot: false,
    );
  }
}

/// Medium — same hierarchy with the live actual-time slot retained.
class TimeViewMediumLayout extends StatelessWidget {
  const TimeViewMediumLayout({required this.common, required this.heightPx});

  final TimeViewCardCommon common;
  final double heightPx;

  @override
  Widget build(BuildContext context) {
    return _TimeViewFooterStackLayout(
      common: common,
      heightPx: heightPx,
      tight: false,
      fullProgressSlot: true,
    );
  }
}

class _TimeViewShortStackLayout extends StatelessWidget {
  const _TimeViewShortStackLayout({required this.common, required this.heightPx});

  final TimeViewCardCommon common;
  final double heightPx;

  @override
  Widget build(BuildContext context) {
    const contentLeft =
        PlanCardGeom.padLeft +
        PlanCardGeom.controlSize +
        PlanCardGeom.timeViewRailToContentGap;
    return SizedBox(
      height: heightPx,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: PlanCardGeom.padLeft,
            top: PlanCardGeom.padTopSmall,
            child: PlanCardCheckbox(
              selectMode: common.selectMode,
              isSelected: common.isSelected,
              displayIsDone: common.displayIsDone,
              toggleDoneEnabled: common.toggleDoneEnabled,
              onToggleDone: common.onToggleDone,
              onSelectToggle: common.onSelectToggle,
            ),
          ),
          Positioned(
            left: contentLeft,
            right: PlanCardGeom.padRight,
            top: 0,
            bottom: 0,
            child: PlanCardBodyTapShell(
              onTap: common.onBodyTap,
              onLongPress: common.onBodyLongPress,
              child: LayoutBuilder(
                builder: (context, constraints) {
                  // Keep the two-line format on narrow cards to avoid
                  // sacrificing title and tag visibility.
                  final timeOnRight = common.timeLabel.isNotEmpty &&
                      constraints.maxWidth >= 290;
                  final hasSecondLine = common.visibleTags.isNotEmpty ||
                      (!timeOnRight && common.timeLabel.isNotEmpty);
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            SizedBox(
                              height: PlanCardGeom.titleLineHeight,
                              child: Transform.translate(
                                offset: const Offset(0, -1),
                                child: PlanCardTitleRow(
                                  title: common.task.title,
                                  displayIsDone: common.displayIsDone,
                                  hasRepeat: common.hasRepeat,
                                  maxLines: 1,
                                  metaIcons: common.metaIcons,
                                ),
                              ),
                            ),
                            if (hasSecondLine) ...[
                              const SizedBox(height: PlanCardGeom.timeViewTitleToTagsGap),
                              TimeViewTagsRow(
                                tags: common.visibleTags,
                                trailing: !timeOnRight &&
                                        common.timeLabel.isNotEmpty
                                    ? PlanCardTimeText(label: common.timeLabel)
                                    : null,
                              ),
                            ],
                          ],
                        ),
                      ),
                      if (timeOnRight) ...[
                        const SizedBox(width: 12),
                        Container(
                          width: 1,
                          height: 22,
                          color: PlanCardTokens.dividerFor(context),
                        ),
                        const SizedBox(width: 10),
                        Icon(
                          Icons.access_time_rounded,
                          size: AppIconSizes.minimum,
                          color: PlanCardTokens.timeFor(context),
                        ),
                        const SizedBox(width: 6),
                        PlanCardTimeText(label: common.timeLabel),
                      ],
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TimeViewFooterStackLayout extends StatelessWidget {
  const _TimeViewFooterStackLayout({
    required this.common,
    required this.heightPx,
    required this.tight,
    required this.fullProgressSlot,
  });

  final TimeViewCardCommon common;
  final double heightPx;
  final bool tight;
  final bool fullProgressSlot;

  @override
  Widget build(BuildContext context) {
    const contentLeft =
        PlanCardGeom.padLeft +
        PlanCardGeom.controlSize +
        PlanCardGeom.timeViewRailToContentGap;
    final contentTop = tight ? PlanCardGeom.timeViewTightContentTop : 8.0;
    final titleToTags =
        tight ? 5.0 : PlanCardGeom.timeViewTitleToTagsGap;
    final footerBottom = tight
        ? PlanCardGeom.timeViewTightFooterBottomPad
        : PlanCardGeom.timeViewFooterBottomPad;
    final progressToFooter = tight
        ? PlanCardGeom.timeViewTightProgressToFooterGap
        : PlanCardGeom.timeViewProgressToFooterGap;
    final showFooter =
        common.categoryTrail.trim().isNotEmpty || common.timeLabel.isNotEmpty;
    final metrics = common.metricsBlock;
    final showProgress = common.showProgressBar && metrics != null;
    final progressHeight = fullProgressSlot && metrics != null
        ? common.spacing.progressSlotHeight(
            hasTrackedProgress: metrics.planTrackedSeconds > 0 || metrics.isRunning,
          )
        : PlanCardGeom.progressBarHeight;

    // A fixed 14dp footer cannot paint a 20dp glyph. Expand only if
    // the real duration block has spare room for the original rows. Otherwise
    // retain the same warning in the existing 20dp title metadata rail.
    final hasConflictIcon = common.scheduleConflict &&
        common.timeLabel.isNotEmpty && showFooter;
    final contentEnd = contentTop + PlanCardGeom.titleLineHeight +
        (common.visibleTags.isNotEmpty
            ? titleToTags + PlanCardGeom.tagRowHeight
            : 0);
    final footerCanFitIcon = heightPx - footerBottom - AppIconSizes.minimum -
        (showProgress ? progressToFooter + progressHeight : 0) >= contentEnd;
    final warningInTitle = hasConflictIcon && !footerCanFitIcon;
    final footerHeight = hasConflictIcon && footerCanFitIcon
        ? AppIconSizes.minimum
        : PlanCardGeom.footerTextHeight;

    Widget? progress;
    if (showProgress && metrics != null) {
      progress = fullProgressSlot
          ? metrics
          : PlanCardProgressRow(
              trackedSeconds: metrics.planTrackedSeconds,
              estimatedSeconds: metrics.planEstimatedSeconds ?? 0,
              categoryColor: common.categoryColor,
              compact: true,
              alwaysShowTrack: true,
              trackHeight: PlanCardGeom.progressBarHeight,
            );
    }

    return SizedBox(
      height: heightPx,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned(
            left: PlanCardGeom.padLeft,
            top: PlanCardGeom.padTopMediumLarge,
            child: PlanCardCheckbox(
              selectMode: common.selectMode,
              isSelected: common.isSelected,
              displayIsDone: common.displayIsDone,
              toggleDoneEnabled: common.toggleDoneEnabled,
              onToggleDone: common.onToggleDone,
              onSelectToggle: common.onSelectToggle,
            ),
          ),
          Positioned(
            left: contentLeft,
            right: PlanCardGeom.padRight,
            top: 0,
            bottom: 0,
            child: PlanCardBodyTapShell(
              onTap: common.onBodyTap,
              onLongPress: common.onBodyLongPress,
              child: Stack(
                children: [
                  Positioned(
                    left: 0,
                    right: 0,
                    top: contentTop,
                    height: PlanCardGeom.titleLineHeight,
                    child: Transform.translate(
                      // The tall card title sits 2px above the checkbox top.
                      // Move only the title; keep tags and footer anchored.
                      offset: Offset(0, fullProgressSlot ? 2.0 : 0.0),
                      child: PlanCardTitleRow(
                        title: common.task.title,
                        displayIsDone: common.displayIsDone,
                        hasRepeat: common.hasRepeat,
                        maxLines: 1,
                        metaIcons: [
                          ...common.metaIcons,
                          if (warningInTitle) ...[
                            if (common.metaIcons.isNotEmpty)
                              const SizedBox(width: 4),
                            const PlanCardScheduleConflictIcon(),
                          ],
                        ],
                      ),
                    ),
                  ),
                  if (common.visibleTags.isNotEmpty)
                    Positioned(
                      left: 0,
                      right: 0,
                      top:
                          contentTop +
                          PlanCardGeom.titleLineHeight +
                          titleToTags,
                      height: PlanCardGeom.tagRowHeight,
                      child: TimeViewTagsRow(tags: common.visibleTags),
                    ),
                  if (progress != null)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom:
                          footerBottom +
                          footerHeight +
                          progressToFooter,
                      height: progressHeight,
                      child: progress,
                    ),
                  if (showFooter)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: footerBottom,
                      height: footerHeight,
                      child: PlanCardFooterRow(
                        categoryTrail: common.categoryTrail,
                        timeLabel: common.timeLabel,
                        scheduleConflict: common.scheduleConflict && !warningInTitle,
                        categoryColor: common.categoryColor,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

// --- CardPlan_Small (legacy list path) ----------------------------------------

class TimelinePlanCardSmall extends StatelessWidget {
  const TimelinePlanCardSmall({
    required this.task,
    required this.timeLabel,
    required this.displayIsDone,
    required this.selectMode,
    required this.isSelected,
    required this.hasRepeat,
    required this.showPlay,
    required this.visibleTags,
    required this.toggleDoneEnabled,
    this.metaIcons = const [],
    this.metricsBlock,
    this.timelineFillHeight = false,
    this.categoryTrail = '',
    this.categoryColor = PlanCardTokens.breadcrumbFallbackColor,
    this.scheduleConflict = false,
    this.onToggleDone,
    this.onSelectToggle,
    this.onPlay,
    this.onOpenMenu,
    this.onBodyTap,
    this.onBodyLongPress,
  });

  final PlanningTask task;
  final String timeLabel;
  final bool displayIsDone;
  final bool selectMode;
  final bool isSelected;
  final bool hasRepeat;
  final bool showPlay;
  final List<Tag> visibleTags;
  final bool toggleDoneEnabled;
  final List<Widget> metaIcons;
  final PlanCardProgressSlot? metricsBlock;
  final bool timelineFillHeight;
  final String categoryTrail;
  final Color categoryColor;
  final bool scheduleConflict;
  final VoidCallback? onToggleDone;
  final VoidCallback? onSelectToggle;
  final VoidCallback? onPlay;
  final void Function(BuildContext)? onOpenMenu;
  final VoidCallback? onBodyTap;
  final VoidCallback? onBodyLongPress;

  @override
  Widget build(BuildContext context) {
    final showTagRow = !timelineFillHeight && visibleTags.isNotEmpty;
    return Padding(
      padding: EdgeInsets.fromLTRB(
        PlanCardGeom.padLeft,
        timelineFillHeight
            ? PlanCardGeom.padTopSmall
            : PlanCardGeom.padTopSmall,
        PlanCardGeom.padRight,
        timelineFillHeight
            ? PlanCardGeom.footerBottomPad
            : PlanCardGeom.padTopSmall,
      ),
      child: Row(
        crossAxisAlignment: timelineFillHeight
            ? CrossAxisAlignment.stretch
            : CrossAxisAlignment.start,
        children: [
          PlanCardCheckbox(
            selectMode: selectMode,
            isSelected: isSelected,
            displayIsDone: displayIsDone,
            toggleDoneEnabled: toggleDoneEnabled,
            onToggleDone: onToggleDone,
            onSelectToggle: onSelectToggle,
          ),
          if (showPlay) ...[
            const SizedBox(width: PlanCardGeom.playAfterCheckboxGap),
            PlanCardPlayButton(onPlay: onPlay),
            const SizedBox(width: PlanCardGeom.playAfterCheckboxGap),
          ] else
            SizedBox(
              width:
                  PlanCardGeom.contentXSmall -
                  PlanCardGeom.padLeft -
                  PlanCardGeom.controlSize,
            ),
          Expanded(
            child: PlanCardBodyTapShell(
              onTap: onBodyTap,
              onLongPress: onBodyLongPress,
              child: timelineFillHeight
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        SizedBox(
                          height: PlanCardGeom.controlSize,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: PlanCardTitleRow(
                              title: task.title,
                              displayIsDone: displayIsDone,
                              hasRepeat: hasRepeat,
                              maxLines: 1,
                              metaIcons: metaIcons,
                            ),
                          ),
                        ),
                        const Spacer(),
                        PlanCardFooterRow(
                          categoryTrail: '',
                          timeLabel: timeLabel,
                          scheduleConflict: scheduleConflict,
                          categoryColor: categoryColor,
                        ),
                      ],
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          height: PlanCardGeom.controlSize,
                          child: Align(
                            alignment: Alignment.centerLeft,
                            child: PlanCardTitleRow(
                              title: task.title,
                              displayIsDone: displayIsDone,
                              hasRepeat: hasRepeat,
                              maxLines: 1,
                              metaIcons: metaIcons,
                            ),
                          ),
                        ),
                        if (showTagRow)
                          Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: PlanCardTagsRow(tags: visibleTags),
                          ),
                        if (metricsBlock != null)
                          Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: metricsBlock!,
                          ),
                      ],
                    ),
            ),
          ),
          if (onOpenMenu != null)
            Padding(
              padding: const EdgeInsets.only(left: 4),
              child: PlanCardMenuButton(onOpenMenu: onOpenMenu!),
            ),
        ],
      ),
    );
  }
}

// --- CardPlan_Medium / CardPlan_Large (invariant skeleton) --------------------

class TimelinePlanCardMedium extends StatelessWidget {
  const TimelinePlanCardMedium({
    required this.task,
    required this.timeLabel,
    required this.categoryTrail,
    required this.displayIsDone,
    required this.selectMode,
    required this.isSelected,
    required this.hasRepeat,
    required this.showPlay,
    required this.visibleTags,
    required this.scheduleConflict,
    required this.toggleDoneEnabled,
    required this.titleMaxLines,
    this.metaIcons = const [],
    this.metricsBlock,
    this.categoryColor = PlanCardTokens.breadcrumbFallbackColor,
    this.spacing = PlanCardVerticalSpacing.shared,
    this.timelineFillHeight = false,
    this.onToggleDone,
    this.onSelectToggle,
    this.onPlay,
    this.onOpenMenu,
    this.onBodyTap,
    this.onBodyLongPress,
  });

  final PlanningTask task;
  final String timeLabel;
  final String categoryTrail;
  final bool displayIsDone;
  final bool selectMode;
  final bool isSelected;
  final bool hasRepeat;
  final bool showPlay;
  final List<Tag> visibleTags;
  final bool scheduleConflict;
  final bool toggleDoneEnabled;
  final int titleMaxLines;
  final List<Widget> metaIcons;
  final PlanCardProgressSlot? metricsBlock;
  final Color categoryColor;
  final PlanCardVerticalSpacing spacing;
  final bool timelineFillHeight;
  final VoidCallback? onToggleDone;
  final VoidCallback? onSelectToggle;
  final VoidCallback? onPlay;
  final void Function(BuildContext)? onOpenMenu;
  final VoidCallback? onBodyTap;
  final VoidCallback? onBodyLongPress;

  @override
  Widget build(BuildContext context) {
    final progressSlot =
        metricsBlock ??
        PlanCardProgressSlot(
          planTrackedSeconds: 0,
          categoryColor: categoryColor,
          spacing: spacing,
        );
    return PlanCardRailShell(
      showPlay: showPlay,
      selectMode: selectMode,
      isSelected: isSelected,
      displayIsDone: displayIsDone,
      toggleDoneEnabled: toggleDoneEnabled,
      spacing: spacing,
      fillHeight: timelineFillHeight,
      onToggleDone: onToggleDone,
      onSelectToggle: onSelectToggle,
      onPlay: onPlay,
      body: PlanCardInvariantBody(
        task: task,
        titleMaxLines: titleMaxLines,
        visibleTags: visibleTags,
        displayIsDone: displayIsDone,
        hasRepeat: hasRepeat,
        metaIcons: metaIcons,
        progressSlot: progressSlot,
        categoryTrail: categoryTrail,
        timeLabel: timeLabel,
        scheduleConflict: scheduleConflict,
        categoryColor: categoryColor,
        spacing: spacing,
        anchorFooterBottom: timelineFillHeight,
        onOpenMenu: onOpenMenu,
        onBodyTap: onBodyTap,
        onBodyLongPress: onBodyLongPress,
      ),
    );
  }
}

class TimelinePlanCardLarge extends StatelessWidget {
  const TimelinePlanCardLarge({
    required this.task,
    required this.timeLabel,
    required this.categoryTrail,
    required this.displayIsDone,
    required this.selectMode,
    required this.isSelected,
    required this.hasRepeat,
    required this.showPlay,
    required this.visibleTags,
    required this.scheduleConflict,
    required this.toggleDoneEnabled,
    this.metaIcons = const [],
    this.metricsBlock,
    this.categoryColor = PlanCardTokens.breadcrumbFallbackColor,
    this.spacing = PlanCardVerticalSpacing.shared,
    this.timelineFillHeight = false,
    this.onToggleDone,
    this.onSelectToggle,
    this.onPlay,
    this.onOpenMenu,
    this.onBodyTap,
    this.onBodyLongPress,
  });

  final PlanningTask task;
  final String timeLabel;
  final String categoryTrail;
  final bool displayIsDone;
  final bool selectMode;
  final bool isSelected;
  final bool hasRepeat;
  final bool showPlay;
  final List<Tag> visibleTags;
  final bool scheduleConflict;
  final bool toggleDoneEnabled;
  final List<Widget> metaIcons;
  final PlanCardProgressSlot? metricsBlock;
  final Color categoryColor;
  final PlanCardVerticalSpacing spacing;
  final bool timelineFillHeight;
  final VoidCallback? onToggleDone;
  final VoidCallback? onSelectToggle;
  final VoidCallback? onPlay;
  final void Function(BuildContext)? onOpenMenu;
  final VoidCallback? onBodyTap;
  final VoidCallback? onBodyLongPress;

  @override
  Widget build(BuildContext context) {
    final progressSlot =
        metricsBlock ??
        PlanCardProgressSlot(
          planTrackedSeconds: 0,
          categoryColor: categoryColor,
          spacing: spacing,
        );
    return PlanCardRailShell(
      showPlay: showPlay,
      selectMode: selectMode,
      isSelected: isSelected,
      displayIsDone: displayIsDone,
      toggleDoneEnabled: toggleDoneEnabled,
      spacing: spacing,
      fillHeight: timelineFillHeight,
      onToggleDone: onToggleDone,
      onSelectToggle: onSelectToggle,
      onPlay: onPlay,
      body: PlanCardInvariantBody(
        task: task,
        titleMaxLines: 3,
        visibleTags: visibleTags,
        displayIsDone: displayIsDone,
        hasRepeat: hasRepeat,
        metaIcons: metaIcons,
        progressSlot: progressSlot,
        categoryTrail: categoryTrail,
        timeLabel: timeLabel,
        scheduleConflict: scheduleConflict,
        categoryColor: categoryColor,
        spacing: spacing,
        anchorFooterBottom: timelineFillHeight,
        onOpenMenu: onOpenMenu,
        onBodyTap: onBodyTap,
        onBodyLongPress: onBodyLongPress,
      ),
    );
  }
}
