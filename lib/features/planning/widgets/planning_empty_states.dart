import 'package:counter/core/app_ui_icons.dart';
import 'package:counter/core/widgets/app_loading.dart';
import 'package:counter/core/widgets/app_state_views.dart';
import 'package:flutter/foundation.dart';
import 'package:counter/features/shared/shared_widgets.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:flutter/material.dart';

/// Standard Planning day empty state (no tasks for selected day).
class PlanningDayEmptyState extends StatelessWidget {
  const PlanningDayEmptyState({
    super.key,
    this.onFocusQuickAdd,
  });

  final VoidCallback? onFocusQuickAdd;

  @override
  Widget build(BuildContext context) {
    return EmptyStatePlaceholder(
      icon: AppUiIcons.target,
      titleL10nKey: 'empty_planning_title',
      subtitleL10nKey: 'empty_planning_subtitle',
      actionLabelL10nKey: onFocusQuickAdd != null
          ? 'empty_action_focus_planning_field'
          : null,
      onAction: onFocusQuickAdd,
    );
  }
}

/// Empty state inside frozen plan card list (no action button).
class PlanningFrozenListEmptyState extends StatelessWidget {
  const PlanningFrozenListEmptyState({super.key, required this.scheme});

  final ColorScheme scheme;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: scheme.surface,
      child: const PlanningDayEmptyState(),
    );
  }
}

/// An absent browser snapshot is still loading; a read error must not
/// produce the same UI as an authoritative empty plan day.
Widget? planningDaySyncPlaceholder({
  required bool hasData,
  required bool hasError,
}) {
  if (hasData) return null;
  if (hasError) {
    return AppErrorState(message: t(currentLocale.value,
        kIsWeb ? 'sync_failed' : 'no_data_found'));
  }
  return kIsWeb ? const AppLoading() : null;
}
