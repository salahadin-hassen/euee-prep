import 'package:flutter/material.dart';

import '../../../../core/design/tokens.dart';

enum AnswerOutcome { correct, wrong, notAnswered }

/// What the student reads after checking: right or wrong, and why.
class ExplanationBlock extends StatelessWidget {
  const ExplanationBlock({
    super.key,
    required this.outcome,
    required this.correctLabel,
    required this.explanation,
    this.textbookReference,
  });

  final AnswerOutcome outcome;

  /// Letter of the right option.
  final String correctLabel;
  final String explanation;
  final String? textbookReference;

  @override
  Widget build(BuildContext context) {
    final (title, color) = switch (outcome) {
      AnswerOutcome.correct => ('Correct', AppColors.colorSuccess),
      AnswerOutcome.wrong => (
          'The answer is $correctLabel',
          AppColors.colorError,
        ),
      AnswerOutcome.notAnswered => (
          'Not answered',
          AppColors.colorTextSecondary,
        ),
    };
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.spaceMs),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            liveRegion: true,
            child: Text(
              title,
              style: AppTypography.typeHeading3.copyWith(color: color),
            ),
          ),
          if (explanation.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.spaceSm),
            Text(explanation, style: AppTypography.typeReading),
          ],
          if (textbookReference != null) ...[
            const SizedBox(height: AppSpacing.spaceMs),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Icon(
                  Icons.menu_book_outlined,
                  size: AppIconSize.iconSizeSm,
                  color: AppColors.colorTextSecondary,
                ),
                const SizedBox(width: AppSpacing.spaceSm),
                Expanded(
                  child: Text(
                    textbookReference!,
                    style: AppTypography.typeCaption,
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
