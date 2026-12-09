import 'package:counter/core/life_color_compat.dart';
// Notes surfaces — shared visual layer for the Notes library and editor.
// Presentation only. No Brain / PocketBase imports.

import 'dart:ui' as ui;

import 'package:counter/core/widgets/app_text_field.dart';
import 'package:counter/features/notes/notes_figma_tokens.dart';
import 'package:flutter/material.dart';

/// Editor column (`max-w-3xl`).
const double kGlmEditorMaxWidth = 768;

const double kGlmEditorPadH = 20;
const double kGlmEditorPadV = 16;
const double kGlmTopBarHeight = 56;
const double kGlmToolbarHeight = 56;

const double kGlmTitleSizeDesktop = 30;
const double kGlmTitleSizeMobile = 28;
const double kGlmBodySize = 16;
const double kGlmMetaSize = 12;
const double kGlmPillHeight = 32;
const double kNotesLibraryControlHeight = 42;

// v32-gapfix5 reference palette.
const Color kNotesInk = Color(0xFF111827);
const Color kNotesMuted = Color(0xFF6B7280);
const Color kNotesAccent = kNordicWork;
const Color kNotesRule = Color(0xFFDFE3E8);
const Color kNotesPaper = Color(0xFFF7F8FA);
const Color kNotesCard = Color(0xFFFCFDFE);
const Color kNotesCardBorder = Color(0xFFEEF1F5);
const Color kNotesFolderPane = Color(0xFFE3ECF8);

/// Kept for existing editor widgets that use the old public token names.
const Color kGlmMetaColor = Color(0xFF6B7280);
const Color kGlmPillTextColor = Color(0xFF475569);
final Color kGlmActiveBlockWash = kNordicWork.withValues(alpha: 10 / 255);

Color notesGlmMetaColor(BuildContext context) {
  final theme = Theme.of(context);
  if (theme.brightness == Brightness.dark) {
    return theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.92);
  }
  return kGlmMetaColor;
}

Color notesGlmPillTextColor(BuildContext context) {
  final theme = Theme.of(context);
  if (theme.brightness == Brightness.dark) {
    return theme.colorScheme.onSurfaceVariant;
  }
  return kGlmPillTextColor;
}

/// Full-page Notes background from the supplied v32-gapfix5 mockup.
class NotesGlmBackground extends StatelessWidget {
  const NotesGlmBackground({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    if (theme.brightness == Brightness.dark) {
      return ColoredBox(color: theme.colorScheme.surface, child: child);
    }
    // Notes should read like a focused productivity surface, not a decorative
    // landing page. Keep the library background neutral and let hierarchy come
    // from spacing, cards and typography.
    return ColoredBox(
      color: theme.colorScheme.surface,
      child: child,
    );
  }
}

/// Notes uses the full content area supplied by the LIFE OS shell. The HTML's
/// geometry defines the internal layout, not a fixed desktop canvas width.
class NotesGlmLibraryFrame extends StatelessWidget {
  const NotesGlmLibraryFrame({
    super.key,
    required this.child,
    this.mobileEdgeToEdge = false,
  });

  final Widget child;
  /// Remove the outer gutter only for the mobile Notes folder surface.
  final bool mobileEdgeToEdge;

