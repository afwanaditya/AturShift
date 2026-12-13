import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

/// Palet warna AturShift (selaras dengan logo).
class AppColors {
  static const Color primary = Color(0xFF4338CA); // indigo
  static const Color dark = Color(0xFF1E1B4B); // indigo gelap, untuk teks
  static const Color accent = Color(0xFFF97360); // coral
  static const Color soft = Color(0xFFE0E7FF); // indigo lembut
  static const Color background = Color(0xFFF7F7FB);
  static const Color muted = Color(0xFF475569);
  static const Color border = Color(0xFFE2E8F0);
}

ThemeData buildAppTheme() {
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: ColorScheme.fromSeed(
      seedColor: AppColors.primary,
      primary: AppColors.primary,
      secondary: AppColors.accent,
    ),
    scaffoldBackgroundColor: AppColors.background,
  );

  final text = GoogleFonts.interTextTheme(base.textTheme).apply(
    bodyColor: AppColors.dark,
    displayColor: AppColors.dark,
  );

  TextStyle? heading(TextStyle? s) =>
      GoogleFonts.spaceGrotesk(textStyle: s, fontWeight: FontWeight.w700);

  return base.copyWith(
    textTheme: text.copyWith(
      headlineLarge: heading(text.headlineLarge),
      headlineMedium: heading(text.headlineMedium),
      headlineSmall: heading(text.headlineSmall),
      titleLarge: heading(text.titleLarge),
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: Colors.white,
      foregroundColor: AppColors.dark,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
    ),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        minimumSize: const Size(0, 48),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
    outlinedButtonTheme: OutlinedButtonThemeData(
      style: OutlinedButton.styleFrom(
        foregroundColor: AppColors.dark,
        minimumSize: const Size(0, 48),
        side: const BorderSide(color: AppColors.border),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      ),
    ),
  );
}
