import 'package:counter/core/app_control_tokens.dart';
import 'package:counter/core/app_icon_sizes.dart';
import 'package:counter/core/widgets/app_text_field.dart';
import 'package:counter/core/widgets/app_button_ink.dart';
import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;

enum AppButtonVariant {
  primary,
  secondary,
  outlined,
  ghost,
  destructive,
}

enum AppButtonSize { s, m, l }

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.size = AppButtonSize.m,
    this.icon,
    this.leading,
    this.leadingInkInsets,
    this.trailingIcon,
    this.trailing,
    this.trailingInkInsets,
    this.loading = false,
    this.expand = false,
    this.fullWidth,
  });

  const AppButton.primary({
    super.key,
    required this.label,
    required this.onPressed,
    this.size = AppButtonSize.m,
    this.icon,
    this.leading,
    this.leadingInkInsets,
    this.trailingIcon,
    this.trailing,
    this.trailingInkInsets,
    this.loading = false,
    this.expand = false,
    this.fullWidth,
  }) : variant = AppButtonVariant.primary;

  const AppButton.secondary({
    super.key,
    required this.label,
    required this.onPressed,
    this.size = AppButtonSize.m,
    this.icon,
    this.leading,
    this.leadingInkInsets,
    this.trailingIcon,
    this.trailing,
    this.trailingInkInsets,
    this.loading = false,
    this.expand = false,
    this.fullWidth,
  }) : variant = AppButtonVariant.secondary;

  const AppButton.outlined({
    super.key,
    required this.label,
    required this.onPressed,
    this.size = AppButtonSize.m,
    this.icon,
    this.leading,
    this.leadingInkInsets,
    this.trailingIcon,
    this.trailing,
    this.trailingInkInsets,
    this.loading = false,
    this.expand = false,
    this.fullWidth,
  }) : variant = AppButtonVariant.outlined;

  const AppButton.ghost({
    super.key,
    required this.label,
    required this.onPressed,
    this.size = AppButtonSize.m,
    this.icon,
    this.leading,
    this.leadingInkInsets,
    this.trailingIcon,
    this.trailing,
    this.trailingInkInsets,
    this.loading = false,
    this.expand = false,
    this.fullWidth,
  }) : variant = AppButtonVariant.ghost;

  const AppButton.destructive({
    super.key,
    required this.label,
    required this.onPressed,
    this.size = AppButtonSize.m,
    this.icon,
    this.leading,
    this.leadingInkInsets,
    this.trailingIcon,
    this.trailing,
    this.trailingInkInsets,
    this.loading = false,
    this.expand = false,
    this.fullWidth,
  }) : variant = AppButtonVariant.destructive;

  const AppButton.danger({
    super.key,
    required this.label,
    required this.onPressed,
    this.size = AppButtonSize.m,
    this.icon,
    this.leading,
    this.leadingInkInsets,
    this.trailingIcon,
    this.trailing,
    this.trailingInkInsets,
    this.loading = false,
    this.expand = false,
    this.fullWidth,
  }) : variant = AppButtonVariant.destructive;

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final AppButtonSize size;
  final IconData? icon;
  /// Optional composed glyph; keeps the same canonical button metrics.
  final Widget? leading;
  /// Optional known physical painted left/right insets (dp) within the
  /// canonical icon slot, for composed artwork whose font outline is unknown.
  final EdgeInsets? leadingInkInsets;
  /// Optional end glyph. [trailingIcon] and [trailing] are alternative ways
  /// to supply the same slot; start and end slots may coexist.
  final IconData? trailingIcon;
  final Widget? trailing;
  /// See [leadingInkInsets]. For standard [trailingIcon] this is inferred.
  final EdgeInsets? trailingInkInsets;
  final bool loading;
  final bool expand;
  final bool? fullWidth;

  double get _height => switch (size) {
        AppButtonSize.s => AppControlTokens.smallHeight,
        AppButtonSize.m => AppControlTokens.height,
        AppButtonSize.l => AppControlTokens.largeHeight,
      };

  double get _baseHorizontalPadding => switch (size) {
        AppButtonSize.s => 12,
        AppButtonSize.m => AppControlTokens.buttonHorizontalPadding,
        AppButtonSize.l => 20,
      };

  bool get _hasLeading => icon != null || leading != null;
  bool get _hasTrailing => trailingIcon != null || trailing != null;

  EdgeInsetsGeometry _padding(BuildContext context) {
    final base = _baseHorizontalPadding;
    if (loading) return EdgeInsetsDirectional.symmetric(horizontal: base);
    final direction = Directionality.of(context);
    final rtl = direction == TextDirection.rtl;
    final textScaler = MediaQuery.textScalerOf(context);
    final iconScaler = IconTheme.of(context).applyTextScaling == true
        ? textScaler.scale(_iconSize)
        : _iconSize;
    final text = AppButtonInk.label(label, _textStyle(context), textScaler);
    EdgeInsets? iconInsets(IconData? data, Widget? custom, EdgeInsets? explicit) {
      if (explicit != null) return explicit;
      if (data != null) return AppButtonInk.icon(data, iconScaler, direction);
      // A direct Icon supplied as a Widget has known outline geometry.
      if (custom is Icon && custom.icon != null &&
          custom.shadows == null && custom.fontWeight == null) {
        return AppButtonInk.icon(custom.icon!, iconScaler,
            custom.textDirection ?? direction);
      }
      return null;
    }
    final leadingBounds = iconInsets(icon, leading, leadingInkInsets);
    final trailingBounds = iconInsets(trailingIcon, trailing, trailingInkInsets);
    double start(EdgeInsets? e, double fallback) =>
        e == null ? fallback : rtl ? e.right : e.left;
    double end(EdgeInsets? e, double fallback) =>
        e == null ? fallback : rtl ? e.left : e.right;
    // Fallback bearings preserve the existing generic two-pixel policy
    // for compositions without documented outlines. No claim of exact ink
    // centering is made for those widgets.
    const estimatedIconBearing = 2 * AppControlTokens.buttonIconOpticalCompensation;
    final startBearing = _hasLeading
        ? start(leadingBounds, estimatedIconBearing)
        : start(text, 0);
    final endBearing = _hasTrailing
        ? end(trailingBounds, estimatedIconBearing)
        : end(text, 0);
    // Equalize visible outer ink gaps at fixed total padding:
    // base - offset + startBearing == base + offset + endBearing.
    final optical = ((startBearing - endBearing) / 2).clamp(-base, base).toDouble();
    return EdgeInsetsDirectional.fromSTEB(base - optical, 0, base + optical, 0);
  }

  double get _iconSize => AppIconSizes.minimum;

  TextStyle? _textStyle(BuildContext context) => switch (size) {
        AppButtonSize.s => Theme.of(context).textTheme.labelMedium,
        AppButtonSize.m => Theme.of(context).textTheme.labelLarge,
        AppButtonSize.l => Theme.of(context).textTheme.titleSmall,
      }
          ?.copyWith(
            fontWeight: FontWeight.w700,
            fontSize: size == AppButtonSize.m ? AppControlTokens.fontSize : null,
          );

  ButtonStyle _baseStyle(BuildContext context, {required bool touchPressed}) => ButtonStyle(
        minimumSize: WidgetStatePropertyAll(Size(0, _height)),
        maximumSize: WidgetStatePropertyAll(Size(double.infinity, _height)),
        padding: WidgetStatePropertyAll(_padding(context)),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: WidgetStatePropertyAll(
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppControlTokens.radius)),
        ),
        textStyle: WidgetStatePropertyAll(_textStyle(context)),
        // The touch layer below owns touch-down feedback immediately. Keep
        // Material hover and keyboard-focus behavior untouched; avoid adding
        // a second Material pressed overlay while the touch layer is active.
        overlayColor: touchPressed
            ? WidgetStateProperty.resolveWith((states) =>
                states.contains(WidgetState.pressed) ? Colors.transparent : null)
            : null,
      );

  @override
  Widget build(BuildContext context) {
    assert(icon == null || leading == null, 'Use either icon or leading');
    assert(trailingIcon == null || trailing == null,
        'Use either trailingIcon or trailing');
    final scheme = Theme.of(context).colorScheme;
    final disabled = loading || onPressed == null;
    final stretch = fullWidth ?? expand;
    final spinnerColor = switch (variant) {
      AppButtonVariant.primary => scheme.onPrimary,
      AppButtonVariant.destructive => scheme.onError,
      AppButtonVariant.secondary ||
      AppButtonVariant.outlined ||
      AppButtonVariant.ghost => scheme.primary,
    };
    final child = loading
        ? SizedBox(
            width: _iconSize,
            height: _iconSize,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              valueColor: AlwaysStoppedAnimation<Color>(spinnerColor),
            ),
          )
        : !_hasLeading && !_hasTrailing
            ? Text(label)
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_hasLeading) ...[
                    if (leading != null)
                      SizedBox(width: _iconSize, height: _iconSize, child: leading)
                    else
                      Icon(icon, size: _iconSize),
                    const SizedBox(width: AppControlTokens.buttonIconGap),
                  ],
                  Text(label),
                  if (_hasTrailing) ...[
                    const SizedBox(width: AppControlTokens.buttonIconGap),
                    if (trailing != null)
                      SizedBox(width: _iconSize, height: _iconSize, child: trailing)
                    else
                      Icon(trailingIcon, size: _iconSize),
                  ],
                ],
              );
    Widget button(bool touchPressed) => switch (variant) {
      AppButtonVariant.primary => FilledButton(
          style: _baseStyle(context, touchPressed: touchPressed),
          onPressed: disabled ? null : onPressed,
          child: child,
        ),
      AppButtonVariant.secondary => FilledButton.tonal(
          style: _baseStyle(context, touchPressed: touchPressed),
          onPressed: disabled ? null : onPressed,
          child: child,
        ),
      AppButtonVariant.outlined => OutlinedButton(
          style: _baseStyle(context, touchPressed: touchPressed),
          onPressed: disabled ? null : onPressed,
          child: child,
        ),
      AppButtonVariant.ghost => TextButton(
          style: _baseStyle(context, touchPressed: touchPressed),
          onPressed: disabled ? null : onPressed,
          child: child,
        ),
      AppButtonVariant.destructive => FilledButton(
          style: FilledButton.styleFrom(
              backgroundColor: scheme.error,
              foregroundColor: scheme.onError,
              disabledBackgroundColor: scheme.onSurface.withValues(alpha: 0.12),
              disabledForegroundColor: scheme.onSurface.withValues(alpha: 0.38),
            ).merge(_baseStyle(context, touchPressed: touchPressed)),
          onPressed: disabled ? null : onPressed,
          child: child,
        ),
    };
    return SizedBox(
      width: stretch ? double.infinity : null,
      height: _height,
      child: _AppButtonTouchSurface(
        enabled: !disabled,
        color: switch (variant) {
          AppButtonVariant.primary => scheme.onPrimary,
          AppButtonVariant.destructive => scheme.onError,
          _ => scheme.onSurface,
        },
        builder: button,
      ),
    );
  }
}

