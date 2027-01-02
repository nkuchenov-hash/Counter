import 'dart:ui' as ui;

import 'package:counter/core/app_control_tokens.dart';
import 'package:counter/core/app_icon_sizes.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Single canonical input element. Search, passwords, numeric/email input,
/// validation and multi-line editors are variants, not feature-local controls.
enum AppTextFieldVariant { text, search, email, number, password, multiline }

enum AppTextFieldSurface { standard, glass, inlineTitle }

class AppTextField extends StatelessWidget {
  const AppTextField({
    super.key,
    required this.controller,
    this.focusNode,
    this.hintText = '',
    this.labelText,
    this.errorText,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.keyboardType,
    this.onChanged,
    this.onSubmitted,
    this.onEditingComplete,
    this.onTap,
    this.suffixIcon,
    this.prefixIcon,
    this.suffixText,
    this.enableSuggestions = true,
    this.showSearchIcon = false,
    this.variant = AppTextFieldVariant.text,
    this.surface = AppTextFieldSurface.standard,
    this.inlineTitleStyle,
    this.obscureText,
    this.autofocus = false,
    this.enabled = true,
    this.readOnly = false,
    this.autocorrect = true,
    this.autofillHints,
    this.inputFormatters,
    this.minLines,
    this.maxLines,
    this.validator,
  });

  static const double height = AppControlTokens.height;
  static const double radius = AppControlTokens.radius;

  final TextEditingController controller;
  final FocusNode? focusNode;
  final String hintText;
  final String? labelText;
  final String? errorText;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final TextInputType? keyboardType;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final VoidCallback? onEditingComplete;
  final VoidCallback? onTap;
  final Widget? suffixIcon;
  final Widget? prefixIcon;
  final String? suffixText;
  final bool enableSuggestions;
  final bool showSearchIcon;
  final AppTextFieldVariant variant;
  final AppTextFieldSurface surface;
  /// Typography for the borderless title surface; normal inputs keep canonical sizing.
  final TextStyle? inlineTitleStyle;
  final bool? obscureText;
  final bool autofocus;
  final bool enabled;
  final bool readOnly;
  final bool autocorrect;
  final Iterable<String>? autofillHints;
  final List<TextInputFormatter>? inputFormatters;
  final int? minLines;
  final int? maxLines;
  final String? Function(String?)? validator;

  @override
  Widget build(BuildContext context) {
    // All ordinary fields share the same painted capsule, including validated
    // single-line forms. FormField owns validation, not a second decoration.
    if (validator != null && surface != AppTextFieldSurface.inlineTitle) {
      return _AppControlledFormField(
        controller: controller,
        enabled: enabled,
        validator: validator!,
        onControllerReset: onChanged,
        builder: (state) => _buildInput(
          context,
          validationError: state.errorText,
          change: (value) {
            state.didChange(value);
            onChanged?.call(value);
          },
        ),
      );
    }
    return _buildInput(context, change: onChanged);
  }

