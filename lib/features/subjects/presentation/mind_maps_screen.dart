import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/tokens.dart';
import '../../../core/design/widgets/app_card.dart';
import '../../../core/design/widgets/app_header.dart';
import '../../../core/design/widgets/status_message.dart';
import '../../../core/design/widgets/subject_icon_tile.dart';
import '../../../core/providers.dart';
import '../../progress/domain/models/study_overview.dart';
import '../data/unit_note_provider.dart';
import '../domain/models/subject.dart';
import '../domain/models/unit_note.dart';
import 'mind_map_screen.dart';
import 'widgets/notes_access_cards.dart';

/// More, Mind maps: every subject, and the grades that have a map.
class MindMapsScreen extends ConsumerWidget {
  const MindMapsScreen({super.key, required this.overview});

  final StudyOverview overview;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppColors.colorBackground,
      body: HeaderPage(
        header: const AppHeader(
          title: 'Mind maps',
          subtitle: 'One map for each grade, from its units to single facts',
          leading: HeaderLeading.back,
        ),
        child: AsyncView(
          value: ref.watch(sampleNotesProvider),
          onRetry: () => ref.invalidate(sampleNotesProvider),
          loading: const CardListSkeleton(),
          data: (notes) => ListView(
            padding: _padding,
            children: [
              AppListCard(
                rows: [
                  for (final subject in overview.subjects)
                    _subjectRow(context, subject, notes[subject.slug]),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _subjectRow(BuildContext context, Subject subject, SubjectNotes? n) {
    final grades = n == null ? const <int>[] : _gradesWithMap(n);
    return AppListRow(
      leading: SubjectIconTile(slug: subject.slug, locked: grades.isEmpty),
      title: subject.title,
      subtitle: switch (grades) {
        [] => 'No mind map yet',
        [final grade] => 'Grade $grade',
        [final last, ...final most] =>
          'Grades ${most.reversed.join(', ')} and $last',
      },
      onTap: grades.isEmpty
          ? null
          : () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => SubjectMindMapsScreen(
                    subject: subject,
                    overview: overview,
                  ),
                ),
              ),
    );
  }
}

/// Grade 12 first.
List<int> _gradesWithMap(SubjectNotes notes) => [
      for (final MapEntry(key: grade, value: units) in notes.grades.entries)
        if (units.any((unit) => unit.asked != null)) grade,
    ]..sort((a, b) => b - a);

const _padding = EdgeInsets.fromLTRB(
  AppSpacing.screen,
  AppSpacing.screen,
  AppSpacing.screen,
  AppSpacing.spaceLg,
);

/// The maps of one subject. They come with its notes, in the same download.
class SubjectMindMapsScreen extends ConsumerWidget {
  const SubjectMindMapsScreen({
    super.key,
    required this.subject,
    required this.overview,
  });

  final Subject subject;
  final StudyOverview overview;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = subjectNotesProvider(subject.slug);
    final hasAccess = ref.watch(lifetimeAccessProvider).valueOrNull ?? false;
    final pack = ref.watch(notePacksProvider).valueOrNull?[subject.slug];
    return Scaffold(
      backgroundColor: AppColors.colorBackground,
      body: HeaderPage(
        header: AppHeader(
          title: subject.title,
          subtitle: 'Mind maps',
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
          value: ref.watch(provider),
          onRetry: () => ref.invalidate(provider),
          loading: const CardListSkeleton(),
          data: (notes) => ListView(
            padding: _padding,
            children: [
              if (!hasAccess && notes.hasLocked)
                const NotesUnlockCard(isGuide: false)
              else if (hasAccess && (notes.hasLocked || notes.version != null))
                NotesDownloadCard(subject: subject, notes: notes, pack: pack),
              const SizedBox(height: AppSpacing.spaceMd),
              AppListCard(
                rows: [
                  for (final grade in _gradesWithMap(notes))
                    AppListRow(
                      leading: const AppIconBadge(
                        icon: Icons.account_tree_outlined,
                        color: AppColors.colorSecondary,
                        tint: AppColors.colorTint,
                      ),
                      title: 'Grade $grade',
                      subtitle: _summary(notes.grades[grade]!),
                      onTap: () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => MindMapScreen(
                            subject: subject,
                            grade: grade,
                            overview: overview,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  static String _summary(List<UnitNote> units) {
    final asked = units.fold(0, (sum, unit) => sum + (unit.asked ?? 0));
    return '${units.length} units, $asked past questions';
  }
}
