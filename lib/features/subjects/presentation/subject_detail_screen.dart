import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/app_button.dart';
import '../../../core/design/subject_palette.dart';
import '../../../core/design/tokens.dart';
import '../../../core/design/widgets/app_card.dart';
import '../../../core/design/widgets/app_header.dart';
import '../../../core/design/widgets/section_title.dart';
import '../../../core/design/widgets/status_message.dart';
import '../../../core/design/widgets/subject_icon_tile.dart';
import '../../../core/providers.dart';
import '../../account/presentation/unlock_screen.dart';
import '../../entitlements/domain/services/paper_access_policy.dart';
import '../../exams/domain/models/published_paper.dart';
import '../../exams/presentation/paper_download_controller.dart';
import '../../practice/presentation/models/practice_models.dart';
import '../../practice/presentation/practice_launcher.dart';
import '../../progress/domain/models/study_overview.dart';
import '../data/chapter_index_provider.dart';
import '../data/unit_note_provider.dart';
import '../domain/models/chapter_index.dart';
import 'notes_screen.dart';
import 'subject_actions.dart';
import 'widgets/unit_list.dart';

/// One subject's past papers, newest first: the ones on the phone and the
/// ones that can be downloaded.
///
/// Local papers come from [studyOverviewProvider]; the rest from
/// [papersWithStatusProvider]. Learners never import content by hand —
/// [paperDownloadControllerProvider] is the only way it arrives.
class SubjectDetailScreen extends ConsumerWidget {
  const SubjectDetailScreen({
    super.key,
    required this.subjectId,
    required this.subjectName,
    required this.subjectSlug,
    required this.streamId,
  });

  final int subjectId;
  final String subjectName;
  final String subjectSlug;
  final int streamId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final overview = ref.watch(studyOverviewProvider(streamId));
    final streams = ref.watch(allStreamsProvider);
    final streamSlug =
        streams.valueOrNull?.where((s) => s.id == streamId).firstOrNull?.slug;

    // The whole stream's list, which the Subjects tab has already fetched.
    final query = PublishedPaperQuery(stream: streamSlug);
    final catalog =
        streamSlug == null ? null : ref.watch(papersWithStatusProvider(query));
    // While offline the last try counts, not the one before it.
    final isListMissing = catalog != null && catalog.hasError;

    void retry() {
      ref.invalidate(publishedPapersProvider(query));
    }

    return Scaffold(
      backgroundColor: AppColors.colorBackground,
      body: HeaderPage(
        header: AppHeader(
          title: subjectName,
          subtitle: 'Past papers',
          leading: HeaderLeading.back,
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.spaceMs),
              child: SubjectIconTile(
                slug: subjectSlug,
                size: 40,
                onNavy: true,
              ),
            ),
          ],
        ),
        child: AsyncView(
          value: overview,
          onRetry: () => ref.invalidate(studyOverviewProvider(streamId)),
          loading: const CardListSkeleton(),
          data: (data) {
            final rows = _rows(
              data.papers.where((p) => p.exam.subjectId == subjectId),
              (catalog?.valueOrNull ?? const [])
                  .where((a) => a.paper.subjectSlug == subjectSlug),
            );
            if (rows.isEmpty) {
              if (isListMissing) {
                return StatusMessage(
                  icon: Icons.wifi_off_rounded,
                  title: 'Connect to see papers',
                  message: 'The list of $subjectName papers needs internet. '
                      'Once a paper is downloaded it works without it.',
                  actionLabel: 'Try again',
                  onAction: catalog.isLoading ? null : retry,
                );
              }
              if (catalog == null ? streams.isLoading : catalog.isLoading) {
                return const CardListSkeleton();
              }
              return const StatusMessage(
                icon: Icons.description_outlined,
                title: 'No papers available',
                message: 'Papers for this subject are still being prepared.',
              );
            }
            return RefreshIndicator(
              color: AppColors.colorSecondary,
              onRefresh: () async {
                retry();
                try {
                  await ref.read(publishedPapersProvider(query).future);
                } catch (_) {
                  // The notice in the list says so.
                }
              },
              child: _PaperList(
                rows: rows,
                overview: data,
                subjectName: subjectName,
                subjectSlug: subjectSlug,
                stats: data.stats[subjectId] ?? SubjectStats.empty,
                publishedCount: catalog?.valueOrNull == null
                    ? null
                    : rows.where((r) => r.availability != null).length,
                onRetryList: isListMissing && !catalog.isLoading ? retry : null,
                isListMissing: isListMissing,
              ),
            );
          },
        ),
      ),
    );
  }

  /// Joins papers on the phone with the ones on offer, newest year first.
  static List<_PaperRow> _rows(
    Iterable<PaperProgress> local,
    Iterable<PaperAvailability> published,
  ) {
    final byPackId = {for (final a in published) a.paper.packId: a};
    return [
      for (final paper in local)
        _PaperRow(
          local: paper,
          availability: byPackId.remove(packIdOf(paper.exam.sourcePackId)),
        ),
      // Installed packs always have a local paper (import is atomic), so what
      // is left has to be downloaded.
      for (final availability in byPackId.values)
        if (availability.state == PaperInstallState.available)
          _PaperRow(availability: availability),
    ]..sort((a, b) => b.year.compareTo(a.year));
  }
}

