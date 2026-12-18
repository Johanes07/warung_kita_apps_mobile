import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:forui/forui.dart';
import 'package:google_fonts/google_fonts.dart';

enum WarungToastType { success, error, warning, info }

class _WarungFeedbackStyle {
  final Color color;
  final IconData icon;
  final String defaultButtonText;

  const _WarungFeedbackStyle({
    required this.color,
    required this.icon,
    required this.defaultButtonText,
  });

  static _WarungFeedbackStyle of(WarungToastType type) => switch (type) {
    WarungToastType.success => const _WarungFeedbackStyle(
      color: Color(0xFF16A34A),
      icon: Icons.check_rounded,
      defaultButtonText: 'Mantap!',
    ),
    WarungToastType.error => const _WarungFeedbackStyle(
      color: Color(0xFFDC2626),
      icon: Icons.close_rounded,
      defaultButtonText: 'Coba Lagi',
    ),
    WarungToastType.warning => const _WarungFeedbackStyle(
      color: Color(0xFFD97706),
      icon: Icons.priority_high_rounded,
      defaultButtonText: 'Mengerti',
    ),
    WarungToastType.info => const _WarungFeedbackStyle(
      color: Color(0xFFD9A638),
      icon: Icons.info_rounded,
      defaultButtonText: 'Oke',
    ),
  };
}

/// Draws a scalloped seal badge with a soft drop shadow and centered icon.
class _ScallopedBadge extends StatelessWidget {
  final WarungToastType type;
  final double size;

  const _ScallopedBadge({required this.type, this.size = 78});

  @override
  Widget build(BuildContext context) {
    final style = _WarungFeedbackStyle.of(type);
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(
        painter: _ScallopedBadgePainter(color: style.color),
        child: Center(
          child: Icon(
            style.icon,
            color: Colors.white,
            size: size * 0.44,
          ),
        ),
      ),
    );
  }
}

class _ScallopedBadgePainter extends CustomPainter {
  final Color color;

  const _ScallopedBadgePainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final side = size.shortestSide;
    final center = Offset(size.width / 2, size.height / 2);
    final ringRadius = side * 0.27;
    final lobeRadius = side * 0.175;
    const lobes = 9;

    final lobeCenters = List<Offset>.generate(lobes, (i) {
      final angle = -math.pi / 2 + (i * 2 * math.pi / lobes);
      return center + Offset(
        math.cos(angle) * ringRadius,
        math.sin(angle) * ringRadius,
      );
    });

    // Crisp bottom-left pop-out shadow matching the sticker-style seal.
    final shadowOffset = Offset(-side * 0.045, side * 0.055);
    final shadowPaint = Paint()
      ..color = Colors.black.withValues(alpha: 0.9)
      ..maskFilter = MaskFilter.blur(BlurStyle.normal, side * 0.015);

    canvas.drawCircle(center + shadowOffset, ringRadius, shadowPaint);
    for (final lobeCenter in lobeCenters) {
      canvas.drawCircle(lobeCenter + shadowOffset, lobeRadius, shadowPaint);
    }

    final fillPaint = Paint()
      ..color = color
      ..style = PaintingStyle.fill;

    canvas.drawCircle(center, ringRadius, fillPaint);
    for (final lobeCenter in lobeCenters) {
      canvas.drawCircle(lobeCenter, lobeRadius, fillPaint);
    }
  }

  @override
  bool shouldRepaint(covariant _ScallopedBadgePainter oldDelegate) =>
      oldDelegate.color != color;
}

/// Modal feedback bottom sheet for important confirmations, errors, and milestones.
Future<void> showWarungFeedbackSheet(
  BuildContext context, {
  required String title,
  String? description,
  WarungToastType type = WarungToastType.info,
  String? buttonText,
  VoidCallback? onPressed,
  bool isDismissible = true,
}) {
  final style = _WarungFeedbackStyle.of(type);
  final label = buttonText ?? style.defaultButtonText;

  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    isDismissible: isDismissible,
    enableDrag: isDismissible,
    backgroundColor: Colors.transparent,
    barrierColor: Colors.black.withValues(alpha: 0.45),
    builder: (sheetContext) {
      return Container(
        width: double.infinity,
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4.5,
                  decoration: BoxDecoration(
                    color: const Color(0xFFE4E4E7),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
                const SizedBox(height: 28),
                TweenAnimationBuilder<double>(
                  tween: Tween(begin: 0.6, end: 1.0),
                  duration: const Duration(milliseconds: 380),
                  curve: Curves.easeOutBack,
                  builder: (context, scale, child) => Transform.scale(
                    scale: scale,
                    child: child,
                  ),
                  child: _ScallopedBadge(type: type, size: 78),
                ),
                const SizedBox(height: 22),
                Text(
                  title,
                  textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: const Color(0xFF18181B),
                    letterSpacing: -0.3,
                  ),
                ),
                if (description != null && description.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    description,
                    textAlign: TextAlign.center,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
                      height: 1.45,
                      color: const Color(0xFF6B7280),
                    ),
                  ),
                ],
                const SizedBox(height: 26),
                ElevatedButton(
                  onPressed: () {
                    Navigator.of(sheetContext).pop();
                    onPressed?.call();
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF18181B),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    minimumSize: const Size(168, 48),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 32,
                      vertical: 14,
                    ),
                    shape: const StadiumBorder(),
                  ),
                  child: Text(
                    label,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
    },
  );
}

