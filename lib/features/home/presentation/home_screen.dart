import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/tokens.dart';
import '../../../core/design/widgets/app_header.dart';
import '../../../core/design/widgets/app_card.dart';
import '../../../core/design/widgets/section_title.dart';
import '../../../core/design/widgets/status_message.dart';
import '../../../core/providers.dart';
import '../../entitlements/domain/models/subject_access.dart';
import '../../entitlements/domain/services/access_policy.dart';
import '../../practice/presentation/practice_launcher.dart';
import '../../progress/data/study_store.dart';
import '../../progress/domain/models/study_overview.dart';
import '../../subjects/domain/models/subject.dart';
import '../../subjects/presentation/subject_actions.dart';
import 'widgets/home_hero.dart';
import 'widgets/home_status_cards.dart';
import 'widgets/stats_row.dart';
import 'widgets/subject_preview_card.dart';

/// The launch tab: what to do next, then how it is going.
class HomeScreen extends ConsumerWidget {
  const HomeScreen({super.key, required this.onViewAll});

  /// Switches the shell to the Subjects tab.
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppColors.colorBackground,
      body: HeaderPage(
        header: const AppHeader.tab(),
        rise: false,
        child: AsyncView(
          value: ref.watch(preferredStreamIdProvider),
          onRetry: () => ref.invalidate(preferredStreamIdProvider),
          data: (streamId) => streamId == null
              ? const WelcomeMessage()
              : AsyncView(
                  value: ref.watch(studyOverviewProvider(streamId)),
                  onRetry: () =>
                      ref.invalidate(studyOverviewProvider(streamId)),
                  loading: const CardListSkeleton(height: 120),
                  data: (overview) => overview.subjects.isEmpty
                      ? const StatusMessage(
                          icon: Icons.library_books_outlined,
                          title: 'No subjects available',
                        )
                      : _HomeBody(
                          streamId: streamId,
                          overview: overview,
                          onViewAll: onViewAll,
                        ),
                ),
        ),
      ),
    );
  }
}

/// Shown while no stream is chosen.
class WelcomeMessage extends StatelessWidget {
  const WelcomeMessage({super.key});

  @override
  Widget build(BuildContext context) {
    return StatusMessage(
      icon: Icons.school_outlined,
      title: 'Welcome to EUEE Prep',
      message: 'Choose your stream to see its subjects and past papers.',
      actionLabel: 'Choose stream',
      onAction: () => openOnboarding(context),
    );
  }
}

class _HomeBody extends ConsumerWidget {
  const _HomeBody({
    required this.streamId,
    required this.overview,
    required this.onViewAll,
  });

  final int streamId;
  final StudyOverview overview;
  final VoidCallback onViewAll;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final isEntitled = ref.watch(streamAccessProvider(streamId)).valueOrNull ??
        !ref.watch(paymentsEnabledProvider);
    final mistakes = overview.mistakeQuestionIds.length;

    // Subjects being worked on come first; each keeps its place in the full
    // list, which decides whether it is open while the stream is locked.
    final places = {
      for (var i = 0; i < overview.subjects.length; i++)
        overview.subjects[i].id: i,
    };
    final papers = ref.watch(subjectAccessProvider(streamId));
    final access =
        papers?.values.any((a) => a.locked > 0) ?? false ? papers : null;
    int lockedLast(Subject s) => access?[s.slug]?.isLocked ?? false ? 1 : 0;
    final preview = [...overview.subjects]..sort((a, b) {
        final byLock = lockedLast(a).compareTo(lockedLast(b));
        if (byLock != 0) return byLock;
        final byAnswers = (overview.stats[b.id]?.answeredCount ?? 0)
            .compareTo(overview.stats[a.id]?.answeredCount ?? 0);
        return byAnswers != 0
            ? byAnswers
            : places[a.id]!.compareTo(places[b.id]!);
      });

