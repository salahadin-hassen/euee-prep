import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/tokens.dart';
import '../../../../core/providers.dart';

/// The bar under the questions: a step back or forward, how far along the
/// student is, and the way out.
class BottomActions extends StatelessWidget {
  const BottomActions({
    super.key,
    this.status,
    required this.primary,
    this.onPrevious,
    this.onNext,
  });

  final String? status;

  final Widget primary;

  /// Null hides the step buttons; a step is turned off at either end.
  final VoidCallback? onPrevious;
  final VoidCallback? onNext;

  bool get _hasSteps => onPrevious != null || onNext != null;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(
        color: AppColors.colorSurface,
        border: Border(top: BorderSide(color: AppColors.colorBorder)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.spaceMs,
            AppSpacing.spaceSm,
            AppSpacing.spaceMs,
            AppSpacing.spaceSm,
          ),
          child: Row(
            children: [
              if (_hasSteps) ...[
                _StepButton(
                  icon: Icons.keyboard_arrow_up_rounded,
                  tooltip: 'Previous question',
                  onPressed: onPrevious,
                ),
                const SizedBox(width: AppSpacing.spaceXs),
                _StepButton(
                  icon: Icons.keyboard_arrow_down_rounded,
                  tooltip: 'Next question',
                  onPressed: onNext,
                ),
                const SizedBox(width: AppSpacing.spaceMs),
              ],
              if (status != null) ...[
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Text(
                      status!,
                      maxLines: 1,
                      style: AppTypography.typeCaption.copyWith(
                        color: AppColors.colorTextPrimary,
                        fontWeight: FontWeight.w600,
                        fontFeatures: AppTypography.tabularFigures,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.spaceSm),
                primary,
              ] else
                Expanded(child: primary),
            ],
          ),
        ),
      ),
    );
  }
}

class _StepButton extends StatelessWidget {
  const _StepButton({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    return IconButton(
      icon: Icon(icon),
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        foregroundColor: AppColors.colorPrimary,
        disabledForegroundColor: AppColors.colorDisabled,
        backgroundColor: AppColors.colorTint,
        disabledBackgroundColor: AppColors.colorSurfaceMuted,
        fixedSize: const Size(44, 44),
      ),
    );
  }
}

/// Bookmark beside a question's number; keeps a question in "Saved questions".
class SaveQuestionButton extends ConsumerWidget {
  const SaveQuestionButton({
    super.key,
    required this.questionId,
  });

  final int questionId;

  Future<void> _toggle(WidgetRef ref, bool isSaved) async {
    // The button may be scrolled away before the write is done.
    final container = ProviderScope.containerOf(ref.context, listen: false);
    await container
        .read(studyStoreProvider)
        .setSaved(questionId, saved: !isSaved);
    container.invalidate(savedQuestionIdsProvider);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isSaved =
        ref.watch(savedQuestionIdsProvider).valueOrNull?.contains(questionId) ??
            false;
    return IconButton(
      icon: Icon(
        isSaved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
        color: isSaved ? AppColors.colorAccent : AppColors.colorTextSecondary,
      ),
      tooltip: isSaved ? 'Remove from saved' : 'Save question',
      onPressed: () => _toggle(ref, isSaved),
    );
  }
}
