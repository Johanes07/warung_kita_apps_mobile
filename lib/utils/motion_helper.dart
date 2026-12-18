import 'dart:ui' show lerpDouble;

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

/// Applies 2-layer parallax depth when another route is pushed on top of this one.
Widget _buildSecondaryParallax(
  Animation<double> secondaryAnimation,
  Widget child,
) {
  final curved = CurvedAnimation(
    parent: secondaryAnimation,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );
  return AnimatedBuilder(
    animation: curved,
    builder: (context, innerChild) {
      final t = curved.value;
      if (t == 0) return innerChild!;
      final scale = lerpDouble(1.0, 0.94, t)!;
      return Transform.scale(
        scale: scale,
        child: ColorFiltered(
          colorFilter: ColorFilter.mode(
            Colors.black.withValues(alpha: 0.14 * t),
            BlendMode.srcOver,
          ),
          child: innerChild,
        ),
      );
    },
    child: child,
  );
}

/// Expands smoothly from the tapped card's screen rect (or zooms from center if unavailable).
class WarungExpandRoute<T> extends PageRouteBuilder<T> {
  WarungExpandRoute({
    required WidgetBuilder builder,
    BuildContext? originContext,
    super.settings,
  }) : super(
          transitionDuration: const Duration(milliseconds: 280),
          reverseTransitionDuration: const Duration(milliseconds: 220),
          pageBuilder: (context, animation, secondaryAnimation) =>
              builder(context),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final rect = _resolveOriginRect(originContext);
            final curved = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
              reverseCurve: Curves.easeInCubic,
            );

            final layeredChild =
                _buildSecondaryParallax(secondaryAnimation, child);

            if (rect == null) {
              return FadeTransition(
                opacity: curved,
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.91, end: 1.0).animate(curved),
                  child: layeredChild,
                ),
              );
            }

            return AnimatedBuilder(
              animation: curved,
              builder: (context, innerChild) {
                final t = curved.value;
                final screenSize = MediaQuery.sizeOf(context);
                final fullRect = Offset.zero & screenSize;
                final currentRect = Rect.lerp(rect, fullRect, t)!;
                final radius = lerpDouble(18, 0, t)!;

                return Stack(
                  children: [
                    Positioned.fromRect(
                      rect: currentRect,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(radius),
                        child: Opacity(
                          opacity: (t * 1.4).clamp(0.0, 1.0),
                          child: OverflowBox(
                            maxWidth: screenSize.width,
                            maxHeight: screenSize.height,
                            alignment: Alignment.center,
                            child: SizedBox(
                              width: screenSize.width,
                              height: screenSize.height,
                              child: innerChild,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
              child: layeredChild,
            );
          },
        );

  static Rect? _resolveOriginRect(BuildContext? originContext) {
    if (originContext == null || !originContext.mounted) return null;
    final renderObject = originContext.findRenderObject();
    if (renderObject is! RenderBox || !renderObject.hasSize) return null;
    final topLeft = renderObject.localToGlobal(Offset.zero);
    return topLeft & renderObject.size;
  }
}

/// Two-layer parallax slide + depth route tuned for POS flows (e.g. Cashier -> Checkout).
class WarungParallaxRoute<T> extends PageRouteBuilder<T> {
  WarungParallaxRoute({
    required WidgetBuilder builder,
    Offset beginOffset = const Offset(0.24, 0),
    super.settings,
  }) : super(
          transitionDuration: const Duration(milliseconds: 260),
          reverseTransitionDuration: const Duration(milliseconds: 210),
          pageBuilder: (context, animation, secondaryAnimation) =>
              builder(context),
          transitionsBuilder: (context, animation, secondaryAnimation, child) {
            final curved = CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutCubic,
              reverseCurve: Curves.easeInCubic,
            );
            final layeredChild =
                _buildSecondaryParallax(secondaryAnimation, child);

            return FadeTransition(
              opacity: Tween<double>(begin: 0.4, end: 1.0).animate(curved),
              child: SlideTransition(
                position: Tween<Offset>(
                  begin: beginOffset,
                  end: Offset.zero,
                ).animate(curved),
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.97, end: 1.0).animate(curved),
                  child: layeredChild,
                ),
              ),
            );
          },
        );
}
