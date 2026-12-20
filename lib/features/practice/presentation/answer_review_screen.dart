import 'package:flutter/material.dart';

import '../../../core/design/app_button.dart';
import '../../../core/design/tokens.dart';
import 'models/practice_models.dart';
import 'widgets/question_card.dart';

/// Steps through a finished session showing, for every question, the
/// student's answer, the correct answer and the explanation.
class AnswerReviewScreen extends StatefulWidget {
  const AnswerReviewScreen({
    super.key,
    required this.questions,
    required this.states,
  });

  final List<QuestionUiModel> questions;
  final List<QuestionAttemptState> states;

  @override
  State<AnswerReviewScreen> createState() => _AnswerReviewScreenState();
}

class _AnswerReviewScreenState extends State<AnswerReviewScreen> {
  int _index = 0;

  @override
  Widget build(BuildContext context) {
    final last = widget.questions.length - 1;
    return Scaffold(
      backgroundColor: AppColors.colorBackground,
      appBar: AppBar(
        backgroundColor: AppColors.colorBackground,
        elevation: 0,
        title: Text(
          'Answer ${_index + 1}/${widget.questions.length}',
          style: AppTypography.typeHeading3,
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: QuestionCard(
                key: ValueKey(_index),
                question: widget.questions[_index],
                attemptState: widget.states[_index],
                showFeedback: true,
                onSelectOption: (_) {},
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(AppSpacing.spaceMd),
              child: Row(
                children: [
                  Expanded(
                    child: AppButton(
                      label: 'Previous',
                      variant: AppButtonVariant.secondary,
                      isFullWidth: true,
                      onPressed:
                          _index > 0 ? () => setState(() => _index--) : null,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.spaceMd),
                  Expanded(
                    child: AppButton(
                      label: 'Next',
                      isFullWidth: true,
                      onPressed:
                          _index < last ? () => setState(() => _index++) : null,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
