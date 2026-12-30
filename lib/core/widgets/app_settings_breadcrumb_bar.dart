import 'package:counter/core/widgets/app_glass_edge_fade.dart';
import 'package:counter/core/widgets/app_header.dart';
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
    final header = AppHeader.page(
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


/// Compatibility name only; the implementation belongs to AppHeader.page.
typedef AppSettingsBackHeader = AppHeaderPage;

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
