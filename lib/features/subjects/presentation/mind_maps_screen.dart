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
import 'widgets/notes_subject_list.dart';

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
              NotesSubjectList(
                subjects: overview.subjects,
                notes: notes,
                emptyText: 'No mind map yet',
                detailOf: (notes) => switch (_gradesWithMap(notes)) {
                  [] => null,
                  [final grade] => 'Grade $grade',
                  [final last, ...final most] =>
                    'Grades ${most.reversed.join(', ')} and $last',
                },
                isUnitLocked: (unit) => unit.isMapLocked,
                freeTextOf: (notes) => _freeText(notes.units),
                onOpen: (subject) => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SubjectMindMapsScreen(
                      subject: subject,
                      overview: overview,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

bool _isOpen(Iterable<UnitNote> units) =>
    !units.any((unit) => unit.isMapLocked);

/// "1 of 7 units free".
String _freeText(Iterable<UnitNote> units) =>
    '${units.where((unit) => !unit.isMapLocked).length} of ${units.length} '
    'units free';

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
              if (hasAccess && (notes.hasLocked || notes.version != null)) ...[
                NotesDownloadCard(subject: subject, notes: notes, pack: pack),
                const SizedBox(height: AppSpacing.spaceMd),
              ],
              AppListCard(
                rows: [
                  for (final grade in _gradesWithMap(notes))
                    AppListRow(
                      leading: hasAccess || _isOpen(notes.grades[grade]!)
                          ? const AppIconBadge(
                              icon: Icons.account_tree_outlined,
                            )
                          : const AppIconBadge.locked(
                              icon: Icons.account_tree_outlined,
                            ),
                      title: 'Grade $grade',
                      subtitle: hasAccess || _isOpen(notes.grades[grade]!)
                          ? _summary(notes.grades[grade]!)
                          : _freeText(notes.grades[grade]!),
                      isLocked: !hasAccess && !_isOpen(notes.grades[grade]!),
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
              if (!hasAccess && !_isOpen(notes.units)) ...[
                const SizedBox(height: AppSpacing.spaceMd),
                NotesUnlockCard(
                  notes: notes,
                  isUnitLocked: (unit) => unit.isMapLocked,
                ),
              ],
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
