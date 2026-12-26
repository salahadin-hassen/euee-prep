import 'package:flutter/material.dart';

import '../tokens.dart';
import 'access_marks.dart';

/// The white surface every screen groups its content on.
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding = const EdgeInsets.all(AppSpacing.spaceMd),
    this.color = AppColors.colorSurface,
    this.borderColor = AppColors.colorBorder,
    this.borderWidth = AppStroke.strokeThin,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsets padding;
  final Color color;
  final Color borderColor;
  final double borderWidth;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: color,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.radiusCard),
        side: BorderSide(color: borderColor, width: borderWidth),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// One tappable line inside an [AppCard]: icon, title, detail, trailing.
class AppListRow extends StatelessWidget {
  const AppListRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.trailing,
    this.onTap,
    this.isLocked = false,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;

  /// Defaults to a chevron when the row can be tapped.
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Grey, with a lock: a tap offers the unlock, or shows what is in it.
  final bool isLocked;

  @override
  Widget build(BuildContext context) {
    final end = trailing ??
        (isLocked
            ? const LockMark()
            : onTap == null
                ? null
                : const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.colorOutline,
                  ));
    final row = InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(
          horizontal: AppSpacing.spaceMd,
          vertical: 14,
        ),
        child: Row(
          children: [
            if (leading != null) ...[
              leading!,
              const SizedBox(width: AppSpacing.spaceMs),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: AppTypography.typeBody.copyWith(
                      fontWeight: FontWeight.w600,
                      color: isLocked ? AppColors.colorTextSecondary : null,
                    ),
                  ),
                  if (subtitle != null)
                    Text(subtitle!, style: AppTypography.typeCaption),
                ],
              ),
            ),
            if (end != null) ...[
              const SizedBox(width: AppSpacing.spaceSm),
              end,
            ],
          ],
        ),
      ),
    );
    return isLocked
        ? Material(color: AppColors.colorSurfaceMuted, child: row)
        : row;
  }
}

/// Rows of one kind on a single card, with hairlines between them.
class AppListCard extends StatelessWidget {
  const AppListCard({super.key, required this.rows});

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: Column(
        children: [
          for (var i = 0; i < rows.length; i++) ...[
            if (i > 0) const Divider(height: 1, color: AppColors.colorBorder),
            rows[i],
          ],
        ],
      ),
    );
  }
}

/// Small rounded icon used at the start of an [AppListRow].
class AppIconBadge extends StatelessWidget {
  const AppIconBadge({
    super.key,
    required this.icon,
    this.color = AppColors.colorSecondary,
    this.tint = AppColors.colorTint,
  });

  /// In front of a locked row.
  const AppIconBadge.locked({super.key, required this.icon})
      : color = AppColors.colorOutline,
        tint = AppColors.colorBorder;

  final IconData icon;
  final Color color;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      height: 40,
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(AppRadius.radiusMd),
      ),
      child: Icon(icon, size: AppIconSize.iconSizeMd, color: color),
    );
  }
}