/// The button's gesture recognizer still owns activation. This purely visual
/// layer only follows real touch/stylus pointer events, before tap recognition.
/// Pointer movement beyond the common tolerance cancels the painted state so
/// scrolling never leaves a pressed rectangle behind. No pointer/callback is
/// intercepted, and mouse/keyboard retain their existing Material states.
class _AppButtonTouchSurface extends StatefulWidget {
  const _AppButtonTouchSurface({required this.enabled, required this.color,
    required this.builder});
  final bool enabled;
  final Color color;
  final Widget Function(bool pressed) builder;
  @override
  State<_AppButtonTouchSurface> createState() => _AppButtonTouchSurfaceState();
}

class _AppButtonTouchSurfaceState extends State<_AppButtonTouchSurface> {
  int? _pointer;
  Offset? _origin;
  bool get _pressed => _pointer != null;

  void _down(PointerDownEvent event) {
    if (!widget.enabled || _pressed ||
        (event.kind != PointerDeviceKind.touch &&
         event.kind != PointerDeviceKind.stylus &&
         event.kind != PointerDeviceKind.invertedStylus)) return;
    setState(() { _pointer = event.pointer; _origin = event.position; });
  }

  void _clear(PointerEvent event) {
    if (_pointer != event.pointer) return;
    setState(() { _pointer = null; _origin = null; });
  }

