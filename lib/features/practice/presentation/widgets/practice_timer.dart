import 'package:flutter/material.dart';

import '../../../../core/design/tokens.dart';

/// "1:05:09", or "05:09" under an hour.
String formatClock(int seconds) {
  final hours = seconds ~/ 3600;
  final minutes = (seconds % 3600 ~/ 60).toString().padLeft(2, '0');
  final secs = (seconds % 60).toString().padLeft(2, '0');
  return hours > 0 ? '$hours:$minutes:$secs' : '$minutes:$secs';
}

/// The clock in the app bar: time left in an exam, time spent in practice.
/// The screen owns the ticking.
class PracticeTimer extends StatelessWidget {
  const PracticeTimer({super.key, required this.seconds, this.totalSeconds});

  final int seconds;

  /// Set when counting down. The last tenth of it is shown in red.
  final int? totalSeconds;

  @override
  Widget build(BuildContext context) {
    final total = totalSeconds;
    final isLow = total != null && seconds < total / 10;
    final text = formatClock(seconds);
    return Semantics(
      label: total == null ? 'Time spent $text' : 'Time left $text',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isLow ? AppColors.colorErrorTint : AppColors.colorTint,
          borderRadius: BorderRadius.circular(AppRadius.radiusFull),
        ),
        child: Text(
          text,
          style: AppTypography.typeCaption.copyWith(
            fontWeight: FontWeight.w600,
            fontFeatures: AppTypography.tabularFigures,
            color: isLow ? AppColors.colorError : AppColors.colorPrimary,
          ),
        ),
      ),
    );
  }
}
