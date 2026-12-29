part of '../app_shell.dart';

mixin ShellTabHost on ShellTaskActions, ShellEditHosts {
  /// Only Timeline and Plans use Menu's desktop content width.
  /// Called from the tab builders after MediaQuery is available.
  Widget _readableWorkPage(Widget page) {
    if (!shellUsesSideNavigation(MediaQuery.sizeOf(context).width)) {
      return page;
    }
    return Align(
      alignment: Alignment.topCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: settingsContentMaxWidth(context),
        ),
        child: page,
      ),
    );
  }

  Widget buildTimelineSwipeTab() {
    final sw = Stopwatch()..start();
    final child = TimelineSwipeWrapper(
      selectedDate: selectedDate,
      shellTabActive: shellPageIndex == 0,
      onDateChanged: (d) => applySharedSelectedDate(
        shellDateOnly(d),
        loadTimelineTasks: true,
      ),
      onJumpToConflict: jumpToConflictDate,
      tasks: tasks,
      tasksLoading: tasksLoading,
      titleController: titleController,
      titleFocus: titleFocus,
      selectedCategoryId: selectedCategoryId,
      onCategoryChanged: (id) => setState(() => selectedCategoryId = id),
      onStart: startTaskFromInput,
      onPlan: planTaskFromInput,
      onNewTaskForPastDate: openNewTaskForPastDate,
      onStopRecord: stopRecordByDocId,
      onDeleteRecord: deleteRecordByDocId,
      rules: rules,
      onShowEditRecordSheet:
          showEditRecordSheetForTimeline,
    );
    sw.stop();
    StartupLog.tabBuild(
      tab: 'Timeline',
      active: shellPageIndex == 0,
      ms: sw.elapsedMilliseconds,
    );
    // Keep the Timeline scroll viewport full width, centering only content.
    return child;
  }

  Widget buildPlanningSwipeTab() {
    final sw = Stopwatch()..start();
    final child = PlanningSwipeWrapper(
      selectedDate: selectedDate,
      shellTabActive: shellPageIndex == 1,
      onDateChanged: (d) => applySharedSelectedDate(shellDateOnly(d)),
      selectedCategoryId: selectedCategoryId,
      onCategoryChanged: (id) => setState(() => selectedCategoryId = id),
      onStartRecordFromTask: startRecordFromPlanning,
      onEditTask: (task) => openEditDialog(task),
    );
    sw.stop();
    StartupLog.tabBuild(
      tab: 'Plans',
      active: shellPageIndex == 1,
      ms: sw.elapsedMilliseconds,
    );
    return _readableWorkPage(child);
  }

  Widget buildCalendarTab() {
    return CalendarView(
      selectedDate: selectedDate,
      focusedDay: focusedDay,
      activeTab: shellPageIndexListenable,
      onSelectDate: (d, f) async {
        // Calendar day selection opens that day's Plans, not the new-plan sheet.
        // Update the shared date before switching the tab's rendered content.
        setState(() {
          selectedDate = shellDateOnly(d);
          focusedDay = shellDateOnly(f);
          setShellPageIndex(1);
        });
        selectedDateListenable.value = selectedDate;
      },
      onEditTask: openEditDialog,
      onStartRecordFromTask: startRecordFromPlanning,
    );
  }

  Widget buildListsTab() {
    return ListsPage(
      selectedDate: selectedDate,
      activeTab: shellPageIndexListenable,
      onDateChanged: (d) {
        final day = shellDateOnly(d);
        setState(() => selectedDate = day);
        selectedDateListenable.value = day;
      },
      onEditTask: openEditDialog,
    );
  }
}
