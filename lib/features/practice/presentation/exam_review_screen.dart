import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';

import '../../../core/design/app_button.dart';
import '../../../core/design/tokens.dart';
import '../../../core/design/widgets/answer_bubble.dart';
import '../../../core/design/widgets/app_card.dart';
import 'models/practice_models.dart';
import 'widgets/practice_timer.dart';

sealed class ExamReviewResult {
  const ExamReviewResult();
}

class ReviewQuestion extends ExamReviewResult {
  const ReviewQuestion(this.index);
  final int index;
}

class SubmitExam extends ExamReviewResult {
  const SubmitExam();
}

/// The last look before handing in: what is answered, blank and flagged.
/// Tapping a question goes back to it.
class ExamReviewScreen extends StatefulWidget {
  const ExamReviewScreen({
    super.key,
    required this.states,
    required this.deadline,
  });

  final List<QuestionAttemptState> states;
  final DateTime deadline;

  @override
  State<ExamReviewScreen> createState() => _ExamReviewScreenState();
}

class _ExamReviewScreenState extends State<ExamReviewScreen> {
  late final Timer _ticker =
      Timer.periodic(const Duration(seconds: 1), (_) => setState(() {}));

  @override
  void initState() {
    super.initState();
    _ticker; // start
  }

  @override
  void dispose() {
    _ticker.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final states = widget.states;
    final answered = states.where((s) => s.isAnswered).length;
    final blank = states.length - answered;
    final flagged = states.where((s) => s.isFlagged).length;
    final left = widget.deadline.difference(clock.now()).inSeconds;

    return Scaffold(
      backgroundColor: AppColors.colorBackground,
      appBar: AppBar(
        backgroundColor: AppColors.colorBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title:
            const Text('Before you hand in', style: AppTypography.typeHeading3),
        actions: [
          Center(child: PracticeTimer(seconds: left < 0 ? 0 : left)),
          const SizedBox(width: AppSpacing.spaceMd),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(AppSpacing.screen),
              children: [
                Text(
                  blank == 0
                      ? 'Every question is answered'
                      : '$blank still blank',
                  style: AppTypography.typeHeading1,
                ),
                const SizedBox(height: AppSpacing.spaceXs),
                Text(
                  [
                    '$answered of ${states.length} answered',
                    if (flagged > 0) '$flagged flagged',
                  ].join(', '),
                  style: AppTypography.typeBody
                      .copyWith(color: AppColors.colorTextSecondary),
                ),
                const SizedBox(height: AppSpacing.screen),
                AppCard(
                  child: AnswerSheetGrid(
                    entries: [
                      for (final s in states)
                        SheetEntry(
                          state: s.isAnswered
                              ? BubbleState.filled
                              : BubbleState.empty,
                          isMarked: s.isFlagged,
                          semanticState: [
                            s.isAnswered ? 'answered' : 'not answered',
                            if (s.isFlagged) 'flagged',
                          ].join(', '),
                        ),
                    ],
                    onTap: (i) => Navigator.of(context).pop(ReviewQuestion(i)),
                  ),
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
              child: AppButton(
                label: 'Hand in exam',
                isFullWidth: true,
                onPressed: () => Navigator.of(context).pop(const SubmitExam()),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
