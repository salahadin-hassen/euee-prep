import 'package:flutter_test/flutter_test.dart';

import 'package:euee_prep/features/subjects/domain/models/study_card.dart';
import 'package:euee_prep/features/subjects/domain/models/unit_map.dart';
import 'package:euee_prep/features/subjects/domain/services/card_deck.dart';

MapTopic _topic(String title, int asked) => MapTopic(
      title: title,
      text: '',
      section: 1,
      facts: const [],
      asked: {'p': List.generate(asked, (i) => i + 1)},
    );

List<DeckCard> _cards(String topic, int asked, int count) {
  final t = _topic(topic, asked);
  return [
    for (var i = 0; i < count; i++)
      DeckCard(
        grade: 9,
        unit: 1,
        topic: t,
        card: StudyCard(
          topic: topic,
          question: '$topic$i',
          answer: '',
          text: '',
        ),
      ),
  ];
}

List<String> _names(Iterable<DeckCard> cards) =>
    [for (final c in cards) c.card.question];

void main() {
  test('a card comes back later each time, but not twice in a day', () {
    var mark = markSeen(null, 100);
    expect(mark, (due: 101, gap: 1));
    expect(markSeen(mark, 100), mark);
    for (final gap in [3, 7, 14, 30, 30]) {
      mark = markSeen(mark, mark.due);
      expect(mark.gap, gap);
    }
  });

  test('a day starts at midnight on the phone', () {
    final late = dayOf(DateTime(2026, 12, 26, 23, 59));
    expect(dayOf(DateTime(2026, 12, 26)), late);
    expect(dayOf(DateTime(2026, 12, 27)), late + 1);
  });

  test('new cards: weak topics, then the most asked, two of each at first', () {
    final deck = [
      ..._cards('rare', 1, 3),
      ..._cards('often', 9, 4),
      ..._cards('weak', 0, 2),
    ];
    final plan = planRound(deck, const {}, 0, weak: {'9/1/weak'});
    expect((plan.review, plan.fresh), (0, 9));
    final names = _names(plan.cards);
    expect(names.take(3), ['weak0', 'often0', 'rare0']);
    expect(names.indexOf('rare1'), lessThan(names.indexOf('often2')));
  });

  test('a round has room for new cards', () {
    final deck = [
      for (var i = 0; i < 30; i++) ..._cards('old$i-', 1, 1),
      for (var i = 0; i < 30; i++) ..._cards('new$i-', 1, 1),
    ];
    final old = deck.take(30).toList();
    final marks = {for (final c in old) c.id: (due: 5, gap: 3)};
    final plan = planRound(deck, marks, 5, weak: {old.last.topicId});
    expect((plan.cards.length, plan.review, plan.fresh), (20, 12, 8));
    expect(_names(plan.cards).first, 'old29-0');
    // Nothing new is left: the whole round is review.
    expect(planRound(old, marks, 5).review, 20);
    // Nothing is due.
    expect(planRound(old, marks, 4).cards, isEmpty);
    expect(planRound(old, marks, 4, isPractice: true).cards, hasLength(20));
  });

  test('cards of one topic do not follow each other', () {
    final deck = [
      for (final t in ['a', 'b', 'c', 'd']) ..._cards(t, 2, 3),
    ];
    final cards = planRound(deck, const {}, 0).cards;
    expect(cards.toSet(), deck.toSet());
    for (var i = 1; i < 9; i++) {
      expect(cards[i].topicId, isNot(cards[i - 1].topicId));
    }
  });
}