  Widget _buildInput(
    BuildContext context, {
    String? validationError,
    required ValueChanged<String>? change,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final dark = theme.brightness == Brightness.dark;
    final defaultMeta = dark
        ? scheme.onSurfaceVariant.withValues(alpha: 0.92)
        : scheme.onSurfaceVariant;
    final error = errorText?.isNotEmpty == true ? errorText : validationError;
    final hasError = error?.isNotEmpty == true;
    final glass = surface == AppTextFieldSurface.glass;
    final search = showSearchIcon || variant == AppTextFieldVariant.search;
    final multiline = variant == AppTextFieldVariant.multiline;
    final hidden = obscureText ?? (variant == AppTextFieldVariant.password);
    final lines = hidden ? 1 : (maxLines ?? (multiline ? 6 : 1));
    final minVisibleLines = hidden ? null : (minLines ?? (multiline ? 3 : null));
    final action = textInputAction ??
        (multiline ? TextInputAction.newline : TextInputAction.done);
    final type = keyboardType ??
        switch (variant) {
          AppTextFieldVariant.email => TextInputType.emailAddress,
          AppTextFieldVariant.number => TextInputType.number,
          AppTextFieldVariant.multiline => TextInputType.multiline,
          _ => TextInputType.text,
        };

    // The title editor is intentionally borderless, a separately documented
    // semantic surface rather than an ordinary form field.
    if (surface == AppTextFieldSurface.inlineTitle) {
      final titleStyle = inlineTitleStyle ?? theme.textTheme.headlineSmall;
      return TextField(
        controller: controller, focusNode: focusNode,
        readOnly: readOnly, enabled: enabled, autofocus: autofocus,
        keyboardType: type, textInputAction: action,
        minLines: minLines ?? 1, maxLines: multiline ? maxLines : maxLines ?? 2,
        textCapitalization: textCapitalization,
        onChanged: change, onSubmitted: onSubmitted,
        onEditingComplete: onEditingComplete, onTap: onTap,
        style: titleStyle,
        decoration: InputDecoration(
          hintText: hintText, hintStyle: titleStyle?.copyWith(color: defaultMeta),
          filled: false, isDense: true, constraints: const BoxConstraints(),
          contentPadding: EdgeInsets.zero, border: InputBorder.none,
          enabledBorder: InputBorder.none, focusedBorder: InputBorder.none,
          disabledBorder: InputBorder.none,
        ),
      );
    }

    final singleLine = !multiline && lines == 1;
    return _AppFieldInteraction(
      focusNode: focusNode,
      enabled: enabled,
      readOnly: readOnly,
      onTap: onTap,
      builder: (context, editorFocus, focused, hovered, pressed) {
        final palette = _AppFieldPalette.resolve(
          scheme,
          glass: glass,
          error: hasError,
          enabled: enabled,
          passiveReadOnly: readOnly && onTap == null,
          focused: focused || pressed,
          hovered: hovered,
        );
        // All ordinary label, hint, value and error roles use the semantic
        // main text size; no independent component typography.
        final style = (theme.textTheme.bodyLarge ?? const TextStyle()).copyWith(
          fontSize: AppControlTokens.fontSize,
          color: palette.ink,
          height: 1.2,
        );
        final hintStyle = style.copyWith(color: palette.meta);
        Widget ornament(Widget child) => ExcludeFocus(
          excluding: !enabled,
          child: IgnorePointer(
            ignoring: !enabled,
            child: Opacity(opacity: enabled ? 1 : 0.38, child: child),
          ),
        );
        final leadingIcon = prefixIcon == null
            ? (search ? Icon(Icons.search_rounded,
                size: AppIconSizes.minimum, color: palette.meta) : null)
            : ornament(prefixIcon!);
        final endingIcon = suffixIcon == null ? null : ornament(suffixIcon!);
        Widget editor(InputDecoration decoration) => TextField(
          controller: controller,
          focusNode: editorFocus,
          keyboardType: type,
          obscureText: hidden,
          autofocus: autofocus,
          enabled: enabled,
          readOnly: readOnly,
          autocorrect: autocorrect,
          enableSuggestions: enableSuggestions,
          autofillHints: autofillHints,
          inputFormatters: inputFormatters,
          minLines: minVisibleLines,
          maxLines: lines,
          textInputAction: action,
          textCapitalization: textCapitalization,
          textAlignVertical: TextAlignVertical.center,
          onChanged: change,
          onSubmitted: onSubmitted,
          onEditingComplete: onEditingComplete,
          onTap: onTap,
          style: style,
          decoration: decoration,
        );
        Widget body;
        if (singleLine) {
          // Native editor owns typography/caret, wrapper owns 44dp fill/border.
          // Preserve the deployed same-unit web baseline correction until a
          // real bundled-Onest browser measurement warrants changing it.
          final inner = editor(InputDecoration(
            isCollapsed: true,
            constraints: const BoxConstraints.tightFor(
              height: AppControlTokens.singleLineEditorHeight,
            ),
            hintText: hintText.isEmpty ? null : hintText,
            hintStyle: hintStyle,
            filled: false,
            border: InputBorder.none,
            enabledBorder: InputBorder.none,
            focusedBorder: InputBorder.none,
            disabledBorder: InputBorder.none,
            contentPadding: EdgeInsets.zero,
          ));
          body = SizedBox(
            height: height,
            child: DecoratedBox(
              key: const ValueKey('app-text-field-painted-surface'),
              decoration: BoxDecoration(
                color: palette.fill,
                borderRadius: BorderRadius.circular(radius),
                border: Border.all(color: palette.stroke, width: palette.strokeWidth),
              ),
              child: Row(children: [
                if (leadingIcon != null)
                  SizedBox(
                    width: 40,
                    height: height,
                    child: Center(child: leadingIcon),
                  )
                else
                  const SizedBox(width: AppControlTokens.horizontalPadding),
                Expanded(
                  child: Center(
                    child: SizedBox(
                      height: AppControlTokens.singleLineEditorHeight,
                      child: Transform.translate(
                        offset: const Offset(0, kIsWeb
                            ? AppControlTokens.webSingleLineInkCorrectionY : 0),
                        child: inner,
                      ),
                    ),
                  ),
                ),
                if (suffixText != null && suffixText!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8),
                    child: Text(suffixText!, style: hintStyle),
                  ),
                if (endingIcon != null)
                  SizedBox(width: height, height: height, child: endingIcon)
                else
                  const SizedBox(width: AppControlTokens.horizontalPadding),
              ]),
            ),
          );
        } else {
          // Multiline keeps its adaptive height. The same palette and real
          // validation state own the border; no duplicate error in the field.
          final border = OutlineInputBorder(
            borderRadius: BorderRadius.circular(radius),
            borderSide: BorderSide(color: palette.stroke, width: palette.strokeWidth),
          );
          body = editor(InputDecoration(
            floatingLabelBehavior: FloatingLabelBehavior.never,
            hintText: hintText,
            hintStyle: hintStyle,
            prefixIcon: leadingIcon,
            prefixIconConstraints: leadingIcon != null
                ? const BoxConstraints(minWidth: 40, minHeight: height) : null,
            suffixIcon: endingIcon,
            suffixText: suffixText,
            suffixStyle: hintStyle,
            suffixIconConstraints: endingIcon != null
                ? const BoxConstraints.tightFor(width: height, height: height) : null,
            filled: true,
            fillColor: palette.fill,
            hoverColor: Colors.transparent,
            isDense: true,
            contentPadding: EdgeInsetsDirectional.fromSTEB(
              search ? 0 : AppControlTokens.horizontalPadding,
              12, AppControlTokens.horizontalPadding, 12,
            ),
            enabledBorder: border,
            focusedBorder: border,
            disabledBorder: border,
            errorBorder: border,
            focusedErrorBorder: border,
            border: border,
          ));
        }
        if (glass) {
          body = ClipRRect(
            borderRadius: BorderRadius.circular(radius),
            child: BackdropFilter(
              filter: ui.ImageFilter.blur(sigmaX: 16, sigmaY: 16),
              child: body,
            ),
          );
        }
        return body;
      },
      // Label and message are outside the interactive painted field.
      decorate: (control) => _withLabel(context, control, error),
    );
  }

