import 'dart:convert';
import 'dart:typed_data';

import 'package:counter/core/widgets/app_button_ink_metrics.g.dart';
import 'package:flutter/material.dart';

/// Deterministic horizontal ink insets of the actual bundled font outlines.
/// These do not measure app content, invoke the renderer or resize the glyph.
abstract final class AppButtonInk {
  static final _material = ByteData.sublistView(base64Decode(materialInkMetrics));
  static final _regular = ByteData.sublistView(base64Decode(fluentRegularInkMetrics));
  static final _filled = ByteData.sublistView(base64Decode(fluentFilledInkMetrics));
  static final _onest = ByteData.sublistView(base64Decode(onestBoldInkMetrics));

  static EdgeInsets? _lookup(ByteData table, int codePoint, double em) {
    var lo = 0;
    var hi = table.lengthInBytes ~/ 8;
    while (lo < hi) {
      final mid = (lo + hi) ~/ 2;
      final cp = table.getUint32(mid * 8);
      if (cp < codePoint) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    final pos = lo * 8;
    if (pos >= table.lengthInBytes || table.getUint32(pos) != codePoint) {
      return null;
    }
    return EdgeInsets.only(
      left: table.getInt16(pos + 4) * em / 10000,
      right: table.getInt16(pos + 6) * em / 10000,
    );
  }

  /// Physical left and right insets in logical pixels, before Row direction.
  static EdgeInsets? icon(IconData glyph, double size, TextDirection direction) {
    final table = switch ((glyph.fontFamily, glyph.fontPackage)) {
      ('MaterialIcons', null) => _material,
      ('FluentSystemIcons-Regular', 'fluentui_system_icons') => _regular,
      ('FluentSystemIcons-Filled', 'fluentui_system_icons') => _filled,
      _ => null,
    };
    if (table == null) return null;
    final result = _lookup(table, glyph.codePoint, size);
    if (result == null) return null;
    if (glyph.matchTextDirection && direction == TextDirection.rtl) {
      return EdgeInsets.only(left: result.right, right: result.left);
    }
    return result;
  }

  /// Only the known, bundled bold Onest and straightforward LTR-script text
  /// are covered. Complex shaping, fallback fonts and externally composed
  /// glyphs have explicit fallback behavior, not a false precision guarantee.
  static EdgeInsets? label(String text, TextStyle? style, TextScaler scaler) {
    if (style?.fontFamily != 'Onest' ||
        style?.fontWeight != FontWeight.w700 ||
        style?.fontSize == null ||
        text.isEmpty ||
        text.trim() != text) {
      return null;
    }
    // A combining mark, bidi control, complex-script or unsupported rune can
    // change the visual edge and font shaping; do not pretend its code-point
    // bounds are the layout ink bounds.
    final runes = text.runes;
    if (runes.any((r) =>
        !((r >= 0x20 && r <= 0x7e) ||
          (r >= 0x00c0 && r <= 0x024f) ||
          (r >= 0x0400 && r <= 0x052f) ||
          (r >= 0x2010 && r <= 0x2027)))) {
      return null;
    }
    final em = scaler.scale(style!.fontSize!);
    final first = _lookup(_onest, runes.first, em);
    final last = _lookup(_onest, runes.last, em);
    if (first == null || last == null) return null;
    final halfTracking = (style.letterSpacing ?? 0) / 2;
    return EdgeInsets.only(
      left: first.left + halfTracking,
      right: last.right + halfTracking,
    );
  }
}
