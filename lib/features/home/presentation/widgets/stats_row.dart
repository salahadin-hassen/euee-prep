import 'package:flutter/material.dart';

import '../../../../core/design/tokens.dart';
import '../../../../core/design/widgets/app_card.dart';

/// Three counts from the student's own answers.
class StatsRow extends StatelessWidget {
  const StatsRow({
    super.key,
    required this.questionsAnswered,
    required this.accuracy,
    required this.papersStarted,
  });

  final int questionsAnswered;

  /// 0.0–1.0, or null before the first answer.
  final double? accuracy;
  final int papersStarted;

  @override
  Widget build(BuildContext context) {
    final percent = accuracy == null ? '–' : '${(accuracy! * 100).round()}%';
    return AppCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _stat('$questionsAnswered', 'Answered'),
          const SizedBox(width: AppSpacing.spaceMs),
          _stat(percent, 'Correct'),
          const SizedBox(width: AppSpacing.spaceMs),
          _stat('$papersStarted', 'Papers'),
        ],
      ),
    );
  }

  Widget _stat(String value, String label) => Expanded(
        child: MergeSemantics(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                value,
                style: AppTypography.typeHeading1
                    .copyWith(fontFeatures: AppTypography.tabularFigures),
              ),
              // One word to a line: shrunk, never broken, at large text sizes.
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(label, style: AppTypography.typeCaption),
              ),
            ],
          ),
        ),
      );
}
