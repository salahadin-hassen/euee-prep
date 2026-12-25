import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/design/tokens.dart';
import 'practice_timer.dart';

/// The navy band over a paper: its name, then one small line with the clock
/// and where the student is, and the actions. The question is what should be
/// read, so the clock stays small and only changes colour when time is short.
class PracticeAppBar extends StatelessWidget {
  const PracticeAppBar({
    super.key,
    required this.title,
    required this.currentIndex,
    required this.totalQuestions,
    required this.answeredCount,
    required this.onClose,
    required this.onOpenNavigator,
    this.seconds,
    this.totalSeconds,
    this.onToggleTimer,
    this.isTimerShown = false,
    this.onFinish,
    this.finishTooltip = 'Finish',
  });

  /// e.g. "Biology 2017".
  final String title;
  final int currentIndex; // 0-based
  final int totalQuestions;
  final int answeredCount;
  final VoidCallback onClose;
  final VoidCallback onOpenNavigator;

  /// What the clock reads: time left with [totalSeconds], else time spent.
  final int? seconds;
  final int? totalSeconds;

  /// Shows or hides the clock. Null leaves out the button.
  final VoidCallback? onToggleTimer;
  final bool isTimerShown;

  /// Hand in or finish. Null leaves out the button.
  final VoidCallback? onFinish;
  final String finishTooltip;

  @override
  Widget build(BuildContext context) {
    final showClock = isTimerShown && seconds != null;
    final faded = Colors.white.withValues(alpha: 0.72);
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
            child: Row(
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
                        ),
                      ),
                      const SizedBox(height: 2),
                      // Wraps instead of clipping when the text is large.
                      Wrap(
                        spacing: AppSpacing.spaceMs,
                        children: [
                          if (showClock)
                            PracticeTimer(
                              seconds: seconds!,
                              totalSeconds: totalSeconds,
                              onNavy: true,
                            ),
                          Text(
                            // The count of answers gives way to the clock;
                            // the question navigator always has it.
                            showClock
                                ? '${currentIndex + 1} of $totalQuestions'
                                : '${currentIndex + 1} of $totalQuestions, '
                                    '$answeredCount answered',
                            semanticsLabel: 'Question ${currentIndex + 1} of '
                                '$totalQuestions, $answeredCount answered',
                            style: AppTypography.typeCaption.copyWith(
                              color: faded,
                              fontFeatures: AppTypography.tabularFigures,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                if (onToggleTimer != null)
                  IconButton(
                    icon: Icon(
                      isTimerShown
                          ? Icons.timer_off_outlined
                          : Icons.timer_outlined,
                    ),
                    color: Colors.white,
                    tooltip: isTimerShown ? 'Hide timer' : 'Show timer',
                    onPressed: onToggleTimer,
                  ),
                if (onFinish != null)
                  IconButton(
                    icon: const Icon(Icons.check_rounded, size: 28),
                    color: Colors.white,
                    tooltip: finishTooltip,
                    onPressed: onFinish,
                  ),
                IconButton(
                  icon: const Icon(Icons.grid_view_rounded),
                  color: Colors.white,
                  tooltip: 'Question navigator',
                  onPressed: onOpenNavigator,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
