import 'package:flutter/material.dart';

import '../../../../core/design/tokens.dart';

enum AnswerOutcome { correct, wrong, notAnswered }

/// Why an answer is right, closed until the student asks for it. The answers
/// above already show in colour which one is right, so nothing here repeats it
/// on screen; a screen reader still says it.
class ExplanationBlock extends StatefulWidget {
  const ExplanationBlock({
    super.key,
    required this.outcome,
    required this.correctLabel,
    required this.explanation,
    this.textbookReference,
  });

  final AnswerOutcome outcome;

  /// Letter of the right option.
  final String correctLabel;

  final String explanation;
  final String? textbookReference;

  @override
  State<ExplanationBlock> createState() => _ExplanationBlockState();
}

class _ExplanationBlockState extends State<ExplanationBlock>
    with AutomaticKeepAliveClientMixin {
  bool _isOpen = false;

  /// An open explanation is still open when the student scrolls back to it.
  @override
  bool get wantKeepAlive => _isOpen;

  void _toggle() {
    setState(() => _isOpen = !_isOpen);
    updateKeepAlive();
  }

  /// Brings an explanation that opened below the screen into sight.
  void _reveal() {
    if (!_isOpen || !mounted) return;
    Scrollable.ensureVisible(
      context,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : AppDuration.durationMedium,
      curve: Curves.easeOutCubic,
      alignmentPolicy: ScrollPositionAlignmentPolicy.keepVisibleAtEnd,
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final ExplanationBlock(
      :outcome,
      :correctLabel,
      :explanation,
      :textbookReference,
    ) = widget;
    final hasMore = explanation.isNotEmpty || textbookReference != null;
    return Semantics(
      container: true,
      explicitChildNodes: true,
      liveRegion: true,
      label: switch (outcome) {
        AnswerOutcome.correct => 'Correct',
        AnswerOutcome.wrong => 'Incorrect. The answer is $correctLabel.',
        AnswerOutcome.notAnswered =>
          'Not answered. The answer is $correctLabel.',
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (hasMore) _toggleRow() else const SizedBox(height: 1),
          AnimatedSize(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : AppDuration.durationMedium,
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            onEnd: _reveal,
            child: !_isOpen
                ? const SizedBox(width: double.infinity)
                : Padding(
                    padding: const EdgeInsets.fromLTRB(
                      AppSpacing.spaceMd,
                      0,
                      AppSpacing.spaceMd,
                      AppSpacing.spaceMs,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        if (explanation.isNotEmpty)
                          Text(explanation, style: AppTypography.typeOption),
                        if (textbookReference != null) ...[
                          const SizedBox(height: AppSpacing.spaceMs),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Icon(
                                Icons.menu_book_outlined,
                                size: AppIconSize.iconSizeSm,
                                color: AppColors.colorTextSecondary,
                              ),
                              const SizedBox(width: AppSpacing.spaceSm),
                              Expanded(
                                child: Text(
                                  textbookReference,
                                  style: AppTypography.typeCaption,
                                ),
                              ),
                            ],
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

  Widget _toggleRow() {
    return Semantics(
      button: true,
      expanded: _isOpen,
      child: InkWell(
        onTap: _toggle,
        child: Padding(
          // The arrow is centred under the answers' rings, and the word starts
          // where their letters do.
          padding: const EdgeInsets.only(left: 13, right: AppSpacing.spaceMd),
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 48),
            child: Row(
              children: [
                AnimatedRotation(
                  turns: _isOpen ? 0.5 : 0,
                  duration: MediaQuery.disableAnimationsOf(context)
                      ? Duration.zero
                      : AppDuration.durationMedium,
                  child: const Icon(
                    Icons.arrow_drop_down_rounded,
                    size: 28,
                    color: AppColors.colorTextSecondary,
                  ),
                ),
                const SizedBox(width: 9),
                Text(
                  'Explanation',
                  style: AppTypography.typeOption.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.colorSecondary,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
