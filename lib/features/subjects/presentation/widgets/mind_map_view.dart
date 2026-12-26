import 'dart:math';

import 'package:flutter/material.dart';

import '../../../../core/design/tokens.dart';
import 'mind_map_layout.dart';

/// A mind map to drag, zoom and open branch by branch. It slides to [focusId]
/// whenever that or the open branches change.
class MindMapView extends StatefulWidget {
  const MindMapView({
    super.key,
    required this.root,
    required this.open,
    required this.focusId,
    required this.onToggle,
    required this.onTap,
    this.isOverview = false,
    this.marks = const {},
    this.hidden = const {},
    this.currentId,
  });

  final MapNode root;
  final Set<String> open;
  final String focusId;

  /// Shows the whole height, small, in place of the branch in focus.
  final bool isOverview;
  final ValueChanged<MapNode> onToggle;
  final ValueChanged<MapNode> onTap;

  /// Facts the student knew, or not yet, by id.
  final Map<String, bool> marks;

  /// Facts whose answer is covered, in a test.
  final Set<String> hidden;

  /// The fact being asked.
  final String? currentId;

  @override
  State<MindMapView> createState() => _MindMapViewState();
}

typedef _Camera = ({double scale, Offset offset});

class _MindMapViewState extends State<MindMapView>
    with SingleTickerProviderStateMixin {
  static const _margin = 12.0;

  /// Smaller than this, text of the usual size is hard to read.
  static const _minReadable = 0.8;

  final _transform = TransformationController();
  late final _move = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 320),
  )..addListener(_tick);

  MindMapLayout? _layout;
  Map<String, Rect> _before = const {};
  _Camera? _from, _to;
  Size _viewport = Size.zero;
  TextScaler _textScaler = TextScaler.noScaling;

  @override
  void dispose() {
    _move.dispose();
    _transform.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(MindMapView old) {
    super.didUpdateWidget(old);
    final isSameMap = identical(widget.root, old.root) &&
        widget.open.length == old.open.length &&
        widget.open.containsAll(old.open);
    if (isSameMap &&
        widget.focusId == old.focusId &&
        widget.currentId == old.currentId) {
      return;
    }
    _arrange(keepLayout: isSameMap);
  }

  /// Lays the map out for the first time, or again for a new screen size.
  void _fit(Size viewport, TextScaler scaler) {
    if (viewport == _viewport && scaler == _textScaler) return;
    _viewport = viewport;
    _textScaler = scaler;
    _arrange(isAnimated: false);
  }

  void _arrange({bool keepLayout = false, bool isAnimated = true}) {
    if (_viewport.isEmpty) return;
    final old = _layout;
    if (!keepLayout || old == null) {
      _before = _rectsNow();
      _layout = MindMapLayout.of(
        widget.root,
        open: widget.open,
        textScaler: _textScaler,
      );
    } else {
      _before = old.rects;
    }
    final target = _cameraFor(widget.focusId);
    if (!isAnimated || old == null || MediaQuery.disableAnimationsOf(context)) {
      _move.stop();
      _before = _layout!.rects;
      _from = _to = null;
      if (old == null) {
        _show(target);
      } else {
        // A new screen size arrives while the viewer is being built.
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) _show(target);
        });
      }
      return;
    }
    final now = _transform.value;
    _from = (
      scale: now.getMaxScaleOnAxis(),
      offset: Offset(now.storage[12], now.storage[13]),
    );
    _to = target;
    _move.forward(from: 0);
  }

  Map<String, Rect> _rectsNow() => {
        for (final node in _layout?.nodes ?? const <MapNode>[])
          node.id: _rectOf(node),
      };

  double get _progress => Curves.easeOutCubic.transform(
        _move.isAnimating ? _move.value : 1,
      );

  /// A box that has just opened slides out from its parent.
  Rect _rectOf(MapNode node) {
    final to = _layout!.rects[node.id]!;
    if (!_move.isAnimating) return to;
    var id = node.id;
    while (!_before.containsKey(id) && id.isNotEmpty) {
      id = id.contains('/') ? id.substring(0, id.lastIndexOf('/')) : '';
    }
    final from = _before[id];
    if (from == null) return to;
    return Rect.lerp(
      id == node.id ? from : from.centerLeft & to.size,
      to,
      _progress,
    )!;
  }

  void _tick() {
    if (_from case final from?) {
      final to = _to!;
      _show((
        scale: from.scale + (to.scale - from.scale) * _progress,
        offset: Offset.lerp(from.offset, to.offset, _progress)!,
      ));
    }
    setState(() {});
  }

  void _show(_Camera camera) {
    _transform.value = Matrix4.diagonal3Values(camera.scale, camera.scale, 1)
      ..setTranslationRaw(camera.offset.dx, camera.offset.dy, 0);
  }

  /// The box in focus and its open branch, with as much of what comes before
  /// it as fits.
  _Camera _cameraFor(String id) {
    final rects = _layout!.rects;
    final area = Offset.zero & _viewport;
    final focus = rects[id] ?? rects['']!;
    if (widget.isOverview) {
      const scale = 0.5;
      return (
        scale: scale,
        offset: Offset(_margin, area.center.dy - focus.center.dy * scale),
      );
    }
    var block = focus;
    var right = focus.right + MindMapLayout.toggleSpace;
    for (final node in _layout!.nodes) {
      final isChild = node.id != id &&
          (id.isEmpty
              ? node.depth == 1
              : node.id.startsWith('$id/') &&
                  !node.id.substring(id.length + 1).contains('/'));
      if (!isChild) continue;
      final rect = rects[node.id]!;
      block = block.expandToInclude(rect);
      right = max(
        right,
        rect.right +
            (node.children.isEmpty && !node.isLocked
                ? 0
                : MindMapLayout.toggleSpace),
      );
    }
    final width = area.width - 2 * _margin;
    final scale = (width / (right - focus.left))
        // Large text may shrink more, so that the arrows stay in sight.
        .clamp(_minReadable / max(1, _textScaler.scale(1)), 1.0);
    // The first column may stay in sight, but never pushes the branch out.
    final dx = max(
      _margin - focus.left * scale,
      min(_margin, _margin + width - right * scale),
    );
    final fits = block.height * scale <= area.height - 2 * _margin;
    // A branch taller than the screen follows the fact being asked.
    final middle = (fits ? block : rects[widget.currentId] ?? focus).center;
    return (
      scale: scale,
      offset: Offset(
        dx,
        area.center.dy - middle.dy * scale,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.6);
    return LayoutBuilder(
      builder: (context, constraints) {
        _fit(constraints.biggest, scaler);
        final layout = _layout!;
        final rects = {for (final n in layout.nodes) n.id: _rectOf(n)};
        return InteractiveViewer(
          constrained: false,
          minScale: 0.25,
          maxScale: 2,
          // Room to bring any box to the middle, but not to lose the map.
          boundaryMargin: EdgeInsets.symmetric(
            horizontal: _viewport.width * 2,
            vertical: _viewport.height * 2,
          ),
          transformationController: _transform,
          onInteractionStart: (_) => _from = null,
          child: SizedBox.fromSize(
            size: layout.size,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned.fill(
                  child: CustomPaint(
                    painter: _Branches(layout.nodes, rects, widget.open),
                  ),
                ),
                for (final node in layout.nodes) ...[
                  Positioned.fromRect(
                    key: ValueKey('box ${node.id}'),
                    rect: rects[node.id]!,
                    child: _Box(
                      node: node,
                      textScaler: scaler,
                      isOpen: widget.open.contains(node.id),
                      isHidden: widget.hidden.contains(node.id),
                      isCurrent: widget.currentId == node.id,
                      mark: widget.marks[node.id],
                      onTap: () => widget.onTap(node),
                    ),
                  ),
                  if (node.children.isNotEmpty || node.isLocked)
                    Positioned.fromRect(
                      key: ValueKey('arrow ${node.id}'),
                      rect: Rect.fromCenter(
                        center:
                            rects[node.id]!.centerRight + const Offset(18, 0),
                        width: 36,
                        height: 44,
                      ),
                      child: _Arrow(
                        node: node,
                        isOpen: widget.open.contains(node.id),
                        onTap: () => widget.onToggle(node),
                      ),
                    ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _Box extends StatelessWidget {
  const _Box({
    required this.node,
    required this.textScaler,
    required this.isOpen,
    required this.isHidden,
    required this.isCurrent,
    required this.mark,
    required this.onTap,
  });

  final MapNode node;
  final TextScaler textScaler;
  final bool isOpen;
  final bool isHidden;
  final bool isCurrent;
  final bool? mark;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fill = switch (node.depth) {
      0 || 1 => node.color,
      2 => Color.alphaBlend(node.color.withValues(alpha: 0.15), Colors.white),
      _ => Colors.white,
    };
    final side = isCurrent
        ? const BorderSide(color: AppColors.colorAccent, width: 3)
        : node.depth == 3
            ? BorderSide(color: node.color.withValues(alpha: 0.55), width: 1.5)
            : BorderSide.none;
    final asked = node.asked ?? 0;
    return Semantics(
      button: true,
      expanded: node.children.isEmpty ? null : isOpen,
      label: [
        node.title,
        if (isHidden)
          'answer hidden'
        else if (node.detail case final detail?)
          detail,
        if (asked > 0) '$asked past questions',
        if (node.isLocked) 'locked',
        if (mark != null && !isHidden) mark! ? 'you knew it' : 'not yet known',
      ].join(', '),
      excludeSemantics: true,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: Material(
              color: fill,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppRadius.radiusMd),
                side: side,
              ),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: onTap,
                child: Padding(
                  padding: MindMapLayout.padding,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: isHidden
                        ? _Hidden(node: node, textScaler: textScaler)
                        : Text.rich(
                            MindMapLayout.labelOf(node),
                            textScaler: textScaler,
                          ),
                  ),
                ),
              ),
            ),
          ),
          if (mark case final knewIt? when !isHidden)
            Positioned(
              right: -7,
              top: -7,
              child: IgnorePointer(
                child: Container(
                  width: 20,
                  height: 20,
                  decoration: BoxDecoration(
                    color: knewIt
                        ? AppColors.colorSecondary
                        : AppColors.colorAccent,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 1.5),
                  ),
                  child: Icon(
                    knewIt ? Icons.check_rounded : Icons.replay_rounded,
                    size: 13,
                    color: knewIt ? Colors.white : AppColors.colorPrimary,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// The cue alone. The box keeps its size, so nothing moves when it opens.
class _Hidden extends StatelessWidget {
  const _Hidden({required this.node, required this.textScaler});

  final MapNode node;
  final TextScaler textScaler;

  @override
  Widget build(BuildContext context) {
    final style = MindMapLayout.labelOf(node).style!;
    return Text.rich(
      TextSpan(
        style: style,
        children: [
          TextSpan(
            text: node.title,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const TextSpan(
            text: '\n?',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: AppColors.colorSecondary,
            ),
          ),
        ],
      ),
      textScaler: textScaler,
    );
  }
}

class _Arrow extends StatelessWidget {
  const _Arrow({
    required this.node,
    required this.isOpen,
    required this.onTap,
  });

  final MapNode node;
  final bool isOpen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isFilled = node.depth < 2;
    return Semantics(
      button: true,
      label: node.isLocked
          ? 'Unlock ${node.title}'
          : '${isOpen ? 'Close' : 'Open'} ${node.title}',
      excludeSemantics: true,
      child: InkResponse(
        onTap: onTap,
        radius: 22,
        child: Center(
          child: Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isFilled
                  ? node.color
                  : Color.alphaBlend(
                      node.color.withValues(alpha: 0.15),
                      Colors.white,
                    ),
            ),
            child: Icon(
              node.isLocked
                  ? Icons.lock_outline_rounded
                  : isOpen
                      ? Icons.chevron_left_rounded
                      : Icons.chevron_right_rounded,
              size: node.isLocked ? 15 : 20,
              color: isFilled ? Colors.white : node.color,
            ),
          ),
        ),
      ),
    );
  }
}

class _Branches extends CustomPainter {
  const _Branches(this.nodes, this.rects, this.open);

  final List<MapNode> nodes;
  final Map<String, Rect> rects;
  final Set<String> open;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2.2;
    for (final node in nodes) {
      if (!open.contains(node.id)) continue;
      final start = rects[node.id]!.centerRight + const Offset(31, 0);
      for (final child in node.children) {
        final end = rects[child.id]!.centerLeft;
        final middle = (start.dx + end.dx) / 2;
        canvas.drawPath(
          Path()
            ..moveTo(start.dx, start.dy)
            ..cubicTo(middle, start.dy, middle, end.dy, end.dx, end.dy),
          paint..color = child.color.withValues(alpha: 0.6),
        );
      }
    }
  }

  @override
  bool shouldRepaint(_Branches old) =>
      old.rects != rects || old.open != open || old.nodes != nodes;
}
