import 'package:flutter/material.dart';

import '../../../../core/design/tokens.dart';
import '../../../../core/design/widgets/app_card.dart';
import '../../domain/models/study_overview.dart';

/// The share of answers right, week by week, as columns on one scale from 0
/// to 100%. Weeks with too few answers to judge show a dash.
class WeeklyTrend extends StatelessWidget {
  const WeeklyTrend({super.key, required this.weeks});

  /// Oldest first.
  final List<StudyWeek> weeks;

  static const _height = 88.0;

  /// One week alone is not a trend.
  static bool hasTrend(List<StudyWeek> weeks) =>
      weeks.where((w) => w.accuracy != null).length >= 2;

  static int _percent(StudyWeek week) => (week.accuracy! * 100).round();

  static String _name(int weeksAgo) => switch (weeksAgo) {
        0 => 'This week',
        1 => 'Last week',
        _ => '$weeksAgo weeks ago',
      };

  @override
  Widget build(BuildContext context) {
    final judged = weeks.where((w) => w.accuracy != null).toList();
    final latest = judged.last;
    final before = judged[judged.length - 2];
    final change = _percent(latest) - _percent(before);
    final points = change.abs() == 1 ? 'point' : 'points';
    final than = before.weeksAgo == latest.weeksAgo + 1
        ? 'the week before'
        : _name(before.weeksAgo).toLowerCase();
    final summary = switch (change) {
      > 0 => 'Up $change $points on $than',
      < 0 => 'Down ${-change} $points on $than',
      _ => 'The same as $than',
    };
    final shown = weeks.skipWhile((w) => w.accuracy == null).toList();

    return AppCard(
      child: Semantics(
        label: [
          '$summary.',
          for (final week in shown)
            '${_name(week.weeksAgo)}, '
                '${week.accuracy == null ? 'too few answers' : '${_percent(week)}% right'}.',
        ].join(' '),
        excludeSemantics: true,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${_name(latest.weeksAgo)}: ${_percent(latest)}% right',
              style: AppTypography.typeHeading3,
            ),
            const SizedBox(height: 2),
            Text(summary, style: AppTypography.typeCaption),
            const SizedBox(height: AppSpacing.spaceMd),
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final week in shown)
                  Expanded(child: _column(week, isLatest: week == latest)),
              ],
            ),
            const Divider(),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final week in shown)
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 2),
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          _name(week.weeksAgo)
                              .replaceFirst(RegExp(r' (?=ago|week$)'), '\n'),
                          textAlign: TextAlign.center,
                          style: AppTypography.typeCaption.copyWith(
                            height: 1.2,
                            fontWeight: week == latest ? FontWeight.w700 : null,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _column(StudyWeek week, {required bool isLatest}) {
    final accuracy = week.accuracy;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            accuracy == null ? '–' : '${_percent(week)}%',
            style: AppTypography.typeCaption.copyWith(
              color: isLatest ? AppColors.colorTextPrimary : null,
              fontWeight: isLatest ? FontWeight.w700 : FontWeight.w500,
              fontFeatures: AppTypography.tabularFigures,
            ),
          ),
        ),
        const SizedBox(height: AppSpacing.spaceXs),
        Container(
          width: 28,
          height: _height * (accuracy ?? 0),
          decoration: BoxDecoration(
            color: isLatest ? AppColors.colorSecondary : AppColors.colorTrend,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
          ),
        ),
      ],
    );
  }
}
