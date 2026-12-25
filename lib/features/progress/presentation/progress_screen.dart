import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/subject_palette.dart';
import '../../../core/design/tokens.dart';
import '../../../core/design/widgets/app_header.dart';
import '../../../core/design/widgets/app_card.dart';
import '../../../core/design/widgets/progress_bar.dart';
import '../../../core/design/widgets/section_title.dart';
import '../../../core/design/widgets/status_message.dart';
import '../../../core/design/widgets/subject_icon_tile.dart';
import '../../../core/providers.dart';
import '../../home/presentation/home_screen.dart' show WelcomeMessage;
import '../../practice/presentation/practice_launcher.dart';
import '../../subjects/domain/models/subject.dart';
import '../domain/models/study_overview.dart';
import 'paper_results_screen.dart';
import 'saved_questions_screen.dart';
import 'widgets/weekly_trend.dart';

/// The Progress tab: how well each subject is going, what to revise and the
/// papers done so far. Worked out from the student's own answers.
class ProgressScreen extends ConsumerWidget {
  const ProgressScreen({super.key, required this.onChooseSubject});

  /// Switches the shell to the Subjects tab.
  final VoidCallback onChooseSubject;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppColors.colorBackground,
      body: HeaderPage(
        header: const AppHeader.tab(),
        child: AsyncView(
          value: ref.watch(preferredStreamIdProvider),
          onRetry: () => ref.invalidate(preferredStreamIdProvider),
          data: (streamId) => streamId == null
              ? const WelcomeMessage()
              : AsyncView(
                  value: ref.watch(studyOverviewProvider(streamId)),
                  onRetry: () =>
                      ref.invalidate(studyOverviewProvider(streamId)),
                  loading: const CardListSkeleton(),
                  data: (overview) => _ProgressBody(
                    streamId: streamId,
                    overview: overview,
                    onChooseSubject: onChooseSubject,
                  ),
                ),
        ),
      ),
    );
  }
}

class _ProgressBody extends ConsumerWidget {
  const _ProgressBody({
    required this.streamId,
    required this.overview,
    required this.onChooseSubject,
  });

  /// Papers shown here; the rest are behind "See all".
  static const _paperPreview = 2;

  final int streamId;
  final StudyOverview overview;
  final VoidCallback onChooseSubject;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final savedIds =
        ref.watch(savedQuestionIdsProvider).valueOrNull ?? const [];
    final inStream = {
      for (final paper in overview.papers) ...paper.exam.questionIds,
    };
    final saved = savedIds.where(inStream.contains).length;
    final answered = overview.questionsAnswered;

    if (answered == 0 && saved == 0) {
      return StatusMessage(
        icon: Icons.insights_rounded,
        title: 'Nothing to show yet',
        message: 'Answer a few questions and you will see your strong and '
            'weak subjects here.',
        actionLabel: 'Choose a subject',
        onAction: onChooseSubject,
      );
    }

    final mistakes = overview.mistakeQuestionIds.length;
    final practised = [
      for (final subject in overview.subjects)
        if ((overview.stats[subject.id]?.answeredCount ?? 0) > 0)
          (subject, overview.stats[subject.id]!),
    ]..sort((a, b) => a.$2.accuracy!.compareTo(b.$2.accuracy!));

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.screen,
        AppSpacing.screen,
        AppSpacing.spaceLg,
      ),
      children: [
        if (answered > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: AppSpacing.spaceMs),
            child: Text(
              '${overview.questionsCorrect} of $answered '
              '${answered == 1 ? 'question' : 'questions'} right',
              style: AppTypography.typeHeading3,
            ),
          ),
        if (WeeklyTrend.hasTrend(overview.weeks)) ...[
          WeeklyTrend(weeks: overview.weeks),
          const SizedBox(height: AppSpacing.spaceMs),
        ],
        AppListCard(
          rows: [
            AppListRow(
              leading: const AppIconBadge(
                icon: Icons.replay_rounded,
                color: AppColors.colorWarning,
                tint: AppColors.colorAccentTint,
              ),
              title: 'Practise your mistakes',
              subtitle: mistakes == 0
                  ? 'None left to practise'
                  : mistakes == 1
                      ? '1 question to get right'
                      : '$mistakes questions to get right',
              onTap: mistakes == 0
                  ? null
                  : () => openMistakes(context, ref, overview),
            ),
            AppListRow(
              leading: const AppIconBadge(
                icon: Icons.bookmark_rounded,
                color: AppColors.colorWarning,
                tint: AppColors.colorAccentTint,
              ),
              title: 'Saved questions',
              subtitle: saved == 0
                  ? 'Tap the bookmark on a question to keep it here'
                  : saved == 1
                      ? '1 question'
                      : '$saved questions',
              onTap: saved == 0
                  ? null
                  : () => Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) =>
                              SavedQuestionsScreen(overview: overview),
                        ),
                      ),
            ),
          ],
        ),
        if (practised.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.spaceMs),
          SectionTitle(
            title: practised.length == 1
                ? 'By subject'
                : 'By subject, weakest first',
          ),
          AppListCard(
            rows: [
              for (final (subject, stats) in practised)
                _SubjectRow(
                  subject: subject,
                  stats: stats,
                  mistakes: overview.mistakesBySubject[subject.id]?.length ?? 0,
                  onTap: () =>
                      openMistakes(context, ref, overview, subject: subject),
                ),
            ],
          ),
        ],
        if (overview.papersStarted > 0) ...[
          const SizedBox(height: AppSpacing.spaceMs),
          SectionTitle(
            title: overview.papersStarted > _paperPreview
                ? 'Latest papers'
                : 'Your papers',
            actionLabel: overview.papersStarted > _paperPreview
                ? 'See all ${overview.papersStarted}'
                : null,
            onAction: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => PaperResultsScreen(streamId: streamId),
              ),
            ),
          ),
          for (final paper in overview.recentPapers.take(_paperPreview)) ...[
            PaperResultCard(paper: paper),
            const SizedBox(height: AppSpacing.spaceMs),
          ],
        ],
      ],
    );
  }
}

/// How a subject is going. Tapping it practises that subject's mistakes.
class _SubjectRow extends StatelessWidget {
  const _SubjectRow({
    required this.subject,
    required this.stats,
    required this.mistakes,
    required this.onTap,
  });

  final Subject subject;
  final SubjectStats stats;
  final int mistakes;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final right = '${stats.correctCount} of ${stats.answeredCount} right';
    return InkWell(
      onTap: mistakes == 0 ? null : onTap,
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.spaceMd),
        child: Row(
          children: [
            SubjectIconTile(slug: subject.slug),
            const SizedBox(width: AppSpacing.spaceMs),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          subject.title,
                          style: AppTypography.typeBody.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        '${(stats.accuracy! * 100).round()}%',
                        style: AppTypography.typeHeading3,
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  ProgressBar(
                    progress: stats.accuracy!,
                    fillColor: SubjectPalette.accentOf(subject.slug),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    mistakes == 0
                        ? '$right, no mistakes left'
                        : '$right, practise $mistakes '
                            '${mistakes == 1 ? 'mistake' : 'mistakes'}',
                    style: AppTypography.typeCaption,
                  ),
                ],
              ),
            ),
            if (mistakes > 0) ...[
              const SizedBox(width: AppSpacing.spaceSm),
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.colorOutline,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
