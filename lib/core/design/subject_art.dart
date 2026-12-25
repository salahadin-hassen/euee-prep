import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'tokens.dart';

/// The drawing on a subject's tile, on a 48 by 48 grid.
///
/// Each shows something from the subject itself. [ink] draws the subject and
/// a fainter [ink] draws the supporting lines.
class SubjectArt extends CustomPainter {
  const SubjectArt({required this.slug, required this.ink});

  final String slug;
  final Color ink;

  static const _art = {
    'biology': _helix,
    'chemistry': _benzene,
    'physics': _prism,
    'mathematics': _integral,
    'english': _letters,
    'sat': _pattern,
    'geography': _contours,
    'history': _obelisk,
    'economics': _market,
  };

  static bool has(String slug) => _art.containsKey(slug);

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 48, size.height / 48);
    (_art[slug] ?? _cap)(_Pen(canvas, ink));
    canvas.restore();
  }

  @override
  bool shouldRepaint(SubjectArt old) => old.slug != slug || old.ink != ink;

  /// DNA: two strands that cross, with the pairs between them.
  static void _helix(_Pen pen) {
    const top = 9.0, bottom = 39.0, reach = 8.0;
    double wave(double y) =>
        reach * math.cos((y - top) / (bottom - top) * math.pi * 2);
    pen.turned(24, 24, 0.42, () {
      for (final y in const [11.0, 14.2, 21.0, 24.0, 27.0, 33.8, 37.0]) {
        pen.line(24 - wave(y), y, 24 + wave(y), y, faint: true, width: 2);
      }
      for (final side in const [1, -1]) {
        final strand = Path()..moveTo(24 + side * wave(top), top);
        for (var y = top + 1; y <= bottom; y++) {
          strand.lineTo(24 + side * wave(y), y);
        }
        pen.stroke(strand, width: 3);
      }
    });
  }

  /// Benzene: the ring, its shared electrons, and one atom bonded to it.
  static void _benzene(_Pen pen) {
    const cx = 21.5, cy = 26.5, r = 11.5;
    Offset corner(int i) => Offset(
          cx + r * math.cos(math.pi / 3 * i - math.pi / 6),
          cy + r * math.sin(math.pi / 3 * i - math.pi / 6),
        );
    pen.stroke(
      Path()..addPolygon([for (var i = 0; i < 6; i++) corner(i)], true),
      width: 2.8,
    );
    pen.ring(cx, cy, 5.4, faint: true, width: 2.2);
    final from = corner(0);
    pen.line(from.dx, from.dy, 35, 18.7, width: 2.8);
    pen.dot(37, 14.5, 4);
  }

  /// A ray entering a prism and leaving as a spectrum.
  static void _prism(_Pen pen) {
    const glass = [Offset(22, 11), Offset(34, 35), Offset(10, 35)];
    pen.line(4.5, 28.5, 13.6, 25, width: 2.4);
    for (final (x, y, end) in const [
      (30.8, 22.5, 18.5),
      (32.4, 25.7, 25.7),
      (34.0, 28.9, 32.9),
    ]) {
      pen.line(x, y, 43, end, width: 2.2);
    }
    pen.fill(Path()..addPolygon(glass, true), opacity: 0.25);
    pen.stroke(Path()..addPolygon(glass, true), width: 2.8);
  }

  /// An integral: the area under a curve between two limits.
  static void _integral(_Pen pen) {
    Path curve() => Path()
      ..moveTo(13, 29)
      ..cubicTo(19, 8, 25, 10, 28, 18)
      ..cubicTo(30.5, 24.5, 34, 23, 38, 12);
    final area = Path.combine(
      PathOperation.intersect,
      curve()
        ..lineTo(38, 37)
        ..lineTo(13, 37)
        ..close(),
      Path()..addRect(const Rect.fromLTRB(18, 5, 32, 37)),
    );
    pen.fill(area, opacity: 0.42);
    pen.line(10, 37, 39, 37, width: 2.4);
    pen.stroke(curve(), width: 3);
  }

  /// Letters in the face the exam questions are set in, over a ruled line.
  static void _letters(_Pen pen) {
    pen.text('Aa', 24, 21.5, 25);
    pen.line(11, 37, 37, 37, faint: true, width: 2.2);
  }

  /// An aptitude question: which shape completes the set?
  static void _pattern(_Pen pen) {
    pen.dot(17, 17, 5.6);
    pen.fill(
      Path()
        ..addRRect(RRect.fromRectAndRadius(
          Rect.fromCenter(
              center: const Offset(31.5, 17), width: 10.6, height: 10.6),
          const Radius.circular(1.8),
        )),
    );
    pen.fill(
      Path()
        ..addPolygon(
          const [Offset(17, 25.6), Offset(23, 36.8), Offset(11, 36.8)],
          true,
        ),
    );
    for (var i = 0; i < 6; i++) {
      pen.arc(31.5, 31.5, 5.2, math.pi / 3 * i, math.pi / 5, width: 2.2);
    }
  }

  /// Height lines of a hill on a map, with its summit.
  static void _contours(_Pen pen) {
    Path loop(double s) {
      Offset at(double x, double y) =>
          Offset(25 + (x - 25) * s, 23 + (y - 23) * s);
      final p = [
        at(9, 26), at(8, 13), at(18, 13), at(24, 10), //
        at(33, 6), at(42, 13), at(40, 23),
        at(38, 32), at(32, 31), at(28, 36),
        at(22, 42), at(10, 37), at(9, 26),
      ];
      return Path()
        ..moveTo(p[0].dx, p[0].dy)
        ..cubicTo(p[1].dx, p[1].dy, p[2].dx, p[2].dy, p[3].dx, p[3].dy)
        ..cubicTo(p[4].dx, p[4].dy, p[5].dx, p[5].dy, p[6].dx, p[6].dy)
        ..cubicTo(p[7].dx, p[7].dy, p[8].dx, p[8].dy, p[9].dx, p[9].dy)
        ..cubicTo(p[10].dx, p[10].dy, p[11].dx, p[11].dy, p[12].dx, p[12].dy);
    }

    pen.stroke(loop(1), width: 2.6);
    pen.stroke(loop(0.66), width: 2.2, faint: true);
    pen.fill(
      Path()
        ..addPolygon(
          const [Offset(25, 17.6), Offset(30, 26.4), Offset(20, 26.4)],
          true,
        ),
    );
  }

  /// The obelisk at Aksum: a slab with a round head, rows of carved windows
  /// and a false door, among the smaller stones of the field.
  static void _obelisk(_Pen pen) {
    final stone = Path()
      ..moveTo(17.6, 37)
      ..lineTo(18.8, 11.5)
      ..cubicTo(19, 4.6, 29, 4.6, 29.2, 11.5)
      ..lineTo(30.4, 37)
      ..close();
    final carved = Path()..addRect(const Rect.fromLTWH(22, 31, 4, 6));
    for (final y in const [12.0, 18.0, 24.0]) {
      carved
        ..addRect(Rect.fromLTWH(21, y, 2, 3))
        ..addRect(Rect.fromLTWH(25, y, 2, 3));
    }
    pen.fill(Path.combine(PathOperation.difference, stone, carved));
    pen.line(9, 39.8, 39, 39.8, width: 2.4);
    pen.line(12.4, 28, 12.4, 34.8, width: 4.4, faint: true);
    pen.line(35.8, 22, 35.8, 34.8, width: 4.4, faint: true);
  }

  /// Supply and demand, with the market price read off the axis.
  static void _market(_Pen pen) {
    pen.stroke(
      Path()
        ..moveTo(11, 9.5)
        ..lineTo(11, 37.5)
        ..lineTo(39, 37.5),
      width: 2.4,
    );
    for (final x in const [14.8, 19.2]) {
      pen.line(x, 22.5, x + 1.2, 22.5, width: 2, faint: true);
    }
    for (final y in const [28.4, 32.6]) {
      pen.line(26.5, y, 26.5, y + 0.8, width: 2, faint: true);
    }
    pen.line(17, 32, 36, 13, width: 2.8, faint: true);
    pen.line(17, 13, 36, 32, width: 2.8);
    pen.dot(26.5, 22.5, 4);
  }

  /// A subject added later, before it has a drawing.
  static void _cap(_Pen pen) {
    pen.fill(
      Path()
        ..addPolygon(
          const [Offset(24, 13), Offset(40, 21), Offset(24, 29), Offset(8, 21)],
          true,
        ),
    );
    pen.stroke(
      Path()
        ..moveTo(14.5, 27.5)
        ..lineTo(14.5, 32)
        ..quadraticBezierTo(24, 39, 33.5, 32)
        ..lineTo(33.5, 27.5),
      width: 2.6,
    );
  }
}

