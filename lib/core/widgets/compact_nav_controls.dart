import 'package:counter/core/app_control_tokens.dart';
import 'package:counter/core/shell_adaptive.dart';
import 'package:counter/core/widgets/app_button.dart';
import 'package:counter/core/widgets/app_text_field.dart';
import 'package:flutter/material.dart';

const double kAppCompactControlHeight = 44;
const double kAppQuickEntryControlHeight = AppControlTokens.height;
const double kAppCompactControlFontSize = 12;

ButtonStyle appCompactSegmentedButtonStyle(
  BuildContext context, {
  double segmentWidth = 84,
}) {
  return SegmentedButton.styleFrom(
    selectedBackgroundColor: Theme.of(context).colorScheme.primary,
    selectedForegroundColor: Theme.of(context).colorScheme.onPrimary,
    backgroundColor: Theme.of(context).colorScheme.surfaceContainerHighest,
    foregroundColor: Theme.of(context).colorScheme.onSurfaceVariant,
    side: BorderSide(color: Theme.of(context).colorScheme.outline),
    fixedSize: Size(segmentWidth, kAppCompactControlHeight),
    tapTargetSize: MaterialTapTargetSize.padded,
    padding: EdgeInsets.zero,
    textStyle: TextStyle(
      fontSize: kAppCompactControlFontSize,
      fontWeight: FontWeight.w600,
      height: 1.1,
    ),
    visualDensity: VisualDensity.compact,
  );
}

class AppCompactSegmentLabel extends StatelessWidget {
  const AppCompactSegmentLabel({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final inherited = DefaultTextStyle.of(context).style;
    final style = inherited.copyWith(
      fontSize: kAppCompactControlFontSize,
      fontWeight: FontWeight.w600,
      height: 1.1,
    );
    return SizedBox(
      height: kAppCompactControlHeight,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            softWrap: false,
            textAlign: TextAlign.center,
            style: style,
            textHeightBehavior: const TextHeightBehavior(
              applyHeightToFirstAscent: false,
              applyHeightToLastDescent: false,
            ),
          ),
        ),
      ),
    );
  }
}

class AppCompactTextTab extends StatelessWidget {
  const AppCompactTextTab({super.key, required this.text, this.fontSize = kAppCompactControlFontSize, this.inheritWeight = false});

  final String text;
  final double fontSize;
  final bool inheritWeight;

  @override
  Widget build(BuildContext context) {
    final inherited = DefaultTextStyle.of(context).style;
    final style = inherited.copyWith(
      fontSize: fontSize,
      fontWeight: inheritWeight ? inherited.fontWeight : FontWeight.w600,
      height: 1.1,
    );
    return SizedBox(
      height: kAppCompactControlHeight,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            text,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            softWrap: false,
            textAlign: TextAlign.center,
            style: style,
            textHeightBehavior: const TextHeightBehavior(
              applyHeightToFirstAscent: false,
              applyHeightToLastDescent: false,
            ),
          ),
        ),
      ),
    );
  }
}

/// Text-only view tab. Hover changes the label color, not its rectangle.
/// This widget owns only its local hover state and never rebuilds its owning screen.
class AppTextModeTab extends StatefulWidget {
  const AppTextModeTab({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  State<AppTextModeTab> createState() => _AppTextModeTabState();
}

class _AppTextModeTabState extends State<AppTextModeTab> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final highlighted = widget.selected || _hovered;
    return Semantics(
      button: true,
      selected: widget.selected,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.onTap,
          child: Container(
            height: kAppCompactControlHeight,
            alignment: Alignment.center,
            margin: const EdgeInsets.symmetric(horizontal: 3),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              border: Border(
                bottom: widget.selected
                    ? BorderSide(color: scheme.primary, width: 2)
                    : BorderSide.none,
              ),
            ),
            child: AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 120),
              style: (Theme.of(context).textTheme.bodyMedium ??
                      const TextStyle())
                  .copyWith(
                fontSize: 15,
                fontWeight: widget.selected
                    ? FontWeight.w700
                    : FontWeight.w500,
                color: highlighted
                    ? scheme.onSurface
                    : scheme.onSurfaceVariant.withValues(alpha: 0.80),
              ),
              child: Text(
                widget.label,
                maxLines: 1,
                softWrap: false,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Canonical one-line heading row for desktop primary sections.
///
/// Feature-owned controls live on the same line as the section name; the shell
/// must not add a second copy of the title above this row. Keep this chrome to
/// one visual line; section-specific content starts below it.
class AppDesktopSectionControlRow extends StatelessWidget {
  const AppDesktopSectionControlRow({
    super.key,
    required this.title,
    required this.controls,
  });

  final String title;
  final Widget controls;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        kShellDesktopContentHorizontalPadding,
        kShellDesktopContentTopPadding,
        kShellDesktopContentHorizontalPadding,
        6,
      ),
      child: SizedBox(
        height: kAppCompactControlHeight,
        child: Row(
          children: [
            Flexible(
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w800,
                  height: 1.0,
                ),
              ),
            ),
            const SizedBox(width: 20),
            const Spacer(),
            controls,
          ],
        ),
      ),
    );
  }
}

/// Canonical quick-entry line shared by desktop Planning and Timeline.
/// The field is the same component as Notes; field and action share height and radius.
class AppQuickEntryRow extends StatelessWidget {
  const AppQuickEntryRow({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.hintText,
    required this.actionLabel,
    required this.actionIcon,
    required this.onAction,
    this.onSubmitted,
    this.loading = false,
  });

  final TextEditingController controller;
  final FocusNode? focusNode;
  final String hintText;
  final String actionLabel;
  final IconData actionIcon;
  final VoidCallback? onAction;
  final ValueChanged<String>? onSubmitted;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    // Own one *tight* painted row. Two separate control-sized wrappers leave
    // room for a parent theme/viewport to render their surfaces at different
    // optical heights (see Timeline capture, 2026-11-06). Clipping each shared
    // primitive to the SAME row geometry also prevents bleeding on web zoom.
    return SizedBox(
      height: kAppQuickEntryControlHeight,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: GestureDetector(
              // The painted pill must be tappable across its FULL height,
              // including above/below the compact EditableText line box.
              behavior: HitTestBehavior.opaque,
              onTap: focusNode?.requestFocus,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppControlTokens.radius),
                child: AppTextField(
                  controller: controller,
                  focusNode: focusNode,
                  hintText: hintText,
                  textInputAction: TextInputAction.done,
                  onSubmitted: onSubmitted,
                ),
              ),
            ),
          ),
          const SizedBox(width: AppControlTokens.horizontalGap),
          ClipRRect(
            borderRadius: BorderRadius.circular(AppControlTokens.radius),
            child: AppButton.primary(
              label: actionLabel,
              icon: actionIcon,
              onPressed: onAction,
              loading: loading,
              size: AppButtonSize.m,
            ),
          ),
        ],
      ),
    );
  }
}
