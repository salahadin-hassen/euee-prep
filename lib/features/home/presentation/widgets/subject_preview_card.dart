import 'package:flutter/material.dart';

import '../../../../core/design/subject_palette.dart';
import '../../../../core/design/tokens.dart';
import '../../../../core/design/widgets/access_marks.dart';
import '../../../../core/design/widgets/app_card.dart';
import '../../../../core/design/widgets/progress_bar.dart';
import '../../../../core/design/widgets/subject_icon_tile.dart';
import '../../../entitlements/domain/models/subject_access.dart';
import '../../../progress/domain/models/study_overview.dart';
import '../../../subjects/domain/models/subject.dart';
import '../../../subjects/presentation/subject_actions.dart';

/// A few subjects on one card, the ones being worked on first.
class SubjectPreviewCard extends StatelessWidget {
  const SubjectPreviewCard({
    super.key,
    required this.subjects,
    required this.stats,
    required this.publishedCounts,
    required this.onSubjectTap,
    this.access,
  });

  final List<Subject> subjects;
  final Map<int, SubjectStats> stats;

  /// Papers on offer by subject slug, or null while unknown.
  final Map<String, int>? publishedCounts;
  final ValueChanged<Subject> onSubjectTap;

  /// Set while some papers are locked, by subject slug.
  final Map<String, SubjectAccess>? access;

  @override
  Widget build(BuildContext context) {
    return AppListCard(
      rows: [
        for (final subject in subjects) _row(subject),
      ],
    );
  }

  Widget _row(Subject subject) {
    final s = stats[subject.id] ?? SubjectStats.empty;
    final papers = access?[subject.slug];
    final isLocked = papers?.isLocked ?? false;
    final started = s.answeredCount > 0 && !isLocked;
    final row = InkWell(
      onTap: () => onSubjectTap(subject),
      child: Padding(
        padding: const EdgeInsets.all(AppSpacing.spaceMd),
        child: Row(
          children: [
            SubjectIconTile(slug: subject.slug, locked: isLocked),
            const SizedBox(width: AppSpacing.spaceMs),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    subject.title,
                    style: AppTypography.typeBody.copyWith(
                      fontWeight: FontWeight.w600,
                      color: isLocked ? AppColors.colorTextSecondary : null,
                    ),
                  ),
                  Text(
                    started
                        ? '${s.answeredCount} of ${s.questionCount} questions'
                        : papers?.text ??
                            paperCountText(s, publishedCounts?[subject.slug]),
                    style: AppTypography.typeCaption,
                  ),
                  if (started) ...[
                    const SizedBox(height: AppSpacing.spaceSm),
                    ProgressBar(
                      progress: s.progress ?? 0,
                      fillColor: SubjectPalette.accentOf(subject.slug),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.spaceSm),
            if (isLocked)
              const LockMark()
            else
              const Icon(
                Icons.chevron_right_rounded,
                color: AppColors.colorOutline,
              ),
          ],
        ),
      ),
    );
    return isLocked
        ? Material(color: AppColors.colorSurfaceMuted, child: row)
        : row;
  }
}
