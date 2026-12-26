import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design/tokens.dart';
import '../providers.dart';

/// Whether the long intro plays: until a stream is chosen, so once per phone.
final isFirstOpenProvider = FutureProvider<bool>(
  (ref) async => await ref.watch(preferredStreamIdProvider.future) == null,
);

/// The logo, and which cells of a bubble sheet laid over it are filled in.
class IntroArt {
  IntroArt._(this.logo, this.bubble, this._pixels);

  /// Read before the first frame, so the intro never starts half loaded.
  /// Null when it can't be read: the app then opens without an intro.
  static Future<IntroArt?> load() async {
    try {
      final data = await rootBundle.load('assets/brand/ibex-gold.webp');
      final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
      final logo = (await codec.getNextFrame()).image;
      final pixels = await logo.toByteData();
      return IntroArt._(logo, await _drawBubbles(), pixels!);
    } catch (_) {
      return null;
    }
  }

  final ui.Image logo;

  /// An empty bubble and, beside it, a filled one. White, to be tinted.
  final ui.Image bubble;
  final ByteData _pixels;

  static const bubbleSize = 32.0;

  static Future<ui.Image> _drawBubbles() {
    final recorder = ui.PictureRecorder();
    Canvas(recorder)
      ..drawCircle(
        const Offset(16, 16),
        13,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3.5,
      )
      ..drawCircle(const Offset(48, 16), 15, Paint()..color = Colors.white);
    return recorder.endRecording().toImage(64, 32);
  }

  /// The logo's color at a point from 0 to 1, or null where it is empty.
  Color? at(double x, double y) {
    final px = (x * logo.width).floor(), py = (y * logo.height).floor();
    if (px < 0 || py < 0 || px >= logo.width || py >= logo.height) return null;
    final i = (py * logo.width + px) * 4;
    final alpha = _pixels.getUint8(i + 3);
    if (alpha < 128) return null;
    // The horns are gold, the head is white. Soft edges are darkened by their
    // alpha, so compare with that.
    return _pixels.getUint8(i + 2) < alpha * 0.6 ? AppColors.colorAccent : Colors.white;
  }
}

/// Covers [child] while it loads: a sheet of answer bubbles that fill in
/// from the middle and become the ibex. Then the app comes in from the side.
///
/// After the first time only the logo and that entrance are shown. A tap skips it,
/// and phones set to reduce motion never see it.
class AppIntro extends ConsumerStatefulWidget {
  const AppIntro({
    super.key,
    required this.art,
    required this.child,
    this.content,
  });

  final IntroArt art;

  /// What [child] shows first. The app comes in once this is loaded, or could
  /// not be, so that nothing changes on it as it moves.
  final ProviderListenable<AsyncValue<void>>? content;
  final Widget child;

  @override
  ConsumerState<AppIntro> createState() => _AppIntroState();
}

