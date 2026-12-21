import 'package:flutter/material.dart';

import '../../../core/design/tokens.dart';
import '../../../core/design/widgets/answer_bubble.dart';
import 'exam_navigator_sheet.dart';
import 'models/practice_models.dart';
import 'widgets/save_question_button.dart';
import 'widgets/question_list.dart';

/// A finished set on one page: the student's answers, the right ones and the
/// explanations. Opens at [initialIndex].
class AnswerReviewScreen extends StatefulWidget {
  const AnswerReviewScreen({
    super.key,
    required this.questions,
    required this.states,
    this.initialIndex = 0,
  });

  final List<QuestionUiModel> questions;
  final List<QuestionAttemptState> states;
  final int initialIndex;

  @override
  State<AnswerReviewScreen> createState() => _AnswerReviewScreenState();
}

class _AnswerReviewScreenState extends State<AnswerReviewScreen> {
  final _list = QuestionListController();
  late int _current = widget.initialIndex;

  Future<void> _openNavigator() async {
    final action = await showQuestionNavigator(
      context: context,
      isExam: false,
      questions: widget.questions,
      states: widget.states,
      currentIndex: _current,
      unanswered: BubbleState.skipped,
      showActions: false,
    );
    if (mounted && action is GoToQuestion) _list.jumpTo(action.index);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.colorBackground,
      appBar: AppBar(
        backgroundColor: AppColors.colorBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        scrolledUnderElevation: 0,
        title: Text(
          'Answer ${_current + 1} of ${widget.questions.length}',
          style: AppTypography.typeHeading3
              .copyWith(fontFeatures: AppTypography.tabularFigures),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.apps_rounded),
            tooltip: 'Question navigator',
            onPressed: _openNavigator,
          ),
          const SizedBox(width: AppSpacing.spaceXs),
        ],
      ),
      body: SafeArea(
        top: false,
        child: QuestionList(
          controller: _list,
          questions: widget.questions,
          states: widget.states,
          initialIndex: widget.initialIndex,
          showFeedback: (_) => true,
          markBuilder: (i) => SaveQuestionButton(
            questionId: widget.questions[i].dbQuestionId,
          ),
          onCurrentChanged: (i) => setState(() => _current = i),
        ),
      ),
    );
  }
}
