import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../../entitlements/presentation/payment_submission_flow.dart';
import '../../progress/domain/models/study_overview.dart';
import '../../streams/presentation/onboarding_screen.dart';
import '../domain/models/subject.dart';
import 'subject_detail_screen.dart';

/// "5 papers, 2 downloaded": what a subject holds. [published] is null while
/// the list of papers on offer isn't known.
String paperCountText(SubjectStats stats, int? published) {
  final downloaded = stats.paperCount;
  if (published == null) {
    return downloaded == 0
        ? 'No papers downloaded'
        : '$downloaded ${downloaded == 1 ? 'paper' : 'papers'} downloaded';
  }
  final total = published > downloaded ? published : downloaded;
  if (total == 0) return 'No papers yet';
  final papers = '$total ${total == 1 ? 'paper' : 'papers'}';
  if (downloaded == 0) return papers;
  return downloaded == total
      ? '$papers, downloaded'
      : '$papers, $downloaded downloaded';
}

void openOnboarding(BuildContext context) => Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const OnboardingScreen()),
    );

/// Opens a subject, or the payment flow when it is locked (Decision 012/013).
///
/// [hasAccess] is the row's own answer — entitled stream, or a free-sample
/// row while it is locked (see [AccessPolicy]) — not the stream-level
/// entitlement flag.
Future<void> openSubject(
  BuildContext context,
  WidgetRef ref, {
  required Subject subject,
  required bool hasAccess,
  required int streamId,
}) async {
  if (!hasAccess) return openUnlock(context, ref, streamId);
  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (context) => SubjectDetailScreen(
        subjectId: subject.id,
        subjectName: subject.title,
        subjectSlug: subject.slug,
        streamId: streamId,
      ),
    ),
  );
}

/// Opens the payment flow for a stream.
Future<void> openUnlock(
  BuildContext context,
  WidgetRef ref,
  int streamId,
) async {
  final streams = await ref.read(streamRepositoryProvider).getAll();
  final slug = streams.where((s) => s.id == streamId).firstOrNull?.slug ?? '';
  if (!context.mounted) return;

  await Navigator.of(context).push(
    MaterialPageRoute<void>(
      builder: (_) => PaymentSubmissionFlow(
        streamName: streamDisplayName(slug),
        onFlowComplete: () {
          if (!context.mounted) return;
          Navigator.of(context).pop();
          ref.invalidate(activeEntitlementForStreamProvider(streamId));
        },
      ),
    ),
  );
}