class _PaperRow {
  const _PaperRow({this.local, this.availability});

  final PaperProgress? local;
  final PaperAvailability? availability;

  int get year => local?.exam.examYearEc ?? availability!.paper.year;
  String? get packId => local == null
      ? availability!.paper.packId
      : packIdOf(local!.exam.sourcePackId);
}

class _PaperList extends ConsumerStatefulWidget {
  const _PaperList({
    required this.rows,
    required this.overview,
    required this.subjectName,
    required this.subjectSlug,
    required this.stats,
    required this.publishedCount,
    required this.isListMissing,
    required this.onRetryList,
  });

  final List<_PaperRow> rows;
  final StudyOverview overview;
  final String subjectName;
  final String subjectSlug;
  final SubjectStats stats;
  final int? publishedCount;
  final bool isListMissing;
  final VoidCallback? onRetryList;

  @override
  ConsumerState<_PaperList> createState() => _PaperListState();
}

class _PaperListState extends ConsumerState<_PaperList> {
  /// Null shows every year, [_unitsTab] every textbook unit.
  int? _year;

  @override
  Widget build(BuildContext context) {
    final download = ref.watch(paperDownloadControllerProvider);
    final controller = ref.read(paperDownloadControllerProvider.notifier);
    final rows = widget.rows;
    final years = {for (final r in rows) r.year}.toList();
    // Until the index is read, and for English and SAT, there are no units.
    final index = ref.watch(chapterIndexProvider).valueOrNull;
    final hasUnits = index != null && index.hasUnits(widget.subjectSlug);
    final showsUnits = hasUnits && _year == _unitsTab;
    final shown = _year == null || !years.contains(_year)
        ? rows
        : rows.where((r) => r.year == _year).toList();
    final hasAccess = ref.watch(lifetimeAccessProvider).valueOrNull ?? false;
    final tiers =
        ref.watch(installedPaperAccessProvider).valueOrNull ?? const {};
    // Locked papers are offered for unlocking, never downloaded or opened:
    // the server refuses them anyway (Decision 046).
    // An installed paper follows the tier it was downloaded with, unless the
    // server now says it is not paid (relaxPackTiers has already updated the
    // record the open-paper gate reads).
    bool locked(_PaperRow row) => row.local != null
        ? !PaperAccessPolicy.canOpen(
              tiers[packIdOf(row.local!.exam.sourcePackId)],
              hasLifetimeAccess: hasAccess,
            ) &&
            (row.availability == null ||
                row.availability!.paper.access == PaperAccess.paid)
        : PaperAccessPolicy.isLocked(
            row.availability!.paper.access,
            hasLifetimeAccess: hasAccess,
          );
    final waiting = [
      for (final row in rows)
        if (row.local == null && !locked(row)) row.availability!.paper,
    ];
    final accuracy = widget.stats.accuracy;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (years.length > 1 || hasUnits)
          _YearTabs(
            years: years,
            hasUnits: hasUnits,
            selected: showsUnits || years.contains(_year) ? _year : null,
            onSelect: (year) => setState(() => _year = year),
          ),
        Expanded(
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.screen,
              AppSpacing.spaceMd,
              AppSpacing.screen,
              AppSpacing.spaceLg,
            ),
            children: [
              if (showsUnits)
                ..._allUnits(index, rows.where((r) => !locked(r)))
              else ...[
                Text(
                  [
                    paperCountText(widget.stats, widget.publishedCount),
                    if (accuracy != null) '${(accuracy * 100).round()}% right',
                  ].join(', '),
                  style: AppTypography.typeBody
                      .copyWith(color: AppColors.colorTextSecondary),
                ),
                const SizedBox(height: AppSpacing.spaceMs),
                if (_year == null &&
                    (ref
                            .watch(sampleNotesProvider)
                            .valueOrNull?[widget.subjectSlug]
                            ?.isGuide ??
                        false)) ...[
                  AppListCard(
                    rows: [
                      AppListRow(
                        leading: const AppIconBadge(
                          icon: Icons.sticky_note_2_outlined,
                        ),
                        title: 'Skill guide',
                        subtitle: 'How to answer each kind of question',
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => SubjectNotesScreen(
                              subject: widget.overview.subjects.firstWhere(
                                (s) => s.slug == widget.subjectSlug,
                              ),
                              overview: widget.overview,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.spaceMd),
                ],
                if (waiting.length > 1 && _year == null) ...[
                  AppButton(
                    label: download.isDownloading
                        ? 'Downloading papers'
                        : 'Download all ${waiting.length} papers '
                            '(${formatSize(waiting.fold(0, (sum, p) => sum + p.sizeBytes))})',
                    icon: Icons.download_rounded,
                    variant: AppButtonVariant.secondary,
                    isFullWidth: true,
                    onPressed: download.isDownloading
                        ? null
                        : () => controller.downloadAll(waiting),
                  ),
                  const SizedBox(height: AppSpacing.spaceMd),
                ],
                for (final row in shown) ...[
                  _PaperCard(
                    row: row,
                    subjectSlug: widget.subjectSlug,
                    isLocked: locked(row),
                    updateLocked: row.availability != null &&
                        PaperAccessPolicy.isLocked(
                          row.availability!.paper.access,
                          hasLifetimeAccess: hasAccess,
                        ),
                    onUnlock: () => openLifetimeUnlock(context),
                    download: download,
                    onDownload: () =>
                        controller.download(row.availability!.paper),
                    onOpen: () => _showStartSheet(context, ref, row.local!),
                  ),
                  const SizedBox(height: AppSpacing.spaceMs),
                  if (hasUnits && _year == row.year)
                    ..._unitsOf(
                      index,
                      row,
                      onOpenMissing: locked(row)
                          ? () => openLifetimeUnlock(context)
                          : row.local == null
                              ? () =>
                                  controller.download(row.availability!.paper)
                              : null,
                    ),
                ],
              ],
              if (widget.isListMissing)
                AppCard(
                  color: AppColors.colorSurfaceMuted,
                  borderColor: AppColors.colorSurfaceMuted,
                  padding: EdgeInsets.zero,
                  child: AppListRow(
                    leading: const Icon(
                      Icons.wifi_off_rounded,
                      color: AppColors.colorTextSecondary,
                    ),
                    title: 'Showing downloaded papers',
                    subtitle: 'Connect to the internet to see the rest.',
                    trailing: TextButton(
                      onPressed: widget.onRetryList,
                      child: const Text('Try again'),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }

  UnitListCard _unitCard(
    List<UnitQuestions> units, {
    String? year,
    VoidCallback? onOpenMissing,
  }) {
    final notes =
        ref.watch(sampleNotesProvider).valueOrNull?[widget.subjectSlug];

    void practise(UnitQuestions unit) => openUnitPractice(
          context,
          ref,
          widget.overview,
          questionIds: unit.questionIds,
          title: [
            widget.subjectName,
            if (year != null) year,
            if (unit.unit case final book?)
              'Grade ${book.grade} Unit ${book.number}'
            else
              'older topics',
          ].join(' '),
        );

    return UnitListCard(
      units: units,
      accent: SubjectPalette.accentOf(widget.subjectSlug),
      isAnswered: widget.overview.latestAnswers.containsKey,
      onOpen: onOpenMissing == null ? practise : (_) => onOpenMissing(),
      hasNote: (book) => notes?.unit(book.grade, book.number) != null,
      onReadNote: (unit) => openUnitNote(
        context,
        ref,
        overview: widget.overview,
        subject: widget.overview.subjects
            .firstWhere((s) => s.slug == widget.subjectSlug),
        grade: unit.unit!.grade,
        unit: unit.unit!.number,
      ),
    );
  }

  /// The units one paper asks about, under its card. [onOpenMissing] is set
  /// while its questions can't be opened: it downloads or unlocks the paper.
  List<Widget> _unitsOf(
    ChapterIndex index,
    _PaperRow row, {
    required VoidCallback? onOpenMissing,
  }) {
    final units = index.unitsOfPaper(
      widget.subjectSlug,
      row.packId ?? '',
      questionIds: onOpenMissing == null ? row.local!.exam.questionIds : null,
    );
    if (units.isEmpty) return const [];
    return [
      const SectionTitle(title: 'By textbook unit'),
      _unitCard(units, year: '${row.year}', onOpenMissing: onOpenMissing),
      const SizedBox(height: AppSpacing.spaceMd),
    ];
  }

  /// All four grades, with the questions of every paper that can be opened.
  List<Widget> _allUnits(ChapterIndex index, Iterable<_PaperRow> open) {
    final papers = [
      for (final row in open)
        if (row.local != null) row.local!,
    ];
    final units = index.unitsOfSubject(widget.subjectSlug, papers);
    final byGrade = <int?, List<UnitQuestions>>{};
    for (final unit in units) {
      byGrade.putIfAbsent(unit.unit?.grade, () => []).add(unit);
    }
    return [
      Text(
        papers.isEmpty
            ? 'Download a paper to practise its questions by unit.'
            : 'Questions from the ${papers.length == 1 ? 'paper' : '${papers.length} papers'} '
                'on your phone, sorted by textbook unit.',
        style: AppTypography.typeBody
            .copyWith(color: AppColors.colorTextSecondary),
      ),
      const SizedBox(height: AppSpacing.spaceSm),
      for (final MapEntry(key: grade, value: units) in byGrade.entries) ...[
        SectionTitle(title: grade == null ? 'Other' : 'Grade $grade'),
        _unitCard(units),
        const SizedBox(height: AppSpacing.spaceSm),
      ],
    ];
  }

  void _showStartSheet(
    BuildContext context,
    WidgetRef ref,
    PaperProgress paper,
  ) {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.colorSurface,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      shape: const RoundedRectangleBorder(
        borderRadius:
            BorderRadius.vertical(top: Radius.circular(AppRadius.radiusLg)),
      ),
      builder: (sheetContext) => _PaperStartSheet(
        paper: paper,
        onChoose: (choice) {
          Navigator.of(sheetContext).pop();
          switch (choice) {
            case _StartChoice.practice:
              openPaperPractice(context, ref, paper);
            case _StartChoice.startAgain:
              openPaperPractice(context, ref, paper, startAgain: true);
            case _StartChoice.exam:
              openTimedExam(
                context,
                ref,
                exam: paper.exam,
                subjectName: paper.subject.title,
              );
            case _StartChoice.results:
              openPaperResults(context, ref, paper);
          }
        },
      ),
    );
  }
}

/// "38 KB", "1.2 MB".
String formatSize(int bytes) {
  if (bytes < 1024 * 1024) return '${(bytes / 1024).ceil()} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

/// "2 h 30 min", "45 min".
String formatDuration(int seconds) {
  final hours = seconds ~/ 3600;
  final minutes = (seconds % 3600 / 60).round();
  if (hours == 0) return '$minutes min';
  return minutes == 0 ? '$hours h' : '$hours h $minutes min';
}

/// Stands in for a year in [_YearTabs]: every unit of the subject.
const _unitsTab = 0;

/// All, the textbook units, then one tab per year, under the header.
class _YearTabs extends StatelessWidget {
  const _YearTabs({
    required this.years,
    required this.hasUnits,
    required this.selected,
    required this.onSelect,
  });

  final List<int> years;
  final bool hasUnits;
  final int? selected;
  final ValueChanged<int?> onSelect;

  @override
  Widget build(BuildContext context) {
    final tabs = <(String, int?)>[
      ('All', null),
      if (hasUnits) ('Units', _unitsTab),
      for (final y in years) ('$y', y),
    ];
    return Material(
      color: AppColors.colorSurface,
      child: DecoratedBox(
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.colorBorder)),
        ),
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.spaceSm),
          child: Row(
            children: [
              for (final (label, year) in tabs)
                _YearTab(
                  label: label,
                  isSelected: year == selected,
                  onTap: () => onSelect(year),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _YearTab extends StatelessWidget {
  const _YearTab({
    required this.label,
    required this.isSelected,
    required this.onTap,
  });

  final String label;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      selected: isSelected,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.spaceMd),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const SizedBox(height: AppSpacing.spaceMs),
              AnimatedDefaultTextStyle(
                duration: AppDuration.durationFast,
                style: AppTypography.typeBody.copyWith(
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: isSelected
                      ? AppColors.colorPrimary
                      : AppColors.colorTextSecondary,
                ),
                child: Text(label),
              ),
              const SizedBox(height: 10),
              AnimatedContainer(
                duration: AppDuration.durationMedium,
                curve: Curves.easeOutCubic,
                height: 3,
                width: isSelected ? 28 : 0,
                decoration: BoxDecoration(
                  color: AppColors.colorSecondary,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PaperCard extends StatelessWidget {
  const _PaperCard({
    required this.row,
    required this.subjectSlug,
    required this.isLocked,
    required this.updateLocked,
    required this.onUnlock,
    required this.download,
    required this.onDownload,
    required this.onOpen,
  });

  final _PaperRow row;
  final String subjectSlug;

  /// Paid and not unlocked: the card offers the unlock instead.
  final bool isLocked;

  /// The newer version on offer is paid and not unlocked.
  final bool updateLocked;
  final VoidCallback onUnlock;
  final PaperDownloadState download;
  final VoidCallback onDownload;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final local = row.local;
    final availability = row.availability;
    final versionId = availability?.paper.packVersionId;
    final isThis =
        versionId != null && download.paper?.packVersionId == versionId;
    final isDownloading = isThis && download.isDownloading;
    final hasFailed = isThis && download.phase == PaperDownloadPhase.failed;
    final isWaiting = download.queued.contains(versionId);
    final hasUpdate =
        availability?.state == PaperInstallState.updateAvailable &&
            !updateLocked;
    final isFree = availability?.paper.access == PaperAccess.trial;
    // One download at a time: the other buttons wait for it.
    final start = download.isDownloading ? null : onDownload;
    final total = local?.total ?? availability!.paper.questionCount;
    final accent = SubjectPalette.accentOf(subjectSlug);

    final (String chip, Color chipColor, Color chipTint) = isLocked
        ? ('Locked', AppColors.colorWarning, AppColors.colorAccentTint)
        : isDownloading
            ? ('Downloading', AppColors.colorSecondary, AppColors.colorTint)
            : isWaiting
                ? (
                    'Waiting',
                    AppColors.colorTextSecondary,
                    AppColors.colorSurfaceMuted
                  )
                : local == null
                    ? (
                        isFree ? 'Free' : 'Not downloaded',
                        AppColors.colorTextSecondary,
                        AppColors.colorSurfaceMuted,
                      )
                    : local.isFinished
                        ? (
                            'Finished',
                            AppColors.colorSuccess,
                            AppColors.colorSuccessTint
                          )
                        : local.isInProgress
                            ? (
                                '${(local.answered / local.total * 100).round()}% done',
                                AppColors.colorSecondary,
                                AppColors.colorTint,
                              )
                            : (
                                'Ready',
                                AppColors.colorSecondary,
                                AppColors.colorTint
                              );

    final Widget action;
    if (isLocked) {
      action = AppButton(
        label: 'Unlock every paper',
        icon: Icons.lock_open_rounded,
        variant: AppButtonVariant.tonal,
        isFullWidth: true,
        onPressed: onUnlock,
      );
    } else if (hasFailed) {
      action = AppButton(
        label: 'Retry',
        icon: Icons.refresh_rounded,
        variant: AppButtonVariant.tonal,
        isFullWidth: true,
        onPressed: start,
      );
    } else if (local == null) {
      action = AppButton(
        label: isDownloading ? 'Downloading' : 'Download paper',
        icon: Icons.download_rounded,
        variant: AppButtonVariant.tonal,
        isFullWidth: true,
        onPressed: isDownloading || isWaiting ? null : start,
      );
    } else {
      action = AppButton(
        label: local.isInProgress
            ? 'Continue'
            : local.isFinished
                ? 'Open'
                : 'Start',
        isFullWidth: true,
        isCompact: true,
        onPressed: onOpen,
      );
    }

    final share = local == null
        ? null
        : local.isFinished
            ? local.correct / local.total
            : local.answered / local.total;

    return AppCard(
      padding: EdgeInsets.zero,
      onTap: isLocked ? onUnlock : (local == null ? null : onOpen),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.spaceMd,
              AppSpacing.spaceMs,
              AppSpacing.spaceMd,
              AppSpacing.spaceMs,
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${row.year}',
                        semanticsLabel: '${row.year} paper',
                        style: AppTypography.typeHeading2.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        [
                          'E.C., $total questions',
                          if (local == null)
                            formatSize(availability!.paper.sizeBytes),
                          if (isFree) 'free to use',
                        ].join(', '),
                        style: AppTypography.typeCaption,
                      ),
                    ],
                  ),
                ),
                _Chip(label: chip, color: chipColor, tint: chipTint),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.all(AppSpacing.spaceMd),
            child: Row(
              children: [
                _Ring(
                  share: isDownloading ? download.progress : share,
                  isFinished: local?.isFinished ?? false,
                  color: accent,
                  isDownloading: isDownloading,
                ),
                const SizedBox(width: AppSpacing.spaceMd),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (isLocked)
                        const Text(
                          'Part of the one-time unlock. Free papers stay '
                          'open without an account.',
                          style: AppTypography.typeCaption,
                        )
                      else if (local != null) ...[
                        _Fact(
                          label: 'Time allowed',
                          value: formatDuration(
                            local.exam.durationSeconds ??
                                ExamPacingConfig.sessionTimeSeconds(total),
                          ),
                        ),
                        const SizedBox(height: AppSpacing.spaceXs),
                        _Fact(
                          label: local.isFinished ? 'Score' : 'Answered',
                          value: local.isFinished
                              ? '${local.correct} / ${local.total}'
                              : local.isStarted
                                  ? '${local.answered} / ${local.total}'
                                  : '–',
                        ),
                      ] else
                        Text(
                          hasFailed
                              ? download.failureText!
                              : 'Download this paper to practise it offline.',
                          style: AppTypography.typeCaption.copyWith(
                            color: hasFailed ? AppColors.colorError : null,
                          ),
                        ),
                      const SizedBox(height: AppSpacing.spaceMs),
                      action,
                      if (hasUpdate && !isDownloading) ...[
                        const SizedBox(height: AppSpacing.spaceXs),
                        AppButton(
                          label: 'Update',
                          icon: Icons.system_update_alt_rounded,
                          variant: AppButtonVariant.text,
                          isFullWidth: true,
                          isCompact: true,
                          onPressed: start,
                        ),
                      ],
                      if (local != null && hasFailed) ...[
                        const SizedBox(height: AppSpacing.spaceXs),
                        Text(
                          download.failureText!,
                          style: AppTypography.typeCaption
                              .copyWith(color: AppColors.colorError),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          if (share != null && share > 0)
            ExcludeSemantics(
              child: LinearProgressIndicator(
                value: share,
                minHeight: 4,
                color: local!.isFinished ? AppColors.colorSuccess : accent,
                backgroundColor: AppColors.colorSurfaceMuted,
              ),
            ),
        ],
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.color, required this.tint});

  final String label;
  final Color color;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: tint,
        borderRadius: BorderRadius.circular(AppRadius.radiusFull),
      ),
      child: Text(
        label,
        style: AppTypography.typeCaption.copyWith(
          fontWeight: FontWeight.w700,
          color: color,
          fontFeatures: AppTypography.tabularFigures,
        ),
      ),
    );
  }
}

/// A paper's share done (or right, once finished) as a ring with the number
/// in it; a download arrow before it is on the phone.
class _Ring extends StatelessWidget {
  const _Ring({
    required this.share,
    required this.isFinished,
    required this.color,
    required this.isDownloading,
  });

  final double? share;
  final bool isFinished;
  final Color color;
  final bool isDownloading;

  @override
  Widget build(BuildContext context) {
    final value = share;
    return SizedBox.square(
      dimension: 76,
      child: Stack(
        fit: StackFit.expand,
        children: [
          CircularProgressIndicator(
            value: isDownloading && (value ?? 0) == 0 ? null : (value ?? 0),
            strokeWidth: 7,
            strokeCap: StrokeCap.round,
            color: isFinished ? AppColors.colorSuccess : color,
            backgroundColor: AppColors.colorSurfaceMuted,
            semanticsLabel: isDownloading ? 'Downloading' : null,
          ),
          Center(
            child: value == null || isDownloading
                ? const Icon(
                    Icons.download_rounded,
                    color: AppColors.colorPrimary,
                  )
                : Text.rich(
                    TextSpan(
                      text: '${(value * 100).round()}',
                      style: AppTypography.typeHeading2.copyWith(
                        fontWeight: FontWeight.w700,
                        fontFeatures: AppTypography.tabularFigures,
                      ),
                      children: const [
                        TextSpan(text: '%', style: AppTypography.typeCaption),
                      ],
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}

class _Fact extends StatelessWidget {
  const _Fact({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppTypography.typeCaption,
          ),
        ),
        Text(
          value,
          style: AppTypography.typeBody.copyWith(
            fontWeight: FontWeight.w700,
            fontFeatures: AppTypography.tabularFigures,
          ),
        ),
      ],
    );
  }
}

enum _StartChoice { practice, startAgain, exam, results }

/// How to work through the paper: practice, or under exam conditions.
class _PaperStartSheet extends StatelessWidget {
  const _PaperStartSheet({required this.paper, required this.onChoose});

  final PaperProgress paper;
  final ValueChanged<_StartChoice> onChoose;

  @override
  Widget build(BuildContext context) {
    final minutes = ((paper.exam.durationSeconds ??
                ExamPacingConfig.sessionTimeSeconds(paper.total)) /
            60)
        .round();
    final inProgress = paper.isInProgress;

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(
          AppSpacing.screen,
          0,
          AppSpacing.screen,
          AppSpacing.screen,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${paper.subject.title} ${paper.exam.examYearEc}',
              style: AppTypography.typeHeading1,
            ),
            const SizedBox(height: AppSpacing.spaceXs),
            Text(
              paper.isFinished
                  ? '${paper.correct} of ${paper.total} correct'
                  : inProgress
                      ? '${paper.answered} of ${paper.total} answered'
                      : '${paper.total} questions',
              style: AppTypography.typeBody
                  .copyWith(color: AppColors.colorTextSecondary),
            ),
            const SizedBox(height: AppSpacing.screen),
            AppListCard(
              rows: [
                if (inProgress)
                  AppListRow(
                    leading: const AppIconBadge(icon: Icons.play_arrow_rounded),
                    title: 'Continue practice',
                    subtitle: 'Question ${paper.nextIndex! + 1} is next',
                    onTap: () => onChoose(_StartChoice.practice),
                  ),
                if (paper.isStarted)
                  AppListRow(
                    leading:
                        const AppIconBadge(icon: Icons.fact_check_outlined),
                    title: 'See results',
                    subtitle: paper.isFinished
                        ? 'Your answers and the explanations'
                        : 'Your answers so far',
                    onTap: () => onChoose(_StartChoice.results),
                  ),
                AppListRow(
                  leading: AppIconBadge(
                    icon: paper.isStarted
                        ? Icons.replay_rounded
                        : Icons.edit_outlined,
                  ),
                  title: paper.isStarted ? 'Start again' : 'Start practice',
                  subtitle: 'The answer and explanation after each question',
                  onTap: () => onChoose(
                    paper.isStarted
                        ? _StartChoice.startAgain
                        : _StartChoice.practice,
                  ),
                ),
                AppListRow(
                  leading: const AppIconBadge(icon: Icons.timer_outlined),
                  title: 'Timed exam',
                  subtitle: '$minutes minutes, answers at the end',
                  onTap: () => onChoose(_StartChoice.exam),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
