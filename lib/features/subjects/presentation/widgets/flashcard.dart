import 'dart:math';

import 'package:flutter/material.dart';

import '../../../../core/design/subject_palette.dart';
import '../../../../core/design/tokens.dart';
import '../../domain/models/study_card.dart';
import '../../domain/services/card_deck.dart';
import 'note_view.dart';

const _radius = BorderRadius.all(Radius.circular(26));

/// One flashcard: its question, and its answer once [isOpen].
class Flashcard extends StatelessWidget {
  const Flashcard({
    super.key,
    required this.card,
    required this.subjectSlug,
    required this.isOpen,
    this.onFlip,
  });

  final DeckCard card;
  final String subjectSlug;
  final bool isOpen;
  final VoidCallback? onFlip;

  @override
  Widget build(BuildContext context) {
    final front = _Front(card: card, subjectSlug: subjectSlug);
    final back = _Back(card: card, subjectSlug: subjectSlug);
    return Semantics(
      button: true,
      onTapHint: isOpen ? 'see the question' : 'see the answer',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onFlip,
        child: TweenAnimationBuilder<double>(
          tween: Tween(end: isOpen ? 1 : 0),
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 380),
          curve: Curves.easeInOutCubic,
          builder: (context, turn, _) {
            final isBack = turn > 0.5;
            return Transform(
              alignment: Alignment.center,
              transform: Matrix4.identity()
                ..setEntry(3, 2, 0.0011)
                ..rotateY(pi * (isBack ? turn - 1 : turn)),
              child: isBack ? back : front,
            );
          },
        ),
      ),
    );
  }
}

/// The edges of the cards that are still to come.
class CardStack extends StatelessWidget {
  const CardStack({super.key, required this.behind, required this.child});

  /// How many cards wait under this one.
  final int behind;
  final Widget child;

  static const double depth = 18;

  @override
  Widget build(BuildContext context) {
    Widget edge(double inset, double bottom, Color color) => Positioned(
          left: inset,
          right: inset,
          bottom: bottom,
          height: 60,
          child: DecoratedBox(
            decoration: BoxDecoration(color: color, borderRadius: _radius),
          ),
        );
    return Stack(
      clipBehavior: Clip.none,
      children: [
        if (behind > 1) edge(28, 0, AppColors.colorSurfaceMuted),
        if (behind > 0) edge(14, depth / 2, AppColors.colorBorder),
        Positioned.fill(bottom: depth, child: child),
      ],
    );
  }
}

/// Text that fills the card, and scrolls when it does not fit.
class _Page extends StatelessWidget {
  const _Page({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppSpacing.spaceLg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: children,
      ),
    );
  }
}

/// The question on the subject's color, with the ibex of the app behind it.
class _Front extends StatelessWidget {
  const _Front({required this.card, required this.subjectSlug});

  final DeckCard card;
  final String subjectSlug;