OverlayEntry? _activeToastEntry;

/// Non-blocking floating toast for quick feedback (e.g. adding items to cart).
void showWarungToast(
  BuildContext context, {
  required String title,
  String? description,
  WarungToastType type = WarungToastType.info,
  Duration duration = const Duration(seconds: 3),
}) {
  final overlay = Overlay.maybeOf(context, rootOverlay: true);
  if (overlay == null) {
    final style = _WarungFeedbackStyle.of(type);
    showFToast(
      context: context,
      alignment: FToastAlignment.topCenter,
      duration: duration,
      icon: _ScallopedBadge(type: type, size: 32),
      title: Text(
        title,
        style: GoogleFonts.plusJakartaSans(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: const Color(0xFF18181B),
        ),
      ),
      description: description != null
          ? Text(
              description,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12.5,
                color: style.color,
              ),
            )
          : null,
    );
    return;
  }

  _activeToastEntry?.remove();
  _activeToastEntry = null;

  late final OverlayEntry entry;
  entry = OverlayEntry(
    builder: (overlayContext) => _FloatingWarungToast(
      title: title,
      description: description,
      type: type,
      duration: duration,
      onDismissed: () {
        if (_activeToastEntry == entry) {
          _activeToastEntry = null;
        }
        if (entry.mounted) {
          entry.remove();
        }
      },
    ),
  );

  _activeToastEntry = entry;
  overlay.insert(entry);
}

class _FloatingWarungToast extends StatefulWidget {
  final String title;
  final String? description;
  final WarungToastType type;
  final Duration duration;
  final VoidCallback onDismissed;

  const _FloatingWarungToast({
    required this.title,
    required this.description,
    required this.type,
    required this.duration,
    required this.onDismissed,
  });

  @override
  State<_FloatingWarungToast> createState() => _FloatingWarungToastState();
}

class _FloatingWarungToastState extends State<_FloatingWarungToast>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<Offset> _slideAnimation;
  late final Animation<double> _fadeAnimation;
  Timer? _dismissTimer;
  bool _isDismissing = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 320),
      reverseDuration: const Duration(milliseconds: 220),
    );
    _slideAnimation = Tween<Offset>(
      begin: const Offset(0, -0.35),
      end: Offset.zero,
    ).animate(
      CurvedAnimation(
        parent: _controller,
        curve: Curves.easeOutBack,
        reverseCurve: Curves.easeIn,
      ),
    );
    _fadeAnimation = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOut,
    );

    _controller.forward();
    _dismissTimer = Timer(widget.duration, _dismiss);
  }

  Future<void> _dismiss() async {
    if (_isDismissing || !mounted) return;
    _isDismissing = true;
    _dismissTimer?.cancel();
    await _controller.reverse();
    if (mounted) {
      widget.onDismissed();
    }
  }

  @override
  void dispose() {
    _dismissTimer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = _WarungFeedbackStyle.of(widget.type);
    final topPadding = MediaQuery.paddingOf(context).top;

    return Positioned(
      top: topPadding + 12,
      left: 16,
      right: 16,
      child: Material(
        color: Colors.transparent,
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 440),
            child: SlideTransition(
              position: _slideAnimation,
              child: FadeTransition(
                opacity: _fadeAnimation,
                child: GestureDetector(
                  onVerticalDragEnd: (details) {
                    if ((details.primaryVelocity ?? 0) < -120) {
                      _dismiss();
                    }
                  },
                  onTap: _dismiss,
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: style.color.withValues(alpha: 0.2),
                        width: 1.2,
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.1),
                          blurRadius: 24,
                          offset: const Offset(0, 10),
                        ),
                        BoxShadow(
                          color: style.color.withValues(alpha: 0.12),
                          blurRadius: 12,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        _ScallopedBadge(type: widget.type, size: 36),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                widget.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w700,
                                  color: const Color(0xFF18181B),
                                ),
                              ),
                              if (widget.description != null &&
                                  widget.description!.isNotEmpty) ...[
                                const SizedBox(height: 2),
                                Text(
                                  widget.description!,
                                  maxLines: 2,
                                  overflow: TextOverflow.ellipsis,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 12.5,
                                    color: const Color(0xFF6B7280),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                        const SizedBox(width: 8),
                        Icon(
                          Icons.close_rounded,
                          size: 16,
                          color: const Color(0xFF9CA3AF),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