class _AppIntroState extends ConsumerState<AppIntro>
    with SingleTickerProviderStateMixin {
  static const _long = 2170 + _enter;
  static const _short = 420 + _enter;

  /// How long the app takes to come in, at the end of either.
  static const _enter = 600;

  /// The long intro has drawn everything by now and holds still, so the work of
  /// building the app under it does not show.
  static const _drawn = 1870;

  /// The most that one frame moves the intro on. A slow frame, common while an
  /// app starts, then holds it for a moment instead of skipping a part of it.
  static const _maxStep = 34.0;

  late final Ticker _ticker = createTicker(_tick);
  final _time = ValueNotifier<double>(0);
  Duration _last = Duration.zero;
  /// It waits this long for the content, then comes in without it.
  static const _patience = Duration(seconds: 2);
  Duration? _waitingSince;
  ProviderSubscription<AsyncValue<void>>? _content;

  bool _isLong = false;
  bool _hasChild = false;
  bool _isEntering = false;
  bool _isDone = false;

  int get _total => _isLong ? _long : _short;
  int get _enterAt => _total - _enter;

  @override
  void initState() {
    super.initState();
    unawaited(_start());
  }

  Future<void> _start() async {
    var isLong = false;
    try {
      isLong = await ref.read(isFirstOpenProvider.future);
    } catch (_) {
      // The app under the intro says what is wrong.
    }
    if (!mounted) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      setState(() => _isDone = _hasChild = true);
      return;
    }
    setState(() => _isLong = isLong);
    if (!isLong) _addChild();
    unawaited(_ticker.start());
  }

  void _addChild() {
    if (_hasChild) return;
    if (widget.content case final content?) {
      _content = ref.listenManual(content, (_, __) {});
    }
    setState(() => _hasChild = true);
  }

  bool _isWaiting(Duration now) {
    if (!(_content?.read().isLoading ?? false)) return false;
    return now - (_waitingSince ??= now) < _patience;
  }

  void _tick(Duration elapsed) {
    final step = (elapsed - _last).inMicroseconds / 1000;
    _last = elapsed;
    var time = _time.value + min(step, _maxStep);
    if (time >= (_isLong ? _drawn : 0)) _addChild();
    if (!_isEntering && time >= _enterAt) {
      if (_isWaiting(elapsed)) {
        time = _enterAt.toDouble();
      } else {
        setState(() => _isEntering = true);
      }
    }
    _time.value = time;
    if (_time.value >= _total) {
      _ticker.stop();
      setState(() => _isDone = true);
    }
  }

  void _skip() {
    if (!_ticker.isActive) return;
    if (_time.value < _enterAt) _time.value = _enterAt.toDouble();
  }

  @override
  void dispose() {
    _content?.close();
    _ticker.dispose();
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final intro = AnnotatedRegion<SystemUiOverlayStyle>(
      key: const ValueKey('intro'),
      value: SystemUiOverlayStyle.light,
      child: Semantics(
        label: 'EUEE Prep',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _skip,
          child: RepaintBoundary(
            child: CustomPaint(
              size: Size.infinite,
              painter: IntroPainter(
                art: widget.art,
                time: _time,
                isLong: _isLong,
                enterAt: _enterAt,
              ),
            ),
          ),
        ),
      ),
    );
    // The key keeps the app's state as it moves from under the intro to the
    // top. It waits under it, drawn already, so that it comes in smoothly.
    final app = IgnorePointer(
      key: const ValueKey('app'),
      ignoring: !_isDone,
      child: ExcludeSemantics(
        excluding: !_isDone,
        child: _Entrance(
          time: _time,
          enterAt: _enterAt,
          isMoving: _isEntering && !_isDone,
          child: widget.child,
        ),
      ),
    );
    final isOnTop = _isEntering || _isDone;
    return Stack(
      fit: StackFit.expand,
      children: [
        if (_hasChild && !isOnTop) app,
        if (!_isDone) intro,
        if (isOnTop) app,
      ],
    );
  }
}

/// Fast off the edge, then a long, soft stop.
double _entered(double time, int enterAt) => Curves.fastEaseInToSlowEaseOut
    .transform(((time - enterAt) / _AppIntroState._enter).clamp(0, 1));

/// Brings the app in from the right, as a page over the intro.
class _Entrance extends StatelessWidget {
  const _Entrance({
    required this.time,
    required this.enterAt,
    required this.isMoving,
    required this.child,
  });

  final ValueListenable<double> time;
  final int enterAt;
  final bool isMoving;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final pixels = MediaQuery.devicePixelRatioOf(context);
    return AnimatedBuilder(
      animation: time,
      // Moved as one picture, not drawn again for every frame.
      child: RepaintBoundary(child: child),
      builder: (context, page) {
        final left = isMoving ? 1 - _entered(time.value, enterAt) : 0.0;
        // The same widgets at rest too, so the app keeps its state.
        return Transform.translate(
          // On whole pixels, or the pale page shows as a line beside its header.
          offset: Offset((width * left * pixels).round() / pixels, 0),
          child: DecoratedBox(
            decoration: BoxDecoration(
              boxShadow: [
                if (left > 0)
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.28 * min(1, left * 4)),
                    blurRadius: 32,
                  ),
              ],
            ),
            child: page,
          ),
        );
      },
    );
  }
}

class IntroPainter extends CustomPainter {
  IntroPainter({
    required this.art,
    required this.time,
    required this.isLong,
    required this.enterAt,
  }) : super(repaint: time);

  final IntroArt art;
  final bool isLong;

