import 'package:flutter/material.dart';

import 'tokens.dart';

enum AppButtonVariant {
  primary,
  secondary,
  text,
  destructive,

  /// Pale blue, for an action repeated down a list.
  tonal,

  /// White, for use on the navy card.
  onDark,
}

class AppButton extends StatelessWidget {
  const AppButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.variant = AppButtonVariant.primary,
    this.icon,
    this.isFullWidth = false,
    this.isCompact = false,
  });

  final String label;
  final VoidCallback? onPressed;
  final AppButtonVariant variant;
  final IconData? icon;
  final bool isFullWidth;

  /// For a button inside a list row.
  final bool isCompact;

  @override
  Widget build(BuildContext context) {
    final text = Text(
      label,
      style: AppTypography.typeButtonLabel
          .copyWith(fontSize: isCompact ? 14 : null),
      textAlign: TextAlign.center,
    );
    final child = icon == null
        ? text
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 20),
              const SizedBox(width: AppSpacing.spaceSm),
              Flexible(child: text),
            ],
          );

    final (Color background, Color foreground, Color? side) = switch (variant) {
      AppButtonVariant.primary => (AppColors.colorPrimary, Colors.white, null),
      AppButtonVariant.secondary => (
          AppColors.colorSurface,
          AppColors.colorPrimary,
          AppColors.colorDisabled,
        ),
      AppButtonVariant.tonal => (
          AppColors.colorTint,
          AppColors.colorPrimary,
          null,
        ),
      AppButtonVariant.text => (
          Colors.transparent,
          AppColors.colorSecondary,
          null,
        ),
      AppButtonVariant.destructive => (
          AppColors.colorError,
          Colors.white,
          null,
        ),
      AppButtonVariant.onDark => (Colors.white, AppColors.colorPrimary, null),
    };
    final isFilled = variant != AppButtonVariant.text &&
        variant != AppButtonVariant.secondary;

    final button = TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        backgroundColor: background,
        foregroundColor: foreground,
        disabledBackgroundColor:
            isFilled ? AppColors.colorSurfaceMuted : background,
        disabledForegroundColor: AppColors.colorOutline,
        side: side == null ? null : BorderSide(color: side),
        minimumSize: Size(isCompact ? 0 : 64, isCompact ? 40 : 52),
        tapTargetSize: MaterialTapTargetSize.padded,
        padding: EdgeInsets.symmetric(
          horizontal: isCompact ? AppSpacing.spaceMs : AppSpacing.screen,
          vertical: AppSpacing.spaceSm,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(
            isCompact ? 10 : AppRadius.radiusMd,
          ),
        ),
      ),
      child: child,
    );

    return isFullWidth
        ? SizedBox(width: double.infinity, child: button)
        : button;
  }
}
