import 'package:counter/core/app_ui_icons.dart';
import 'package:counter/core/widgets/app_glass_edge_fade.dart';
import 'package:counter/core/widgets/app_icon_button.dart';
import 'package:counter/core/shell_adaptive.dart';
import 'package:counter/core/widgets/app_settings_layout.dart';
import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/material.dart';

/// A single-line Settings header: approved frosted circular back action and title.
/// The parent name is an accessibility/tooltip label, not a visible extra row.
class AppSettingsBreadcrumbBar extends StatelessWidget
    implements PreferredSizeWidget {
  const AppSettingsBreadcrumbBar({
    super.key,
    required this.parentLabel,
    required this.title,
    required this.onBack,
    this.actions,
    this.bottom,
    this.alignWithSettingsBody = false,
  });

  final String parentLabel;
  final String title;
  final VoidCallback onBack;
  final List<Widget>? actions;
  final PreferredSizeWidget? bottom;
  final bool alignWithSettingsBody;

  @override
  Size get preferredSize =>
      Size.fromHeight(72 + (bottom?.preferredSize.height ?? 0));

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final desktop = shellUsesSideNavigation(MediaQuery.sizeOf(context).width);
    final header = AppSettingsBackHeader(
      parentLabel: parentLabel,
      title: title,
      onBack: onBack,
    );

    return AppBar(
      toolbarHeight: 72,
      titleSpacing: alignWithSettingsBody ? 0 : 16,
      automaticallyImplyLeading: false,
      backgroundColor: scheme.surfaceContainerLowest,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
      elevation: 0,
      flexibleSpace: AppGlassEdgeFade(
        edge: AppGlassEdge.top,
        surfaceColor: scheme.surfaceContainerLowest,
        blurSigma: 16,
      ),
      title: alignWithSettingsBody
          ? Align(
              alignment: Alignment.center,
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: settingsContentMaxWidth(context),
                ),
                child: SizedBox(
                  width: double.infinity,
                  child: Padding(
                    padding: EdgeInsets.symmetric(
                      horizontal: desktop
                          ? kShellDesktopContentHorizontalPadding
                          : 16,
                    ),
                    child: header,
                  ),
                ),
              ),
            )
          : header,
      actions: actions,
      bottom: bottom,
    );
  }
}


/// Shared back-and-title row for pinned headers and app bars.
class AppSettingsBackHeader extends StatelessWidget {
  const AppSettingsBackHeader({
    super.key,
    required this.parentLabel,
    required this.title,
    required this.onBack,
    this.actions = const <Widget>[],
  });

  final String parentLabel;
  final String title;
  final VoidCallback onBack;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      AppIconButton(
        icon: AppUiIcons.arrowLeftDirectional,
        tooltip: parentLabel,
        onPressed: onBack,
        variant: AppIconButtonVariant.frosted,
        shape: AppIconButtonShape.circular,
        size: AppIconButtonSize.l,
      ),
      const SizedBox(width: 12),
      Expanded(
        child: Text(
          title,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: Theme.of(context).textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      for (final action in actions) ...[
        const SizedBox(width: 4),
        action,
      ],
    ],
  );
}

/// The phone shell keeps destinations mounted. System Back belongs only to
/// the currently visible secondary destination; desktop sidebar roots and
/// independently pushed routes retain their ordinary navigation behavior.
class AppSettingsShellBackScope extends StatelessWidget {
  const AppSettingsShellBackScope({
    super.key,
    required this.activeTab,
    required this.tabIndex,
    required this.onBack,
    required this.child,
  });

  final ValueListenable<int>? activeTab;
  final int tabIndex;
  final VoidCallback? onBack;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final tab = activeTab;
    final back = onBack;
    if (tab == null || back == null ||
        shellUsesSideNavigation(MediaQuery.sizeOf(context).width)) {
      return child;
    }
    return ValueListenableBuilder<int>(
      valueListenable: tab,
      child: child,
      builder: (context, selectedTab, child) => PopScope(
        canPop: selectedTab != tabIndex,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop && selectedTab == tabIndex) back();
        },
        child: child!,
      ),
    );
  }
}
