import 'package:flutter/material.dart';

import '../../../../core/design/tokens.dart';
import '../../../../core/design/widgets/progress_bar.dart';

/// Where the student is in the set, with the clock and the question list.
class PracticeAppBar extends StatelessWidget implements PreferredSizeWidget {
  const PracticeAppBar({
    super.key,
    required this.currentIndex,
    required this.totalQuestions,
    required this.answeredCount,
    required this.subtitle,
    required this.onClose,
    required this.onOpenNavigator,
    this.timer,
  });

  final int currentIndex; // 0-based
  final int totalQuestions;
  final int answeredCount;
  final String subtitle;
  final VoidCallback onClose;
  final VoidCallback onOpenNavigator;
  final Widget? timer;

  @override
  Size get preferredSize => const Size.fromHeight(64);

  @override
  Widget build(BuildContext context) {
    return AppBar(
      backgroundColor: AppColors.colorBackground,
      foregroundColor: AppColors.colorPrimary,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      toolbarHeight: 60,
      titleSpacing: 0,
      leading: IconButton(
        icon: const Icon(Icons.close_rounded),
        tooltip: 'Close',
        onPressed: onClose,
      ),
      title: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '${currentIndex + 1} of $totalQuestions',
            semanticsLabel: 'Question ${currentIndex + 1} of $totalQuestions',
            maxLines: 1,
            style: AppTypography.typeHeading3
                .copyWith(fontFeatures: AppTypography.tabularFigures),
          ),
          Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.typeCaption,
          ),
        ],
      ),
      actions: [
        if (timer != null) timer!,
        IconButton(
          icon: const Icon(Icons.apps_rounded),
          tooltip: 'Question navigator',
          onPressed: onOpenNavigator,
        ),
        const SizedBox(width: AppSpacing.spaceXs),
      ],
      bottom: PreferredSize(
        preferredSize: const Size.fromHeight(4),
        child: ProgressBar(
          progress: totalQuestions == 0 ? 0 : answeredCount / totalQuestions,
          height: 4,
        ),
      ),
    );
  }
}
