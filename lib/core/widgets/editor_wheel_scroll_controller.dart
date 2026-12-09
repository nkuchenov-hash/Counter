import 'dart:async';

import 'package:flutter/material.dart';

/// Smooth coarse mouse-wheel input without changing touch/trackpad drags.
class EditorWheelScrollController extends ScrollController {
  EditorWheelScrollController({required this.smoothWheel});

  final bool Function() smoothWheel;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => _EditorWheelPosition(
    physics: physics,
    context: context,
    oldPosition: oldPosition,
    initialPixels: initialScrollOffset,
    keepScrollOffset: keepScrollOffset,
    debugLabel: debugLabel,
    smoothWheel: smoothWheel,
  );
}

class _EditorWheelPosition extends ScrollPositionWithSingleContext {
  _EditorWheelPosition({
    required super.physics,
    required super.context,
    super.oldPosition,
    super.initialPixels,
    super.keepScrollOffset,
    super.debugLabel,
    required this.smoothWheel,
  });

  final bool Function() smoothWheel;
  double? _wheelTarget;
  int _revision = 0;

  @override
  void pointerScroll(double delta) {
    // High-resolution trackpads already provide per-frame deltas. Preserve
    // them, native drag physics and reduced-motion behavior.
    if (!smoothWheel() || delta.abs() < 32 || !hasContentDimensions) {
      _revision++;
      _wheelTarget = null;
      super.pointerScroll(delta);
      return;
    }
    final currentTarget = _wheelTarget ?? pixels;
    // Reverse direction immediately instead of consuming queued movement.
    final sameDirection = (currentTarget - pixels) * delta >= 0;
    final target = ((sameDirection ? currentTarget : pixels) + delta)
        .clamp(minScrollExtent, maxScrollExtent).toDouble();
    if (target == pixels) {
      _revision++;
      _wheelTarget = null;
      super.pointerScroll(delta);
      return;
    }
    final revision = ++_revision;
    _wheelTarget = target;
    unawaited(animateTo(
      target,
      duration: const Duration(milliseconds: 140),
      curve: Curves.easeOutCubic,
    ).whenComplete(() {
      if (_revision == revision) _wheelTarget = null;
    }));
  }
}
