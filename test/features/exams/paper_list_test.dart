import 'dart:io';

import 'package:euee_prep/features/exams/data/paper_list_provider.dart';
import 'package:euee_prep/features/exams/domain/models/published_paper.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final text = File('assets/papers/papers.json').readAsStringSync();
  final papers = parsePaperList(text);

  test('the built-in list names every paper once, with the four free ones',
      () {
    expect(papers, hasLength(55));
    expect({for (final p in papers) p.packId}, hasLength(55));
    expect(
      {
        for (final p in papers)
          if (p.access != PaperAccess.paid) p.packId,
      },
      {
        'mathematics-2016-natural_science',
        'mathematics-2016-social_science',
        'physics-2016-natural_science',
        'geography-2016-social_science',
      },
    );
    for (final p in papers) {
      expect(p.stream, isIn(['natural_science', 'social_science']));
      expect(p.questionCount, greaterThan(0));
      expect(p.sizeBytes, greaterThan(0));
    }
  });

  test('a re-sit keeps its round', () {
    final resit = papers.singleWhere((p) => p.packId.contains('-r'));
    expect(PublishedPaper.roundOf(resit.packId), 3);
    expect(resit.year, 2018);
    expect(PublishedPaper.roundOf('english-2018-natural_science'), 1);
  });

  test('it holds no question text', () {
    expect(text, isNot(contains('prompt')));
    expect(text.length, lessThan(8000));
  });
}
