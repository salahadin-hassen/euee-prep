import '../../../progress/domain/models/study_overview.dart';

/// One unit of a Grade 9 to 12 textbook.
class TextbookUnit {
  const TextbookUnit({
    required this.grade,
    required this.number,
    required this.title,
    this.sameAsGrade,
  });

  final int grade;
  final int number;
  final String title;

  /// Another grade whose unit of this number covers the same ground (the
  /// History books of Grades 9 and 11, and of 10 and 12).
  final int? sameAsGrade;
}

/// The questions of one unit. [unit] is null for questions on topics the new
/// textbooks no longer teach.
class UnitQuestions {
  const UnitQuestions({
    required this.unit,
    required this.count,
    this.questionIds = const [],
  });

  final TextbookUnit? unit;
  final int count;

  /// Empty when the paper is not on the phone.
  final List<int> questionIds;
}

/// Which textbook unit each question of each paper belongs to, as shipped in
/// `assets/chapters/chapters.json` (built by `tool/chapters/build.py`).
///
/// Papers are matched by pack id and position. One this index doesn't know,
/// or whose length differs, is left out rather than guessed at.
class ChapterIndex {
  const ChapterIndex._(this._units, this._papers);

  factory ChapterIndex.fromJson(Map<String, dynamic> json) {
    final sameUnits = json['same_units'] as Map<String, dynamic>;
    final units = <String, Map<String, TextbookUnit>>{};
    (json['units'] as Map<String, dynamic>).forEach((slug, grades) {
      // Read both ways: 9 is the same as 11, and 11 the same as 9.
      final twins = <String, String>{};
      ((sameUnits[slug] as Map<String, dynamic>?) ?? const {})
          .forEach((a, b) => twins
            ..[a] = b as String
            ..[b] = a);
      units[slug] = {
        for (final entry in (grades as Map<String, dynamic>).entries)
          for (final (i, title) in (entry.value as List).indexed)
            '${entry.key}-${i + 1}': TextbookUnit(
              grade: int.parse(entry.key),
              number: i + 1,
              title: title as String,
              sameAsGrade: int.tryParse(twins[entry.key] ?? ''),
            ),
      };
    });
    return ChapterIndex._(units, {
      for (final entry in (json['papers'] as Map<String, dynamic>).entries)
        entry.key: (entry.value as String).split(' '),
    });
  }

  static const _noUnit = 'x';

  /// By subject slug, then by "grade-unit".
  final Map<String, Map<String, TextbookUnit>> _units;

  /// By pack id: the unit code of each question, in paper order.
  final Map<String, List<String>> _papers;

  /// False for English and SAT, which follow no textbook units.
  bool hasUnits(String subjectSlug) => _units.containsKey(subjectSlug);

  /// The units one paper asks about, Grade 12 first. Pass [questionIds] when
  /// the paper is on the phone. Empty when the paper isn't in the index.
  List<UnitQuestions> unitsOfPaper(
    String subjectSlug,
    String packId, {
    List<int>? questionIds,
  }) {
    final units = _units[subjectSlug];
    final codes = _papers[packId];
    if (units == null || codes == null) return const [];
    if (questionIds != null && questionIds.length != codes.length) {
      return const [];
    }
    final positions = <String, List<int>>{};
    for (final (i, code) in codes.indexed) {
      positions.putIfAbsent(code, () => []).add(i);
    }
    return _sorted([
      for (final MapEntry(key: code, value: at) in positions.entries)
        UnitQuestions(
          unit: units[code],
          count: at.length,
          questionIds: [
            if (questionIds != null)
              for (final i in at) questionIds[i],
          ],
        ),
    ]);
  }

  /// Every unit of all four grades with its questions from [papers], Grade 12
  /// first, whether or not it has any.
  List<UnitQuestions> unitsOfSubject(
    String subjectSlug,
    Iterable<PaperProgress> papers,
  ) {
    final units = _units[subjectSlug];
    if (units == null) return const [];
    final idsByCode = <String, List<int>>{};
    for (final paper in papers) {
      final codes = _papers[packIdOf(paper.exam.sourcePackId)];
      final ids = paper.exam.questionIds;
      if (codes == null || codes.length != ids.length) continue;
      for (final (i, code) in codes.indexed) {
        idsByCode.putIfAbsent(code, () => []).add(ids[i]);
      }
    }
    List<int> idsOf(String code, TextbookUnit unit) =>
        idsByCode[code] ??
        (unit.sameAsGrade == null
            ? null
            : idsByCode['${unit.sameAsGrade}-${unit.number}']) ??
        const [];

    final other = idsByCode[_noUnit];
    return _sorted([
      for (final MapEntry(key: code, value: unit) in units.entries)
        UnitQuestions(
          unit: unit,
          count: idsOf(code, unit).length,
          questionIds: idsOf(code, unit),
        ),
      if (other != null)
        UnitQuestions(unit: null, count: other.length, questionIds: other),
    ]);
  }

  /// The questions that [asked] numbers, by pack id, from the [papers] on the
  /// phone. A paper this index doesn't know is left out, as everywhere here.
  List<int> questionIdsAt(
    Map<String, List<int>> asked,
    Iterable<PaperProgress> papers,
  ) =>
      [
        for (final paper in papers)
          if (packIdOf(paper.exam.sourcePackId) case final packId?)
            if (_papers[packId]?.length == paper.exam.questionIds.length)
              for (final number in asked[packId] ?? const <int>[])
                paper.exam.questionIds[number - 1],
      ];

  static List<UnitQuestions> _sorted(List<UnitQuestions> units) => units
    ..sort((a, b) {
      final (x, y) = (a.unit, b.unit);
      if (x == null || y == null) return x == y ? 0 : (x == null ? 1 : -1);
      final byGrade = y.grade.compareTo(x.grade);
      return byGrade != 0 ? byGrade : x.number.compareTo(y.number);
    });
}
