import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/app_button.dart';
import '../../../core/design/tokens.dart';
import '../../../core/design/widgets/app_header.dart';
import '../../../core/design/widgets/status_message.dart';
import '../data/unit_note_provider.dart';
import '../domain/models/chapter_index.dart';
import '../domain/models/unit_note.dart';
import 'widgets/note_view.dart';

/// The study note of one unit, ending in that unit's questions.
class NoteScreen extends ConsumerWidget {
  const NoteScreen({
    super.key,
    required this.subjectSlug,
    required this.subjectName,
    required this.unit,
    required this.questionCount,
    required this.onPractise,
  });

  final String subjectSlug;
  final String subjectName;
  final TextbookUnit unit;
  final int questionCount;

  /// Null when none of the unit's questions are on the phone.
  final VoidCallback? onPractise;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = unitNoteProvider(
      UnitNote.keyOf(subjectSlug, unit.grade, unit.number),
    );
    return Scaffold(
      backgroundColor: AppColors.colorBackground,
      body: HeaderPage(
        header: AppHeader(
          title: unit.title,
          subtitle: '$subjectName, Grade ${unit.grade}, Unit ${unit.number}',
          leading: HeaderLeading.back,
        ),
        child: AsyncView(
          value: ref.watch(provider),
          onRetry: () => ref.invalidate(provider),
          data: (note) => SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.spaceLg,
              AppSpacing.screen,
              AppSpacing.spaceXl,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                NoteView(blocks: note.blocks),
                if (onPractise != null) ...[
                  const SizedBox(height: AppSpacing.spaceXl),
                  AppButton(
                    label: questionCount == 1
                        ? 'Practise 1 question'
                        : 'Practise $questionCount questions',
                    isFullWidth: true,
                    onPressed: onPractise,
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
