import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/tokens.dart';
import '../../../core/design/widgets/answer_bubble.dart';
import '../../../core/design/widgets/app_card.dart';
import '../../../core/design/widgets/app_header.dart';
import '../../../core/design/widgets/status_message.dart';
import '../../../core/providers.dart';
import '../../practice/presentation/practice_launcher.dart';
import '../domain/models/study_overview.dart';

/// Every started paper, the one worked on last first.
class PaperResultsScreen extends ConsumerWidget {
  const PaperResultsScreen({super.key, required this.streamId});

  final int streamId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppColors.colorBackground,
      body: HeaderPage(
        header: const AppHeader(
          title: 'Your papers',
          leading: HeaderLeading.back,
        ),
        child: AsyncView(
          value: ref.watch(studyOverviewProvider(streamId)),
          onRetry: () => ref.invalidate(studyOverviewProvider(streamId)),
          loading: const CardListSkeleton(),
          data: (overview) {
            final papers = overview.recentPapers;
            return ListView.separated(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.screen,
                AppSpacing.screen,
                AppSpacing.spaceLg,
              ),
              itemCount: papers.length,
              separatorBuilder: (_, __) =>
                  const SizedBox(height: AppSpacing.spaceMs),
              itemBuilder: (_, i) => PaperResultCard(paper: papers[i]),
            );
          },
        ),
      ),
    );
  }
}

/// A started paper as its marked answer sheet.
class PaperResultCard extends ConsumerWidget {
  const PaperResultCard({super.key, required this.paper});

  final PaperProgress paper;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return AppCard(
      onTap: () => openPaperResults(context, ref, paper),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Side by side, or on two lines at large text sizes.
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: AppSpacing.spaceSm,
              children: [
                Text(
                  '${paper.subject.title} ${paper.exam.examYearEc}',
                  style: AppTypography.typeHeading3,
                ),
                Text(
                  paper.isFinished
                      ? '${paper.correct} of ${paper.total}'
                      : '${paper.answered} of ${paper.total} answered',
                  style: AppTypography.typeCaption,
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.spaceMs),
          AnswerSheetMap(
            maxDot: 10,
            states: [
              for (final id in paper.exam.questionIds)
                switch (paper.answers[id]?.isCorrect) {
                  true => BubbleState.correct,
                  false => BubbleState.missed,
                  null => BubbleState.empty,
                },
            ],
          ),
        ],
      ),
    );
  }
}
