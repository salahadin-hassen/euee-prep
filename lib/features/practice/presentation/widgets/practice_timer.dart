import 'package:flutter/material.dart';

import '../../../../core/design/tokens.dart';

/// "1:05:09", or "05:09" under an hour.
String formatClock(int seconds) {
  final hours = seconds ~/ 3600;
  final minutes = (seconds % 3600 ~/ 60).toString().padLeft(2, '0');
  final secs = (seconds % 60).toString().padLeft(2, '0');
  return hours > 0 ? '$hours:$minutes:$secs' : '$minutes:$secs';
}

/// The clock: time left in an exam, time spent in practice. The screen owns
/// the ticking.
///
/// Counting down, it turns gold in the last tenth of the time and red in the
/// last five minutes.
class PracticeTimer extends StatelessWidget {
  const PracticeTimer({
    super.key,
    required this.seconds,
    this.totalSeconds,
    this.isLarge = false,
  });

  final int seconds;

  /// Set when counting down.
  final int? totalSeconds;

  /// Large white figures, for the navy paper header.
  final bool isLarge;

  @override
  Widget build(BuildContext context) {
    final total = totalSeconds;
    final isLast = total != null && seconds <= 5 * 60;
    final isLow = total != null && seconds < total / 10;
    final text = formatClock(seconds);
    if (isLarge) {
      return Semantics(
        label: total == null ? 'Time spent $text' : 'Time left $text',
        excludeSemantics: true,
        child: Text(
          text,
          maxLines: 1,
          style: TextStyle(
            fontFamily: AppTypography.fontUi,
            fontSize: 28,
            height: 1.1,
            fontWeight: FontWeight.w600,
            fontFeatures: AppTypography.tabularFigures,
            color: isLast
                ? const Color(0xFFFF8F84)
                : isLow
                    ? AppColors.colorAccent
                    : Colors.white,
          ),
        ),
      );
    }
    final (Color background, Color foreground) = isLast
        ? (AppColors.colorError, Colors.white)
        : isLow
            ? (AppColors.colorAccent, AppColors.colorPrimary)
            : (AppColors.colorTint, AppColors.colorPrimary);
    return Semantics(
      label: total == null ? 'Time spent $text' : 'Time left $text',
      excludeSemantics: true,
      child: AnimatedContainer(
        duration: AppDuration.durationMedium,
        padding: const EdgeInsets.fromLTRB(8, 6, 10, 6),
        decoration: BoxDecoration(
          color: background,
          borderRadius: BorderRadius.circular(AppRadius.radiusFull),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              total == null ? Icons.timer_outlined : Icons.schedule_rounded,
              size: AppIconSize.iconSizeSm,
              color: foreground,
            ),
            const SizedBox(width: 5),
            Text(
              text,
              style: AppTypography.typeBody.copyWith(
                fontWeight: FontWeight.w700,
                height: 1.1,
                fontFeatures: AppTypography.tabularFigures,
                color: foreground,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
