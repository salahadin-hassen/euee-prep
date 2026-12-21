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
        scrolledUnderElevation: 0,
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
                _ScoreHero(
                  correct: correct,
                  wrong: wrong,
                  blank: blank,
                  total: total,
                  percent: percent,
                  timeSeconds: totalTimeSeconds,
                ),
                const SizedBox(height: AppSpacing.spaceMd),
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

/// The score: a ring of the share right, the count, and how it splits.
class _ScoreHero extends StatelessWidget {
  const _ScoreHero({
    required this.correct,
    required this.wrong,
    required this.blank,
    required this.total,
    required this.percent,
    required this.timeSeconds,
  });

  final int correct;
  final int wrong;
  final int blank;
  final int total;
  final int percent;
  final int? timeSeconds;

  String get _verdict => switch (percent) {
        >= 80 => 'Excellent work',
        >= 60 => 'Good result',
        >= 40 => 'Getting there',
        _ => 'Keep practising',
      };

  @override
  Widget build(BuildContext context) {
    final white70 = Colors.white.withValues(alpha: 0.72);
    return Container(
      padding: const EdgeInsets.all(AppSpacing.screen),
      decoration: BoxDecoration(
        color: AppColors.colorPrimary,
        borderRadius: BorderRadius.circular(AppRadius.radiusLg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SizedBox(
                width: 104,
                height: 104,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    CircularProgressIndicator(
                      value: total == 0 ? 0 : correct / total,
                      strokeWidth: 9,
                      strokeCap: StrokeCap.round,
                      backgroundColor: Colors.white.withValues(alpha: 0.14),
                      color: const Color(0xFF6FD3A0),
                    ),
                    Center(
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '$percent%',
                          style: AppTypography.typeHeading1.copyWith(
                            color: Colors.white,
                            fontFeatures: AppTypography.tabularFigures,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.screen),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$correct of $total correct',
                      style: AppTypography.typeHeading2.copyWith(
                        color: Colors.white,
                        fontFeatures: AppTypography.tabularFigures,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.spaceXs),
                    Text(
                      timeSeconds == null
                          ? _verdict
                          : '$_verdict, finished in '
                              '${formatClock(timeSeconds!)}',
                      style: AppTypography.typeBody.copyWith(color: white70),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppSpacing.screen),
          Row(
            children: [
              _Split(
                  value: correct,
                  label: 'Right',
                  color: const Color(0xFF6FD3A0)),
              _Split(
                  value: wrong, label: 'Wrong', color: const Color(0xFFFF8F84)),
              _Split(value: blank, label: 'Blank', color: white70),
            ],
          ),
        ],
      ),
    );
  }
}

class _Split extends StatelessWidget {
  const _Split({required this.value, required this.label, required this.color});

  final int value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Row(
        children: [
          Container(
            width: 4,
            height: 30,
            decoration: BoxDecoration(
              color: color,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(width: AppSpacing.spaceSm),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$value',
                  style: AppTypography.typeHeading3.copyWith(
                    color: Colors.white,
                    height: 1.1,
                    fontFeatures: AppTypography.tabularFigures,
                  ),
                ),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppTypography.typeCaption.copyWith(
                    color: Colors.white.withValues(alpha: 0.72),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
