import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'tokens.dart';

/// The one theme of the app, so Material's own pieces (dialogs, sheets,
/// snack bars, progress rings) match the screens.
ThemeData buildAppTheme() {
  const scheme = ColorScheme(
    brightness: Brightness.light,
    primary: AppColors.colorPrimary,
    onPrimary: Colors.white,
    secondary: AppColors.colorSecondary,
    onSecondary: Colors.white,
    error: AppColors.colorError,
    onError: Colors.white,
    surface: AppColors.colorSurface,
    onSurface: AppColors.colorTextPrimary,
    onSurfaceVariant: AppColors.colorTextSecondary,
    outline: AppColors.colorOutline,
    outlineVariant: AppColors.colorBorder,
  );

  return ThemeData(
    colorScheme: scheme,
    scaffoldBackgroundColor: AppColors.colorBackground,
    fontFamily: AppTypography.fontUi,
    textTheme: const TextTheme(
      bodyLarge: AppTypography.typeBody,
      bodyMedium: AppTypography.typeBody,
      titleLarge: AppTypography.typeHeading2,
      titleMedium: AppTypography.typeHeading3,
    ),
    appBarTheme: const AppBarTheme(
      backgroundColor: AppColors.colorBackground,
      foregroundColor: AppColors.colorPrimary,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: AppTypography.typeHeading3,
      systemOverlayStyle: SystemUiOverlayStyle(
        statusBarColor: Colors.transparent,
        statusBarIconBrightness: Brightness.dark,
        statusBarBrightness: Brightness.light,
        systemNavigationBarColor: AppColors.colorSurface,
        systemNavigationBarIconBrightness: Brightness.dark,
      ),
    ),
    dividerTheme: const DividerThemeData(
      color: AppColors.colorBorder,
      thickness: 1,
      space: 1,
    ),
    progressIndicatorTheme: const ProgressIndicatorThemeData(
      color: AppColors.colorSecondary,
    ),
    bottomSheetTheme: const BottomSheetThemeData(
      backgroundColor: AppColors.colorSurface,
      surfaceTintColor: Colors.transparent,
      showDragHandle: true,
      dragHandleColor: AppColors.colorDisabled,
      shape: RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(AppRadius.radiusLg)),
      ),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: AppColors.colorSurface,
      surfaceTintColor: Colors.transparent,
      titleTextStyle: AppTypography.typeHeading2,
      contentTextStyle:
          AppTypography.typeBody.copyWith(color: AppColors.colorTextSecondary),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.radiusLg),
      ),
    ),
    textButtonTheme: TextButtonThemeData(
      style: TextButton.styleFrom(
        foregroundColor: AppColors.colorSecondary,
        textStyle: AppTypography.typeButtonLabel,
      ),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: AppColors.colorPrimary,
      contentTextStyle: AppTypography.typeBody.copyWith(color: Colors.white),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.radiusMd),
      ),
    ),
  );
}
