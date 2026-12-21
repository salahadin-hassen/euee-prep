import 'package:flutter/material.dart';

import '../../../core/design/app_button.dart';
import '../../../core/design/tokens.dart';
import '../../../core/design/widgets/answer_bubble.dart';
import 'models/practice_models.dart';

/// What the student chose in the question list.
sealed class NavigatorAction {
  const NavigatorAction();
}

class GoToQuestion extends NavigatorAction {
  const GoToQuestion(this.index);
  final int index;
}

class FinishSession extends NavigatorAction {
  const FinishSession();
}

class ToggleTimer extends NavigatorAction {
  const ToggleTimer();
}

/// The session's answer sheet: every question at once, to jump to any of them
/// or to finish.
Future<NavigatorAction?> showQuestionNavigator({
  required BuildContext context,
  required bool isExam,
  required List<QuestionUiModel> questions,
  required List<QuestionAttemptState> states,
  required int currentIndex,
  bool isTimerShown = false,
  BubbleState unanswered = BubbleState.empty,
  bool showActions = true,
}) {
  return showModalBottomSheet<NavigatorAction>(
    context: context,
    backgroundColor: AppColors.colorSurface,
    isScrollControlled: true,
    showDragHandle: true,
    useSafeArea: true,
    shape: const RoundedRectangleBorder(
      borderRadius:
          BorderRadius.vertical(top: Radius.circular(AppRadius.radiusLg)),
    ),
    builder: (context) {
      final answered = states.where((s) => s.isSubmitted).length;
      final flagged = states.where((s) => s.isFlagged).length;
      return SafeArea(
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.sizeOf(context).height * 0.75,
          ),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              0,
              AppSpacing.screen,
              AppSpacing.spaceMd,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Questions', style: AppTypography.typeHeading2),
                const SizedBox(height: AppSpacing.spaceXs),
                Text(
                  '$answered of ${states.length} answered'
                  '${flagged > 0 ? ', $flagged flagged' : ''}',
                  style: AppTypography.typeBody
                      .copyWith(color: AppColors.colorTextSecondary),
                ),
                const SizedBox(height: AppSpacing.spaceMd),
                Flexible(
                  child: AnswerSheetGrid(
                    isScrollable: true,
                    entries: sheetEntries(
                      questions,
                      states,
                      isExam: isExam,
                      currentIndex: currentIndex,
                      unanswered: unanswered,
                    ),
                    onTap: (i) => Navigator.of(context).pop(GoToQuestion(i)),
                  ),
                ),
                if (showActions) ...[
                  const SizedBox(height: AppSpacing.spaceMd),
                  AppButton(
                    label: isExam ? 'Review and hand in' : 'Finish practice',
                    isFullWidth: true,
                    onPressed: () =>
                        Navigator.of(context).pop(const FinishSession()),
                  ),
                  if (!isExam)
                    AppButton(
                      label: isTimerShown ? 'Hide timer' : 'Show timer',
                      variant: AppButtonVariant.text,
                      isFullWidth: true,
                      onPressed: () =>
                          Navigator.of(context).pop(const ToggleTimer()),
                    ),
                ],
              ],
            ),
          ),
        ),
      );
    },
  );
}

/// Draws [states] as answer sheet circles. With [isExam] false, checked
/// answers also show whether they were right.
List<SheetEntry> sheetEntries(
  List<QuestionUiModel> questions,
  List<QuestionAttemptState> states, {
  required bool isExam,
  int? currentIndex,
  BubbleState unanswered = BubbleState.empty,
}) =>
    [
      for (var i = 0; i < states.length; i++)
        () {
          final state = states[i];
          final (bubble, text) = !state.isSubmitted
              ? (unanswered, 'not answered')
              : isExam
                  ? (BubbleState.filled, 'answered')
                  : state.selectedIndex == questions[i].correctIndex
                      ? (BubbleState.correct, 'correct')
                      : (BubbleState.missed, 'wrong');
          return SheetEntry(
            state: bubble,
            isCurrent: i == currentIndex,
            isMarked: state.isFlagged,
            semanticState: [
              text,
              if (state.isFlagged) 'flagged',
              if (i == currentIndex) 'on screen now',
            ].join(', '),
          );
        }(),
    ];
