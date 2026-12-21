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
    builder: (context) => _NavigatorSheet(
      isExam: isExam,
      questions: questions,
      states: states,
      currentIndex: currentIndex,
      isTimerShown: isTimerShown,
      unanswered: unanswered,
      showActions: showActions,
    ),
  );
}

enum _Filter { all, blank, flagged, wrong }

class _NavigatorSheet extends StatefulWidget {
  const _NavigatorSheet({
    required this.isExam,
    required this.questions,
    required this.states,
    required this.currentIndex,
    required this.isTimerShown,
    required this.unanswered,
    required this.showActions,
  });

  final bool isExam;
  final List<QuestionUiModel> questions;
  final List<QuestionAttemptState> states;
  final int currentIndex;
  final bool isTimerShown;
  final BubbleState unanswered;
  final bool showActions;

  @override
  State<_NavigatorSheet> createState() => _NavigatorSheetState();
}

class _NavigatorSheetState extends State<_NavigatorSheet> {
  _Filter _filter = _Filter.all;

  bool _matches(int i, _Filter filter) {
    final s = widget.states[i];
    return switch (filter) {
      _Filter.all => true,
      _Filter.blank => !s.isSubmitted,
      _Filter.flagged => s.isFlagged,
      _Filter.wrong =>
        s.isSubmitted && s.selectedIndex != widget.questions[i].correctIndex,
    };
  }

  int _count(_Filter filter) => [
        for (var i = 0; i < widget.states.length; i++)
          if (_matches(i, filter)) i,
      ].length;

  @override
  Widget build(BuildContext context) {
    final states = widget.states;
    final isExam = widget.isExam;
    final answered = states.where((s) => s.isSubmitted).length;
    final entries = sheetEntries(
      widget.questions,
      states,
      isExam: isExam,
      currentIndex: widget.currentIndex,
      unanswered: widget.unanswered,
    );
    final indices = [
      for (var i = 0; i < states.length; i++)
        if (_matches(i, _filter)) i,
    ];
    final filters = [
      _Filter.all,
      _Filter.blank,
      if (isExam || _count(_Filter.flagged) > 0) _Filter.flagged,
      if (!isExam) _Filter.wrong,
    ];
    String name(_Filter f) => switch (f) {
          _Filter.all => 'All',
          _Filter.blank => 'Blank',
          _Filter.flagged => 'Flagged',
          _Filter.wrong => 'Wrong',
        };

    return SafeArea(
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.8,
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
                '$answered of ${states.length} answered',
                style: AppTypography.typeCaption.copyWith(
                  fontWeight: FontWeight.w600,
                  fontFeatures: AppTypography.tabularFigures,
                ),
              ),
              const SizedBox(height: AppSpacing.spaceSm),
              ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.radiusFull),
                child: LinearProgressIndicator(
                  value: states.isEmpty ? 0 : answered / states.length,
                  minHeight: 6,
                  backgroundColor: AppColors.colorSurfaceMuted,
                  color: AppColors.colorSecondary,
                ),
              ),
              const SizedBox(height: AppSpacing.spaceMs),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    for (final f in filters) ...[
                      ChoiceChip(
                        label: Text('${name(f)} ${_count(f)}'),
                        selected: _filter == f,
                        showCheckmark: false,
                        onSelected: (_) => setState(() => _filter = f),
                        labelStyle: AppTypography.typeCaption.copyWith(
                          fontWeight: FontWeight.w600,
                          color: _filter == f
                              ? Colors.white
                              : AppColors.colorTextPrimary,
                          fontFeatures: AppTypography.tabularFigures,
                        ),
                        selectedColor: AppColors.colorPrimary,
                        backgroundColor: AppColors.colorSurface,
                        side: BorderSide(
                          color: _filter == f
                              ? AppColors.colorPrimary
                              : AppColors.colorBorder,
                        ),
                        shape: const StadiumBorder(),
                      ),
                      const SizedBox(width: AppSpacing.spaceSm),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: AppSpacing.spaceMs),
              Flexible(
                child: indices.isEmpty
                    ? Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppSpacing.spaceLg,
                        ),
                        child: Center(
                          child: Text(
                            switch (_filter) {
                              _Filter.blank => 'Every question has an answer.',
                              _Filter.flagged => 'No question is flagged.',
                              _Filter.wrong => 'No wrong answers so far.',
                              _Filter.all => '',
                            },
                            style: AppTypography.typeBody.copyWith(
                              color: AppColors.colorTextSecondary,
                            ),
                          ),
                        ),
                      )
                    : AnswerSheetGrid(
                        isScrollable: true,
                        entries: [for (final i in indices) entries[i]],
                        indices: indices,
                        onTap: (i) =>
                            Navigator.of(context).pop(GoToQuestion(i)),
                      ),
              ),
              const SizedBox(height: AppSpacing.spaceMs),
              SheetLegend(isExam: isExam, unanswered: widget.unanswered),
              if (widget.showActions) ...[
                const SizedBox(height: AppSpacing.spaceMd),
                AppButton(
                  label: isExam ? 'Review and hand in' : 'Finish practice',
                  isFullWidth: true,
                  onPressed: () =>
                      Navigator.of(context).pop(const FinishSession()),
                ),
                if (!isExam)
                  AppButton(
                    label: widget.isTimerShown ? 'Hide timer' : 'Show timer',
                    icon: Icons.timer_outlined,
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
  }
}

/// What the circles on an answer sheet mean.
class SheetLegend extends StatelessWidget {
  const SheetLegend({
    super.key,
    required this.isExam,
    this.unanswered = BubbleState.empty,
    this.showCurrent = true,
  });

  final bool isExam;
  final BubbleState unanswered;
  final bool showCurrent;

  @override
  Widget build(BuildContext context) {
    Widget key(Widget mark, String label) => Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            mark,
            const SizedBox(width: 6),
            Text(
              label,
              style: AppTypography.typeCaption
                  .copyWith(color: AppColors.colorTextPrimary),
            ),
          ],
        );
    Widget dot(BubbleState state,
            {bool marked = false, bool current = false}) =>
        AnswerBubble(
          label: '',
          state: state,
          size: 14,
          isMarked: marked,
          isCurrent: current,
        );
    return ExcludeSemantics(
      child: Wrap(
        spacing: AppSpacing.spaceMd,
        runSpacing: AppSpacing.spaceSm,
        children: [
          if (isExam)
            key(dot(BubbleState.filled), 'Answered')
          else ...[
            key(dot(BubbleState.correct), 'Right'),
            key(dot(BubbleState.missed), 'Wrong'),
          ],
          key(dot(unanswered), 'Blank'),
          if (isExam) key(dot(BubbleState.empty, marked: true), 'Flagged'),
          if (showCurrent)
            key(dot(BubbleState.empty, current: true), 'On screen'),
        ],
      ),
    );
  }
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
