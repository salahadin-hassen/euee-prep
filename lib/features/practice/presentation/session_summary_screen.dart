import 'package:flutter/material.dart';

import '../../../core/design/app_button.dart';
import '../../../core/design/tokens.dart';
import '../../../core/design/widgets/answer_bubble.dart';
import '../../../core/design/widgets/app_card.dart';
import 'answer_review_screen.dart';
import 'exam_navigator_sheet.dart';
import 'models/practice_models.dart';
import 'practice_screen.dart';
import 'widgets/practice_timer.dart';

/// Results: the score over the marked answer sheet. Tapping a question shows
/// its answer and explanation.
class SessionSummaryScreen extends StatelessWidget {
  const SessionSummaryScreen({
    super.key,
    required this.title,
    required this.questions,
    required this.states,
    this.examId,
    this.subjectId,
    this.totalTimeSeconds,
  });

  final String title;
  final List<QuestionUiModel> questions;
  final List<QuestionAttemptState> states;
  final int? examId;
  final int? subjectId;

  /// Null when the set was done over more than one sitting.
  final int? totalTimeSeconds;

  bool _isCorrect(int i) =>
      states[i].selectedIndex == questions[i].correctIndex;

  void _review(BuildContext context, int index) {
    // The time's-up message would cover the buttons.
    ScaffoldMessenger.of(context).hideCurrentSnackBar();
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => AnswerReviewScreen(
          questions: questions,
          states: states,
          initialIndex: index,
        ),
      ),
    );
  }

  void _practiseMissed(BuildContext context, List<QuestionUiModel> missed) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => PracticeScreen(
          mode: PracticeMode.practice,
          questions: missed,
          title: title,
          examId: examId,
          subjectId: subjectId,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final total = questions.length;
    final missed = [
      for (var i = 0; i < total; i++)
        if (!_isCorrect(i)) questions[i],
    ];
    final correct = total - missed.length;
    final blank = states.where((s) => !s.isAnswered).length;
    final wrong = missed.length - blank;
    final percent = total == 0 ? 0 : (correct / total * 100).round();

    return Scaffold(
      backgroundColor: AppColors.colorBackground,
      appBar: AppBar(
        backgroundColor: AppColors.colorBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close_rounded),
          tooltip: 'Close',
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(title, style: AppTypography.typeHeading3),
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.spaceSm,
                AppSpacing.screen,
                AppSpacing.spaceLg,
              ),
              children: [
                Text.rich(
                  TextSpan(
                    text: '$correct',
                    style: AppTypography.typeDisplay.copyWith(
                      fontSize: 64,
                      height: 1,
                      letterSpacing: -2,
                    ),
                    children: [
                      TextSpan(
                        text: ' of $total correct',
                        style: AppTypography.typeHeading1,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.spaceSm),
                Text(
                  totalTimeSeconds == null
                      ? '$percent%'
                      : '$percent%, finished in '
                          '${formatClock(totalTimeSeconds!)}',
                  style: AppTypography.typeBody
                      .copyWith(color: AppColors.colorTextSecondary),
                ),
                const SizedBox(height: AppSpacing.spaceLg),
                AppCard(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.spaceMs,
                    AppSpacing.spaceMs,
                    AppSpacing.spaceMs,
                    AppSpacing.spaceMd,
                  ),
                  child: Column(
                    children: [
                      AnswerSheetGrid(
                        entries: sheetEntries(
                          questions,
                          [
                            for (final s in states)
                              QuestionAttemptState(
                                selectedIndex: s.selectedIndex,
                                isSubmitted: s.isAnswered,
                              ),
                          ],
                          isExam: false,
                          unanswered: BubbleState.skipped,
                        ),
                        onTap: (i) => _review(context, i),
                      ),
                      const SizedBox(height: AppSpacing.spaceMs),
                      Wrap(
                        spacing: AppSpacing.spaceMd,
                        runSpacing: AppSpacing.spaceSm,
                        children: [
                          _Key(
                            state: BubbleState.correct,
                            label: '$correct correct',
                          ),
                          _Key(
                            state: BubbleState.missed,
                            label: '$wrong wrong',
                          ),
                          if (blank > 0)
                            _Key(
                              state: BubbleState.skipped,
                              label: '$blank not answered',
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.spaceMs),
                const Text(
                  'Tap a number to see its answer and explanation.',
                  textAlign: TextAlign.center,
                  style: AppTypography.typeCaption,
                ),
              ],
            ),
          ),
          Container(
            decoration: const BoxDecoration(
              color: AppColors.colorSurface,
              border: Border(top: BorderSide(color: AppColors.colorBorder)),
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.screen,
              vertical: AppSpacing.spaceMs,
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppButton(
                    label: 'Review answers',
                    isFullWidth: true,
                    onPressed: () => _review(context, 0),
                  ),
                  if (missed.isNotEmpty) ...[
                    const SizedBox(height: AppSpacing.spaceSm),
                    AppButton(
                      label: missed.length == 1
                          ? 'Practise the 1 you missed'
                          : 'Practise the ${missed.length} you missed',
                      variant: AppButtonVariant.secondary,
                      isFullWidth: true,
                      onPressed: () => _practiseMissed(context, missed),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Key extends StatelessWidget {
  const _Key({required this.state, required this.label});

  final BubbleState state;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        AnswerBubble(label: '', state: state, size: 14),
        const SizedBox(width: 6),
        Text(
          label,
          style: AppTypography.typeCaption
              .copyWith(color: AppColors.colorTextPrimary),
        ),
      ],
    );
  }
}
