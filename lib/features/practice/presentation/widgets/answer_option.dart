import 'package:flutter/material.dart';

import '../../../../core/design/tokens.dart';

enum AnswerOptionVisualState {
  unselected,
  selected,
  correctSelected,
  incorrectSelected,
  correctUnselected,
}

/// One answer: a radio ring and its lettered text, on a row that is tinted
/// across the whole question when chosen.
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
    final (Color ring, Color? background, icon) = switch (state) {
      AnswerOptionVisualState.unselected => (
          AppColors.colorOutline,
          null,
          null,
        ),
      AnswerOptionVisualState.selected => (
          AppColors.colorSecondary,
          AppColors.colorTint,
          null,
        ),
      AnswerOptionVisualState.correctSelected ||
      AnswerOptionVisualState.correctUnselected =>
        (
          AppColors.colorSuccess,
          AppColors.colorSuccessTint,
          Icons.check_rounded,
        ),
      AnswerOptionVisualState.incorrectSelected => (
          AppColors.colorError,
          AppColors.colorErrorTint,
          Icons.close_rounded,
        ),
    };
    final isFilled = state != AnswerOptionVisualState.unselected &&
        state != AnswerOptionVisualState.correctUnselected;

    return Semantics(
      label: _semanticLabel,
      button: onTap != null,
      selected: isFilled,
      excludeSemantics: true,
      onTap: onTap,
      child: AnimatedOpacity(
        opacity: isDimmed ? 0.5 : 1,
        duration: AppDuration.durationMedium,
        child: Material(
          color: background ?? Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: AppSpacing.spaceMd,
                vertical: 7,
              ),
              // Short options keep a full finger's height.
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 30),
                child: Row(
                  children: [
                    _Radio(
                      color: ring,
                      isFilled: isFilled,
                      icon: state == AnswerOptionVisualState.correctUnselected
                          ? null
                          : icon,
                    ),
                    const SizedBox(width: AppSpacing.spaceMs),
                    Expanded(
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ConstrainedBox(
                            constraints: const BoxConstraints(minWidth: 24),
                            child: Padding(
                              padding: const EdgeInsets.only(right: 6),
                              child: Text(
                                '$label.',
                                softWrap: false,
                                style: AppTypography.typeOption.copyWith(
                                  fontWeight: FontWeight.w700,
                                  color: isFilled
                                      ? ring
                                      : AppColors.colorTextSecondary,
                                ),
                              ),
                            ),
                          ),
                          Expanded(
                            child: Text(text, style: AppTypography.typeOption),
                          ),
                        ],
                      ),
                    ),
                    if (state == AnswerOptionVisualState.correctUnselected) ...[
                      const SizedBox(width: AppSpacing.spaceSm),
                      const Icon(
                        Icons.check_rounded,
                        size: 22,
                        color: AppColors.colorSuccess,
                      ),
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

/// The round button before an option: an empty ring, or filled when chosen.
/// Once marked, a check or a cross sits in it.
class _Radio extends StatelessWidget {
  const _Radio({required this.color, required this.isFilled, this.icon});

  final Color color;
  final bool isFilled;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : AppDuration.durationFast,
      width: 22,
      height: 22,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: icon != null && isFilled ? color : null,
        border: Border.all(color: color, width: 2),
      ),
      alignment: Alignment.center,
      child: icon != null && isFilled
          ? Icon(icon, size: 15, color: Colors.white)
          : AnimatedScale(
              scale: isFilled ? 1 : 0,
              duration: AppDuration.durationFast,
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(shape: BoxShape.circle, color: color),
              ),
            ),
    );
  }
}
