import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../../core/design/tokens.dart';

/// What one question's mark on the [AnswerStrip] shows.
enum StripMark { blank, answered, correct, wrong, flagged }

/// The whole paper as one line of marks, one per question, under the header.
///
/// It shows at a glance what is done and where the gaps are. Dragging along
/// it picks a question, which is jumped to when the finger lifts; a tap opens
/// the question list.
class AnswerStrip extends StatefulWidget {
  const AnswerStrip({
    super.key,
    required this.marks,
    required this.currentIndex,
    required this.onJump,
    required this.onOpenList,
  });

  final List<StripMark> marks;
  final int currentIndex;
  final ValueChanged<int> onJump;
  final VoidCallback onOpenList;

  static const markColors = {
    StripMark.blank: Color(0x40FFFFFF),
    StripMark.answered: Color(0xFFFFFFFF),
    StripMark.correct: Color(0xFF6FD3A0),
    StripMark.wrong: Color(0xFFFF8F84),
    StripMark.flagged: AppColors.colorAccent,
  };

  @override
  State<AnswerStrip> createState() => _AnswerStripState();
}

class _AnswerStripState extends State<AnswerStrip> {
  /// The question under the finger while dragging.
  int? _picking;

  int _indexAt(double dx, double width) => (dx / width * widget.marks.length)
      .floor()
      .clamp(0, widget.marks.length - 1);

  void _pick(double dx, double width) {
    final index = _indexAt(dx, width);
    if (index == _picking) return;
    HapticFeedback.selectionClick();
    setState(() => _picking = index);
  }

  void _release() {
    final index = _picking;
    setState(() => _picking = null);
    if (index != null) widget.onJump(index);
  }

  @override
  Widget build(BuildContext context) {
    final answered = widget.marks.where((m) => m != StripMark.blank).length;
    return Semantics(
      button: true,
      label: '$answered of ${widget.marks.length} answered. '
          'Opens the question list.',
      excludeSemantics: true,
      onTap: widget.onOpenList,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth;
          final picking = _picking;
          return GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: widget.onOpenList,
            onHorizontalDragStart: (d) => _pick(d.localPosition.dx, width),
            onHorizontalDragUpdate: (d) => _pick(d.localPosition.dx, width),
            onHorizontalDragEnd: (_) => _release(),
            onHorizontalDragCancel: () => setState(() => _picking = null),
            child: SizedBox(
              height: 30,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _StripPainter(
                        marks: widget.marks,
                        current: picking ?? widget.currentIndex,
                      ),
                    ),
                  ),
                  if (picking != null)
                    _PickLabel(
                      index: picking,
                      count: widget.marks.length,
                      width: width,
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

/// "Question 47", above the finger while dragging along the strip.
class _PickLabel extends StatelessWidget {
  const _PickLabel({
    required this.index,
    required this.count,
    required this.width,
  });

  final int index;
  final int count;
  final double width;

  @override
  Widget build(BuildContext context) {
    const labelWidth = 112.0;
    final center = (index + 0.5) / count * width;
    return Positioned(
      left: (center - labelWidth / 2).clamp(0, width - labelWidth),
      bottom: 34,
      width: labelWidth,
      child: IgnorePointer(
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.colorSurface,
            borderRadius: BorderRadius.circular(AppRadius.radiusMd),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 12,
                offset: Offset(0, 4),
              ),
            ],
          ),
          alignment: Alignment.center,
          child: Text(
            'Question ${index + 1}',
            style: AppTypography.typeCaption.copyWith(
              fontWeight: FontWeight.w700,
              color: AppColors.colorPrimary,
              fontFeatures: AppTypography.tabularFigures,
            ),
          ),
        ),
      ),
    );
  }
}

class _StripPainter extends CustomPainter {
  _StripPainter({required this.marks, required this.current});

  final List<StripMark> marks;
  final int current;

  @override
  void paint(Canvas canvas, Size size) {
    if (marks.isEmpty) return;
    final slot = size.width / marks.length;
    final gap = slot > 6 ? 2.0 : (slot > 3.5 ? 1.0 : 0.5);
    final barWidth = (slot - gap).clamp(1.0, 14.0);
    const barHeight = 8.0;
    final mid = size.height / 2;
    final paint = Paint();
    for (var i = 0; i < marks.length; i++) {
      paint.color = AnswerStrip.markColors[marks[i]]!;
      final left = i * slot + (slot - barWidth) / 2;
      final isCurrent = i == current;
      final height = isCurrent ? 20.0 : barHeight;
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(left, mid - height / 2, barWidth, height),
          Radius.circular(barWidth / 2),
        ),
        paint,
      );
    }
    // The place being read: a white pin through its mark.
    final x = (current + 0.5) * slot;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromCenter(center: Offset(x, mid), width: 4, height: 24),
        const Radius.circular(2),
      ),
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_StripPainter old) =>
      old.current != current || old.marks != marks;
}