    return ListView(
      padding: const EdgeInsets.only(bottom: AppSpacing.spaceLg),
      children: [
        // The header's navy runs on behind the hero and scrolls away with it.
        Container(
          decoration: const BoxDecoration(
            color: AppColors.colorPrimary,
            borderRadius: BorderRadius.vertical(
              bottom: Radius.circular(AppRadius.radiusLg + 8),
            ),
          ),
          padding: const EdgeInsets.fromLTRB(
            AppSpacing.screen,
            0,
            AppSpacing.screen,
            AppSpacing.screen,
          ),
          child: _hero(context, ref, access),
        ),
        const SizedBox(height: AppSpacing.spaceMd),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: AppSpacing.screen),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (overview.questionsAnswered > 0) ...[
                StatsRow(
                  questionsAnswered: overview.questionsAnswered,
                  accuracy: overview.accuracy,
                  papersStarted: overview.papersStarted,
                ),
                const SizedBox(height: AppSpacing.spaceMs),
              ],
              if (mistakes > 0)
                AppCard(
                  padding: EdgeInsets.zero,
                  child: AppListRow(
                    leading: const AppIconBadge(
                      icon: Icons.replay_rounded,
                      color: AppColors.colorWarning,
                      tint: AppColors.colorAccentTint,
                    ),
                    title: 'Practise your mistakes',
                    subtitle: mistakes == 1
                        ? '1 question to get right'
                        : '$mistakes questions to get right',
                    onTap: () => openMistakes(context, ref, overview),
                  ),
                ),
              const SizedBox(height: AppSpacing.spaceSm),
              SectionTitle(
                title: 'Your subjects',
                actionLabel: 'View all',
                onAction: onViewAll,
              ),
              SubjectPreviewCard(
                subjects: preview.take(3).toList(),
                stats: overview.stats,
                access: access,
                publishedCounts:
                    ref.watch(publishedPaperCountsProvider(streamId)),
                onSubjectTap: (subject) => openSubject(
                  context,
                  ref,
                  subject: subject,
                  hasAccess: AccessPolicy.isOpen(
                    index: places[subject.id]!,
                    isEntitled: isEntitled,
                  ),
                  streamId: streamId,
                ),
              ),
              if (!isEntitled) ...[
                const SizedBox(height: AppSpacing.spaceMs),
                UnlockBar(onTap: () => openUnlock(context, ref, streamId)),
              ],
              if (overview.papers.isNotEmpty) ...[
                const SizedBox(height: AppSpacing.screen),
                OfflineReadyRow(paperCount: overview.papers.length),
              ],
            ],
          ),
        ),
      ],
    );
  }

  Widget _hero(
    BuildContext context,
    WidgetRef ref,
    Map<String, SubjectAccess>? access,
  ) {
    final draft = ref.watch(examDraftProvider).valueOrNull;
    final examPaper = draft == null
        ? null
        : overview.papers.where((p) => p.exam.id == draft.examId).firstOrNull;
    if (draft != null && examPaper != null) {
      return _examHero(context, ref, draft, examPaper);
    }

    final paper = overview.paperToContinue;
    if (paper != null) {
      return ContinueStudyingCard(
        paper: paper,
        onContinue: () => openPaperPractice(context, ref, paper),
      );
    }
    final free = [
      for (final subject in overview.subjects)
        if (access?[subject.slug]?.isTrial ?? false) subject.title,
    ];
    if (overview.papersStarted == 0 && free.isNotEmpty) {
      return HomeHero(
        title: 'Try a whole paper free',
        message: '${free.join(' and ')} ${free.length == 1 ? 'has' : 'have'} '
            'a free paper, with an explanation for every answer.',
        actionLabel: 'Choose a subject',
        onAction: onViewAll,
      );
    }
    return HomeHero(
      title: overview.papersStarted == 0
          ? 'Start with a past paper'
          : 'Pick your next paper',
      message: 'Real entrance exam questions, with an explanation for every '
          'answer.',
      actionLabel: 'Choose a subject',
      onAction: onViewAll,
    );
  }

  Widget _examHero(
    BuildContext context,
    WidgetRef ref,
    ExamDraft draft,
    PaperProgress paper,
  ) {
    final name = '${paper.subject.title} ${paper.exam.examYearEc}';
    final isOver = !draft.deadline.isAfter(clock.now());
    return HomeHero(
      title: '$name exam',
      message: isOver
          ? 'Time ran out while the app was closed. Your answers are kept.'
          : 'You left in the middle of this exam. The clock is still running.',
      actionLabel: isOver ? 'Hand in and see results' : 'Return to exam',
      onAction: () => openTimedExam(
        context,
        ref,
        exam: paper.exam,
        subjectName: paper.subject.title,
        draft: draft,
      ),
    );
  }
}
