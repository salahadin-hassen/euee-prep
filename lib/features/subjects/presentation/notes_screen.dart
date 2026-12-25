import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/tokens.dart';
import '../../../core/design/widgets/app_card.dart';
import '../../../core/design/widgets/app_header.dart';
import '../../../core/design/widgets/section_title.dart';
import '../../../core/design/widgets/status_message.dart';
import '../../../core/design/widgets/subject_icon_tile.dart';
import '../../practice/presentation/practice_launcher.dart';
import '../../progress/domain/models/study_overview.dart';
import '../data/chapter_index_provider.dart';
import '../data/unit_note_provider.dart';
import '../domain/models/chapter_index.dart';
import '../domain/models/subject.dart';
import '../domain/models/unit_note.dart';
import 'note_screen.dart';
import 'widgets/unit_list.dart';

/// More, Notes: every subject with how many units have a note.
class NotesScreen extends ConsumerWidget {
  const NotesScreen({super.key, required this.overview});

  final StudyOverview overview;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppColors.colorBackground,
      body: HeaderPage(
        header: const AppHeader(
          title: 'Notes',
          subtitle: 'Short notes for each textbook unit',
          leading: HeaderLeading.back,
        ),
        child: AsyncView(
          value: ref.watch(unitNoteKeysProvider),
          onRetry: () => ref.invalidate(unitNoteKeysProvider),
          loading: const CardListSkeleton(),
          data: (keys) {
            int countOf(Subject subject) =>
                keys.where((key) => key.startsWith('${subject.slug}-')).length;
            return ListView(
              padding: _padding,
              children: [
                AppListCard(
                  rows: [
                    for (final subject in overview.subjects)
                      _SubjectRow(
                        subject: subject,
                        count: countOf(subject),
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => SubjectNotesScreen(
                              subject: subject,
                              overview: overview,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

const _padding = EdgeInsets.fromLTRB(
  AppSpacing.screen,
  AppSpacing.screen,
  AppSpacing.screen,
  AppSpacing.spaceLg,
);

class _SubjectRow extends StatelessWidget {
  const _SubjectRow({
    required this.subject,
    required this.count,
    required this.onTap,
  });

  final Subject subject;
  final int count;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppListRow(
      leading: SubjectIconTile(slug: subject.slug, locked: count == 0),
      title: subject.title,
      subtitle: switch (count) {
        0 => 'No notes yet',
        1 => '1 note',
        _ => '$count notes',
      },
      onTap: count == 0 ? null : onTap,
    );
  }
}

/// The notes of one subject, Grade 12 first.
class SubjectNotesScreen extends ConsumerWidget {
  const SubjectNotesScreen({
    super.key,
    required this.subject,
    required this.overview,
  });

  final Subject subject;
  final StudyOverview overview;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final keys = ref.watch(unitNoteKeysProvider).valueOrNull ?? const {};
    return Scaffold(
      backgroundColor: AppColors.colorBackground,
      body: HeaderPage(
        header: AppHeader(
          title: subject.title,
          subtitle: 'Notes',
          leading: HeaderLeading.back,
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.spaceMs),
              child: SubjectIconTile(
                slug: subject.slug,
                size: 40,
                onNavy: true,
              ),
            ),
          ],
        ),
        child: AsyncView(
          value: ref.watch(chapterIndexProvider),
          onRetry: () => ref.invalidate(chapterIndexProvider),
          loading: const CardListSkeleton(),
          data: (index) {
            final byGrade = <int, List<TextbookUnit>>{};
            for (final questions
                in index.unitsOfSubject(subject.slug, const [])) {
              final unit = questions.unit;
              if (unit == null || !keys.contains(_keyOf(unit))) continue;
              byGrade.putIfAbsent(unit.grade, () => []).add(unit);
            }
            return ListView(
              padding: _padding,
              children: [
                for (final MapEntry(key: grade, value: units)
                    in byGrade.entries) ...[
                  SectionTitle(title: 'Grade $grade'),
                  AppListCard(
                    rows: [
                      for (final unit in units)
                        AppListRow(
                          leading: GradeBadge(grade: grade),
                          title: unit.title,
                          subtitle: 'Unit ${unit.number}',
                          onTap: () => _open(context, ref, index, unit),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.spaceSm),
                ],
              ],
            );
          },
        ),
      ),
    );
  }

  String _keyOf(TextbookUnit unit) =>
      UnitNote.keyOf(subject.slug, unit.grade, unit.number);

  Future<void> _open(
    BuildContext context,
    WidgetRef ref,
    ChapterIndex index,
    TextbookUnit unit,
  ) async {
    final papers = overview.papers.where((p) => p.subject.id == subject.id);
    final locked = await lockedExamIds(ref, papers.map((p) => p.exam));
    if (!context.mounted) return;
    final questionIds = index
        .unitsOfSubject(
          subject.slug,
          papers.where((p) => !locked.contains(p.exam.id)),
        )
        .where((q) => q.unit == unit)
        .expand((q) => q.questionIds)
        .toList();
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => NoteScreen(
          subjectSlug: subject.slug,
          subjectName: subject.title,
          unit: unit,
          questionCount: questionIds.length,
          onPractise: questionIds.isEmpty
              ? null
              : () => openUnitPractice(
                    context,
                    ref,
                    overview,
                    questionIds: questionIds,
                    title: '${subject.title} Grade ${unit.grade} '
                        'Unit ${unit.number}',
                  ),
        ),
      ),
    );
  }
}