class _Pen {
  _Pen(this.canvas, this.ink);

  final Canvas canvas;
  final Color ink;

  Paint _paint({double? width, bool faint = false, double opacity = 1}) {
    final paint = Paint()
      ..color = ink.withValues(alpha: ink.a * (faint ? 0.5 : opacity))
      ..isAntiAlias = true;
    if (width != null) {
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round;
    }
    return paint;
  }

  void line(double x1, double y1, double x2, double y2,
          {required double width, bool faint = false}) =>
      canvas.drawLine(
          Offset(x1, y1), Offset(x2, y2), _paint(width: width, faint: faint));

  void stroke(Path path, {required double width, bool faint = false}) =>
      canvas.drawPath(path, _paint(width: width, faint: faint));

  void fill(Path path, {double opacity = 1}) =>
      canvas.drawPath(path, _paint(opacity: opacity));

  void dot(double x, double y, double r) =>
      canvas.drawCircle(Offset(x, y), r, _paint());

  void ring(double x, double y, double r,
          {required double width, bool faint = false}) =>
      canvas.drawCircle(Offset(x, y), r, _paint(width: width, faint: faint));

  void arc(double x, double y, double r, double start, double sweep,
          {required double width}) =>
      canvas.drawArc(Rect.fromCircle(center: Offset(x, y), radius: r), start,
          sweep, false, _paint(width: width));

  void turned(double x, double y, double angle, VoidCallback draw) {
    canvas.save();
    canvas.translate(x, y);
    canvas.rotate(angle);
    canvas.translate(-x, -y);
    draw();
    canvas.restore();
  }

  void text(String value, double x, double y, double size) {
    final painter = TextPainter(
      text: TextSpan(
        text: value,
        style: TextStyle(
          fontFamily: AppTypography.fontReading,
          fontSize: size,
          height: 1,
          fontWeight: FontWeight.w700,
          color: ink,
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    painter.paint(
        canvas, Offset(x - painter.width / 2, y - painter.height / 2));
    painter.dispose();
  }
}
