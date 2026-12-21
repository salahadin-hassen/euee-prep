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
  });

  /// "A", "B", "C"…
  final String label;
  final String text;
  final AnswerOptionVisualState state;

  /// Null once the answer has been checked.
  final VoidCallback? onTap;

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
          AppColors.colorSurface,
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
    final radius = BorderRadius.circular(AppRadius.radiusCard);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Semantics(
        label: _semanticLabel,
        button: onTap != null,
        selected: state != AnswerOptionVisualState.unselected &&
            state != AnswerOptionVisualState.correctUnselected,
        excludeSemantics: true,
        onTap: onTap,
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
              padding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: AppSpacing.spaceMs,
              ),
              child: Row(
                children: [
                  AnswerBubble(label: label, state: bubble),
                  const SizedBox(width: 14),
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
    );
  }
}
