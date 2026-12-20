import 'package:flutter/material.dart';

import '../../../../core/design/tokens.dart';
import '../models/practice_models.dart';
import 'answer_option.dart';
import 'explanation_block.dart';

/// Packs have no separate passage field, so a reading question carries its
/// passage in the prompt, ending with this marker before the question itself.
const _questionMarker = '\n\nQuestion: ';

/// The shared reading passage, if the prompt has one, and the question.
(String?, String) splitPassage(String prompt) {
  final at = prompt.lastIndexOf(_questionMarker);
  if (at < 0) return (null, prompt);
  return (
    prompt.substring(0, at),
    prompt.substring(at + _questionMarker.length)
  );
}

/// Question prompt + answer options + conditional feedback.
///
/// [showFeedback] controls whether ExplanationBlock and answer
/// correctness coloring render — true immediately after submit in
/// Learn/Practice, always false during an Exam session (feedback is
/// withheld until the exam is submitted).
class QuestionCard extends StatelessWidget {
  const QuestionCard({
    super.key,
    required this.question,
    required this.attemptState,
    required this.showFeedback,
    required this.onSelectOption,
  });

  final QuestionUiModel question;
  final QuestionAttemptState attemptState;
  final bool showFeedback;
  final ValueChanged<int> onSelectOption;

  static const _optionLabels = ['A', 'B', 'C', 'D', 'E', 'F'];

  AnswerOptionVisualState _stateFor(int index) {
    final selected = attemptState.selectedIndex == index;
    if (!showFeedback) {
      return selected
          ? AnswerOptionVisualState.selected
          : AnswerOptionVisualState.unselected;
    }
    final isCorrectOption = index == question.correctIndex;
    if (isCorrectOption && selected)
      return AnswerOptionVisualState.correctSelected;
    if (isCorrectOption && !selected)
      return AnswerOptionVisualState.correctUnselected;
    if (!isCorrectOption && selected)
      return AnswerOptionVisualState.incorrectSelected;
    return AnswerOptionVisualState.unselected;
  }

  @override
  Widget build(BuildContext context) {
    // Options remain tappable pre-feedback so the student can change
    // their mind (both in-progress Learn/Practice before submitting,
    // and throughout an Exam session where answers are freely
    // revisable until the whole exam is submitted).
    final optionsInteractive = !showFeedback;
    final (passage, ask) = splitPassage(question.prompt);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.spaceMd),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (passage != null) ...[
            // Keyed by passage: stays folded across questions that share it,
            // and opens again for a new one.
            ExpansionTile(
              key: ValueKey(passage),
              initiallyExpanded: true,
              tilePadding: EdgeInsets.zero,
              childrenPadding:
                  const EdgeInsets.only(bottom: AppSpacing.spaceMd),
              expandedCrossAxisAlignment: CrossAxisAlignment.start,
              title: const Text('Passage', style: AppTypography.typeHeading3),
              children: [Text(passage, style: AppTypography.typeBody)],
            ),
            const SizedBox(height: AppSpacing.spaceMd),
          ],
          Text(ask, style: AppTypography.typeHeading2),
          if (question.image != null) ...[
            const SizedBox(height: AppSpacing.spaceMd),
            InteractiveViewer(
              child: Image.memory(
                question.image!,
                width: double.infinity,
                fit: BoxFit.contain,
                gaplessPlayback: true,
                semanticLabel: 'Figure for this question',
                errorBuilder: (_, __, ___) =>
                    const Text('This figure could not be displayed.'),
              ),
            ),
          ],
          const SizedBox(height: AppSpacing.spaceMd),
          for (var i = 0; i < question.options.length; i++)
            AnswerOption(
              label: _optionLabels[i],
              text: question.options[i],
              state: _stateFor(i),
              onTap: optionsInteractive ? () => onSelectOption(i) : null,
            ),
          if (showFeedback)
            ExplanationBlock(
              isCorrect: attemptState.selectedIndex == question.correctIndex,
              explanation: question.explanation,
              textbookReference: question.textbookReference,
              yourAnswerLabel: attemptState.selectedIndex != null
                  ? '${_optionLabels[attemptState.selectedIndex!]}. ${question.options[attemptState.selectedIndex!]}'
                  : 'Not answered',
              correctAnswerLabel:
                  '${_optionLabels[question.correctIndex]}. ${question.options[question.correctIndex]}',
            ),
        ],
      ),
    );
  }
}
