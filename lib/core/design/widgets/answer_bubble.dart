import 'package:flutter/material.dart';

import '../tokens.dart';

/// State of one circle on the exam answer sheet.
///
/// [correct] and [wrong] are filled for an option letter. On a marked sheet
/// a missed question is [missed]: red but hollow, so that it can be told from
/// a right one without seeing the color.
enum BubbleState { empty, filled, correct, wrong, missed, skipped }

/// The circle a student fills in on the real EUEE answer sheet.
///
/// The app uses it everywhere an answer appears: choosing an option, jumping
/// between questions and reading results.
class AnswerBubble extends StatelessWidget {
  const AnswerBubble({
    super.key,
    required this.label,
    required this.state,
    this.size = 34,
    this.isCurrent = false,
    this.isMarked = false,
  });

  /// Option letter or question number.
  final String label;
  final BubbleState state;
  final double size;

  /// Ringed: the question on screen now.
  final bool isCurrent;

  /// Gold dot: flagged or saved.
  final bool isMarked;

  @override
  Widget build(BuildContext context) {
    final (Color fill, Color border, Color text) = switch (state) {
      BubbleState.empty => (
          AppColors.colorSurface,
          AppColors.colorOutline,
          AppColors.colorTextPrimary,
        ),
      BubbleState.filled => (
          AppColors.colorPrimary,
          AppColors.colorPrimary,
          Colors.white,
        ),
      BubbleState.correct => (
          AppColors.colorSuccess,
          AppColors.colorSuccess,
          Colors.white,
        ),
      BubbleState.wrong => (
          AppColors.colorError,
          AppColors.colorError,
          Colors.white,
        ),
      BubbleState.missed => (
          AppColors.colorErrorTint,
          AppColors.colorError,
          AppColors.colorError,
        ),
      BubbleState.skipped => (
          AppColors.colorSurfaceMuted,
          AppColors.colorDisabled,
          AppColors.colorTextSecondary,
        ),
    };

    final bubble = AnimatedContainer(
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : AppDuration.durationFast,
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: fill,
        shape: BoxShape.circle,
        border: Border.all(
          color: border,
          width: state == BubbleState.missed ? 2 : AppStroke.strokeSelected,
        ),
      ),
      alignment: Alignment.center,
      padding: const EdgeInsets.all(2),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          label,
          style: TextStyle(
            fontFamily: AppTypography.fontUi,
            fontSize: size * 0.41,
            height: 1,
            fontWeight: FontWeight.w600,
            fontFeatures: AppTypography.tabularFigures,
            color: text,
          ),
        ),
      ),
    );
    if (!isCurrent && !isMarked) return bubble;

    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (isCurrent)
          Positioned(
            left: -4,
            top: -4,
            right: -4,
            bottom: -4,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.colorSecondary, width: 2),
              ),
            ),
          ),
        bubble,
        if (isMarked)
          Positioned(
            right: -2,
            top: -2,
            child: Container(
              width: size * 0.34,
              height: size * 0.34,
              decoration: BoxDecoration(
                color: AppColors.colorAccent,
                shape: BoxShape.circle,
                border: Border.all(color: AppColors.colorSurface, width: 1.5),
              ),
            ),
          ),
      ],
    );
  }
}

/// One circle of an [AnswerSheetGrid].
class SheetEntry {
  const SheetEntry({
    required this.state,
    this.isCurrent = false,
    this.isMarked = false,
    this.semanticState = '',
  });

  final BubbleState state;
  final bool isCurrent;
  final bool isMarked;

  /// Read after the question number by a screen reader.
  final String semanticState;
}

/// A paper laid out as its answer sheet: numbered circles, in paper order.
class AnswerSheetGrid extends StatelessWidget {
  const AnswerSheetGrid({
    super.key,
    required this.entries,
    this.onTap,
    this.isScrollable = false,
    this.padding = EdgeInsets.zero,
    this.indices,
  });

  final List<SheetEntry> entries;