  /// Milliseconds since the start.
  final ValueListenable<double> time;
  final int enterAt;

  /// The times of the long intro below are written for a faster one, and it
  /// starts a little way in: the sheet is there on the first frame.
  static const _pace = 0.8;
  static const _from = 200;

  _Sheet? _sheet;

  /// 0 before [from], 1 after [to], in milliseconds.
  static double _part(
    double t,
    double from,
    double to, [
    Curve curve = Curves.linear,
  ]) =>
      curve.transform(((t - from) / (to - from)).clamp(0, 1));

  @override
  void paint(Canvas canvas, Size size) {
    var t = time.value;
    final entered = _entered(t, enterAt);
    if (entered >= 1) return;

    // The app passes in front, so what is behind it moves the same way, less.
    canvas
      ..save()
      ..drawPaint(Paint()..color = AppColors.colorPrimary)
      ..translate(-size.width * 0.3 * entered, 0);

    final width = min(size.shortestSide * 0.56, 260.0);
    final height = width * art.logo.height / art.logo.width;
    final logo = Rect.fromCenter(
      center: Offset(
        size.width / 2,
        size.height / 2 - _Sheet.firstRow * _Sheet.cellOf(width),
      ),
      width: width,
      height: height,
    );
    final fade = 1 - _part(entered, 0.1, 0.8);

    if (isLong) {
      t = _from + t * _pace;
      _paintSheet(canvas, size, logo, t);
      _paintLogo(canvas, logo, _part(t, 1080, 1350, Curves.easeOut) * fade, 1);
      _paintName(canvas, size, logo, _part(t, 1230, 1680), fade);
    } else {
      final arrival = _part(t, 0, 320, Curves.easeOutCubic);
      _paintLogo(canvas, logo, arrival * fade, 0.94 + 0.06 * arrival);
      _paintName(canvas, size, logo, _part(t, 40, 400), fade);
    }
    canvas.restore();
  }

  void _paintLogo(Canvas canvas, Rect logo, double opacity, double scale) {
    if (opacity <= 0) return;
    final image = art.logo;
    canvas.drawImageRect(
      image,
      Offset.zero & Size(image.width.toDouble(), image.height.toDouble()),
      Rect.fromCenter(
        center: logo.center,
        width: logo.width * scale,
        height: logo.height * scale,
      ),
      Paint()
        ..color = Colors.white.withValues(alpha: opacity)
        ..filterQuality = FilterQuality.medium,
    );
  }

  /// Each letter comes up from behind the line it stands on.
  void _paintName(
    Canvas canvas,
    Size size,
    Rect logo,
    double progress,
    double fade,
  ) {
    if (progress <= 0 || fade <= 0) return;
    const name = 'EUEE Prep';
    final style = AppTypography.typeDisplay.copyWith(
      fontSize: 36,
      letterSpacing: 0,
      color: Colors.white.withValues(alpha: fade),
    );
    final whole = _text(name, style);
    final left = (size.width - whole.width) / 2;
    final top = logo.bottom + 36;
    canvas
      ..save()
      ..clipRect(Rect.fromLTWH(0, top, size.width, whole.height));
    for (var i = 0; i < name.length; i++) {
      final start = i * 0.055;
      final up = Curves.easeOutCubic
          .transform(((progress - start) / (1 - 8 * 0.055)).clamp(0, 1));
      final x = whole
          .getOffsetForCaret(TextPosition(offset: i), Rect.zero)
          .dx;
      final letter = _text(name[i], style);
      letter
        ..paint(canvas, Offset(left + x, top + whole.height * (1 - up)))
        ..dispose();
    }
    whole.dispose();
    canvas.restore();
  }

