import 'package:flutter/material.dart';
import 'package:forui/forui.dart';
import 'package:google_fonts/google_fonts.dart';

enum WarungToastType { success, error, warning, info }

void showWarungToast(
  BuildContext context, {
  required String title,
  String? description,
  WarungToastType type = WarungToastType.info,
  Duration duration = const Duration(seconds: 3),
}) {
  final (IconData iconData, Color accentColor) = switch (type) {
    WarungToastType.success => (FIcons.circleCheck, const Color(0xFF16A34A)),
    WarungToastType.error => (FIcons.circleX, const Color(0xFFDC2626)),
    WarungToastType.warning => (FIcons.triangleAlert, const Color(0xFFD97706)),
    WarungToastType.info => (FIcons.info, const Color(0xFFD9A638)),
  };

  showFToast(
    context: context,
    alignment: FToastAlignment.topCenter,
    duration: duration,
    icon: Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
        color: accentColor.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Icon(iconData, size: 18, color: accentColor),
    ),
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
              color: const Color(0xFF6B7280),
            ),
          )
        : null,
  );
}
