import 'package:flutter/material.dart';

class AppColors {
  // Canonical brand palette — see /brand (BRAND.md, brand-tokens.json).
  // Source of truth is the website (routineready.co.uk).
  static const Color brandPrimary = Color(0xFF1A7F7A); // teal
  static const Color brandPrimaryDark = Color(0xFF0F5550); // teal-dark
  static const Color brandPrimaryLight = Color(0xFF2A9E98); // teal-light
  static const Color brandAccent = Color(0xFFF59E0B); // amber
  static const Color brandAccentLight = Color(0xFFFBBF24);
  // Amber fails contrast as text on light grounds; use this for amber text.
  static const Color brandAccentDeep = Color(0xFFB45309); // amber-deep
  static const Color brandSuccess = Color(0xFF16A34A);
  static const Color brandError = Color(0xFFEF4444);
  static const Color brandText = Color(0xFF1C2B2A); // warm near-black
  // Sage-tinted muted text — same lightness as the old cool gray #6B7280 but
  // carrying the teal hue so it sits naturally on the warm cream ground.
  static const Color brandTextMuted = Color(0xFF5F6E6C); // sage-gray
  static const Color brandBorder = Color(0xFFE8ECEB);
  static const Color brandBgSubtle = Color(0xFFFAF8F5); // cream
  static const Color brandPrimaryBg = Color(0xFFF0FAF9); // teal-faint
  static const Color brandPrimaryMid = Color(0xFFC8E9E7); // teal-mid
  // Deep ink-teal grounds — hero/band surfaces shared with the website.
  static const Color brandInk = Color(0xFF0B2B29);
  static const Color brandInk2 = Color(0xFF10332F);
}

/// The brand headline face. Body/UI text uses DM Sans via the app theme;
/// reach for this only on headings and the wordmark (never display content —
/// the classroom display keeps its Twinkl faces).
const String kSerifFont = 'Lora';

/// Below this width admin surfaces switch to their phone layouts
/// (collapsed toolbar, vertical schedule builder).
const double kAdminNarrowBreakpoint = 760;

/// 4px spacing grid. Use these instead of ad-hoc EdgeInsets values.
class AppSpace {
  AppSpace._();
  static const double x1 = 4;
  static const double x2 = 8;
  static const double x3 = 12;
  static const double x4 = 16;
  static const double x6 = 24;
  static const double x8 = 32;
  static const double x12 = 48;
  static const double x16 = 64;
}

/// Corner radii: control (buttons/inputs), card, sheet.
class AppRadius {
  AppRadius._();
  static const double control = 8;
  static const double card = 12;
  static const double sheet = 16;
  static const double pill = 999;
}

class AppTheme {
  static ThemeData get lightTheme {
    return ThemeData(
      useMaterial3: true,
      colorSchemeSeed: AppColors.brandPrimary,
      brightness: Brightness.light,
      fontFamily: 'DMSans',
      scaffoldBackgroundColor: AppColors.brandBgSubtle,
      // Headings render in the brand serif; sizes come from the default
      // typography (TextTheme entries merge onto it).
      textTheme: const TextTheme(
        displayLarge: TextStyle(fontFamily: kSerifFont, fontWeight: FontWeight.w700),
        displayMedium: TextStyle(fontFamily: kSerifFont, fontWeight: FontWeight.w700),
        displaySmall: TextStyle(fontFamily: kSerifFont, fontWeight: FontWeight.w600),
        headlineLarge: TextStyle(fontFamily: kSerifFont, fontWeight: FontWeight.w700),
        headlineMedium: TextStyle(fontFamily: kSerifFont, fontWeight: FontWeight.w600),
        headlineSmall: TextStyle(fontFamily: kSerifFont, fontWeight: FontWeight.w600),
        titleLarge: TextStyle(fontFamily: kSerifFont, fontWeight: FontWeight.w600),
      ),
      dialogTheme: DialogThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.sheet),
        ),
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        titleTextStyle: const TextStyle(
          fontFamily: kSerifFont,
          fontWeight: FontWeight.w600,
          fontSize: 20,
          color: AppColors.brandText,
        ),
      ),
      popupMenuTheme: PopupMenuThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: AppColors.brandText,
        elevation: 2,
      ),
      elevatedButtonTheme: ElevatedButtonThemeData(
        style: ElevatedButton.styleFrom(
          backgroundColor: AppColors.brandPrimary,
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.control),
          ),
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          textStyle: const TextStyle(
            fontFamily: 'DMSans',
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      outlinedButtonTheme: OutlinedButtonThemeData(
        style: OutlinedButton.styleFrom(
          foregroundColor: AppColors.brandText,
          side: const BorderSide(color: AppColors.brandBorder),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(AppRadius.control),
          ),
          minimumSize: const Size(0, 44),
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
          textStyle: const TextStyle(
            fontFamily: 'DMSans',
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
      inputDecorationTheme: InputDecorationTheme(
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
          borderSide: const BorderSide(color: AppColors.brandBorder),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
          borderSide: const BorderSide(color: AppColors.brandBorder),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.control),
          borderSide:
              const BorderSide(color: AppColors.brandPrimary, width: 2),
        ),
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
      cardTheme: CardThemeData(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.card),
        ),
        elevation: 2,
        color: Colors.white,
        surfaceTintColor: Colors.transparent,
      ),
    );
  }
}