  static TextPainter _text(String text, TextStyle style) => TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: TextDirection.ltr,
      )..layout();

  void _paintSheet(Canvas canvas, Size size, Rect logo, double t) {
    if (t > 1400) return;
    final sheet = _sheet ??= _Sheet(art, size, logo);
    final leave = 1 - _part(t, 1200, 1400);
    var n = 0;

    void put(int i, double scale, Color color, {required bool filled}) {
      final s = scale * sheet.cell / IntroArt.bubbleSize;
      sheet.transforms
        ..[n * 4] = s
        ..[n * 4 + 1] = 0
        ..[n * 4 + 2] = sheet.x[i] - s * IntroArt.bubbleSize / 2
        ..[n * 4 + 3] = sheet.y[i] - s * IntroArt.bubbleSize / 2;
      final from = filled ? IntroArt.bubbleSize : 0.0;
      sheet.sources
        ..[n * 4] = from
        ..[n * 4 + 1] = 0
        ..[n * 4 + 2] = from + IntroArt.bubbleSize
        ..[n * 4 + 3] = IntroArt.bubbleSize;
      sheet.tints[n] = color.toARGB32();
      n++;
    }

    for (var i = 0; i < sheet.length; i++) {
      final distance = sheet.distance[i];
      // The wave leaves its start at 200 ms and slows as it spreads.
      final reached = 200 + 780 * pow(distance, 0.8);
      final color = sheet.colors[i];
      final appear = _part(t, 140 * distance, 140 * distance + 140);
      final passed = _part(t, reached.toDouble(), reached + 240);
      if (color == null) {
        // Lights up as the wave passes, then goes.
        final alpha = 0.34 * appear * (1 - passed) + 0.5 * sin(pi * passed);
        final edge = 1 - _part(distance, 0.5, 1);
        if (alpha * edge > 0.004) {
          put(
            i,
            0.72,
            Colors.white.withValues(alpha: alpha * edge),
            filled: false,
          );
        }
        continue;
      }
      final fill =
          _part(t, reached.toDouble(), reached + 280, Curves.easeOutBack);
      if (fill < 1) {
        put(
          i,
          0.72,
          Colors.white.withValues(alpha: 0.34 * appear * (1 - fill).clamp(0, 1)),
          filled: false,
        );
      }
      if (fill > 0) {
        // The bubbles swell until they touch, and the drawn logo takes over.
        final join = _part(t, 970, 1260, Curves.easeInOut);
        put(
          i,
          (0.74 + 0.5 * join) * fill,
          color.withValues(alpha: leave),
          filled: true,
        );
      }
    }
    if (n == 0) return;
    canvas.drawRawAtlas(
      art.bubble,
      Float32List.sublistView(sheet.transforms, 0, n * 4),
      Float32List.sublistView(sheet.sources, 0, n * 4),
      Int32List.sublistView(sheet.tints, 0, n),
      BlendMode.modulate,
      null,
      Paint()..filterQuality = FilterQuality.medium,
    );
  }

  @override
  bool shouldRepaint(IntroPainter old) => old.isLong != isLong;
}

/// The bubbles around and inside the logo, measured once.
class _Sheet {
  static double cellOf(double logoWidth) => logoWidth / 25;

  /// The wave starts this far under the middle of the logo, on its neck.
  static const firstRow = 3;

  factory _Sheet(IntroArt art, Size size, Rect logo) {
    final cell = cellOf(logo.width);
    final reach = logo.width * 1.05;
    final start = logo.center + Offset(0, firstRow * cell);
    final x = <double>[], y = <double>[], distance = <double>[];
    final colors = <Color?>[];
    final columns = (reach / cell).ceil();
    for (var row = -columns; row <= columns; row++) {
      for (var column = -columns; column <= columns; column++) {
        final at = logo.center + Offset(column * cell, row * cell);
        final d = (at - start).distance;
        if (d > reach) continue;
        if (at.dx < 0 || at.dx > size.width) continue;
        final color = art.at(
          (at.dx - logo.left) / logo.width,
          (at.dy - logo.top) / logo.height,
        );
        x.add(at.dx);
        y.add(at.dy);
        distance.add(d / reach);
        colors.add(color);
      }
    }
    return _Sheet._(cell, x, y, distance, colors);
  }

  _Sheet._(
    this.cell,
    this.x,
    this.y,
    this.distance,
    this.colors,
  )   : transforms = Float32List(x.length * 8),
        sources = Float32List(x.length * 8),
        tints = Int32List(x.length * 2);

  final double cell;
  final List<double> x;
  final List<double> y;

  /// From the start of the wave, 1 at the edge of the sheet.
  final List<double> distance;
  final List<Color?> colors;

  final Float32List transforms;
  final Float32List sources;
  final Int32List tints;

  int get length => x.length;
}
