import 'package:flutter/material.dart';

import '../tokens.dart';

/// Title at the top of a tab.
class PageTitle extends StatelessWidget {
  const PageTitle({super.key, required this.title, this.subtitle});

  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(
        top: AppSpacing.spaceMd,
        bottom: AppSpacing.screen,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            header: true,
            child: Text(title, style: AppTypography.typeDisplay),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: AppSpacing.spaceXs),
            Text(
              subtitle!,
              style: AppTypography.typeBody
                  .copyWith(color: AppColors.colorTextSecondary),
            ),
          ],
        ],
      ),
    );
  }
}

/// Title above a group of cards, with an optional link at the end.
class SectionTitle extends StatelessWidget {
  const SectionTitle({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 48),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(title, style: AppTypography.typeHeading3),
            ),
          ),
          if (actionLabel != null)
            TextButton(
              onPressed: onAction,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.colorSecondary,
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.spaceSm,
                ),
              ),
              child: Text(
                actionLabel!,
                style: AppTypography.typeButtonLabel.copyWith(fontSize: 14),
              ),
            ),
        ],
      ),
    );
  }
}
