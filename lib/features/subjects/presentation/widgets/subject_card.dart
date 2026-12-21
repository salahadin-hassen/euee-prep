import 'package:flutter/material.dart';

import '../../../../core/design/subject_palette.dart';
import '../../../../core/design/tokens.dart';
import '../../../../core/design/widgets/app_card.dart';
import '../../../../core/design/widgets/progress_bar.dart';
import '../../../../core/design/widgets/subject_icon_tile.dart';
import '../models/subject_ui_model.dart';

/// One subject on the Subjects tab.
class SubjectCard extends StatelessWidget {
  const SubjectCard({
    super.key,
    required this.subject,
    required this.onTap,
  });

  final SubjectUiModel subject;
  final VoidCallback onTap;

  String get _semanticLabel {
    if (!subject.isOpen) {
      return '${subject.name}, locked. Double tap to unlock.';
    }
    final progress = subject.progress;
    if (progress != null && progress > 0) {
      final percent = (progress * 100).round();
      return '${subject.name}, $percent percent complete. Double tap to open.';
    }
    return '${subject.name}. Double tap to open.';
  }

  @override
  Widget build(BuildContext context) {
    final isOpen = subject.isOpen;
    final progress = subject.progress ?? 0;

    return Semantics(
      label: _semanticLabel,
      button: true,
      excludeSemantics: true,
      onTap: onTap,
      child: AppCard(
        onTap: onTap,
        color: isOpen ? AppColors.colorSurface : AppColors.colorSurfaceMuted,
        child: Row(
          children: [
            SubjectIconTile(
              slug: subject.subjectId,
              size: 48,
              locked: !isOpen,
            ),
            const SizedBox(width: AppSpacing.spaceMd),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    subject.name,
                    style: AppTypography.typeHeading3.copyWith(
                      color: isOpen ? null : AppColors.colorTextSecondary,
                    ),
                  ),
                  Text(subject.detail, style: AppTypography.typeCaption),
                  if (isOpen && progress > 0) ...[
                    const SizedBox(height: AppSpacing.spaceSm),
                    ProgressBar(
                      progress: progress,
                      fillColor: SubjectPalette.accentOf(subject.subjectId),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.spaceSm),
            Icon(
              isOpen ? Icons.chevron_right_rounded : Icons.lock_outline,
              color: AppColors.colorOutline,
            ),
          ],
        ),
      ),
    );
  }
}