  @override
  Widget build(BuildContext context) {
    return NotesGlmBackground(
      child: SafeArea(
        top: false,
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final EdgeInsets pagePadding;
            if (width <= 520) {
              pagePadding = mobileEdgeToEdge
                  ? const EdgeInsets.fromLTRB(0, 10, 0, 0)
                  : const EdgeInsets.fromLTRB(12, 10, 12, 20);
            } else if (width <= 1023) {
              pagePadding = const EdgeInsets.symmetric(horizontal: 18);
            } else {
              pagePadding = const EdgeInsets.fromLTRB(28, 12, 28, 28);
            }
            return SizedBox(
              width: double.infinity,
              child: Padding(
                padding: pagePadding,
                child: child,
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Full-height centered editor column: top bar + scroll body + bottom toolbar.
class NotesGlmEditorFrame extends StatelessWidget {
  const NotesGlmEditorFrame({
    super.key,
    required this.topBar,
    required this.body,
    required this.toolbar,
    this.keyboardInset = 0,
  });

  final Widget topBar;
  final Widget body;
  final Widget toolbar;
  final double keyboardInset;

  @override
  Widget build(BuildContext context) {
    return NotesGlmBackground(
      child: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final columnWidth = constraints.maxWidth < kGlmEditorMaxWidth
                ? constraints.maxWidth
                : kGlmEditorMaxWidth;
            final scheme = Theme.of(context).colorScheme;
            final hasOuterCanvas = constraints.maxWidth > kGlmEditorMaxWidth;
            return Center(
              child: SizedBox(
                width: columnWidth,
                height: constraints.maxHeight,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    border: hasOuterCanvas
                        ? Border.symmetric(
                            vertical: BorderSide(
                              color: scheme.outlineVariant.withValues(alpha: 0.45),
                            ),
                          )
                        : null,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      topBar,
                      Expanded(child: body),
                      if (keyboardInset > 0) SizedBox(height: keyboardInset),
                      toolbar,
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

BoxDecoration notesGlmGlassPillDecoration({BuildContext? context}) {
  final dark = context != null && Theme.of(context).brightness == Brightness.dark;
  final scheme = context != null ? Theme.of(context).colorScheme : null;
  return BoxDecoration(
    color: dark
        ? scheme!.surfaceContainerHigh.withValues(alpha: 0.88)
        : const Color(0xFFF7F8FA).withValues(alpha: 0.80),
    borderRadius: BorderRadius.circular(18),
    border: Border.all(
      color: dark
          ? scheme!.outlineVariant.withValues(alpha: 0.78)
          : const Color(0xFFDFE3E8).withValues(alpha: 0.82),
    ),
    boxShadow: [
      BoxShadow(
        color: Colors.black.withValues(alpha: dark ? 0.16 : 0.035),
        blurRadius: dark ? 8 : 12,
        offset: const Offset(0, 3),
      ),
    ],
  );
}

InputDecoration notesGlmSearchDecoration({
  required String hintText,
  Widget? suffixIcon,
  BuildContext? context,
  bool showSearchIcon = true,
}) {
  final dark = context != null && Theme.of(context).brightness == Brightness.dark;
  final scheme = context != null ? Theme.of(context).colorScheme : null;
  final meta = context != null ? notesGlmMetaColor(context) : kGlmMetaColor;
  final fill = dark
      ? scheme!.surfaceContainerHigh.withValues(alpha: 0.82)
      : const Color(0xFFF7F8FA).withValues(alpha: 0.78);
  final borderColor = dark
      ? scheme!.outlineVariant.withValues(alpha: 0.78)
      : const Color(0xFFDFE3E8).withValues(alpha: 0.76);
  return InputDecoration(
    constraints: const BoxConstraints.tightFor(height: 42),
    hintText: hintText,
    hintStyle: TextStyle(fontSize: 13.5, color: meta),
    prefixIcon: showSearchIcon
        ? Icon(Icons.search_rounded, size: 18, color: meta)
        : null,
    prefixIconConstraints: showSearchIcon
        ? const BoxConstraints(minWidth: 40, minHeight: 42)
        : null,
    suffixIcon: suffixIcon,
    filled: true,
    fillColor: fill,
    isDense: true,
    contentPadding: EdgeInsets.fromLTRB(showSearchIcon ? 0 : 13, 11, 13, 11),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide(color: borderColor),
    ),
    focusedBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide(
        color: (scheme?.primary ?? kNotesAccent).withValues(
          alpha: dark ? 0.82 : 0.42,
        ),
      ),
    ),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(18),
      borderSide: BorderSide(color: borderColor),
    ),
  );
}

/// Compatibility wrapper for the Notes library.
///
/// Visual ownership is [AppTextField]; Notes must not define a second input
/// surface or geometry.
class NotesGlmLibraryInput extends StatelessWidget {
  const NotesGlmLibraryInput({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.hintText,
    required this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.onChanged,
    this.onSubmitted,
    this.suffixIcon,
    this.showSearchIcon = true,
    this.glass = false,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final String hintText;
  final TextInputAction textInputAction;
  final TextCapitalization textCapitalization;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final Widget? suffixIcon;
  final bool showSearchIcon;
  final bool glass;

  @override
  Widget build(BuildContext context) => AppTextField(
        controller: controller,
        focusNode: focusNode,
        hintText: hintText,
        textInputAction: textInputAction,
        textCapitalization: textCapitalization,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        suffixIcon: suffixIcon,
        showSearchIcon: showSearchIcon,
        surface: glass
            ? AppTextFieldSurface.glass
            : AppTextFieldSurface.standard,
      );
}


/// Feathered bottom-edge blur for Notes. The backdrop effect is masked to
/// zero opacity at its top edge; it must never render as a rectangular strip
/// behind the independent floating formatting toolbar.
class NotesBottomGlassFade extends StatelessWidget {
  const NotesBottomGlassFade({
    super.key,
    required this.child,
    this.height = 82,
    this.horizontalPadding = 0,
    this.verticalPadding = 0,
    this.toolbarBottomInset = 8,
    this.apertureMaxWidth = 350,
    this.apertureSideInset = 20,
    this.apertureHeight = 48,
    this.enableBackdropBlur = true,
  });

  final Widget child;
  final double height;
  final double horizontalPadding;
  final double verticalPadding;
  final double toolbarBottomInset;
  final double apertureMaxWidth, apertureSideInset, apertureHeight;
  final bool enableBackdropBlur;

  @override
  Widget build(BuildContext context) {
    // Explicit paper-colored fade: blur alone on a fully transparent child
    // had no visual white transition when long notes crossed the bottom edge.
    // Use the editor surface (white in light theme) and fade the whole effect
    // in gradually so no hard horizontal edge is visible.
    final paper = NotesFigmaTokens.surfaceCard(context);
    return SizedBox(
      height: height,
      child: Stack(
        fit: StackFit.expand,
        children: [
          Positioned.fill(
            child: IgnorePointer(
              child: ClipPath(
                key: const ValueKey('notes-bottom-glass-aperture'),
                clipper: _NotesPaperFadeApertureClipper(
                  toolbarBottomInset: toolbarBottomInset,
                  maxWidth: apertureMaxWidth,
                  sideInset: apertureSideInset,
                  height: apertureHeight,
                ),
                // Without live blur, combine the two alpha gradients once.
                // This preserves the feather and aperture without a saveLayer.
                child: !enableBackdropBlur
                    ? DecoratedBox(
                        key: const ValueKey('notes-bottom-paper-gradient'),
                        decoration: BoxDecoration(gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            paper.withValues(alpha: 0),
                            paper.withValues(alpha: 0),
                            paper.withValues(alpha: .013),
                            paper.withValues(alpha: .12),
                            paper.withValues(alpha: .361),
                            paper.withValues(alpha: .404),
                            paper.withValues(alpha: .65),
                            paper.withValues(alpha: .98),
                          ],
                          stops: const [0, .22, .30, .50, .70, .73, .85, 1],
                        )),
                        child: const SizedBox.expand(),
                      )
                    : ShaderMask(
                  key: const ValueKey('notes-feathered-bottom-fade'),
                  blendMode: BlendMode.dstIn,
                  shaderCallback: (bounds) => const LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      Colors.transparent,
                      Color(0x99000000),
                      Colors.black,
                    ],
                    stops: [0, 0.22, 0.73, 1],
                  ).createShader(bounds),
                  child: Builder(builder: (context) {
                    final paperGradient = DecoratedBox(
                      key: const ValueKey('notes-bottom-paper-gradient'),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [
                            Colors.transparent,
                            paper.withValues(alpha: 0.14),
                            paper.withValues(alpha: 0.64),
                            paper.withValues(alpha: 0.98),
                          ],
                          stops: const [0, 0.30, 0.70, 1],
                        ),
                      ),
                      child: const SizedBox.expand(),
                    );
                    // Re-blurring a moving paragraph beneath the Android IME
                    // dock on every keystroke is expensive on phone GPUs.
                    return enableBackdropBlur
                        ? BackdropFilter(
                            filter: ui.ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                            child: paperGradient,
                          )
                        : paperGradient;
                  }),
                ),
              ),
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPadding,
              vertical: verticalPadding,
            ),
            child: child,
          ),
        ],
      ),
    );
  }
}

/// Exclude the floating glass pill from the paper whitening overlay.
/// Otherwise the fully-whitened fade plus the pill's own tint compound into
/// an effectively opaque result, even when the pill is translucent.
class _NotesPaperFadeApertureClipper extends CustomClipper<Path> {
  const _NotesPaperFadeApertureClipper({
    required this.toolbarBottomInset,
    required this.maxWidth,
    required this.sideInset,
    required this.height,
  });

  final double toolbarBottomInset, maxWidth, sideInset, height;

  @override
  Path getClip(Size size) {
    final width = (size.width - 2 * sideInset).clamp(0.0, maxWidth).toDouble();
    final top = size.height - toolbarBottomInset - height;
    final capsule = RRect.fromRectAndRadius(
      Rect.fromLTWH((size.width - width) / 2, top, width, height),
      Radius.circular(height / 2),
    );
    return Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(capsule);
  }

  @override
  bool shouldReclip(covariant _NotesPaperFadeApertureClipper oldClipper) =>
      oldClipper.toolbarBottomInset != toolbarBottomInset ||
      oldClipper.maxWidth != maxWidth || oldClipper.sideInset != sideInset ||
      oldClipper.height != height;
}

/// Card surface from the supplied Notes mockup: quiet paper, 14px corners,
/// no decorative hover elevation. Selection is the only emphasized state.
BoxDecoration notesGlmGlassCardDecoration({
  double radius = 14,
  BuildContext? context,
  bool selected = false,
}) {
  final dark = context != null && Theme.of(context).brightness == Brightness.dark;
  final scheme = context != null ? Theme.of(context).colorScheme : null;
  if (dark) {
    final darkScheme = scheme!;
    return BoxDecoration(
      color: selected
          ? Color.alphaBlend(
              darkScheme.primary.withValues(alpha: 0.13),
              darkScheme.surfaceContainerHigh,
            )
          : darkScheme.surfaceContainerHigh.withValues(alpha: 0.86),
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(
        color: selected
            ? darkScheme.primary.withValues(alpha: 0.55)
            : darkScheme.outlineVariant.withValues(alpha: 0.62),
        width: selected ? 1.2 : 1,
      ),
    );
  }
  return BoxDecoration(
    color: selected
        ? const Color(0xFFF4F7FB)
        : kNotesCard.withValues(alpha: 0.94),
    borderRadius: BorderRadius.circular(radius),
    border: Border.all(
      color: selected
          ? kNotesAccent.withValues(alpha: 0.32)
          : kNotesCardBorder,
      width: selected ? 1.2 : 1,
    ),
  );
}
