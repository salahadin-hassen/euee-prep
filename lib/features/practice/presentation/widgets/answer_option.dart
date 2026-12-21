import 'package:flutter/material.dart';

import '../../../../core/design/tokens.dart';
import '../../../../core/design/widgets/answer_bubble.dart';

enum AnswerOptionVisualState {
  unselected,
  selected,
  correctSelected,
  incorrectSelected,
  correctUnselected,
}

/// One answer: a lettered bubble, filled in when chosen, beside its text.
class AnswerOption extends StatelessWidget {
  const AnswerOption({
    super.key,
    required this.label,
    required this.text,
    required this.state,
    required this.onTap,
    this.isDimmed = false,
  });

  /// "A", "B", "C"…
  final String label;
  final String text;
  final AnswerOptionVisualState state;

  /// Null once the answer has been checked.
  final VoidCallback? onTap;

  /// Neither chosen nor right, once the answer is shown: set back so the
  /// two that matter stand out.
  final bool isDimmed;

  /// Unchosen options sit on the white question sheet in a paper tone.
  static const _paper = Color(0xFFFAF8F3);

  String get _semanticLabel {
    final base = 'Option $label, $text';
    return switch (state) {
      AnswerOptionVisualState.unselected =>
        onTap != null ? '$base. Double tap to select.' : base,
      AnswerOptionVisualState.selected => '$base, selected.',
      AnswerOptionVisualState.correctSelected =>
        '$base, selected, correct answer.',
      AnswerOptionVisualState.incorrectSelected =>
        '$base, selected, incorrect.',
      AnswerOptionVisualState.correctUnselected => '$base, correct answer.',
    };
  }

  @override
  Widget build(BuildContext context) {
    final (bubble, Color background, Color border, icon) = switch (state) {
      AnswerOptionVisualState.unselected => (
          BubbleState.empty,
          _paper,
          AppColors.colorBorder,
          null,
        ),
      AnswerOptionVisualState.selected => (
          BubbleState.filled,
          AppColors.colorTint,
          AppColors.colorSecondary,
          null,
        ),
      AnswerOptionVisualState.correctSelected ||
      AnswerOptionVisualState.correctUnselected =>
        (
          BubbleState.correct,
          AppColors.colorSuccessTint,
          AppColors.colorSuccess,
          Icons.check_rounded,
        ),
      AnswerOptionVisualState.incorrectSelected => (
          BubbleState.wrong,
          AppColors.colorErrorTint,
          AppColors.colorError,
          Icons.close_rounded,
        ),
    };
    final radius = BorderRadius.circular(AppRadius.radiusMd);

    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.spaceSm),
      child: Semantics(
        label: _semanticLabel,
        button: onTap != null,
        selected: state != AnswerOptionVisualState.unselected &&
            state != AnswerOptionVisualState.correctUnselected,
        excludeSemantics: true,
        onTap: onTap,
        child: AnimatedOpacity(
          opacity: isDimmed ? 0.55 : 1,
          duration: AppDuration.durationMedium,
          child: Material(
            color: background,
            shape: RoundedRectangleBorder(
              borderRadius: radius,
              side: BorderSide(
                color: border,
                width: state == AnswerOptionVisualState.unselected
                    ? AppStroke.strokeThin
                    : AppStroke.strokeSelected,
              ),
            ),
            child: InkWell(
              onTap: onTap,
              borderRadius: radius,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.spaceMs,
                  10,
                  AppSpacing.spaceMs,
                  10,
                ),
                child: Row(
                  children: [
                    AnswerBubble(label: label, state: bubble, size: 32),
                    const SizedBox(width: AppSpacing.spaceMs),
                    Expanded(
                      child: Text(text, style: AppTypography.typeReading),
                    ),
                    if (icon != null) ...[
                      const SizedBox(width: AppSpacing.spaceSm),
                      Icon(icon, size: 22, color: border),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
