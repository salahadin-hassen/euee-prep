import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';

import '../../../core/design/app_button.dart';
import '../../../core/design/tokens.dart';
import '../../../core/design/widgets/answer_bubble.dart';
import '../../../core/design/widgets/app_card.dart';
import 'exam_navigator_sheet.dart';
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
    this.totalSeconds,
  });

  final List<QuestionAttemptState> states;
  final DateTime deadline;

  /// The exam's length, for the clock's warning colours.
  final int? totalSeconds;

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

    final firstBlank = states.indexWhere((s) => !s.isAnswered);
    final firstFlagged = states.indexWhere((s) => s.isFlagged);

    return Scaffold(
      backgroundColor: AppColors.colorBackground,
      appBar: AppBar(
        backgroundColor: AppColors.colorBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title:
            const Text('Before you hand in', style: AppTypography.typeHeading3),
        actions: [
          Center(
            child: PracticeTimer(
              seconds: left < 0 ? 0 : left,
              totalSeconds: widget.totalSeconds,
            ),
          ),
          const SizedBox(width: AppSpacing.spaceMd),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.spaceSm,
                AppSpacing.screen,
                AppSpacing.screen,
              ),
              children: [
                Text(
                  blank == 0
                      ? 'Every question is answered'
                      : '$blank still blank',
                  style: AppTypography.typeHeading1,
                ),
                const SizedBox(height: AppSpacing.spaceXs),
                Text(
                  blank == 0
                      ? 'Look over any flagged questions, then hand in.'
                      : 'A blank answer scores nothing, and a guess may '
                          'score. Tap a number to go back to it.',
                  style: AppTypography.typeBody
                      .copyWith(color: AppColors.colorTextSecondary),
                ),
                const SizedBox(height: AppSpacing.spaceMd),
                Row(
                  children: [
                    _Count(
                      value: answered,
                      label: 'Answered',
                      color: AppColors.colorPrimary,
                    ),
                    const SizedBox(width: AppSpacing.spaceSm),
                    _Count(
                      value: blank,
                      label: 'Blank',
                      color: blank > 0
                          ? AppColors.colorError
                          : AppColors.colorTextSecondary,
                      onTap: firstBlank < 0
                          ? null
                          : () => Navigator.of(context)
                              .pop(ReviewQuestion(firstBlank)),
                    ),
                    const SizedBox(width: AppSpacing.spaceSm),
                    _Count(
                      value: flagged,
                      label: 'Flagged',
                      color: flagged > 0
                          ? AppColors.colorWarning
                          : AppColors.colorTextSecondary,
                      onTap: firstFlagged < 0
                          ? null
                          : () => Navigator.of(context)
                              .pop(ReviewQuestion(firstFlagged)),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.spaceMd),
                AppCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      AnswerSheetGrid(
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
                        onTap: (i) =>
                            Navigator.of(context).pop(ReviewQuestion(i)),
                      ),
                      const SizedBox(height: AppSpacing.spaceMs),
                      const SheetLegend(isExam: true, showCurrent: false),
                    ],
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
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.spaceMs,
              AppSpacing.screen,
              AppSpacing.spaceXs,
            ),
            child: SafeArea(
              top: false,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  AppButton(
                    label: 'Hand in exam',
                    icon: Icons.outbox_rounded,
                    isFullWidth: true,
                    onPressed: () =>
                        Navigator.of(context).pop(const SubmitExam()),
                  ),
                  AppButton(
                    label: 'Keep working',
                    variant: AppButtonVariant.text,
                    isFullWidth: true,
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// One count above the sheet; tapping it goes to the first such question.
class _Count extends StatelessWidget {
  const _Count({
    required this.value,
    required this.label,
    required this.color,
    this.onTap,
  });

  final int value;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: AppColors.colorSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppRadius.radiusMd),
          side: const BorderSide(color: AppColors.colorBorder),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(AppRadius.radiusMd),
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: AppSpacing.spaceMs,
              vertical: AppSpacing.spaceMs,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$value',
                  style: AppTypography.typeHeading1.copyWith(
                    color: color,
                    fontFeatures: AppTypography.tabularFigures,
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(label, style: AppTypography.typeCaption),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
