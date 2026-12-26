import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/app_button.dart';
import '../../../core/design/tokens.dart';
import '../../../core/design/widgets/app_card.dart';
import '../../../core/design/widgets/app_header.dart';
import '../../practice/presentation/practice_launcher.dart';
import '../../progress/domain/models/study_overview.dart';
import '../data/card_marks_provider.dart';
import '../data/chapter_index_provider.dart';
import '../domain/models/subject.dart';
import '../domain/services/card_deck.dart';
import 'notes_screen.dart';
import 'widgets/flashcard.dart';

/// One round of flashcards, and what to do after it. Pops with true for
/// another round.
class FlashcardRoundScreen extends ConsumerStatefulWidget {
  const FlashcardRoundScreen({
    super.key,
    required this.subject,
    required this.overview,
    required this.cards,
  });

  final Subject subject;
  final StudyOverview overview;

  /// At least one.
  final List<DeckCard> cards;

  @override
  ConsumerState<FlashcardRoundScreen> createState() =>
      _FlashcardRoundScreenState();
}

class _FlashcardRoundScreenState extends ConsumerState<FlashcardRoundScreen>
    with SingleTickerProviderStateMixin {
  int _at = 0;
  bool _isOpen = false;

  /// The answer has been seen, so the student may go on, also after turning
  /// the card back.
  bool _wasOpened = false;

  /// How far the card is pushed aside, as a share of the screen's width.
  late final _slide = AnimationController.unbounded(vsync: this);

  @override
  void dispose() {
    _slide.dispose();
    super.dispose();
  }

  void _flip() => setState(() {
        _isOpen = !_isOpen;
        _wasOpened = true;
      });

  Future<void> _next({double direction = -1}) async {
    if (!_wasOpened || _slide.isAnimating) return;
    if (!MediaQuery.disableAnimationsOf(context)) {
      await _slide.animateTo(
        direction * 1.3,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeIn,
      );
      if (!mounted) return;
    }
    ref
        .read(cardMarksProvider(widget.subject.slug).notifier)
        .seen(widget.cards[_at].id, today: dayOf(DateTime.now()));
    setState(() {
      _at++;
      _slide.value = 0;
      _isOpen = _wasOpened = false;
    });
  }

  void _drag(DragUpdateDetails details) {
    if (!_wasOpened || _slide.isAnimating) return;
    _slide.value += details.primaryDelta! / MediaQuery.sizeOf(context).width;
  }

  void _drop(DragEndDetails details) {
    if (!_wasOpened || _slide.isAnimating) return;
    final speed = details.primaryVelocity ?? 0;
    final isFlung = speed.abs() > 500 && speed.sign == _slide.value.sign;
    if (_slide.value.abs() > 0.25 || isFlung) {
      _next(direction: _slide.value.sign);
    } else {
      _settle();
    }
  }

  void _settle() => _slide.animateTo(
        0,
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOut,
      );

  @override
  Widget build(BuildContext context) {
    final cards = widget.cards;
    if (_at == cards.length) {
      return _Finished(
        subject: widget.subject,
        overview: widget.overview,
        cards: cards,
      );
    }
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: AppColors.colorSurface,
        body: SafeArea(
          child: Column(
            children: [
              _Progress(at: _at, length: cards.length),
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.screen,
                  ),
                  child: GestureDetector(
                    onHorizontalDragUpdate: _drag,
                    onHorizontalDragEnd: _drop,
                    onHorizontalDragCancel: () {
                      if (!_slide.isAnimating && _slide.value != 0) _settle();
                    },
                    child: CardStack(
                      behind: cards.length - _at - 1,
                      child: AnimatedBuilder(
                        animation: _slide,
                        builder: (context, card) => Stack(
                          fit: StackFit.expand,
                          clipBehavior: Clip.none,
                          children: [
                            if (_slide.value != 0)
                              if (_at + 1 < cards.length)
                                ExcludeSemantics(
                                  child: Flashcard(
                                    card: cards[_at + 1],
                                    subjectSlug: widget.subject.slug,
                                    isOpen: false,
                                  ),
                                ),
                            Transform.translate(
                              offset: Offset(
                                _slide.value * MediaQuery.sizeOf(context).width,
                                0,
                              ),
                              child: Transform.rotate(
                                angle: _slide.value * 0.16,
                                child: card,
                              ),
                            ),
                          ],
                        ),
                        child: Flashcard(
                          // The next card starts closed.
                          key: ValueKey(_at),
                          card: cards[_at],
                          subjectSlug: widget.subject.slug,
                          isOpen: _isOpen,
                          onFlip: _flip,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen,
                  AppSpacing.spaceSm,
                  AppSpacing.screen,
                  AppSpacing.spaceMd,
                ),
                child: _wasOpened
                    ? AppButton(
                        label: 'Next card',
                        isFullWidth: true,
                        onPressed: _next,
                      )
                    : AppButton(
                        label: 'Turn the card',
                        variant: AppButtonVariant.text,
                        isFullWidth: true,
                        onPressed: _flip,
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Progress extends StatelessWidget {
  const _Progress({required this.at, required this.length});

  final int at;
  final int length;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.spaceXs,
        AppSpacing.spaceXs,
        AppSpacing.screen,
        AppSpacing.spaceSm,
      ),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.close_rounded),
            color: AppColors.colorPrimary,
            tooltip: 'End the round',
            onPressed: () => Navigator.of(context).pop(),
          ),
          const SizedBox(width: AppSpacing.spaceXs),
          Expanded(
            child: ExcludeSemantics(
              child: ClipRRect(
                borderRadius: BorderRadius.circular(AppRadius.radiusFull),
                child: LinearProgressIndicator(
                  value: at / length,
                  minHeight: 6,
                  color: AppColors.colorAccent,
                  backgroundColor: AppColors.colorSurfaceMuted,
                ),
              ),
            ),
          ),
          const SizedBox(width: AppSpacing.spaceMs),
          Text(
            '${at + 1} of $length',
            style: AppTypography.typeCaption
                .copyWith(fontFeatures: AppTypography.tabularFigures),
          ),
        ],
      ),
    );
  }
}

class _Finished extends ConsumerStatefulWidget {
  const _Finished({
    required this.subject,
    required this.overview,
    required this.cards,
  });

  final Subject subject;
  final StudyOverview overview;

  /// At least one.
  final List<DeckCard> cards;

  @override
  ConsumerState<_Finished> createState() => _FinishedState();
}

class _FinishedState extends ConsumerState<_Finished> {
  /// The topic of this round that past papers ask most.
  late final DeckCard _topic = widget.cards.reduce(
    (a, b) => b.topic.askedCount > a.topic.askedCount ? b : a,
  );

  /// Its past questions on this phone.
  late final Future<List<int>> _questions = _load();

  Future<List<int>> _load() async {
    final papers = (await currentOverview(ref, widget.overview))
        .papers
        .where((p) => p.subject.id == widget.subject.id)
        .toList();
    final index = await ref.read(chapterIndexProvider.future);
    final locked = await lockedExamIds(ref, papers.map((p) => p.exam));
    final open = papers.where((p) => !locked.contains(p.exam.id));
    return index.questionIdsAt(_topic.topic.asked, open);
  }

  @override
  Widget build(BuildContext context) {
    final count = widget.cards.length;
    return Scaffold(
      backgroundColor: AppColors.colorBackground,
      body: HeaderPage(
        header: AppHeader(
          title: 'Round finished',
          subtitle: '${widget.subject.title} flashcards',
          leading: HeaderLeading.back,
        ),
        child: ListView(
          padding: const EdgeInsets.all(AppSpacing.screen),
          children: [
            Text(
              count == 1 ? '1 card done' : '$count cards done',
              style: AppTypography.typeHeading1,
            ),
            const SizedBox(height: AppSpacing.spaceXs),
            const Text(
              'New cards come back tomorrow, then after longer and longer '
              'breaks, so that they stay in your head.',
              style: AppTypography.typeBody,
            ),
            FutureBuilder(
              future: _questions,
              builder: (context, snapshot) {
                final ids = snapshot.data ?? const <int>[];
                return Padding(
                  padding: const EdgeInsets.only(top: AppSpacing.spaceLg),
                  child: AppCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          ids.isEmpty
                              ? 'Read more about it'
                              : 'Now use it in the exam',
                          style: AppTypography.typeHeading3,
                        ),
                        const SizedBox(height: AppSpacing.spaceXs),
                        Text(
                          ids.isEmpty
                              ? 'The note explains ${_topic.topic.title} step '
                                  'by step.'
                              : 'Past papers ask about ${_topic.topic.title}. '
                                  'Try it while it is fresh.',
                          style: AppTypography.typeBody,
                        ),
                        const SizedBox(height: AppSpacing.spaceMd),
                        if (ids.isNotEmpty) ...[
                          AppButton(
                            label: ids.length == 1
                                ? 'Practise 1 past question'
                                : 'Practise ${ids.length} past questions',
                            onPressed: () => openUnitPractice(
                              context,
                              ref,
                              widget.overview,
                              questionIds: ids,
                              title: _topic.topic.title,
                            ),
                          ),
                          const SizedBox(height: AppSpacing.spaceSm),
                        ],
                        AppButton(
                          label: 'Read the note',
                          variant: AppButtonVariant.secondary,
                          onPressed: () => openUnitNote(
                            context,
                            ref,
                            overview: widget.overview,
                            subject: widget.subject,
                            grade: _topic.grade,
                            unit: _topic.unit,
                            section: _topic.topic.section,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: AppSpacing.spaceLg),
            AppButton(
              label: 'Another round',
              variant: AppButtonVariant.secondary,
              onPressed: () => Navigator.of(context).pop(true),
            ),
            const SizedBox(height: AppSpacing.spaceSm),
            AppButton(
              label: 'Done',
              variant: AppButtonVariant.text,
              onPressed: () => Navigator.of(context).pop(),
            ),
          ],
        ),
      ),
    );
  }
}
