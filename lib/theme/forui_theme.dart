import 'package:flutter/material.dart';
import 'package:forui/forui.dart';
import 'package:google_fonts/google_fonts.dart';

/// Tema Forui kustom untuk Warung Kita:
/// - Font: Plus Jakarta Sans
/// - Radius: 14px (lebih membulat, tidak kaku)
/// - Input: soft-filled tanpa border keras, aksen emas saat fokus
FThemeData buildWarungKitaTheme() {
  final base = FThemes.zinc.light;
  final colors = base.colors;
  final fontFamily = GoogleFonts.plusJakartaSans().fontFamily ?? 'Poppins';

  final typography = FTypography.inherit(
    colors: colors,
    defaultFontFamily: fontFamily,
  );

  final style = base.style.copyWith(
    borderRadius: BorderRadius.circular(14),
  );

  final inputTextStyle = GoogleFonts.plusJakartaSans(
    fontSize: 15,
    fontWeight: FontWeight.w500,
    color: const Color(0xFF09090B),
  );

  final hintStyle = GoogleFonts.plusJakartaSans(
    fontSize: 15,
    fontWeight: FontWeight.w400,
    color: const Color(0xFF6B7280),
  );

  final labelStyle = GoogleFonts.plusJakartaSans(
    fontSize: 14,
    fontWeight: FontWeight.w600,
    color: const Color(0xFF09090B),
  );

  final textFieldStyle = base.textFieldStyle.copyWith(
    filled: true,
    fillColor: const Color(0xFFF3F4F6),
    cursorColor: const Color(0xFFD9A638),
    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
    contentTextStyle: FWidgetStateMap({
      WidgetState.disabled:
          inputTextStyle.copyWith(color: colors.disable(colors.foreground)),
      WidgetState.any: inputTextStyle,
    }),
    hintTextStyle: FWidgetStateMap({
      WidgetState.disabled:
          hintStyle.copyWith(color: colors.disable(colors.mutedForeground)),
      WidgetState.any: hintStyle,
    }),
    labelTextStyle: FWidgetStateMap({
      WidgetState.error: labelStyle.copyWith(color: colors.error),
      WidgetState.any: labelStyle,
    }),
    border: FWidgetStateMap({
      WidgetState.error: OutlineInputBorder(
        borderSide: BorderSide(color: colors.error, width: 1.5),
        borderRadius: BorderRadius.circular(14),
      ),
      WidgetState.focused: OutlineInputBorder(
        borderSide: const BorderSide(color: Color(0xFFD9A638), width: 1.8),
        borderRadius: BorderRadius.circular(14),
      ),
      WidgetState.any: OutlineInputBorder(
        borderSide: BorderSide.none,
        borderRadius: BorderRadius.circular(14),
      ),
    }),
  );

  return base.copyWith(
    typography: typography,
    style: (_) => style,
    textFieldStyle: (_) => textFieldStyle,
    buttonStyles: (styles) => styles.copyWith(
      primary: (primary) => primary.copyWith(
        decoration: FWidgetStateMap({
          WidgetState.disabled: BoxDecoration(
            color: colors.disable(const Color(0xFF18181B)),
            borderRadius: BorderRadius.circular(14),
          ),
          WidgetState.pressed: BoxDecoration(
            color: const Color(0xFF27272A),
            borderRadius: BorderRadius.circular(14),
          ),
          WidgetState.any: BoxDecoration(
            color: const Color(0xFF18181B),
            borderRadius: BorderRadius.circular(14),
          ),
        }),
        contentStyle: (content) => content.copyWith(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          textStyle: FWidgetStateMap({
            WidgetState.any: GoogleFonts.plusJakartaSans(
              fontSize: 16,
              fontWeight: FontWeight.w600,
              color: Colors.white,
            ),
          }),
        ),
      ),
    ),
  );
}
