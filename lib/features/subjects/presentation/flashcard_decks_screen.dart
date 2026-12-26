import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/app_button.dart';
import '../../../core/design/tokens.dart';
import '../../../core/design/widgets/app_card.dart';
import '../../../core/design/widgets/app_header.dart';
import '../../../core/design/widgets/status_message.dart';
import '../../../core/design/widgets/subject_icon_tile.dart';
import '../../../core/providers.dart';
import '../../account/presentation/unlock_screen.dart';
import '../../practice/presentation/practice_launcher.dart';
import '../../progress/domain/models/study_overview.dart';
import '../data/card_marks_provider.dart';
import '../data/chapter_index_provider.dart';
import '../data/unit_note_provider.dart';
import '../domain/models/chapter_index.dart';
import '../domain/models/subject.dart';
import '../domain/models/unit_note.dart';
import '../domain/services/card_deck.dart';
import 'flashcard_round_screen.dart';
import 'widgets/notes_access_cards.dart';
import 'widgets/notes_subject_list.dart';

const _padding = EdgeInsets.fromLTRB(
  AppSpacing.screen,
  AppSpacing.screen,
  AppSpacing.screen,
  AppSpacing.spaceLg,
);

int _count(Iterable<UnitNote> units) =>
    units.fold(0, (sum, unit) => sum + unit.cardCount);

String _cards(int count) => count == 1 ? '1 card' : '$count cards';

/// "148 of 592 cards free".
String _freeText(Iterable<UnitNote> units) =>
    '${_count(units.where((unit) => !unit.isLocked))} of ${_count(units)} '
    'cards free';

/// More, Flashcards: every subject.
class FlashcardSubjectsScreen extends ConsumerWidget {
  const FlashcardSubjectsScreen({super.key, required this.overview});

