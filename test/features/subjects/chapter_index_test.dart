import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:euee_prep/features/content/domain/models/exam.dart';
import 'package:euee_prep/features/progress/domain/models/study_overview.dart';
import 'package:euee_prep/features/subjects/domain/models/chapter_index.dart';
import 'package:euee_prep/features/subjects/domain/models/subject.dart';

PaperProgress _paper(String packId, List<int> questionIds) => PaperProgress(
      exam: Exam(
        id: 1,
        sourcePackId: '$packId#1',
        packLocalId: packId,
        subjectId: 1,
        examYearEc: 2017,
        questionIds: questionIds,
      ),
      subject: const Subject(id: 1, streamId: 1, slug: 'history', title: 'H'),
      answers: const {},
    );

void main() {
  group('grouping', () {
    final index = ChapterIndex.fromJson({
      'units': {
        'history': {
          '9': ['Early', 'Ancient'],
          '10': ['Modern'],
          '11': ['Early again', 'Ancient again'],
          '12': ['Modern again'],
        },
      },
      'same_units': {
        'history': {'9': '11', '10': '12'},
      },
      'papers': {'p': '11-2 12-1 x 11-2 11-1'},
    });

    String name(UnitQuestions u) => u.unit == null
        ? 'other'
        : '${u.unit!.grade}-${u.unit!.number}';

    test('a paper lists its units, Grade 12 first and older topics last', () {
      final units =
          index.unitsOfPaper('history', 'p', questionIds: [10, 11, 12, 13, 14]);
      expect({for (final u in units) name(u): u.questionIds}, {
        '12-1': [11],
        '11-1': [14],
        '11-2': [10, 13],
        'other': [12],
      });
      expect(units.map(name), ['12-1', '11-1', '11-2', 'other']);
    });

    test('a paper that is not downloaded still has its counts', () {
      final units = index.unitsOfPaper('history', 'p');
      expect(units.map((u) => u.count), [1, 1, 2, 1]);
      expect(units.every((u) => u.questionIds.isEmpty), isTrue);
    });

    test('a paper of another length is left out, not guessed at', () {
      expect(index.unitsOfPaper('history', 'p', questionIds: [1]), isEmpty);
      expect(
        index
            .unitsOfSubject('history', [
              _paper('p', [1, 2]),
            ])
            .every((u) => u.count == 0),
        isTrue,
      );
    });

    test('all grades show, and twin grades share their questions', () {
      final units = index.unitsOfSubject('history', [
        _paper('p', [10, 11, 12, 13, 14]),
        _paper('unknown', [99]),
      ]);
      expect({for (final u in units) name(u): u.questionIds}, {
        '12-1': [11],
        '11-1': [14],
        '11-2': [10, 13],
        '10-1': [11],
        '9-1': [14],
        '9-2': [10, 13],
        'other': [12],
      });
      expect(units.first.unit!.sameAsGrade, 10);
    });

    test('a subject without textbook units has none', () {
      expect(index.hasUnits('english'), isFalse);
      expect(index.unitsOfPaper('english', 'p'), isEmpty);
    });
  });

  test('the shipped index covers four grades and only uses real units', () {
    final json = jsonDecode(
      File('assets/chapters/chapters.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    final index = ChapterIndex.fromJson(json);
    final papers = json['papers'] as Map<String, dynamic>;
    expect(papers, hasLength(35));

    for (final slug in (json['units'] as Map<String, dynamic>).keys) {
      final grades =
          index.unitsOfSubject(slug, const []).map((u) => u.unit!.grade);
      expect(grades.toSet(), {9, 10, 11, 12}, reason: slug);
    }
    for (final MapEntry(key: packId, value: codes) in papers.entries) {
      final units = index.unitsOfPaper(packId.split('-').first, packId);
      final total = units.fold(0, (sum, u) => sum + u.count);
      expect(total, (codes as String).split(' ').length, reason: packId);
      final unknown = units.where((u) => u.unit == null).length;
      expect(unknown, codes.split(' ').contains('x') ? 1 : 0, reason: packId);
    }
  });
}