  void _move(PointerMoveEvent event) {
    if (_pointer != event.pointer || _origin == null) return;
    if ((event.position - _origin!).distance >=
        AppControlTokens.buttonTouchCancelDistance) _clear(event);
  }

  @override
  void didUpdateWidget(covariant _AppButtonTouchSurface oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) { _pointer = null; _origin = null; }
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.deferToChild,
    onPointerDown: _down,
    onPointerMove: _move,
    onPointerUp: _clear,
    onPointerCancel: _clear,
    child: Stack(
      fit: StackFit.passthrough,
      children: [
        widget.builder(_pressed),
        if (_pressed)
          Positioned.fill(child: IgnorePointer(child: DecoratedBox(
            key: const ValueKey('app-button-touch-pressed'),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppControlTokens.radius),
              color: widget.color.withValues(
                alpha: AppControlTokens.buttonTouchPressedOpacity),
            ),
          ))),
      ],
    ),
  );
}

class AppFormDialogField {
  const AppFormDialogField({
    required this.keyName,
    required this.label,
    this.initialValue = '',
    this.autofocus = false,
    this.keyboardType,
    this.validator,
  });

  final String keyName;
  final String label;
  final String initialValue;
  final bool autofocus;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;
}

Future<Map<String, String>?> showAppFormDialog({
  required BuildContext context,
  required String title,
  required String cancelLabel,
  required String submitLabel,
  required List<AppFormDialogField> fields,
}) async {
  final formKey = GlobalKey<FormState>();
  final controllers = <String, TextEditingController>{
    for (final field in fields)
      field.keyName: TextEditingController(text: field.initialValue),
  };
  final result = await showDialog<Map<String, String>>(
    context: context,
    builder: (dialogContext) => AlertDialog(
      title: Text(title),
      content: SizedBox(
        width: 620,
        child: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (var i = 0; i < fields.length; i++) ...[
                  AppTextField(
                    controller: controllers[fields[i].keyName]!,
                    autofocus: fields[i].autofocus,
                    keyboardType: fields[i].keyboardType,
                    labelText: fields[i].label,
                    validator: fields[i].validator,
                  ),
                  if (i != fields.length - 1) const SizedBox(height: 12),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        AppButton.ghost(
          label: cancelLabel,
          onPressed: () => Navigator.of(dialogContext).pop(),
        ),
        AppButton.primary(
          label: submitLabel,
          icon: Icons.add_rounded,
          onPressed: () {
            if (formKey.currentState?.validate() != true) return;
            Navigator.of(dialogContext).pop({
              for (final field in fields)
                field.keyName: controllers[field.keyName]!.text.trim(),
            });
          },
        ),
      ],
    ),
  );
  for (final controller in controllers.values) {
    controller.dispose();
  }
  return result;
}