  final StudyOverview overview;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Scaffold(
      backgroundColor: AppColors.colorBackground,
      body: HeaderPage(
        header: const AppHeader(
          title: 'Flashcards',
          subtitle: 'A short round every day, the most asked topics first',
          leading: HeaderLeading.back,
        ),
        child: AsyncView(
          value: ref.watch(sampleNotesProvider),
          onRetry: () => ref.invalidate(sampleNotesProvider),
          loading: const CardListSkeleton(),
          data: (notes) => ListView(
            padding: _padding,
            children: [
              NotesSubjectList(
                subjects: overview.subjects,
                notes: notes,
                emptyText: 'No flashcards yet',
                detailOf: (notes) => switch (_count(notes.units)) {
                  0 => null,
                  final count => _cards(count),
                },
                freeTextOf: (notes) => _freeText(notes.units),
                onOpen: (subject) => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => SubjectFlashcardsScreen(
                      subject: subject,
                      overview: overview,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The rounds of one subject, or the units of one [grade] of it. The cards
/// come with the subject's notes, in the same download.
class SubjectFlashcardsScreen extends ConsumerWidget {
  const SubjectFlashcardsScreen({
    super.key,
    required this.subject,
    required this.overview,
    this.grade,
  });

  final Subject subject;
  final StudyOverview overview;
  final int? grade;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final notes = subjectNotesProvider(subject.slug);
    final marks = cardMarksProvider(subject.slug);
    return Scaffold(
      backgroundColor: AppColors.colorBackground,
      body: HeaderPage(
        header: AppHeader(
          title: subject.title,
          subtitle: grade == null ? 'Flashcards' : 'Grade $grade flashcards',
          leading: HeaderLeading.back,
          actions: [
            Padding(
              padding: const EdgeInsets.only(right: AppSpacing.spaceMs),
              child: SubjectIconTile(
                slug: subject.slug,
                size: 40,
                onNavy: true,
              ),
            ),
          ],
        ),
        child: AsyncView(
          value: ref.watch(notes),
          onRetry: () => ref.invalidate(notes),
          loading: const CardListSkeleton(),
          data: (notes) => AsyncView(
            value: ref.watch(marks),
            onRetry: () => ref.invalidate(marks),
            loading: const CardListSkeleton(),
            data: (marks) => ListView(
              padding: _padding,
              children: grade == null
                  ? _rounds(context, ref, notes, marks)
                  : _units(context, ref, notes, grade!, marks),
            ),
          ),
        ),
      ),
    );
  }

  /// The download, for a student who has paid.
  List<Widget> _download(WidgetRef ref, SubjectNotes notes) => [
        if (_hasAccess(ref) && (notes.hasLocked || notes.version != null)) ...[
          NotesDownloadCard(
            subject: subject,
            notes: notes,
            pack: ref.watch(notePacksProvider).valueOrNull?[subject.slug],
          ),
          const SizedBox(height: AppSpacing.spaceMd),
        ],
      ];

  /// The offer, below what is free.
  List<Widget> _offer(WidgetRef ref, SubjectNotes notes) => [
        if (!_hasAccess(ref) &&
            (grade == null
                ? notes.hasLocked
                : !SubjectNotes.isFree(notes.grades[grade] ?? const []))) ...[
          const SizedBox(height: AppSpacing.spaceMd),
          NotesUnlockCard(notes: notes, grade: grade),
        ],
      ];

  static bool _hasAccess(WidgetRef ref) =>
      ref.watch(lifetimeAccessProvider).valueOrNull ?? false;

  List<Widget> _rounds(
    BuildContext context,
    WidgetRef ref,
    SubjectNotes notes,
    Map<String, CardMark> marks,
  ) {
    final deck = deckOf(notes);
    final weak = _weakTopics(
      ref.watch(chapterIndexProvider).valueOrNull,
      deck,
      overview,
    );
    final plan = planRound(deck, marks, dayOf(DateTime.now()), weak: weak);
    final weakCards = deck.where((c) => weak.contains(c.topicId)).toList();
    final grades = notes.grades.keys.toList()..sort((a, b) => b - a);
    final isLimited = !_hasAccess(ref) && notes.hasLocked;
    void start(List<DeckCard> cards) => _start(context, ref, cards);
    return [
      _Today(
        plan: plan,
        seen: deck.where((c) => marks.containsKey(c.id)).length,
        total: deck.length,
        onStart: () => start(deck),
      ),
      const SizedBox(height: AppSpacing.spaceMd),
      ..._download(ref, notes),
      const SizedBox(height: AppSpacing.spaceSm),
      const Text('Or choose', style: AppTypography.typeHeading3),
      const SizedBox(height: AppSpacing.spaceSm),
      if (notes.isGuide)
        _unitList(context, ref, notes, SubjectNotes.guide, marks)
      else
        AppListCard(
          rows: [
            AppListRow(
              leading: const _Badge(Icons.trending_up_rounded),
              title: 'From your mistakes',
              subtitle: weakCards.isEmpty
                  ? 'Topics you get wrong in past papers'
                  : '${_cards(weakCards.length)} on what you got wrong in papers',
              onTap: weakCards.isEmpty ? null : () => start(weakCards),
            ),
            for (final grade in grades)
              if (_count(notes.grades[grade]!) case final count when count > 0)
                AppListRow(
                  leading: isLimited &&
                          !SubjectNotes.isFree(notes.grades[grade]!)
                      ? const AppIconBadge.locked(icon: Icons.style_outlined)
                      : const _Badge(Icons.style_outlined),
                  title: 'Grade $grade',
                  subtitle:
                      isLimited && !SubjectNotes.isFree(notes.grades[grade]!)
                          ? _freeText(notes.grades[grade]!)
                          : '${notes.grades[grade]!.length} units, '
                              '${_cards(count)}',
                  isLocked:
                      isLimited && !SubjectNotes.isFree(notes.grades[grade]!),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => SubjectFlashcardsScreen(
                        subject: subject,
                        overview: overview,
                        grade: grade,
                      ),
                    ),
                  ),
                ),
          ],
        ),
      ..._offer(ref, notes),
    ];
  }

  List<Widget> _units(
    BuildContext context,
    WidgetRef ref,
    SubjectNotes notes,
    int grade,
    Map<String, CardMark> marks,
  ) {
    final units = notes.grades[grade] ?? const [];
    final deck = deckOf(notes, grade: grade);
    return [
      ..._download(ref, notes),
      AppButton(
        label: units.any((unit) => unit.isLocked)
            ? 'Start with the open units'
            : 'Start with all of Grade $grade',
        onPressed: deck.isEmpty ? null : () => _start(context, ref, deck),
      ),
      const SizedBox(height: AppSpacing.spaceMd),
      _unitList(context, ref, notes, grade, marks),
      ..._offer(ref, notes),
    ];
  }

  Widget _unitList(
    BuildContext context,
    WidgetRef ref,
    SubjectNotes notes,
    int grade,
    Map<String, CardMark> marks,
  ) {
    final hasAccess = _hasAccess(ref);
    return AppListCard(
      rows: [
        for (final unit in notes.grades[grade] ?? const <UnitNote>[])
          if (unit.isLocked)
            AppListRow(
              leading: const AppIconBadge.locked(icon: Icons.style_outlined),
              title: '${unit.number}. ${unit.title}',
              subtitle: _cards(unit.cardCount),
              isLocked: !hasAccess,
              // With the unlock, the download is offered above.
              onTap: hasAccess ? null : () => openLifetimeUnlock(context),
            )
          else
            _openUnit(context, ref, notes, grade, unit, marks),
      ],
    );
  }

  Widget _openUnit(
    BuildContext context,
    WidgetRef ref,
    SubjectNotes notes,
    int grade,
    UnitNote unit,
    Map<String, CardMark> marks,
  ) {
    final deck = deckOf(notes, grade: grade, unit: unit.number);
    final seen = deck.where((c) => marks.containsKey(c.id)).length;
    return AppListRow(
      leading: const _Badge(Icons.style_outlined),
      title: '${unit.number}. ${unit.title}',
      subtitle: seen == 0
          ? _cards(unit.cardCount)
          : '$seen of ${unit.cardCount} cards seen',
      onTap: deck.isEmpty ? null : () => _start(context, ref, deck),
    );
  }

  /// The topics whose past questions the student last answered wrongly.
  Set<String> _weakTopics(
    ChapterIndex? index,
    List<DeckCard> deck,
    StudyOverview overview,
  ) {
    final wrong = {...?overview.mistakesBySubject[subject.id]};
    if (index == null || wrong.isEmpty) return const {};
    final papers = overview.papers.where((p) => p.subject.id == subject.id);
    return {
      for (final card in deck)
        if (index.questionIdsAt(card.topic.asked, papers).any(wrong.contains))
          card.topicId,
    };
  }

  /// Rounds from [cards], as long as the student asks for another.
  Future<void> _start(
    BuildContext context,
    WidgetRef ref,
    List<DeckCard> cards,
  ) async {
    final weak = _weakTopics(
      await ref.read(chapterIndexProvider.future),
      cards,
      await currentOverview(ref, overview),
    );
    var isWanted = true;
    while (isWanted) {
      final marks = await ref.read(cardMarksProvider(subject.slug).future);
      if (!context.mounted) return;
      final plan = planRound(
        cards,
        marks,
        dayOf(DateTime.now()),
        weak: weak,
        isPractice: true,
      );
      if (plan.cards.isEmpty) return;
      isWanted = await Navigator.of(context).push<bool>(
            MaterialPageRoute<bool>(
              builder: (_) => FlashcardRoundScreen(
                subject: subject,
                overview: overview,
                cards: plan.cards,
              ),
            ),
          ) ??
          false;
    }
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.icon);

  final IconData icon;

  @override
  Widget build(BuildContext context) => AppIconBadge(
        icon: icon,
        color: AppColors.colorSecondary,
        tint: AppColors.colorTint,
      );
}

/// What the app has chosen for today.
class _Today extends StatelessWidget {
  const _Today({
    required this.plan,
    required this.seen,
    required this.total,
    required this.onStart,
  });

  final RoundPlan plan;

  /// Of the [total] cards that are open.
  final int seen;
  final int total;
  final VoidCallback onStart;

  @override
  Widget build(BuildContext context) {
    final (:cards, :review, :fresh) = plan;
    // About a third of a minute for each card.
    final minutes = (cards.length / 3).ceil();
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            cards.isEmpty
                ? 'Done for today'
                : '${_cards(cards.length)} for you',
            style: AppTypography.typeHeading1,
          ),
          const SizedBox(height: AppSpacing.spaceXs),
          Text(
            cards.isEmpty
                ? 'You have seen every open card. They come back on the day '
                    'you need them.'
                : [
                    if (review > 0) '$review to review',
                    if (fresh > 0) '$fresh new',
                    'about $minutes min',
                  ].join(', '),
            style: AppTypography.typeBody,
          ),
          const SizedBox(height: AppSpacing.spaceMd),
          AppButton(
            label: cards.isEmpty ? 'Go over them anyway' : 'Start',
            onPressed: onStart,
          ),
          const SizedBox(height: AppSpacing.spaceMs),
          Text(
            '$seen of $total cards seen',
            textAlign: TextAlign.center,
            style: AppTypography.typeCaption,
          ),
        ],
      ),
    );
  }
}
