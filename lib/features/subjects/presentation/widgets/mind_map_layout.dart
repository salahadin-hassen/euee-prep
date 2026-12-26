import 'dart:math';

import 'package:flutter/material.dart';

import '../../../../core/design/tokens.dart';
import '../../domain/models/unit_map.dart';
import '../../domain/models/unit_note.dart';

/// One box of a mind map.
class MapNode {
  MapNode._({
    required this.id,
    required this.depth,
    required this.title,
    required this.color,
    this.detail,
    this.asked,
    this.unit,
    this.topic,
    this.fact,
    this.isLocked = false,
    this.children = const [],
  });

  /// The whole grade: its units, their topics, and the facts of each topic.
  factory MapNode.grade(String title, List<UnitNote> units) => MapNode._(
        id: '',
        depth: 0,
        title: title,
        color: AppColors.colorPrimary,
        children: [
          for (final (i, unit) in units.indexed)
            _unit(unit, _unitColors[i % _unitColors.length]),
        ],
      );

  static MapNode _unit(UnitNote unit, Color color) => MapNode._(
        id: '${unit.number}',
        depth: 1,
        title: unit.title,
        asked: unit.asked,
        color: unit.map.isEmpty ? AppColors.colorOutline : color,
        unit: unit,
        isLocked: unit.map.isEmpty,
        children: [
          for (final topic in unit.map)
            MapNode._(
              id: '${unit.number}/${topic.title}',
              depth: 2,
              title: topic.title,
              asked: topic.askedCount,
              color: color,
              unit: unit,
              topic: topic,
              children: [
                for (final fact in topic.facts)
                  MapNode._(
                    id: '${unit.number}/${topic.title}/${fact.cue}',
                    depth: 3,
                    title: fact.cue,
                    detail: fact.fact,
                    color: color,
                    unit: unit,
                    topic: topic,
                    fact: fact,
                  ),
              ],
            ),
        ],
      );

  /// Stays the same when a new version of the notes adds or moves facts.
  final String id;

  /// 0 the grade, 1 a unit, 2 a topic, 3 a fact.
  final int depth;
  final String title;
  final String? detail;

  /// Past questions, for a unit or a topic.
  final int? asked;
  final Color color;
  final UnitNote? unit;
  final MapTopic? topic;
  final MapFact? fact;

  /// A unit whose map is not on this phone.
  final bool isLocked;
  final List<MapNode> children;

  Iterable<MapNode> get withDescendants sync* {
    yield this;
    for (final child in children) {
      yield* child.withDescendants;
    }
  }
}

/// White text is readable on each. A branch keeps the colour of its unit.
const _unitColors = [
  Color(0xFF0F7F82),
  Color(0xFF6A4FB3),
  Color(0xFF23784A),
  Color(0xFF2566C4),
  Color(0xFFB4560F),
  Color(0xFF8A5530),
  Color(0xFFA83E63),
  Color(0xFF4C5A73),
];

/// Where every visible box goes: children in a column to the right of their
/// parent, the parent at their middle.
class MindMapLayout {
  MindMapLayout._(this.nodes, this.rects, this.size);

  factory MindMapLayout.of(
    MapNode root, {
    required Set<String> open,
    required TextScaler textScaler,
  }) {
    final nodes = <MapNode>[];
    final rects = <String, Rect>{};
    var right = 0.0;

    // Returns the bottom of the branch, gap included.
    double place(MapNode node, double x, double y) {
      final size = _measure(node, textScaler);
      nodes.add(node);
      right = max(right, x + size.width + toggleSpace);
      var bottom = y;
      var top = y;
      if (open.contains(node.id) && node.children.isNotEmpty) {
        for (final child in node.children) {
          bottom = place(child, x + size.width + columnGap, bottom);
        }
        final first = rects[node.children.first.id]!;
        final last = rects[node.children.last.id]!;
        // Never above its own branch, or it would cover the one before.
        top = max(y, (first.center.dy + last.center.dy - size.height) / 2);
      }
      rects[node.id] = Offset(x, top) & size;
      return max(bottom, top + size.height + _rowGap);
    }

    final bottom = place(root, 0, 0);
    return MindMapLayout._(nodes, rects, Size(right, bottom));
  }

  static const columnGap = 52.0;

  /// Beside a box, for its arrow.
  static const toggleSpace = 34.0;
  static const _rowGap = 12.0;
  static const padding = EdgeInsets.symmetric(horizontal: 12, vertical: 10);

  /// The usual limit at each depth, on a small phone.
  static const _maxWidth = [112.0, 146.0, 146.0, 214.0];
  static const _minWidth = 100.0;

  /// Visible boxes, parents before their children.
  final List<MapNode> nodes;
  final Map<String, Rect> rects;
  final Size size;

  static Size _measure(MapNode node, TextScaler scaler) {
    final text = TextPainter(
      text: labelOf(node),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    // Wider for a long word, which would be cut in two otherwise.
    text.layout(
      maxWidth: max(
        scaler.scale(_maxWidth[node.depth]) - padding.horizontal,
        text.minIntrinsicWidth.ceilToDouble() + 1,
      ),
    );
    final size = Size(
      // One more, so that rounding never moves a word to a new line.
      max(text.width.ceilToDouble() + 1 + padding.horizontal, _minWidth),
      max(text.height.ceilToDouble() + padding.vertical, 44),
    );
    text.dispose();
    return size;
  }

  static bool _isFilled(MapNode node) => node.depth < 2;

  static TextSpan labelOf(MapNode node) {
    final ink = node.isLocked
        ? AppColors.colorTextSecondary
        : _isFilled(node)
            ? Colors.white
            : AppColors.colorPrimary;
    final style = AppTypography.typeBody.copyWith(
      // Hanken Grotesk has no small numbers for CO₂ and H⁺.
      fontFamilyFallback: const [AppTypography.fontReading],
      letterSpacing: 0,
      height: 1.25,
      color: ink,
    );
    return TextSpan(
      style: style,
      children: [
        TextSpan(
          text: node.title,
          style: TextStyle(
            fontSize: node.depth == 0 ? 16 : 15,
            fontWeight: FontWeight.w700,
          ),
        ),
        if (node.detail case final detail?)
          TextSpan(
            text: '\n$detail',
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.colorTextPrimary,
            ),
          ),
        if (node.asked case final asked? when asked > 0)
          TextSpan(
            text: '\n$asked asked',
            style: TextStyle(
              fontSize: 13,
              color: _isFilled(node) && !node.isLocked
                  ? Colors.white
                  : AppColors.colorTextSecondary,
            ),
          ),
      ],
    );
  }
}
