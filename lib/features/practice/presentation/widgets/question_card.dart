import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../core/design/app_button.dart';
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

/// Question, figure, answers and, with [showFeedback], the explanation.
class QuestionCard extends StatelessWidget {
  const QuestionCard({
    super.key,
    required this.question,
    required this.attemptState,
    required this.showFeedback,
    required this.onSelectOption,
    this.number,
    this.mark,
    this.footer,
    this.isPassageShownAbove = false,
  });

  final QuestionUiModel question;
  final QuestionAttemptState attemptState;

  /// Shows which answer is right and why. Never true during an exam.
  final bool showFeedback;
  final ValueChanged<int> onSelectOption;

  /// 1-based place in the set.
  final int? number;

  /// Save or flag button, beside the number.
  final Widget? mark;

  /// Shown after the answers.
  final Widget? footer;

  /// The question before this one is about the same passage. It is offered
  /// behind a button instead of being printed again.
  final bool isPassageShownAbove;

  static const _optionLabels = ['A', 'B', 'C', 'D', 'E', 'F'];

  AnswerOptionVisualState _stateFor(int index) {
    final isSelected = attemptState.selectedIndex == index;
    if (!showFeedback) {
      return isSelected
          ? AnswerOptionVisualState.selected
          : AnswerOptionVisualState.unselected;
    }
    if (index == question.correctIndex) {
      return isSelected
          ? AnswerOptionVisualState.correctSelected
          : AnswerOptionVisualState.correctUnselected;
    }
    return isSelected
        ? AnswerOptionVisualState.incorrectSelected
        : AnswerOptionVisualState.unselected;
  }

  @override
  Widget build(BuildContext context) {
    final selected = attemptState.selectedIndex;
    final (passage, ask) = splitPassage(question.prompt);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (number != null)
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Question $number',
                    style: AppTypography.typeBody.copyWith(
                      fontWeight: FontWeight.w600,
                      color: AppColors.colorSecondary,
                    ),
                  ),
                ),
                if (mark != null)
                  Transform.translate(
                    offset: const Offset(12, 0),
                    child: mark,
                  ),
              ],
            ),
          ),
        if (passage != null) ...[
          if (isPassageShownAbove)
            AppButton(
              label: 'Read the passage again',
              icon: Icons.article_outlined,
              variant: AppButtonVariant.tonal,
              isCompact: true,
              onPressed: () => _showPassage(context, passage),
            )
          else
            _Passage(text: passage),
          const SizedBox(height: AppSpacing.spaceMd),
        ],
        Text(ask, style: AppTypography.typeQuestion),
        if (question.image != null) ...[
          const SizedBox(height: AppSpacing.spaceMd),
          _Figure(bytes: question.image!),
        ],
        const SizedBox(height: AppSpacing.spaceMd),
        for (var i = 0; i < question.options.length; i++)
          AnswerOption(
            label: _optionLabels[i],
            text: question.options[i],
            state: _stateFor(i),
            onTap: showFeedback ? null : () => onSelectOption(i),
          ),
        if (footer != null) footer!,
        if (showFeedback)
          ExplanationBlock(
            outcome: selected == null
                ? AnswerOutcome.notAnswered
                : selected == question.correctIndex
                    ? AnswerOutcome.correct
                    : AnswerOutcome.wrong,
            correctLabel: _optionLabels[question.correctIndex],
            explanation: question.explanation,
            textbookReference: question.textbookReference,
          ),
      ],
    );
  }
}

void _showPassage(BuildContext context, String passage) {
  showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    backgroundColor: AppColors.colorSurface,
    builder: (_) => DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      builder: (_, scroll) => ListView(
        controller: scroll,
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          0,
          AppSpacing.screen,
          AppSpacing.spaceXl,
        ),
        children: [
          const Text('Passage', style: AppTypography.typeHeading2),
          const SizedBox(height: AppSpacing.spaceSm),
          Text(passage, style: AppTypography.typeReading),
        ],
      ),
    ),
  );
}

/// A reading passage that can be folded away.
class _Passage extends StatelessWidget {
  const _Passage({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    final shape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(AppRadius.radiusCard),
      side: const BorderSide(color: AppColors.colorBorder),
    );
    return Material(
      color: AppColors.colorSurface,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        initiallyExpanded: true,
        shape: const Border(),
        collapsedShape: const Border(),
        iconColor: AppColors.colorPrimary,
        collapsedIconColor: AppColors.colorPrimary,
        tilePadding: const EdgeInsets.symmetric(horizontal: AppSpacing.spaceMd),
        childrenPadding: const EdgeInsets.fromLTRB(
          AppSpacing.spaceMd,
          0,
          AppSpacing.spaceMd,
          AppSpacing.spaceMd,
        ),
        expandedCrossAxisAlignment: CrossAxisAlignment.start,
        title: const Text('Passage', style: AppTypography.typeHeading3),
        children: [Text(text, style: AppTypography.typeReading)],
      ),
    );
  }
}

/// The question's figure. Tapping it opens it full screen, to zoom into
/// small labels on graphs and diagrams.
class _Figure extends StatelessWidget {
  const _Figure({required this.bytes});

  final Uint8List bytes;

  Widget _image() => Image.memory(
        bytes,
        width: double.infinity,
        fit: BoxFit.contain,
        gaplessPlayback: true,
        semanticLabel: 'Figure for this question',
        errorBuilder: (_, __, ___) =>
            const Text('This figure could not be displayed.'),
      );

  void _open(BuildContext context) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (context) => Scaffold(
          backgroundColor: AppColors.colorSurface,
          appBar: AppBar(
            backgroundColor: AppColors.colorSurface,
            title: const Text('Figure', style: AppTypography.typeHeading3),
          ),
          body: SafeArea(
            child: InteractiveViewer(
              maxScale: 6,
              child: Center(child: _image()),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.colorSurface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.radiusCard),
        side: const BorderSide(color: AppColors.colorBorder),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () => _open(context),
        child: Stack(
          children: [
            Padding(
              padding: const EdgeInsets.all(AppSpacing.spaceMs),
              child: _image(),
            ),
            const Positioned(
              right: AppSpacing.spaceSm,
              bottom: AppSpacing.spaceSm,
              child: ExcludeSemantics(
                child: Icon(
                  Icons.zoom_in_rounded,
                  size: 20,
                  color: AppColors.colorTextSecondary,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
