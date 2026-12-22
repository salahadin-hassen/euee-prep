import 'package:flutter/material.dart';

import '../../../../core/design/app_button.dart';
import '../../../../core/design/tokens.dart';
import '../../../../core/design/widgets/answer_bubble.dart';
import '../../../progress/domain/models/study_overview.dart';

/// The one navy card on Home: what to do next, and the button that does it.
class HomeHero extends StatelessWidget {
  const HomeHero({
    super.key,
    required this.title,
    required this.message,
    required this.actionLabel,
    required this.onAction,
    this.map,
  });

  final String title;
  final String message;
  final String actionLabel;
  final VoidCallback onAction;

  /// The paper's answer sheet, when there is one.
  final Widget? map;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.colorPrimaryRaised,
        borderRadius: BorderRadius.circular(AppRadius.radiusLg),
      ),
      padding: const EdgeInsets.all(AppSpacing.screen),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: AppTypography.typeHeading1.copyWith(color: Colors.white),
          ),
          const SizedBox(height: AppSpacing.spaceXs),
          Text(
            message,
            style: AppTypography.typeBody
                .copyWith(color: Colors.white.withValues(alpha: 0.8)),
          ),
          const SizedBox(height: AppSpacing.screen),
          if (map != null) ...[
            map!,
            const SizedBox(height: AppSpacing.screen),
          ],
          AppButton(
            label: actionLabel,
            variant: AppButtonVariant.onDark,
            isFullWidth: true,
            onPressed: onAction,
          ),
        ],
      ),
    );
  }
}

/// The paper to go on with, drawn as its answer sheet: done in white, next
/// in gold.
class ContinueStudyingCard extends StatelessWidget {
  const ContinueStudyingCard({
    super.key,
    required this.paper,
    required this.onContinue,
  });

  final PaperProgress paper;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) {
    final next = paper.nextIndex ?? 0;
    return HomeHero(
      title: '${paper.subject.title} ${paper.exam.examYearEc}',
      message: 'Question ${next + 1} of ${paper.total} is next',
      map: AnswerSheetMap(
        onDark: true,
        nextIndex: next,
        states: [
          for (final id in paper.exam.questionIds)
            paper.answers.containsKey(id)
                ? BubbleState.filled
                : BubbleState.empty,
        ],
      ),
      actionLabel: 'Continue',
      onAction: onContinue,
    );
  }
}
