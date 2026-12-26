import 'package:flutter/material.dart';

import '../../../../core/design/app_button.dart';
import '../../../../core/design/tokens.dart';
import '../../../../core/design/widgets/app_card.dart';
import '../../../../core/design/widgets/progress_bar.dart';
import '../../domain/models/chapter_index.dart';

/// Textbook units on one card: grade, unit, how many questions, how far.
class UnitListCard extends StatelessWidget {
  const UnitListCard({
    super.key,
    required this.units,
    required this.accent,
    required this.isAnswered,
    required this.onOpen,
    required this.hasNote,
    required this.onReadNote,
  });

  final List<UnitQuestions> units;
  final Color accent;
  final bool Function(int questionId) isAnswered;
  final ValueChanged<UnitQuestions> onOpen;
  final bool Function(TextbookUnit unit) hasNote;
  final ValueChanged<UnitQuestions> onReadNote;

  @override
  Widget build(BuildContext context) {
    return AppListCard(
      rows: [
        for (final unit in units)
          _UnitRow(
            unit: unit,
            answered: unit.questionIds.where(isAnswered).length,
            accent: accent,
            onTap: unit.count == 0 ? null : () => onOpen(unit),
            onReadNote: unit.unit != null && hasNote(unit.unit!)
                ? () => onReadNote(unit)
                : null,
          ),
      ],
    );
  }
}

/// "Grade 12, Unit 2" or, without a unit, what those questions are.
String unitName(TextbookUnit? unit) => unit == null
    ? 'Not in the new textbooks'
    : 'Grade ${unit.grade}, Unit ${unit.number}';

class _UnitRow extends StatelessWidget {
  const _UnitRow({
    required this.unit,
    required this.answered,
    required this.accent,
    required this.onTap,
    required this.onReadNote,
  });

  final UnitQuestions unit;
  final int answered;
  final Color accent;
  final VoidCallback? onTap;

  /// Null when the unit has no note.
  final VoidCallback? onReadNote;

  @override
  Widget build(BuildContext context) {
    final book = unit.unit;
    final isEmpty = unit.count == 0;
    final questions =
        unit.count == 1 ? '1 question' : '${unit.count} questions';
    final count = isEmpty
        ? 'No questions yet'
        : answered == 0
            ? questions
            : '$answered of $questions';
    final row = Semantics(
      button: onTap != null,
      onTap: onTap,
      label: '${unitName(book)}, ${book?.title ?? 'older topics'}, $count',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: AppSpacing.spaceMd,
            vertical: 14,
          ),
          child: Row(
            children: [
              GradeBadge(grade: book?.grade, isMuted: isEmpty),
              const SizedBox(width: AppSpacing.spaceMs),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      book == null
                          ? 'Older topics'
                          : book.sameAsGrade == null
                              ? 'Unit ${book.number}'
                              : 'Unit ${book.number}, also in '
                                  'Grade ${book.sameAsGrade}',
                      style: AppTypography.typeCaption,
                    ),
                    Text(
                      book?.title ?? 'Not in the new textbooks',
                      style: AppTypography.typeBody.copyWith(
                        height: 1.3,
                        fontWeight: FontWeight.w600,
                        color: isEmpty ? AppColors.colorTextSecondary : null,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.spaceXs),
                    Text(count, style: AppTypography.typeCaption),
                    if (answered > 0) ...[
                      const SizedBox(height: AppSpacing.spaceSm),
                      ProgressBar(
                        progress: answered / unit.count,
                        fillColor: accent,
                      ),
                    ],
                  ],
                ),
              ),
              if (onTap != null) ...[
                const SizedBox(width: AppSpacing.spaceSm),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: AppColors.colorOutline,
                ),
              ],
            ],
          ),
        ),
      ),
    );
    if (onReadNote == null) return row;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        row,
        Padding(
          // Under the unit's title.
          padding: const EdgeInsets.only(
            left: AppSpacing.spaceMd + GradeBadge.size + AppSpacing.spaceMs,
            bottom: AppSpacing.spaceMs,
          ),
          child: AppButton(
            label: 'Read note',
            icon: Icons.menu_book_rounded,
            variant: AppButtonVariant.tonal,
            isCompact: true,
            onPressed: onReadNote,
          ),
        ),
      ],
    );
  }
}

/// The grade in a circle, darker the higher it is.
class GradeBadge extends StatelessWidget {
  const GradeBadge({super.key, required this.grade, this.isMuted = false});

  static const double size = 44;

  /// Null for questions outside the textbooks.
  final int? grade;
  final bool isMuted;

  @override
  Widget build(BuildContext context) {
    final (fill, ink) = isMuted
        ? (AppColors.colorSurfaceMuted, AppColors.colorTextSecondary)
        : switch (grade) {
            12 => (AppColors.colorPrimary, AppColors.colorSurface),
            11 => (AppColors.colorSecondary, AppColors.colorSurface),
            10 => (AppColors.colorTrend, AppColors.colorPrimary),
            9 => (AppColors.colorTint, AppColors.colorPrimary),
            _ => (AppColors.colorSurfaceMuted, AppColors.colorTextSecondary),
          };
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: fill, shape: BoxShape.circle),
      child: grade == null
          ? Icon(Icons.history_rounded,
              size: AppIconSize.iconSizeMd, color: ink)
          : Text(
              '$grade',
              textScaler: TextScaler.noScaling,
              style: AppTypography.typeHeading3
                  .copyWith(color: ink, fontWeight: FontWeight.w700),
            ),
    );
  }
}
