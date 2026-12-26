import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/app_button.dart';
import '../../../core/design/tokens.dart';
import '../../../core/design/widgets/app_card.dart';
import '../../../core/design/widgets/app_header.dart';
import '../../../core/design/widgets/section_title.dart';
import '../../../core/design/widgets/status_message.dart';
import '../../../core/design/widgets/subject_icon_tile.dart';
import '../../../core/providers.dart';
import '../../../core/utilities/semver.dart';
import '../../account/presentation/unlock_screen.dart';
import '../../practice/presentation/practice_launcher.dart';
import '../../progress/domain/models/study_overview.dart';
import '../data/chapter_index_provider.dart';
import '../data/note_store.dart';
import '../data/unit_note_provider.dart';
import '../domain/models/subject.dart';
import '../domain/models/unit_note.dart';
import 'note_screen.dart';

const _examGuide = Subject(
  id: 0,
  streamId: 0,
  slug: SubjectNotes.examSlug,
  title: 'Exam guide',
);

/// More, Notes: the exam guide, then every subject with the grades that have a
/// note.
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
          subtitle: 'One note for each grade, unit by unit',
          leading: HeaderLeading.back,
        ),
        child: AsyncView(
          value: ref.watch(sampleNotesProvider),
          onRetry: () => ref.invalidate(sampleNotesProvider),
          loading: const CardListSkeleton(),
          data: (notes) {
            void open(Subject subject) => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SubjectNotesScreen(
                      subject: subject,
                      overview: overview,
                    ),
                  ),
                );
            return ListView(
              padding: _padding,
              children: [
                if (notes.containsKey(SubjectNotes.examSlug)) ...[
                  AppListCard(
                    rows: [
                      AppListRow(
                        leading: const SubjectIconTile(
                          slug: SubjectNotes.examSlug,
                        ),
                        title: _examGuide.title,
                        subtitle: 'How the exam works and how to prepare',
                        onTap: () => open(_examGuide),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.spaceMd),
                ],
                AppListCard(
                  rows: [
                    for (final subject in overview.subjects)
                      _SubjectRow(
                        subject: subject,
                        grades: notes[subject.slug]?.grades.keys.toList() ??
                            const [],
                        onTap: () => open(subject),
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
    required this.grades,
    required this.onTap,
  });

  final Subject subject;
  final List<int> grades;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return AppListRow(
      leading: SubjectIconTile(slug: subject.slug, locked: grades.isEmpty),
      title: subject.title,
      subtitle: switch ([...grades]..sort()) {
        [] => 'No notes yet',
        [SubjectNotes.guide] => 'Skill guide',
        [final grade] => 'Grade $grade',
        [...final most, final last] => 'Grades ${most.join(', ')} and $last',
      },
      onTap: grades.isEmpty ? null : onTap,
    );
  }
}

/// The notes of one subject, Grade 12 first: each grade is one note with its
/// units as chapters. A guide is one list of parts.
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
    final provider = subjectNotesProvider(subject.slug);
    final hasAccess = ref.watch(lifetimeAccessProvider).valueOrNull ?? false;
    final pack = ref.watch(notePacksProvider).valueOrNull?[subject.slug];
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
          value: ref.watch(provider),
          onRetry: () => ref.invalidate(provider),
          loading: const CardListSkeleton(),
          data: (notes) => ListView(
            padding: _padding,
            children: [
              if (!hasAccess && notes.hasLocked)
                _UnlockCard(isGuide: notes.isGuide)
              // A guide that is all free has nothing to download.
              else if (hasAccess && (notes.hasLocked || notes.version != null))
                _DownloadCard(subject: subject, notes: notes, pack: pack),
              for (final grade in notes.grades.keys.toList()
                ..sort((a, b) => b - a)) ...[
                SectionTitle(
                  title: grade != SubjectNotes.guide
                      ? 'Grade $grade'
                      : subject.slug == SubjectNotes.examSlug
                          ? 'About the exam'
                          : 'Skill guide',
                ),
                AppListCard(
                  rows: [
                    for (final unit in notes.grades[grade]!)
                      AppListRow(
                        leading: _UnitNumber(
                          unit.number,
                          isPart: grade == SubjectNotes.guide,
                        ),
                        title: unit.title,
                        subtitle: !hasAccess && !unit.isLocked ? 'Free' : null,
                        trailing: unit.isLocked
                            ? Icon(
                                hasAccess
                                    ? Icons.download_rounded
                                    : Icons.lock_outline_rounded,
                                color: AppColors.colorOutline,
                              )
                            : null,
                        onTap: () {
                          if (!unit.isLocked) {
                            openUnitNote(
                              context,
                              ref,
                              overview: overview,
                              subject: subject,
                              grade: grade,
                              unit: unit.number,
                            );
                          } else if (!hasAccess) {
                            openLifetimeUnlock(context);
                          } else if (pack != null) {
                            ref
                                .read(noteDownloadProvider.notifier)
                                .download(pack);
                          }
                        },
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.spaceSm),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Opens a unit of a grade's note, or the subject's notes, where it can be
/// unlocked or downloaded, when it is not on this phone.
Future<void> openUnitNote(
  BuildContext context,
  WidgetRef ref, {
  required StudyOverview overview,
  required Subject subject,
  required int grade,
  required int unit,
  bool isNext = false,
}) async {
  final navigator = Navigator.of(context);
  final notes = await ref.read(subjectNotesProvider(subject.slug).future);
  final index = await ref.read(chapterIndexProvider.future);
  final papers = overview.papers.where((p) => p.subject.id == subject.id);
  final locked = await lockedExamIds(ref, papers.map((p) => p.exam));
  if (!context.mounted) return;

  final note = notes.unit(grade, unit);
  final Widget screen;
  if (note == null || note.isLocked) {
    screen = SubjectNotesScreen(subject: subject, overview: overview);
  } else {
    final questionIds = index
        .unitsOfSubject(
          subject.slug,
          papers.where((p) => !locked.contains(p.exam.id)),
        )
        .where((q) => q.unit?.grade == grade && q.unit?.number == unit)
        .expand((q) => q.questionIds)
        .toList();
    screen = Consumer(
      builder: (context, ref, _) => NoteScreen(
        subjectSlug: subject.slug,
        subjectName: subject.title,
        grade: grade,
        unit: note,
        questionCount: questionIds.length,
        onPractise: questionIds.isEmpty
            ? null
            : () => openUnitPractice(
                  context,
                  ref,
                  overview,
                  questionIds: questionIds,
                  title: '${subject.title} Grade $grade Unit $unit',
                ),
        onNext: notes.unit(grade, unit + 1) == null
            ? null
            : () => openUnitNote(
                  context,
                  ref,
                  overview: overview,
                  subject: subject,
                  grade: grade,
                  unit: unit + 1,
                  isNext: true,
                ),
      ),
    );
  }
  final route = MaterialPageRoute<void>(builder: (_) => screen);
  // "Back" from any chapter returns to the list of chapters.
  if (isNext) {
    await navigator.pushReplacement(route);
  } else {
    await navigator.push(route);
  }
}

class _UnitNumber extends StatelessWidget {
  const _UnitNumber(this.number, {required this.isPart});

  final int number;

  /// Of a guide, not a textbook unit.
  final bool isPart;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 32,
      child: Text(
        '$number',
        semanticsLabel: isPart ? 'Part $number' : 'Unit $number',
        textAlign: TextAlign.center,
        style: AppTypography.typeHeading2
            .copyWith(color: AppColors.colorSecondary),
      ),
    );
  }
}

class _UnlockCard extends StatelessWidget {
  const _UnlockCard({required this.isGuide});

  final bool isGuide;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            isGuide ? 'Start with the free part' : 'Start with the free unit',
            style: AppTypography.typeHeading3,
          ),
          const SizedBox(height: AppSpacing.spaceXs),
          Text(
            'The other ${isGuide ? 'parts' : 'units'} come with the full '
            'unlock: one payment for all exam papers and all notes.',
            style: AppTypography.typeBody,
          ),
          const SizedBox(height: AppSpacing.spaceMd),
          AppButton(
            label: 'Unlock papers and notes',
            onPressed: () => openLifetimeUnlock(context),
          ),
        ],
      ),
    );
  }
}

/// The subject's one download: every grade together. Nothing once the newest
/// notes are on the phone.
class _DownloadCard extends ConsumerWidget {
  const _DownloadCard({
    required this.subject,
    required this.notes,
    required this.pack,
  });

  final Subject subject;
  final SubjectNotes notes;

  /// Null when offline, or when the server has none for this subject.
  final NotePack? pack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final download = ref.watch(noteDownloadProvider);
    final isMine = download.subjectSlug == subject.slug;
    final installed = notes.version;
    final pack = this.pack;
    final isUpdate = installed != null;
    if (isUpdate &&
        (pack == null || compareSemVer(pack.version, installed) <= 0)) {
      return const SizedBox.shrink();
    }
    final size = pack == null ? 0 : (pack.sizeBytes / 1024).ceil();

    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            isUpdate
                ? 'Newer notes are ready'
                : 'Get all ${subject.title} notes',
            style: AppTypography.typeHeading3,
          ),
          const SizedBox(height: AppSpacing.spaceXs),
          Text(
            pack == null
                ? 'Connect to the internet to download them. After that they '
                    'work without it.'
                : 'One download of $size KB. After that they work without '
                    'internet.',
            style: AppTypography.typeBody,
          ),
          const SizedBox(height: AppSpacing.spaceMd),
          if (isMine && download.isRunning)
            LinearProgressIndicator(
              value: download.progress,
              minHeight: 6,
              color: AppColors.colorSecondary,
              backgroundColor: AppColors.colorBorder,
            )
          else
            AppButton(
              label: pack == null
                  ? 'Try again'
                  : isUpdate
                      ? 'Update notes'
                      : 'Download notes',
              onPressed: () => pack == null
                  ? ref.invalidate(notePacksProvider)
                  : ref.read(noteDownloadProvider.notifier).download(pack),
            ),
          if (isMine && download.error != null) ...[
            const SizedBox(height: AppSpacing.spaceMs),
            Text(
              download.error!,
              style:
                  AppTypography.typeBody.copyWith(color: AppColors.colorError),
            ),
          ],
        ],
      ),
    );
  }
}