  @override
  Widget build(BuildContext context) {
    final asked = card.topic.askedCount;
    final length = card.card.question.length;
    return ClipRRect(
      borderRadius: _radius,
      child: ColoredBox(
        color: SubjectPalette.cardOf(subjectSlug),
        child: LayoutBuilder(
          builder: (context, box) {
            // Larger than the card, so that it reads as a shape.
            final width = min(box.maxWidth * 1.45, box.maxHeight);
            return Stack(
              fit: StackFit.expand,
              children: [
                Positioned(
                  right: (box.maxWidth - width) * 0.62,
                  bottom: -width * 0.25,
                  width: width,
                  child: Image.asset(
                    'assets/brand/ibex.webp',
                    color: Colors.white.withValues(alpha: 0.13),
                    excludeFromSemantics: true,
                  ),
                ),
                _Page(
                  children: [
                    Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      spacing: AppSpacing.spaceMs,
                      children: [
                        Text(
                          card.topic.title,
                          style: AppTypography.typeCaption.copyWith(
                            fontSize: 14,
                            color: Colors.white,
                          ),
                        ),
                        if (asked > 0)
                          Text(
                            asked == 1 ? 'Asked once' : 'Asked $asked times',
                            style: AppTypography.typeCaption.copyWith(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: const Color(0xFFFFE9C4),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.screen),
                    NoteText(
                      card.card.question,
                      style: AppTypography.typeHeading1.copyWith(
                        fontSize: length <= 70
                            ? 28
                            : length <= 105
                                ? 25
                                : 23,
                        letterSpacing: -0.4,
                        color: Colors.white,
                        fontFamilyFallback: const [AppTypography.fontReading],
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _Paper extends StatelessWidget {
  const _Paper({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        color: AppColors.colorSurface,
        borderRadius: _radius,
        border: Border.all(color: AppColors.colorBorder, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: AppColors.colorPrimary.withValues(alpha: 0.1),
            blurRadius: 24,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: ClipRRect(borderRadius: _radius, child: child),
    );
  }
}

class _Topic extends StatelessWidget {
  const _Topic({required this.card, required this.subjectSlug});

  final DeckCard card;
  final String subjectSlug;

  @override
  Widget build(BuildContext context) {
    return Text(
      card.topic.title,
      style: AppTypography.typeCaption.copyWith(
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: SubjectPalette.cardOf(subjectSlug),
      ),
    );
  }
}

const _answerStyle = TextStyle(
  fontFamily: AppTypography.fontUi,
  fontFamilyFallback: [AppTypography.fontReading],
  fontSize: 23,
  height: 1.25,
  letterSpacing: -0.3,
  fontWeight: FontWeight.w700,
  color: AppColors.colorPrimary,
);

class _Back extends StatelessWidget {
  const _Back({required this.card, required this.subjectSlug});

  final DeckCard card;
  final String subjectSlug;

  @override
  Widget build(BuildContext context) {
    final StudyCard(:answer, :chain, :text, :careful, :mixups) = card.card;
    return _Paper(
      child: _Page(
        children: [
          _Topic(card: card, subjectSlug: subjectSlug),
          const SizedBox(height: AppSpacing.spaceMd),
          NoteText(answer, style: _answerStyle),
          if (chain.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.screen),
            _Chain(steps: chain, color: SubjectPalette.cardOf(subjectSlug)),
          ],
          const SizedBox(height: AppSpacing.spaceMd),
          NoteText(text),
          if (careful != null || mixups.isNotEmpty) ...[
            const SizedBox(height: AppSpacing.screen),
            const Divider(
              height: 1,
              thickness: 1.5,
              color: AppColors.colorAccentTint,
            ),
            const SizedBox(height: AppSpacing.spaceMs),
            Text(
              careful == null ? 'Easy to get wrong' : 'Watch out',
              style: AppTypography.typeHeading3
                  .copyWith(color: AppColors.colorWarning),
            ),
            if (careful != null) ...[
              const SizedBox(height: AppSpacing.spaceXs),
              NoteText(careful),
            ],
            for (final (:wrong, :why) in mixups) ...[
              const SizedBox(height: AppSpacing.spaceSm),
              NoteText('**$wrong**', style: _mixupStyle),
              NoteText(why, style: _mixupStyle),
            ],
          ],
        ],
      ),
    );
  }
}

final _mixupStyle = AppTypography.typeBody.copyWith(
  fontSize: 16,
  fontFamilyFallback: const [AppTypography.fontReading],
);

/// Steps under each other, joined by a line.
class _Chain extends StatelessWidget {
  const _Chain({required this.steps, required this.color});

  final List<String> steps;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (final (i, step) in steps.indexed)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SizedBox(
                  width: 14,
                  child: CustomPaint(
                    painter: _Joint(
                      color: color,
                      isFirst: i == 0,
                      isLast: i == steps.length - 1,
                    ),
                  ),
                ),
                const SizedBox(width: AppSpacing.spaceMs),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 5),
                    child: NoteText(
                      step,
                      style: AppTypography.typeHeading3.copyWith(
                        fontFamilyFallback: const [AppTypography.fontReading],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Joint extends CustomPainter {
  const _Joint({
    required this.color,
    required this.isFirst,
    required this.isLast,
  });

  final Color color;
  final bool isFirst;
  final bool isLast;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final line = Paint()
      ..color = color.withValues(alpha: 0.35)
      ..strokeWidth = 2.5;
    if (!isFirst) canvas.drawLine(Offset(center.dx, 0), center, line);
    if (!isLast) {
      canvas.drawLine(center, Offset(center.dx, size.height), line);
    }
    canvas.drawCircle(center, 5.5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_Joint old) =>
      old.color != color || old.isFirst != isFirst || old.isLast != isLast;
}