  /// Where each entry sits in the paper, when only some are shown.
  final List<int>? indices;
  final ValueChanged<int>? onTap;
  final bool isScrollable;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return GridView.builder(
      shrinkWrap: true,
      primary: false,
      physics: isScrollable ? null : const NeverScrollableScrollPhysics(),
      padding: padding,
      itemCount: entries.length,
      gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
        maxCrossAxisExtent: 52,
        mainAxisExtent: 50,
      ),
      itemBuilder: (context, index) {
        final entry = entries[index];
        final at = indices?[index] ?? index;
        return Semantics(
          label: 'Question ${at + 1}, ${entry.semanticState}',
          button: onTap != null,
          onTap: onTap == null ? null : () => onTap!(at),
          excludeSemantics: true,
          child: InkResponse(
            onTap: onTap == null ? null : () => onTap!(at),
            radius: 24,
            child: Center(
              child: AnswerBubble(
                label: '${at + 1}',
                state: entry.state,
                isCurrent: entry.isCurrent,
                isMarked: entry.isMarked,
                size: 36,
              ),
            ),
          ),
        );
      },
    );
  }
}

/// A paper's answer sheet in miniature: one dot per question, so how much is
/// done can be seen at a glance.
class AnswerSheetMap extends StatelessWidget {
  const AnswerSheetMap({
    super.key,
    required this.states,
    this.nextIndex,
    this.onDark = false,
    this.maxDot = 11,
  });

  final List<BubbleState> states;

  /// Drawn in gold: the question to do next.
  final int? nextIndex;
  final bool onDark;
  final double maxDot;

  static const _columns = 20;
  static const _gapRatio = 0.5;

  @override
  Widget build(BuildContext context) {
    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, constraints) {
          const units = _columns + (_columns - 1) * _gapRatio;
          final dot = (constraints.maxWidth / units).clamp(4.0, maxDot);
          final gap = (constraints.maxWidth - dot * _columns) / (_columns - 1);
          final rows = (states.length / _columns).ceil();
          final rowGap = dot * 0.6;
          return CustomPaint(
            size: Size(
              constraints.maxWidth,
              rows == 0 ? 0 : rows * dot + (rows - 1) * rowGap,
            ),
            painter: _SheetPainter(
              states: states,
              nextIndex: nextIndex,
              onDark: onDark,
              dot: dot,
              gap: gap,
              rowGap: rowGap,
            ),
          );
        },
      ),
    );
  }
}

class _SheetPainter extends CustomPainter {
  _SheetPainter({
    required this.states,
    required this.nextIndex,
    required this.onDark,
    required this.dot,
    required this.gap,
    required this.rowGap,
  });

  final List<BubbleState> states;
  final int? nextIndex;
  final bool onDark;
  final double dot;
  final double gap;
  final double rowGap;

  @override
  void paint(Canvas canvas, Size size) {
    final fill = Paint();
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.2
      ..color = onDark
          ? Colors.white.withValues(alpha: 0.45)
          : AppColors.colorDisabled;
    final missed = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..color = AppColors.colorError;
    for (var i = 0; i < states.length; i++) {
      final center = Offset(
        (i % AnswerSheetMap._columns) * (dot + gap) + dot / 2,
        (i ~/ AnswerSheetMap._columns) * (dot + rowGap) + dot / 2,
      );
      final color = i == nextIndex
          ? AppColors.colorAccent
          : switch (states[i]) {
              BubbleState.filled =>
                onDark ? Colors.white : AppColors.colorPrimary,
              BubbleState.correct => AppColors.colorSuccess,
              _ => null,
            };
      if (color == null) {
        final isMissed = states[i] == BubbleState.missed;
        canvas.drawCircle(center, dot / 2 - 0.8, isMissed ? missed : outline);
      } else {
        canvas.drawCircle(center, dot / 2, fill..color = color);
      }
    }
  }

  @override
  bool shouldRepaint(_SheetPainter old) =>
      old.states != states ||
      old.nextIndex != nextIndex ||
      old.dot != dot ||
      old.gap != gap;
}
