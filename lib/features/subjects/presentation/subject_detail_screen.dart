import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/app_button.dart';
import '../../../core/design/subject_palette.dart';
import '../../../core/design/tokens.dart';
import '../../../core/design/widgets/app_card.dart';
import '../../../core/design/widgets/status_message.dart';
import '../../../core/design/widgets/subject_icon_tile.dart';
import '../../../core/providers.dart';
import '../../exams/domain/models/published_paper.dart';
import '../../exams/presentation/paper_download_controller.dart';
import '../../practice/presentation/models/practice_models.dart';
import '../../practice/presentation/practice_launcher.dart';
import '../../progress/domain/models/study_overview.dart';
import 'subject_actions.dart';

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
      appBar: AppBar(
        backgroundColor: AppColors.colorBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          tooltip: 'Back',
          onPressed: () => Navigator.of(context).maybePop(),
        ),
      ),
      body: SafeArea(
        top: false,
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
}

class _PaperList extends ConsumerWidget {
  const _PaperList({
    required this.rows,
    required this.subjectName,
    required this.subjectSlug,
    required this.stats,
    required this.publishedCount,
    required this.isListMissing,
    required this.onRetryList,
  });

  final List<_PaperRow> rows;
  final String subjectName;
  final String subjectSlug;
  final SubjectStats stats;
  final int? publishedCount;
  final bool isListMissing;
  final VoidCallback? onRetryList;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final download = ref.watch(paperDownloadControllerProvider);
    final controller = ref.read(paperDownloadControllerProvider.notifier);
    final waiting = [
      for (final row in rows)
        if (row.local == null) row.availability!.paper,
    ];
    final accuracy = stats.accuracy;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        0,
        AppSpacing.screen,
        AppSpacing.spaceLg,
      ),
      children: [
        Row(
          children: [
            SubjectIconTile(slug: subjectSlug, size: 56),
            const SizedBox(width: AppSpacing.spaceMd),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(subjectName, style: AppTypography.typeHeading1),
                  const SizedBox(height: 2),
                  Text(
                    [
                      paperCountText(stats, publishedCount),
                      if (accuracy != null)
                        '${(accuracy * 100).round()}% right',
                    ].join(', '),
                    style: AppTypography.typeBody
                        .copyWith(color: AppColors.colorTextSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.screen),
        if (waiting.length > 1) ...[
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
        for (final row in rows) ...[
          _PaperCard(
            row: row,
            subjectName: subjectName,
            subjectSlug: subjectSlug,
            download: download,
            onDownload: () => controller.download(row.availability!.paper),
            onOpen: () => _showStartSheet(context, ref, row.local!),
          ),
          const SizedBox(height: AppSpacing.spaceMs),
        ],
        if (isListMissing)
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
                onPressed: onRetryList,
                child: const Text('Try again'),
              ),
            ),
          ),
      ],
    );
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

class _PaperCard extends StatelessWidget {
  const _PaperCard({
    required this.row,
    required this.subjectName,
    required this.subjectSlug,
    required this.download,
    required this.onDownload,
    required this.onOpen,
  });

  final _PaperRow row;
  final String subjectName;
  final String subjectSlug;
  final PaperDownloadState download;
  final VoidCallback onDownload;
  final VoidCallback onOpen;

  String _detail(bool isWaiting) {
    final local = row.local;
    if (local == null) {
      final paper = row.availability!.paper;
      return isWaiting
          ? 'Waiting to download'
          : '${paper.questionCount} questions, ${formatSize(paper.sizeBytes)}';
    }
    if (!local.isStarted) return '${local.total} questions';
    if (local.isInProgress) {
      return '${local.answered} of ${local.total} answered';
    }
    return '${local.correct} of ${local.total} correct';
  }

  @override
  Widget build(BuildContext context) {
    final local = row.local;
    final versionId = row.availability?.paper.packVersionId;
    final isThis =
        versionId != null && download.paper?.packVersionId == versionId;
    final isDownloading = isThis && download.isDownloading;
    final hasFailed = isThis && download.phase == PaperDownloadPhase.failed;
    final isWaiting = download.queued.contains(versionId);
    // One download at a time: the other buttons wait for it.
    final start = download.isDownloading ? null : onDownload;

    final Widget action;
    if (isDownloading) {
      action = SizedBox.square(
        dimension: 28,
        child: CircularProgressIndicator(
          // Unknown until the first bytes arrive.
          value: (download.progress ?? 0) == 0 ? null : download.progress,
          strokeWidth: 3,
          color: AppColors.colorSecondary,
          backgroundColor: AppColors.colorBorder,
          semanticsLabel: 'Downloading',
        ),
      );
    } else if (hasFailed) {
      action = AppButton(
        label: 'Retry',
        isCompact: true,
        variant: AppButtonVariant.tonal,
        onPressed: start,
      );
    } else if (row.availability?.state == PaperInstallState.updateAvailable) {
      action = AppButton(
        label: 'Update',
        isCompact: true,
        variant: AppButtonVariant.tonal,
        onPressed: start,
      );
    } else if (local == null) {
      action = AppButton(
        label: 'Download',
        isCompact: true,
        variant: AppButtonVariant.tonal,
        onPressed: start,
      );
    } else {
      action = AppButton(
        label: 'Open',
        isCompact: true,
        variant: AppButtonVariant.secondary,
        onPressed: onOpen,
      );
    }

    return AppCard(
      onTap: local == null ? null : onOpen,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$subjectName ${row.year}',
                      style: AppTypography.typeHeading3,
                    ),
                    Text(
                      _detail(isWaiting),
                      style: AppTypography.typeCaption,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: AppSpacing.spaceMs),
              action,
            ],
          ),
          if (hasFailed) ...[
            const SizedBox(height: AppSpacing.spaceSm),
            Text(
              download.failureText!,
              style: AppTypography.typeCaption
                  .copyWith(color: AppColors.colorError),
            ),
          ],
          if (local != null && local.isStarted) ...[
            const SizedBox(height: AppSpacing.spaceMs),
            _Share(paper: local, color: SubjectPalette.accentOf(subjectSlug)),
          ],
        ],
      ),
    );
  }
}

/// How much of a paper is done, or how much of a finished one was right.
class _Share extends StatelessWidget {
  const _Share({required this.paper, required this.color});

  final PaperProgress paper;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final share = paper.isFinished
        ? paper.correct / paper.total
        : paper.answered / paper.total;
    return ExcludeSemantics(
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppRadius.radiusFull),
        child: LinearProgressIndicator(
          value: share,
          minHeight: 6,
          color: paper.isFinished ? AppColors.colorSuccess : color,
          backgroundColor: AppColors.colorBorder,
        ),
      ),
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