  Widget _withLabel(BuildContext context, Widget control, String? error) {
    final label = labelText;
    if ((label == null || label.isEmpty) &&
        (error == null || error.isEmpty)) return control;
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final body = (theme.textTheme.bodyLarge ?? const TextStyle()).copyWith(
      fontSize: AppControlTokens.fontSize,
      height: 1.2,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null && label.isNotEmpty) ...[
          Text(label, style: body.copyWith(
            color: enabled ? scheme.onSurfaceVariant : scheme.onSurface.withValues(alpha: .38),
          )),
          const SizedBox(height: 6),
        ],
        control,
        if (error != null && error.isNotEmpty) ...[
          const SizedBox(height: 4),
          Semantics(liveRegion: true, child: Text(error, style: body.copyWith(color: scheme.error))),
        ],
      ],
    );
  }
}

/// One semantic state palette for compact and multiline fields. Disabled,
/// validation error, focused/pressed and mouse hover never masquerade as one
/// another. Read-only navigation controls with onTap remain interactive.
class _AppFieldPalette {
  const _AppFieldPalette(this.fill, this.stroke, this.strokeWidth, this.ink, this.meta);
  final Color fill, stroke, ink, meta;
  final double strokeWidth;

  static _AppFieldPalette resolve(
    ColorScheme scheme, {
    required bool glass,
    required bool error,
    required bool enabled,
    required bool passiveReadOnly,
    required bool focused,
    required bool hovered,
  }) {
    final dark = scheme.brightness == Brightness.dark;
    final normalFill = glass
        ? scheme.surface.withValues(alpha: dark ? .28 : .20)
        : passiveReadOnly
            ? scheme.surfaceContainerLow
            : scheme.surfaceContainerHighest;
    if (!enabled) {
      final muted = scheme.onSurface.withValues(alpha: .38);
      return _AppFieldPalette(
        Color.alphaBlend(scheme.onSurface.withValues(alpha: .06), normalFill),
        scheme.outline.withValues(alpha: .55), 1, muted, muted,
      );
    }
    final baseStroke = glass
        ? scheme.onSurface.withValues(alpha: dark ? .12 : .08)
        : scheme.outline;
    final stroke = error
        ? scheme.error
        : focused
            ? scheme.primary
            : hovered
                ? scheme.onSurfaceVariant
                : baseStroke;
    return _AppFieldPalette(
      normalFill, stroke, focused ? 2 : error ? 1.5 : 1,
      scheme.onSurface,
      dark ? scheme.onSurfaceVariant.withValues(alpha: .92) : scheme.onSurfaceVariant,
    );
  }
}

