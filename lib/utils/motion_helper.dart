import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Snappy tactile press feedback that never steals gestures from InkWell/FButton.
class WarungPressScale extends StatefulWidget {
  final Widget child;
  final double pressedScale;
  final bool haptic;
  final bool enabled;

  const WarungPressScale({
    super.key,
    required this.child,
    this.pressedScale = 0.965,
    this.haptic = false,
    this.enabled = true,
  });

  @override
  State<WarungPressScale> createState() => _WarungPressScaleState();
}

class _WarungPressScaleState extends State<WarungPressScale> {
  bool _isPressed = false;

  void _setPressed(bool pressed) {
    if (!widget.enabled || _isPressed == pressed) return;
    if (pressed && widget.haptic) {
      HapticFeedback.selectionClick();
    }
    setState(() => _isPressed = pressed);
  }

  @override
  Widget build(BuildContext context) {
    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) => _setPressed(true),
      onPointerUp: (_) => _setPressed(false),
      onPointerCancel: (_) => _setPressed(false),
      child: AnimatedScale(
        scale: _isPressed ? widget.pressedScale : 1.0,
        duration: Duration(milliseconds: _isPressed ? 80 : 120),
        curve: Curves.easeOutCubic,
        child: widget.child,
      ),
    );
  }
}

/// Fast, non-blocking page transition tuned for POS workflows.
class WarungPageRoute<T> extends PageRouteBuilder<T> {
  WarungPageRoute({
    required WidgetBuilder builder,
    Offset beginOffset = const Offset(0.06, 0),
    super.settings,
  }) : super(
          transitionDuration: const Duration(milliseconds: 220),
          reverseTransitionDuration: const Duration(milliseconds: 180),
          pageBuilder: (context, animation, secondaryAnimation) =>
              builder(context),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final curved = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
              reverseCurve: Curves.easeInCubic,
            );
            return FadeTransition(
              opacity: curved,
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: beginOffset,
                  end: Offset.zero,
                ).animate(curved),
                child: child,
              ),
            );
          },
        );
}
