import 'package:counter/core/app_ui_icons.dart';
import 'package:flutter/material.dart';

/// Existing ExpansionTile interaction and geometry with canonical Fluent
/// disclosure artwork. One wrapper owns its stateful half-turn; callers never
/// supply an alternate feature-local glyph.
class AppExpansionTile extends StatelessWidget {
  const AppExpansionTile({
    super.key,
    required this.title,
    required this.children,
    this.initiallyExpanded = false,
    this.onExpansionChanged,
    this.tilePadding,
    this.childrenPadding,
    this.shape,
    this.collapsedShape,
  });

  final Widget title;
  final List<Widget> children;
  final bool initiallyExpanded;
  final ValueChanged<bool>? onExpansionChanged;
  final EdgeInsetsGeometry? tilePadding, childrenPadding;
  final ShapeBorder? shape, collapsedShape;

  @override
  Widget build(BuildContext context) => ExpansionTile(
    initiallyExpanded: initiallyExpanded,
    onExpansionChanged: onExpansionChanged,
    tilePadding: tilePadding,
    childrenPadding: childrenPadding,
    shape: shape,
    collapsedShape: collapsedShape,
    title: title,
    trailing: Builder(builder: (context) {
      // Read the original ExpansionTile controller, including restored
      // PageStorage state. Do not duplicate its expansion state.
      final controller = ExpansibleController.of(context);
      return ListenableBuilder(
        listenable: controller,
        builder: (_, child) => AnimatedRotation(
          turns: controller.isExpanded ? .5 : 0,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeIn,
          child: child,
        ),
        child: const Icon(AppUiIcons.chevronDown),
      );
    }),
    children: children,
  );
}
