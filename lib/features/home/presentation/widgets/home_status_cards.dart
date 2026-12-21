import 'package:flutter/material.dart';

import '../../../../core/design/tokens.dart';
import '../../../../core/design/widgets/app_card.dart';

/// How many papers can be studied without internet.
class OfflineReadyRow extends StatelessWidget {
  const OfflineReadyRow({super.key, required this.paperCount});

  final int paperCount;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(
          Icons.offline_pin_outlined,
          size: 18,
          color: AppColors.colorTextSecondary,
        ),
        const SizedBox(width: AppSpacing.spaceSm),
        Flexible(
          child: Text(
            paperCount == 1
                ? '1 paper is ready offline'
                : '$paperCount papers are ready offline',
            style: AppTypography.typeCaption,
          ),
        ),
      ],
    );
  }
}

/// Shown while the stream has no active entitlement; opens the payment flow.
class UnlockBar extends StatelessWidget {
  const UnlockBar({super.key, required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: AppListRow(
        leading: const AppIconBadge(icon: Icons.lock_open_rounded),
        title: 'Unlock all subjects',
        subtitle: 'One payment of 200 birr',
        onTap: onTap,
      ),
    );
  }
}
