import 'dart:math';

import 'package:flutter/material.dart';

import '../../../../core/design/tokens.dart';
import '../models/practice_models.dart';
import 'question_card.dart';

/// Moves a [QuestionList] from outside it.
class QuestionListController {
  _QuestionListState? _state;

  /// Puts a question at the top of the screen.
  void jumpTo(int index) => _state?._jumpTo(index);

  /// Glides to a question when it is close by, otherwise jumps.
  void showQuestion(int index) => _state?._show(index);

  /// Call just before a question grows its explanation, so that the list can
  /// follow it once it is laid out.
  void followGrowth(int index) => _state?._followGrowth(index);
}

/// A whole paper on one page, scrolled from the first question to the last.
///
/// Only the questions near the screen are built, so a 100 question paper
/// with figures scrolls as easily as a short one. Questions differ in height
/// and most aren't laid out yet, so a jump can't compute a distance. Instead
/// the target becomes the list's fixed point: questions before it grow
/// upwards from there, the rest downwards.
class QuestionList extends StatefulWidget {
  const QuestionList({
    super.key,
    required this.controller,
    required this.questions,
    required this.states,
    required this.showFeedback,
    required this.markBuilder,
    this.onSelectOption,
    this.footerBuilder,
    this.initialIndex = 0,
    this.onCurrentChanged,
    this.onScrollEnd,
  });

  final QuestionListController controller;
  final List<QuestionUiModel> questions;
  final List<QuestionAttemptState> states;

  /// Whether the question at an index shows its answer and explanation.
  final bool Function(int index) showFeedback;

  /// The save or flag button beside a question's number.
  final Widget Function(int index) markBuilder;
  final void Function(int index, int option)? onSelectOption;

  /// What follows the answers, such as a "Check answer" button.
  final Widget? Function(int index)? footerBuilder;
  final int initialIndex;

  /// The question being read, as the student scrolls.
  final ValueChanged<int>? onCurrentChanged;
  final VoidCallback? onScrollEnd;

  @override
  State<QuestionList> createState() => _QuestionListState();
}

class _QuestionListState extends State<QuestionList> {
  final _scroll = ScrollController();
  final _centerKey = const ValueKey('anchor');
  final _built = <int, BuildContext>{};
  late int _anchor = widget.initialIndex;
  late int _current = widget.initialIndex;
  bool _isJumping = false;

  /// Questions from more than one paper, such as a set of mistakes.
  late final bool _isMixed =
      widget.questions.map((q) => q.examId).toSet().length > 1;

  @override
  void initState() {
    super.initState();
    widget.controller._state = this;
    _scroll.addListener(_trackCurrent);
  }

  @override
  void didUpdateWidget(QuestionList old) {
    super.didUpdateWidget(old);
    widget.controller._state = this;
  }

  @override
  void dispose() {
    if (widget.controller._state == this) widget.controller._state = null;
    _scroll.dispose();
    super.dispose();
  }

  void _jumpTo(int index) {
    setState(() => _anchor = index);
    // Scrolling reports back at once, while the old layout is still measured:
    // what it finds there is the question being left.
    _isJumping = true;
    _setCurrent(index);
    if (_scroll.hasClients) _scroll.jumpTo(0);
    _isJumping = false;
  }

  void _show(int index) {
    if (index < 0 || index >= widget.questions.length) return;
    final target = _built[index];
    if (target == null || !target.mounted) return _jumpTo(index);
    _setCurrent(index);
    Scrollable.ensureVisible(
      target,
      alignment: 0,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : AppDuration.durationSlow,
      curve: Curves.easeOutCubic,
    );
  }

  void _setCurrent(int index) {
    if (index == _current) return;
    _current = index;
    widget.onCurrentChanged?.call(index);
  }

  /// Top and bottom of a built question, measured from the top of the list.
  (double, double)? _extentOf(int index) {
    final box = _built[index]?.findRenderObject();
    final list = context.findRenderObject();
    if (box is! RenderBox || list is! RenderBox || !box.hasSize) return null;
    final top = box.localToGlobal(Offset.zero, ancestor: list).dy;
    return (top, top + box.size.height);
  }

  void _trackCurrent() {
    if (_isJumping) return;
    final position = _scroll.position;
    if (position.maxScrollExtent > 0 &&
        position.pixels >= position.maxScrollExtent - 1) {
      _setCurrent(widget.questions.length - 1);
      return;
    }
    final line = position.viewportDimension * 0.3;
    int? reading;
    for (final index in _built.keys) {
      final extent = _extentOf(index);
      if (extent == null || extent.$1 > line) continue;
      if (reading == null || index > reading) reading = index;
    }
    if (reading != null) _setCurrent(reading);
  }

  void _followGrowth(int index) {
    final before = _extentOf(index);
    if (before == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final after = mounted ? _extentOf(index) : null;
      if (after == null) return;
      final height = _scroll.position.viewportDimension;
      // Bring the end of the explanation on screen, but not so far that its
      // first line leaves the upper third.
      final distance = min(after.$2 - height, before.$2 - height * 0.35);
      if (distance <= 0) return;
      final target = _scroll.position.pixels + distance;
      if (MediaQuery.disableAnimationsOf(context)) {
        _scroll.jumpTo(target);
      } else {
        _scroll.animateTo(
          target,
          duration: AppDuration.durationSlow,
          curve: Curves.easeOutCubic,
        );
      }
    });
  }

  Widget _item(int index) {
    final passage = splitPassage(widget.questions[index].prompt).$1;
    final previous =
        index == 0 ? null : splitPassage(widget.questions[index - 1].prompt).$1;
    return _Tracked(
      key: ValueKey(index),
      index: index,
      built: _built,
      child: Padding(
        padding: EdgeInsets.fromLTRB(
          6,
          index == 0 ? AppSpacing.spaceSm : AppSpacing.spaceXs,
          6,
          index == widget.questions.length - 1
              ? AppSpacing.spaceXl
              : AppSpacing.spaceXs,
        ),
        child: QuestionCard(
          question: widget.questions[index],
          attemptState: widget.states[index],
          showFeedback: widget.showFeedback(index),
          onSelectOption: (option) =>
              widget.onSelectOption?.call(index, option),
          number: index + 1,
          mark: widget.markBuilder(index),
          footer: widget.footerBuilder?.call(index),
          isPassageShownAbove: passage != null && passage == previous,
          showSource: _isMixed,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollEndNotification>(
      onNotification: (_) {
        widget.onScrollEnd?.call();
        return false;
      },
      child: Scrollbar(
        controller: _scroll,
        child: CustomScrollView(
          controller: _scroll,
          center: _centerKey,
          slivers: [
            SliverList.builder(
              itemCount: _anchor,
              itemBuilder: (_, i) => _item(_anchor - 1 - i),
            ),
            SliverList.builder(
              key: _centerKey,
              itemCount: widget.questions.length - _anchor,
              itemBuilder: (_, i) => _item(_anchor + i),
            ),
          ],
        ),
      ),
    );
  }
}

/// Keeps [built] up to date with the questions that exist right now.
class _Tracked extends StatefulWidget {
  const _Tracked({
    super.key,
    required this.index,
    required this.built,
    required this.child,
  });

  final int index;
  final Map<int, BuildContext> built;
  final Widget child;

  @override
  State<_Tracked> createState() => _TrackedState();
}

class _TrackedState extends State<_Tracked> {
  @override
  void initState() {
    super.initState();
    widget.built[widget.index] = context;
  }

  @override
  void dispose() {
    // A jump may already have built this question again in another place.
    if (widget.built[widget.index] == context) {
      widget.built.remove(widget.index);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
