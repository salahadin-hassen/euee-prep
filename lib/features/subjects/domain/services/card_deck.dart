import 'dart:math';

import '../models/study_card.dart';
import '../models/unit_map.dart';
import '../models/unit_note.dart';

/// A flashcard with the place it comes from.
class DeckCard {
  const DeckCard({
    required this.card,
    required this.grade,
    required this.unit,
    required this.topic,
  });

  final StudyCard card;
  final int grade;
  final int unit;
  final MapTopic topic;

  /// Keeps its mark between versions of the notes, until it is reworded.
  String get id => '$grade/$unit/${card.question}';
  String get topicId => '$grade/$unit/${topic.title}';
}

/// The open cards of a subject, or of one grade or unit of it.
List<DeckCard> deckOf(SubjectNotes notes, {int? grade, int? unit}) => [
      for (final MapEntry(key: g, value: units) in notes.grades.entries)
        if (grade == null || g == grade)
          for (final u in units)
            if (unit == null || u.number == unit)
              for (final card in u.cards)
                if (_topicOf(u, card.topic) case final topic?)
                  DeckCard(card: card, grade: g, unit: u.number, topic: topic),
    ];

MapTopic? _topicOf(UnitNote unit, String title) {
  if (unit.map.isNotEmpty) {
    return unit.map.where((t) => t.title == title).firstOrNull;
  }
  final at = unit.sections.indexWhere((s) => s.title == title);
  return at < 0
      ? null
      : MapTopic(title: title, text: '', section: at + 1, facts: const []);
}

/// When a card comes back: on [due], a [dayOf] number, [gap] days after it was
/// last seen. A card that was never seen has none.
typedef CardMark = ({int due, int gap});

/// The calendar day on this phone, as a number that grows by one a day.
int dayOf(DateTime time) =>
    DateTime.utc(time.year, time.month, time.day).millisecondsSinceEpoch ~/
    Duration.millisecondsPerDay;

const _gaps = [1, 3, 7, 14, 30];

/// After a card was turned over. Going over it again before its day changes
/// nothing, so a card is not pushed far away in one evening.
CardMark markSeen(CardMark? mark, int today) {
  if (mark != null && mark.due > today) return mark;
  final gap = _gaps.firstWhere(
    (gap) => gap > (mark?.gap ?? 0),
    orElse: () => _gaps.last,
  );
  return (due: today + gap, gap: gap);
}

typedef RoundPlan = ({List<DeckCard> cards, int review, int fresh});

const roundSize = 20;

/// Chooses a round: cards whose day has come, and new ones. Topics in [weak],
/// by [DeckCard.topicId], come first, then those that past papers ask most.
/// With [isPractice] it is filled up with cards that could still wait.
RoundPlan planRound(
  List<DeckCard> deck,
  Map<String, CardMark> marks,
  int today, {
  Set<String> weak = const {},
  bool isPractice = false,
}) {
  int weakFirst(DeckCard c) => weak.contains(c.topicId) ? 0 : 1;
  final due = [
    for (final c in deck)
      if (marks[c.id] case final mark? when mark.due <= today) c,
  ]..sortBy((c) => [weakFirst(c), marks[c.id]!.due, -c.topic.askedCount]);

  // Two new cards of each topic, before any topic gets two more.
  final turns = <String, int>{};
  final turn = {
    for (final c in deck)
      if (!marks.containsKey(c.id))
        c: turns.update(c.topicId, (n) => n + 1, ifAbsent: () => 0) ~/ 2,
  };
  final fresh = turn.keys.toList()
    ..sortBy(
      (c) => [turn[c]!, weakFirst(c), -c.topic.askedCount, -c.grade, c.unit],
    );

  // Room for new cards, unless there are too few of them.
  final reviewCount =
      min(due.length, max(roundSize * 3 ~/ 5, roundSize - fresh.length));
  final freshCount = min(fresh.length, roundSize - reviewCount);
  final cards = [
    for (var i = 0; i < max(reviewCount, freshCount); i++) ...[
      if (i < reviewCount) due[i],
      if (i < freshCount) fresh[i],
    ],
  ];
  if (isPractice && cards.length < roundSize) {
    final waiting = [
      for (final c in deck)
        if (marks[c.id] case final mark? when mark.due > today) c,
    ]..sortBy((c) => [marks[c.id]!.due, -c.topic.askedCount]);
    cards.addAll(waiting.take(roundSize - cards.length));
  }
  return (cards: _spread(cards), review: reviewCount, fresh: freshCount);
}

/// Keeps cards of one topic apart, so that each has to be recalled afresh.
List<DeckCard> _spread(List<DeckCard> cards) {
  final left = [...cards];
  final out = <DeckCard>[];
  while (left.isNotEmpty) {
    final last = {
      for (final c in out.skip(max(0, out.length - 3))) c.topicId,
    };
    final next = left.indexWhere((c) => !last.contains(c.topicId));
    out.add(left.removeAt(max(0, next)));
  }
  return out;
}

extension<T> on List<T> {
  /// Stable, by the first number that differs.
  void sortBy(List<int> Function(T) key) {
    final keyed = [
      for (final (i, item) in indexed) (key: [...key(item), i], item: item),
    ]..sort((a, b) {
        for (var i = 0; i < a.key.length; i++) {
          final order = a.key[i].compareTo(b.key[i]);
          if (order != 0) return order;
        }
        return 0;
      });
    setAll(0, [for (final k in keyed) k.item]);
  }
}
