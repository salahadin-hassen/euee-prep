import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/tokens.dart';
import '../../../../core/providers.dart';
import '../../../progress/data/saved_questions.dart';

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
    final store = container.read(studyStoreProvider);
    if (isSaved) {
      // It may have been saved under an older version of the paper.
      await removeSavedQuestion(
        store,
        await container.read(versionAliasesProvider.future),
        questionId,
      );
    } else {
      await store.setSaved(questionId, saved: true);
    }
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
      visualDensity: VisualDensity.compact,
      onPressed: () => _toggle(ref, isSaved),
    );
  }
}
