// ---------------------------------------------------------------------------
// Global SnackBar helper — root [ScaffoldMessenger] (@MaterialApp.scaffoldMessengerKey).
// ---------------------------------------------------------------------------

import 'dart:async';

import 'package:counter/core/app_colors.dart';
import 'package:counter/l10n/dictionary.dart';
import 'package:flutter/material.dart';

final GlobalKey<ScaffoldMessengerState> appSnackMessengerKey =
    GlobalKey<ScaffoldMessengerState>();

/// Brief feedback after DB mutations (success = green, error = red).
class AppSnack {
  AppSnack._();

  static void show(
    String message, {
    bool error = false,
  }) {
    _present(
      message,
      error ? AppColors.error : AppColors.success,
      const Duration(seconds: 2),
    );
  }

  static void _present(String message, Color color, Duration duration) {
    final layer = _appSnackLayerKey.currentState;
    if (layer != null) {
      layer.present(message, color, duration);
      return;
    }
    final messenger = appSnackMessengerKey.currentState;
    if (messenger == null) return;
    messenger
      ..clearSnackBars()
      ..removeCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: color,
          behavior: SnackBarBehavior.floating,
          duration: duration,
        ),
      );
  }

  static void saved() =>
      show(t(currentLocale.value, 'toast_saved'), error: false);

  /// Confirms local apply after explicit Save in edit sheets (not remote PB ack).
  static void changesSaved() =>
      show(t(currentLocale.value, 'changes_saved'), error: false);

  static void deleted() =>
      show(t(currentLocale.value, 'toast_deleted'), error: false);

  static void updated() =>
      show(t(currentLocale.value, 'toast_updated'), error: false);

  static void failed() =>
      show(t(currentLocale.value, 'toast_error'), error: true);

  static void warning(String message) =>
      _present(message, AppColors.warning, const Duration(seconds: 4));
}

final _appSnackLayerKey = GlobalKey<_AppSnackLayerState>();

/// Mounted only by the web app, outside Navigator so route barriers cannot
/// dim or cover mutation feedback.
class WebAppSnackLayer extends StatelessWidget {
  const WebAppSnackLayer({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      _AppSnackLayer(key: _appSnackLayerKey, child: child);
}

class _AppSnackLayer extends StatefulWidget {
  const _AppSnackLayer({super.key, required this.child});

  final Widget child;

  @override
  State<_AppSnackLayer> createState() => _AppSnackLayerState();
}

class _AppSnackLayerState extends State<_AppSnackLayer> {
  Timer? _timer;
  String? _message;
  Color? _color;

  void present(String message, Color color, Duration duration) {
    _timer?.cancel();
    setState(() {
      _message = message;
      _color = color;
    });
    _timer = Timer(duration, () => setState(() => _message = null));
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final message = _message;
    final theme = Theme.of(context);
    return Stack(
      fit: StackFit.expand,
      children: [
        widget.child,
        if (message != null)
          Align(
            // Both the record editor and nested date picker keep their main
            // actions at the bottom. Leave that row visually unobstructed.
            alignment: Alignment.topCenter,
            child: IgnorePointer(
              child: SafeArea(
                minimum: const EdgeInsets.all(16),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 560),
                  child: Semantics(
                    liveRegion: true,
                    child: Material(
                      elevation: theme.snackBarTheme.elevation ?? 6,
                      color: _color,
                      shape: theme.snackBarTheme.shape ??
                          RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(4),
                          ),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 16,
                          vertical: 14,
                        ),
                        child: Text(
                          message,
                          style: theme.snackBarTheme.contentTextStyle ??
                              theme.textTheme.bodyMedium?.copyWith(
                                color: theme.colorScheme.onInverseSurface,
                              ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
