import 'package:flutter/material.dart';
import 'package:flutter/gestures.dart';

/// Editor-only interaction contract: hover paints, pointer down scales.
class EditorInteractionScope extends InheritedWidget {
  const EditorInteractionScope({super.key, required super.child});
  static bool enabledOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<EditorInteractionScope>() != null;
  @override
  bool updateShouldNotify(EditorInteractionScope oldWidget) => false;
}

Color editorInteractionOverlay(BuildContext context, Set<WidgetState> states,
    {bool primary = false}) {
  final scheme = Theme.of(context).colorScheme;
  final dark = scheme.brightness == Brightness.dark;
  final ink = primary ? scheme.onPrimary : dark ? const Color(0xffebf0ff) : const Color(0xff111827);
  if (states.contains(WidgetState.disabled)) return Colors.transparent;
  if (states.contains(WidgetState.pressed)) return ink.withValues(alpha:dark ? .15 : .12);
  if (states.contains(WidgetState.hovered)) return ink.withValues(alpha:dark ? .085 : .065);
  if (states.contains(WidgetState.focused)) return scheme.primary.withValues(alpha:.10);
  return Colors.transparent;
}

/// Observe pointer events without competing with button or scroll gestures.
class EditorPressFeedback extends StatefulWidget {
  const EditorPressFeedback({super.key,required this.child,this.enabled=true,this.pressedScale=.97});
  final Widget child;
  final bool enabled;
  final double pressedScale;
  @override
  State<EditorPressFeedback> createState()=>_EditorPressFeedbackState();
}
class _EditorPressFeedbackState extends State<EditorPressFeedback> {
  int? _pointer;
  Offset? _origin;
  void _release(PointerEvent e) {
    if (_pointer == e.pointer && mounted) setState(() { _pointer=null; _origin=null; });
  }
  @override
  void didUpdateWidget(covariant EditorPressFeedback oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.enabled) { _pointer=null; _origin=null; }
  }
  @override
  Widget build(BuildContext context) {
    final reduced=MediaQuery.disableAnimationsOf(context);
    return Listener(
      behavior:HitTestBehavior.translucent,
      onPointerDown:(e) {
        if (!widget.enabled || _pointer != null || (e.buttons & kPrimaryButton) == 0) return;
        setState(() { _pointer=e.pointer; _origin=e.position; });
      },
      onPointerMove:(e) {
        if (_pointer==e.pointer && _origin!=null && (e.position-_origin!).distance>kTouchSlop) _release(e);
      },
      onPointerUp:_release,
      onPointerCancel:_release,
      child:TweenAnimationBuilder<double>(
        tween:Tween(end:!reduced && widget.enabled && _pointer!=null ? widget.pressedScale : 1.0),
        duration:reduced ? Duration.zero : const Duration(milliseconds:120),
        curve:const Cubic(.25,.1,.25,1),
        builder:(_,scale,child)=>Transform.scale(scale:scale,transformHitTests:false,child:child),
        child:widget.child,
      ),
    );
  }
}
