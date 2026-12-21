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
    this.chosenLabel,
    this.textbookReference,
  });

  final AnswerOutcome outcome;

  /// Letter of the right option.
  final String correctLabel;

  /// Letter the student picked, if any.
  final String? chosenLabel;
  final String explanation;
  final String? textbookReference;

  @override
  Widget build(BuildContext context) {
    final (title, detail, icon, Color color, Color tint) = switch (outcome) {
      AnswerOutcome.correct => (
          'Correct',
          null,
          Icons.check_rounded,
          AppColors.colorSuccess,
          AppColors.colorSuccessTint,
        ),
      AnswerOutcome.wrong => (
          'The answer is $correctLabel',
          chosenLabel == null ? null : 'You chose $chosenLabel.',
          Icons.close_rounded,
          AppColors.colorError,
          AppColors.colorErrorTint,
        ),
      AnswerOutcome.notAnswered => (
          'Not answered',
          'The answer is $correctLabel.',
          Icons.remove_rounded,
          AppColors.colorTextSecondary,
          AppColors.colorSurfaceMuted,
        ),
    };
    return Container(
      margin: const EdgeInsets.only(top: AppSpacing.spaceXs),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.spaceMd,
        AppSpacing.spaceMs,
        AppSpacing.spaceMd,
        AppSpacing.spaceMd,
      ),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(AppRadius.radiusMd),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            liveRegion: true,
            child: Row(
              children: [
                Container(
                  width: 26,
                  height: 26,
                  decoration:
                      BoxDecoration(color: color, shape: BoxShape.circle),
                  child: Icon(icon, size: 17, color: Colors.white),
                ),
                const SizedBox(width: AppSpacing.spaceSm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style:
                            AppTypography.typeHeading3.copyWith(color: color),
                      ),
                      if (detail != null)
                        Text(
                          detail,
                          style: AppTypography.typeCaption
                              .copyWith(color: AppColors.colorTextPrimary),
                        ),
                    ],
                  ),
                ),
              ],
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
