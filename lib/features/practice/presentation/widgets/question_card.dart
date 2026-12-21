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
    this.showSource = false,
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

  /// Names the paper the question is from, in a set drawn from several.
  final bool showSource;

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

  AnswerOutcome? get _outcome {
    if (!showFeedback) return null;
    final selected = attemptState.selectedIndex;
    if (selected == null) return AnswerOutcome.notAnswered;
    return selected == question.correctIndex
        ? AnswerOutcome.correct
        : AnswerOutcome.wrong;
  }

  @override
  Widget build(BuildContext context) {
    final selected = attemptState.selectedIndex;
    final (passage, ask) = splitPassage(question.prompt);
    final outcome = _outcome;
    final isFlagged = attemptState.isFlagged && !showFeedback;
    final rule = switch (outcome) {
      AnswerOutcome.correct => AppColors.colorSuccess,
      AnswerOutcome.wrong => AppColors.colorError,
      _ when isFlagged => AppColors.colorAccent,
      _ => AppColors.colorSecondary,
    };
    const side = EdgeInsets.symmetric(horizontal: AppSpacing.spaceMd);

    return Material(
      color: AppColors.colorSurface,
      borderRadius: BorderRadius.circular(AppRadius.radiusSm),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: EdgeInsets.only(
          top: number == null ? AppSpacing.spaceMd : AppSpacing.spaceXs,
          bottom: AppSpacing.spaceSm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (number != null) ...[
              Padding(
                padding: side,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Row(
                    children: [
                      Text(
                        '$number',
                        semanticsLabel: 'Question $number',
                        style: AppTypography.typeHeading1.copyWith(
                          fontWeight: FontWeight.w700,
                          fontFeatures: AppTypography.tabularFigures,
                        ),
                      ),
                      const SizedBox(width: AppSpacing.spaceSm),
                      if (outcome == AnswerOutcome.correct)
                        const _Tag(
                          label: 'Correct',
                          color: AppColors.colorSuccess,
                          tint: AppColors.colorSuccessTint,
                        )
                      else if (outcome == AnswerOutcome.wrong)
                        const _Tag(
                          label: 'Wrong',
                          color: AppColors.colorError,
                          tint: AppColors.colorErrorTint,
                        )
                      else if (isFlagged)
                        const _Tag(
                          label: 'Flagged',
                          color: AppColors.colorWarning,
                          tint: AppColors.colorAccentTint,
                        ),
                      const Spacer(),
                      if (mark != null)
                        Transform.translate(
                          offset: const Offset(10, 0),
                          child: mark,
                        ),
                    ],
                  ),
                ),
              ),
              AnimatedContainer(
                duration: AppDuration.durationMedium,
                height: 2,
                margin: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.spaceMs,
                ),
                color: rule,
              ),
              const SizedBox(height: AppSpacing.spaceMs),
            ],
            if (showSource && question.source != null) ...[
              Padding(
                padding: side,
                child: Text(question.source!, style: AppTypography.typeCaption),
              ),
              const SizedBox(height: AppSpacing.spaceSm),
            ],
            if (passage != null) ...[
              Padding(
                padding: side,
                child: isPassageShownAbove
                    ? AppButton(
                        label: 'Read the passage again',
                        icon: Icons.article_outlined,
                        variant: AppButtonVariant.tonal,
                        isCompact: true,
                        onPressed: () => _showPassage(context, passage),
                      )
                    : _Passage(text: passage),
              ),
              const SizedBox(height: AppSpacing.spaceMd),
            ],
            Padding(
              padding: side,
              child: Text(ask, style: AppTypography.typeQuestion),
            ),
            if (question.image != null) ...[
              const SizedBox(height: AppSpacing.spaceMd),
              Padding(padding: side, child: _Figure(bytes: question.image!)),
            ],
            const SizedBox(height: AppSpacing.spaceSm),
            for (var i = 0; i < question.options.length; i++)
              AnswerOption(
                label: _optionLabels[i],
                text: question.options[i],
                state: _stateFor(i),
                isDimmed:
                    showFeedback && i != question.correctIndex && i != selected,
                onTap: showFeedback ? null : () => onSelectOption(i),
              ),
            if (footer != null) Padding(padding: side, child: footer),
            if (outcome != null)
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.spaceMs,
                  AppSpacing.spaceSm,
                  AppSpacing.spaceMs,
                  AppSpacing.spaceXs,
                ),
                child: ExplanationBlock(
                  outcome: outcome,
                  correctLabel: _optionLabels[question.correctIndex],
                  chosenLabel:
                      selected == null ? null : _optionLabels[selected],
                  explanation: question.explanation,
                  textbookReference: question.textbookReference,
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// A word beside the question number: how the answer went, or a flag.
class _Tag extends StatelessWidget {
  const _Tag({required this.label, required this.color, required this.tint});

  final String label;
  final Color color;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(AppRadius.radiusFull),
      ),
      child: Text(
        label,
        style: AppTypography.typeCaption.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
        ),
      ),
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
      color: const Color(0xFFFAF8F3),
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
        leading:
            const Icon(Icons.article_outlined, size: AppIconSize.iconSizeMd),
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
