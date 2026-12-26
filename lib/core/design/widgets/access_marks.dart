import 'package:flutter/material.dart';

import '../app_button.dart';
import '../tokens.dart';

/// The one lock of the app, on whatever opens the unlock when tapped.
class LockMark extends StatelessWidget {
  const LockMark({super.key, this.size = 32});

  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: const BoxDecoration(
        color: AppColors.colorSurface,
        shape: BoxShape.circle,
        border: Border.fromBorderSide(BorderSide(color: AppColors.colorBorder)),
      ),
      child: Icon(
        Icons.lock_rounded,
        size: size / 2,
        color: AppColors.colorTextSecondary,
        semanticLabel: 'Locked',
      ),
    );
  }
}

/// Offers the one payment. Stands between what is free and what is locked, so
/// that a student meets the free part first.
class UnlockCard extends StatelessWidget {
  const UnlockCard({super.key, required this.title, required this.onUnlock});

  /// What is locked here: "4 papers are locked".
  final String title;
  final VoidCallback onUnlock;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.screen),
      decoration: BoxDecoration(
        color: AppColors.colorPrimary,
        borderRadius: BorderRadius.circular(AppRadius.radiusLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: AppTypography.typeHeading2.copyWith(color: Colors.white),
          ),
          const SizedBox(height: AppSpacing.spaceXs),
          Text(
            'One payment opens every paper, note, mind map and flashcard.',
            style: AppTypography.typeBody
                .copyWith(color: Colors.white.withValues(alpha: 0.8)),
          ),
          const SizedBox(height: AppSpacing.spaceMd),
          AppButton(
            label: 'Unlock everything',
            icon: Icons.lock_open_rounded,
            variant: AppButtonVariant.onDark,
            onPressed: onUnlock,
          ),
        ],
      ),
    );
  }
}
