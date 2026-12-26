import 'package:flutter/material.dart';

import '../../../../core/design/tokens.dart';

enum AnswerOutcome { correct, wrong, notAnswered }

/// What the student sees after checking: right or wrong. Why stays closed until
/// they ask for it.
class ExplanationBlock extends StatefulWidget {
  const ExplanationBlock({
    super.key,
    required this.outcome,
    required this.correctLabel,
    required this.explanation,
    this.chosenLabel,
    this.textbookReference,
  });

  final AnswerOutcome outcome;

  /// Letter of the right option.
  final String correctLabel;

  /// Letter the student picked, if any.
  final String? chosenLabel;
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
      :chosenLabel,
      :explanation,
      :textbookReference,
    ) = widget;
    final hasMore = explanation.isNotEmpty || textbookReference != null;
    final (title, detail, icon, Color color, Color tint) = switch (outcome) {
      AnswerOutcome.correct => (
          'Correct',
          null,
          Icons.check_rounded,
          AppColors.colorSuccess,
          AppColors.colorSuccessTint,
        ),
      AnswerOutcome.wrong => (
          'The answer is $correctLabel',
          chosenLabel == null ? null : 'You chose $chosenLabel.',
          Icons.close_rounded,
          AppColors.colorError,
          AppColors.colorErrorTint,
        ),
      AnswerOutcome.notAnswered => (
          'Not answered',
          'The answer is $correctLabel.',
          Icons.remove_rounded,
          AppColors.colorTextSecondary,
          AppColors.colorSurfaceMuted,
        ),
    };
    return Container(
      margin: const EdgeInsets.only(top: AppSpacing.spaceXs),
      padding: EdgeInsets.fromLTRB(
        AppSpacing.spaceMd,
        AppSpacing.spaceMs,
        AppSpacing.spaceMd,
        hasMore && !_isOpen ? AppSpacing.spaceXs : AppSpacing.spaceMd,
      ),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(AppRadius.radiusMd),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(
            liveRegion: true,
            child: Row(
              children: [
                Container(
                  width: 26,
                  height: 26,
                  decoration:
                      BoxDecoration(color: color, shape: BoxShape.circle),
                  child: Icon(icon, size: 17, color: Colors.white),
                ),
                const SizedBox(width: AppSpacing.spaceSm),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style:
                            AppTypography.typeHeading3.copyWith(color: color),
                      ),
                      if (detail != null)
                        Text(
                          detail,
                          style: AppTypography.typeCaption
                              .copyWith(color: AppColors.colorTextPrimary),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (hasMore) _toggleRow(color),
          AnimatedSize(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : AppDuration.durationMedium,
            curve: Curves.easeOutCubic,
            alignment: Alignment.topCenter,
            onEnd: _reveal,
            child: !_isOpen
                ? const SizedBox(width: double.infinity)
                : Column(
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
        ],
      ),
    );
  }

  Widget _toggleRow(Color color) {
    return Semantics(
      button: true,
      expanded: _isOpen,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: _toggle,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  _isOpen ? 'Hide explanation' : 'Show explanation',
                  style: AppTypography.typeBody.copyWith(
                    fontWeight: FontWeight.w600,
                    color: AppColors.colorPrimary,
                  ),
                ),
              ),
              AnimatedRotation(
                turns: _isOpen ? 0.5 : 0,
                duration: AppDuration.durationMedium,
                child: Icon(Icons.expand_more_rounded, color: color),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
