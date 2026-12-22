import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/app_button.dart';
import '../../../core/design/tokens.dart';
import '../../../core/design/widgets/app_header.dart';
import '../../../core/design/widgets/app_card.dart';
import '../../../core/design/widgets/status_message.dart';
import '../../../core/providers.dart';
import '../../entitlements/domain/services/access_policy.dart';
import '../../home/presentation/home_screen.dart' show WelcomeMessage;
import '../../progress/domain/models/study_overview.dart';
import 'models/subject_ui_model.dart';
import 'subject_actions.dart';
import 'widgets/subject_card.dart';

/// The Subjects tab: every subject of the student's stream (Decision 029).
class SubjectListScreen extends ConsumerWidget {
  const SubjectListScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final streamId = ref.watch(preferredStreamIdProvider).valueOrNull;
    final stream = (ref.watch(allStreamsProvider).valueOrNull ?? const [])
        .where((s) => s.id == streamId)
        .firstOrNull;
    return Scaffold(
      backgroundColor: AppColors.colorBackground,
      body: HeaderPage(
        header: AppHeader(
          title: 'Subjects',
          subtitle: stream == null
              ? 'Past papers by subject'
              : '${streamDisplayName(stream.slug)}, past papers by subject',
        ),
        child: AsyncView(
          value: ref.watch(preferredStreamIdProvider),
          onRetry: () => ref.invalidate(preferredStreamIdProvider),
          data: (streamId) => streamId == null
              ? const WelcomeMessage()
              : AsyncView(
                  value: ref.watch(studyOverviewProvider(streamId)),
                  onRetry: () =>
                      ref.invalidate(studyOverviewProvider(streamId)),
                  loading: const CardListSkeleton(count: 6),
                  data: (overview) => overview.subjects.isEmpty
                      ? const StatusMessage(
                          icon: Icons.library_books_outlined,
                          title: 'No subjects available',
                        )
                      : _SubjectListView(
                          streamId: streamId,
                          overview: overview,
                        ),
                ),
        ),
      ),
    );
  }
}

class _SubjectListView extends ConsumerWidget {
  const _SubjectListView({required this.streamId, required this.overview});

  final int streamId;
  final StudyOverview overview;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final subjects = overview.subjects;
    final published = ref.watch(publishedPaperCountsProvider(streamId));
    final isEntitled = ref.watch(streamAccessProvider(streamId)).valueOrNull ??
        !ref.watch(paymentsEnabledProvider);
    final streamSlug = ref
        .watch(allStreamsProvider)
        .valueOrNull
        ?.where((s) => s.id == streamId)
        .firstOrNull
        ?.slug;

    final cards = <Widget>[];
    for (var i = 0; i < subjects.length; i++) {
      final subject = subjects[i];
      final stats = overview.stats[subject.id] ?? SubjectStats.empty;
      final isOpen = AccessPolicy.isOpen(index: i, isEntitled: isEntitled);
      cards
        ..add(
          SubjectCard(
            subject: SubjectUiModel(
              subjectId: subject.slug,
              name: subject.title,
              detail: paperCountText(stats, published?[subject.slug]),
              isOpen: isOpen,
              progress: stats.progress,
            ),
            onTap: () => openSubject(
              context,
              ref,
              subject: subject,
              hasAccess: isOpen,
              streamId: streamId,
            ),
          ),
        )
        ..add(const SizedBox(height: AppSpacing.spaceMs));
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.screen,
        AppSpacing.screen,
        AppSpacing.screen,
        AppSpacing.spaceLg,
      ),
      children: [
        ...cards,
        if (!isEntitled)
          _UnlockAllCard(
            streamName: streamSlug == null ? '' : streamDisplayName(streamSlug),
            onUnlock: () => openUnlock(context, ref, streamId),
          ),
      ],
    );
  }
}

/// Shown while the whole stream is locked.
class _UnlockAllCard extends StatelessWidget {
  const _UnlockAllCard({required this.streamName, required this.onUnlock});

  final String streamName;
  final VoidCallback onUnlock;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      color: AppColors.colorTint,
      borderColor: AppColors.colorTint,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Unlock all subjects', style: AppTypography.typeHeading3),
          const SizedBox(height: AppSpacing.spaceXs),
          Text(
            'One payment opens every $streamName paper.',
            style: AppTypography.typeBody
                .copyWith(color: AppColors.colorTextSecondary),
          ),
          const SizedBox(height: AppSpacing.spaceMd),
          AppButton(label: 'View options', onPressed: onUnlock),
        ],
      ),
    );
  }
}
