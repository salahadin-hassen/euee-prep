import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/design/tokens.dart';
import 'answer_strip.dart';

/// The navy band over a paper: what it is, where the student is, the clock,
/// and the whole paper as an [AnswerStrip].
class PracticeAppBar extends StatelessWidget {
  const PracticeAppBar({
    super.key,
    required this.title,
    required this.currentIndex,
    required this.totalQuestions,
    required this.marks,
    required this.onClose,
    required this.onOpenNavigator,
    required this.onJump,
    this.timer,
  });

  /// e.g. "Biology 2017".
  final String title;
  final int currentIndex; // 0-based
  final int totalQuestions;
  final List<StripMark> marks;
  final VoidCallback onClose;
  final VoidCallback onOpenNavigator;
  final ValueChanged<int> onJump;
  final Widget? timer;

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Material(
        color: AppColors.colorPrimary,
        child: SafeArea(
          bottom: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.spaceXs,
              AppSpacing.spaceXs,
              AppSpacing.spaceXs,
              AppSpacing.spaceSm,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    IconButton(
                      icon: const Icon(Icons.close_rounded),
                      color: Colors.white,
                      tooltip: 'Close',
                      onPressed: onClose,
                    ),
                    const SizedBox(width: AppSpacing.spaceXs),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: AppTypography.typeHeading3.copyWith(
                              color: Colors.white,
                              height: 1.2,
                            ),
                          ),
                          Text(
                            '${currentIndex + 1} of $totalQuestions',
                            semanticsLabel: 'Question ${currentIndex + 1} '
                                'of $totalQuestions',
                            maxLines: 1,
                            style: AppTypography.typeCaption.copyWith(
                              color: Colors.white.withValues(alpha: 0.72),
                              fontFeatures: AppTypography.tabularFigures,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (timer != null) ...[
                      const SizedBox(width: AppSpacing.spaceSm),
                      timer!,
                    ],
                    IconButton(
                      icon: const Icon(Icons.grid_view_rounded),
                      color: Colors.white,
                      tooltip: 'Question navigator',
                      onPressed: onOpenNavigator,
                    ),
                  ],
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.spaceMd,
                    AppSpacing.spaceXs,
                    AppSpacing.spaceMd,
                    0,
                  ),
                  child: AnswerStrip(
                    marks: marks,
                    currentIndex: currentIndex,
                    onJump: onJump,
                    onOpenList: onOpenNavigator,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