typedef _AppFieldBuilder = Widget Function(
  BuildContext context, FocusNode focus, bool focused, bool hovered, bool pressed,
);

/// Same full capsule activation for all consumers, including without an
/// external FocusNode. Interactive suffix children win their own tap gesture.
class _AppFieldInteraction extends StatefulWidget {
  const _AppFieldInteraction({
    required this.focusNode, required this.enabled, required this.readOnly,
    required this.onTap, required this.builder, required this.decorate,
  });
  final FocusNode? focusNode;
  final bool enabled, readOnly;
  final VoidCallback? onTap;
  final _AppFieldBuilder builder;
  final Widget Function(Widget) decorate;

  @override State<_AppFieldInteraction> createState() => _AppFieldInteractionState();
}

class _AppFieldInteractionState extends State<_AppFieldInteraction> {
  final _ownedFocus = FocusNode(debugLabel: 'AppTextField');
  FocusNode get _focus => widget.focusNode ?? _ownedFocus;
  bool _hovered = false;
  int? _pointer;
  Offset? _origin;

  void _down(PointerDownEvent event) {
    if (!widget.enabled || _pointer != null) return;
    if (event.kind != PointerDeviceKind.mouse && _hovered) {
      _hovered = false;
    }
    setState(() { _pointer = event.pointer; _origin = event.position; });
  }
  void _clear(PointerEvent event) {
    if (event.pointer != _pointer) return;
    setState(() { _pointer = null; _origin = null; });
  }
  void _move(PointerMoveEvent event) {
    if (event.pointer == _pointer && _origin != null &&
        (event.position - _origin!).distance > 8) _clear(event);
  }

  @override void didUpdateWidget(covariant _AppFieldInteraction oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) { _pointer = null; _origin = null; _hovered = false; }
  }

  @override void dispose() { _ownedFocus.dispose(); super.dispose(); }

  @override Widget build(BuildContext context) => widget.decorate(
    MouseRegion(
      cursor: !widget.enabled ? SystemMouseCursors.basic
          : widget.readOnly && widget.onTap != null ? SystemMouseCursors.click
          : SystemMouseCursors.text,
      onEnter: (event) {
        if (widget.enabled && event.kind == PointerDeviceKind.mouse && !_hovered) {
          setState(() => _hovered = true);
        }
      },
      onExit: (_) { if (_hovered) setState(() => _hovered = false); },
      child: Listener(
        onPointerDown: _down,
        onPointerMove: _move,
        onPointerUp: _clear,
        onPointerCancel: _clear,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: widget.enabled ? () { _focus.requestFocus(); widget.onTap?.call(); } : null,
          child: ListenableBuilder(
            listenable: _focus,
            builder: (context, _) => widget.builder(
              context, _focus, widget.enabled && _focus.hasFocus,
              _hovered, _pointer != null,
            ),
          ),
        ),
      ),
    ),
  );
}

/// Controller-backed FormField keeps the same synchronization/reset behavior
/// as TextFormField while the canonical field (rather than a second
/// InputDecorator skin) owns presentation.
class _AppControlledFormField extends FormField<String> {
  _AppControlledFormField({
    required this.controller,
    required bool enabled,
    required String? Function(String?) validator,
    required FormFieldBuilder<String> builder,
    required this.onControllerReset,
  }) : super(
    initialValue: controller.text,
    enabled: enabled,
    validator: validator,
    builder: builder,
  );
  final TextEditingController controller;
  final ValueChanged<String>? onControllerReset;
  @override FormFieldState<String> createState() => _AppControlledFormFieldState();
}

class _AppControlledFormFieldState extends FormFieldState<String> {
  _AppControlledFormField get _field => widget as _AppControlledFormField;

  @override void initState() {
    super.initState();
    _field.controller.addListener(_controllerChanged);
  }
  @override void didUpdateWidget(covariant _AppControlledFormField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != _field.controller) {
      oldWidget.controller.removeListener(_controllerChanged);
      _field.controller.addListener(_controllerChanged);
      setValue(_field.controller.text);
    }
  }
  @override void dispose() {
    _field.controller.removeListener(_controllerChanged);
    super.dispose();
  }
  @override void didChange(String? value) {
    super.didChange(value);
    if (_field.controller.text != value) {
      _field.controller.value = TextEditingValue(text: value ?? '');
    }
  }
  @override void reset() {
    _field.controller.value = TextEditingValue(text: widget.initialValue ?? '');
    super.reset();
    _field.onControllerReset?.call(_field.controller.text);
  }
  void _controllerChanged() {
    if (_field.controller.text != value) didChange(_field.controller.text);
  }
}
