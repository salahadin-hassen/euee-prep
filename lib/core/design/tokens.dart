import 'package:flutter/material.dart';

/// Color tokens (docs/design-system.md).
///
/// Navy carries actions and headings, blue carries selection and progress,
/// gold marks things the student set aside. Green and red are kept for one
/// meaning only: a right and a wrong answer.
class AppColors {
  AppColors._();

  static const Color colorPrimary = Color(0xFF142A4E);
  static const Color colorSecondary = Color(0xFF1C4E9C);

  /// A card raised on a navy band.
  static const Color colorPrimaryRaised = Color(0xFF213F6E);

  /// Blue behind a selected item or an icon.
  static const Color colorTint = Color(0xFFCFDFF9);

  /// Earlier weeks in a chart, beside [colorSecondary] for the latest.
  static const Color colorTrend = Color(0xFF8FAEDD);

  /// Gold: a flag, a saved question, the question to do next.
  static const Color colorAccent = Color(0xFFE5A33B);
  static const Color colorAccentTint = Color(0xFFFBF0DC);

  /// Snow white, barely darker than a card: every card needs its
  /// [colorBorder] outline to be seen.
  static const Color colorBackground = Color(0xFFF8FAFC);
  static const Color colorSurface = Color(0xFFFFFFFF);

  /// A surface that can't be used yet.
  static const Color colorSurfaceMuted = Color(0xFFEBF0F8);

  static const Color colorError = Color(0xFFB3352B);
  static const Color colorErrorTint = Color(0xFFFAEBE9);
  static const Color colorSuccess = Color(0xFF1B7046);
  static const Color colorSuccessTint = Color(0xFFE7F3EC);

  /// Dark enough to read as text on the page background.
  static const Color colorWarning = Color(0xFF8F5D0E);

  static const Color colorTextPrimary = Color(0xFF18233A);
  static const Color colorTextSecondary = Color(0xFF596275);
  static const Color colorBorder = Color(0xFFD0D8E5);

  /// The outline of an empty answer bubble, which must stay visible.
  static const Color colorOutline = Color(0xFF8C94A3);
  static const Color colorDisabled = Color(0xFFBFC8D6);
}

/// Typography tokens.
///
/// Hanken Grotesk is the interface. STIX Two Text, a face made for science
/// journals, is what exam questions and explanations are set in: it carries
/// the superscripts, Greek letters and symbols the papers use.
class AppTypography {
  AppTypography._();

  static const String fontUi = 'HankenGrotesk';
  static const String fontReading = 'STIXTwoText';

  /// Digits of equal width, for timers and counts that change in place.
  static const List<FontFeature> tabularFigures = [
    FontFeature.tabularFigures(),
  ];

  static const TextStyle typeDisplay = TextStyle(
    fontFamily: fontUi,
    fontSize: 30,
    height: 1.15,
    letterSpacing: -0.6,
    fontWeight: FontWeight.w700,
    color: AppColors.colorPrimary,
  );

  static const TextStyle typeHeading1 = TextStyle(
    fontFamily: fontUi,
    fontSize: 24,
    height: 1.2,
    letterSpacing: -0.4,
    fontWeight: FontWeight.w700,
    color: AppColors.colorPrimary,
  );

  static const TextStyle typeHeading2 = TextStyle(
    fontFamily: fontUi,
    fontSize: 20,
    height: 1.25,
    letterSpacing: -0.2,
    fontWeight: FontWeight.w700,
    color: AppColors.colorPrimary,
  );

  static const TextStyle typeHeading3 = TextStyle(
    fontFamily: fontUi,
    fontSize: 17,
    height: 1.3,
    fontWeight: FontWeight.w600,
    color: AppColors.colorPrimary,
  );

  static const TextStyle typeBody = TextStyle(
    fontFamily: fontUi,
    fontSize: 15,
    height: 1.45,
    fontWeight: FontWeight.w400,
    color: AppColors.colorTextPrimary,
  );

  static const TextStyle typeCaption = TextStyle(
    fontFamily: fontUi,
    fontSize: 13,
    height: 1.35,
    fontWeight: FontWeight.w400,
    color: AppColors.colorTextSecondary,
  );

  static const TextStyle typeButtonLabel = TextStyle(
    fontFamily: fontUi,
    fontSize: 15,
    height: 1.2,
    fontWeight: FontWeight.w600,
  );

  /// Reading passages.
  static const TextStyle typeReading = TextStyle(
    fontFamily: fontReading,
    fontSize: 17,
    height: 1.5,
    fontWeight: FontWeight.w400,
    color: AppColors.colorTextPrimary,
  );

  /// Study notes. Not [typeReading]: its font file has no bold of its own,
  /// and notes lean on bold.
  static const TextStyle typeNote = TextStyle(
    fontFamily: fontUi,
    fontSize: 17,
    height: 1.6,
    letterSpacing: 0,
    fontWeight: FontWeight.w400,
    color: AppColors.colorTextPrimary,
  );

  /// The question itself.
  static const TextStyle typeQuestion = TextStyle(
    fontFamily: fontUi,
    fontSize: 17,
    height: 1.35,
    fontWeight: FontWeight.w500,
    color: AppColors.colorTextPrimary,
  );

  /// An answer option's text.
  static const TextStyle typeOption = TextStyle(
    fontFamily: fontUi,
    fontSize: 16,
    height: 1.35,
    color: AppColors.colorTextPrimary,
  );
}

/// Spacing tokens (dp).
class AppSpacing {
  AppSpacing._();

  static const double spaceXs = 4;
  static const double spaceSm = 8;

  /// Between related things inside a card.
  static const double spaceMs = 12;
  static const double spaceMd = 16;
  static const double spaceLg = 24;
  static const double spaceXl = 32;
  static const double spaceXxl = 48;

  /// Left and right margin of every screen.
  static const double screen = 20;
}

/// Radius tokens. The bigger the surface, the rounder it is.
class AppRadius {
  AppRadius._();

  static const double radiusSm = 6;

  /// Buttons, fields and icon tiles.
  static const double radiusMd = 12;

  /// Cards and answer options.
  static const double radiusCard = 16;

  /// The one navy card on a screen, and sheets.
  static const double radiusLg = 20;
  static const double radiusFull = 999;
}

/// Stroke widths.
class AppStroke {
  AppStroke._();

  static const double strokeThin = 1;
  static const double strokeSelected = 1.5;
  static const double strokeAccent = 4;
}

/// Animation duration tokens.
class AppDuration {
  AppDuration._();

  static const Duration durationFast = Duration(milliseconds: 150);
  static const Duration durationMedium = Duration(milliseconds: 250);
  static const Duration durationSlow = Duration(milliseconds: 400);
}

/// Icon sizes.
class AppIconSize {
  AppIconSize._();

  static const double iconSizeSm = 16;
  static const double iconSizeMd = 22;
  static const double iconSizeLg = 32;
  static const double iconSizeXl = 64;
}
