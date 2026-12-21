import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/tokens.dart';
import '../../../../core/providers.dart';

/// The bar under the questions: how many are answered, and the way out.
class BottomActions extends StatelessWidget {
  const BottomActions({super.key, this.status, required this.primary});

  final String? status;
  final Widget primary;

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
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.screen,
            vertical: AppSpacing.spaceMs,
          ),
          child: Row(
            children: [
              if (status != null) ...[
                Expanded(
                  child: Text(
                    status!,
                    style: AppTypography.typeBody.copyWith(
                      color: AppColors.colorTextSecondary,
                      fontFeatures: AppTypography.tabularFigures,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.spaceMs),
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
