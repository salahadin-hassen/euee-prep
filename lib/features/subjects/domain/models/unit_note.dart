import 'study_card.dart';
import 'unit_map.dart';

/// The notes of one subject: one note per grade, its textbook units as
/// chapters. English and SAT follow no textbook and have a single guide
/// instead, kept as grade [guide], whose chapters are parts. Text may hold `**bold**`, `_{subscript}` and `^{superscript}`.
class SubjectNotes {
  const SubjectNotes(this.grades, {this.version});

  /// The file a subject's download holds.
  factory SubjectNotes.fromJson(Map<String, dynamic> json) {
    if (json['format'] != 1) {
      throw FormatException('Unknown notes format: ${json['format']}');
    }
    return SubjectNotes(
      {
        for (final grade in json['grades'] as List)
          (grade as Map<String, dynamic>)['grade'] as int: unitsFrom(grade),
      },
      version: json['version'] as String,
    );
  }

  static List<UnitNote> unitsFrom(Map<String, dynamic> grade) => [
        for (final unit in grade['units'] as List)
          UnitNote.fromJson(unit as Map<String, dynamic>),
      ];

  /// Stands in for a grade in [grades].
  static const guide = 0;

  /// The guide to the exam itself, kept like a subject's notes.
  static const examSlug = 'exam';

  /// "Grade 11, Unit 3", or "Part 3" of a guide.
  static String unitName(int grade, int unit) =>
      grade == guide ? 'Part $unit' : 'Grade $grade, Unit $unit';

  final Map<int, List<UnitNote>> grades;

  /// Of the download on this phone. Null when only the free units are here.
  final String? version;

  bool get isEmpty => grades.isEmpty;

  /// Whether some units need the download.
  bool get hasLocked =>
      grades.values.any((units) => units.any((unit) => unit.isLocked));

  /// Units, or parts of a guide.
  Iterable<UnitNote> get units => grades.values.expand((units) => units);

  static bool isFree(List<UnitNote> units) =>
      units.every((unit) => !unit.isLocked);

  bool get isGuide => grades.keys.every((grade) => grade == guide);

  UnitNote? unit(int grade, int number) =>
      grades[grade]?.where((unit) => unit.number == number).firstOrNull;
}

/// One chapter of a grade's note.
class UnitNote {
  const UnitNote({
    required this.number,
    required this.title,
    this.intro = const [],
    this.sections = const [],
    this.map = const [],
    this.asked,
    this.cards = const [],
    this.cardCount = 0,
  });

  factory UnitNote.fromJson(Map<String, dynamic> json) => UnitNote(
        number: json['unit'] as int,
        title: json['title'] as String,
        intro: _blocks(json['intro'] ?? const <Object>[]),
        sections: [
          for (final section in json['sections'] as List? ?? const <Object>[])
            NoteSection(
              (section as Map<String, dynamic>)['title'] as String,
              _blocks(section['blocks']),
            ),
        ],
        map: [
          for (final topic in json['map'] as List? ?? const <Object>[])
            MapTopic.fromJson(topic as Map<String, dynamic>),
        ],
        asked: json['asked'] as int?,
        cards: [
          for (final card in json['cards'] as List? ?? const <Object>[])
            StudyCard.fromJson(card as Map<String, dynamic>),
        ],
        cardCount: json['card_count'] as int? ?? 0,
      );

  final int number;
  final String title;

  /// Before the first section.
  final List<NoteBlock> intro;

  /// Empty for a paid unit that is not on this phone.
  final List<NoteSection> sections;

  /// The unit's branch of the mind map. Empty when it has none, or is locked.
  final List<MapTopic> map;

  /// Questions from this unit in all past papers. Null when the subject has no
  /// mind map yet.
  final int? asked;

  /// Empty when the unit has no flashcards, or is locked.
  final List<StudyCard> cards;

  /// Known for a locked unit too.
  final int cardCount;

  bool get isLocked => sections.isEmpty;

  /// A subject on trial can have all its maps open and only some notes.
  bool get isMapLocked => map.isEmpty;
}

List<NoteBlock> _blocks(Object? json) =>
    [for (final b in json as List) _block(b as Map<String, dynamic>)];

List<String> _strings(Object? json) => (json as List).cast<String>();

List<(String, String)> _pairs(List<dynamic> json) => [
      for (final pair in json)
        if (_strings(pair) case [final first, final second])
          (first, second)
        else
          throw FormatException('Expected two texts: $pair'),
    ];

NoteBlock _block(Map<String, dynamic> json) => switch (json) {
      {'text': final String text} => NoteParagraph(text),
      {'exam': final String text} => NoteExam(text),
      {'careful': final String text} => NoteCareful(text),
      {'remember': final List<dynamic> items} => NoteRemember(_strings(items)),
      {'quiz': final List<dynamic> pairs} => NoteQuiz(_pairs(pairs)),
      {'formula': final List<dynamic> lines, 'label': final String label} =>
        NoteFormula(label, _strings(lines)),
      {'bullets': final List<dynamic> items} => NoteList(_strings(items)),
      {'steps': final List<dynamic> items} =>
        NoteList(_strings(items), isNumbered: true),
      {'points': final List<dynamic> points} => NotePoints([
          for (final (title, detail) in _pairs(points))
            (title: title, detail: detail),
        ]),
      {'table': final List<dynamic> rows} =>
        NoteTable([for (final row in rows) _strings(row)]),
      {
        'example': final String title,
        'blocks': final List<dynamic> blocks,
        'answer': final String answer,
      } =>
        NoteExample(title, _blocks(blocks), answer),
      _ => throw FormatException('Unknown note block: ${json.keys}'),
    };

class NoteSection {
  const NoteSection(this.title, this.blocks);
  final String title;
  final List<NoteBlock> blocks;
}

sealed class NoteBlock {
  const NoteBlock();
}

class NoteParagraph extends NoteBlock {
  const NoteParagraph(this.text);
  final String text;
}

/// What past papers asked from this unit, and so what to learn first.
class NoteExam extends NoteBlock {
  const NoteExam(this.text);
  final String text;
}

/// A mistake that costs marks.
class NoteCareful extends NoteBlock {
  const NoteCareful(this.text);
  final String text;
}

/// The few facts to know by heart.
class NoteRemember extends NoteBlock {
  const NoteRemember(this.items);
  final List<String> items;
}

/// Questions to answer before looking.
class NoteQuiz extends NoteBlock {
  const NoteQuiz(this.questions);
  final List<(String question, String answer)> questions;
}

class NoteFormula extends NoteBlock {
  const NoteFormula(this.label, this.lines);
  final String label;
  final List<String> lines;
}

class NoteList extends NoteBlock {
  const NoteList(this.items, {this.isNumbered = false});
  final List<String> items;
  final bool isNumbered;
}

/// Terms, each with a line of explanation.
class NotePoints extends NoteBlock {
  const NotePoints(this.points);
  final List<({String title, String detail})> points;
}

/// The first row names the columns.
class NoteTable extends NoteBlock {
  const NoteTable(this.rows);
  final List<List<String>> rows;
}

class NoteExample extends NoteBlock {
  const NoteExample(this.title, this.blocks, this.answer);
  final String title;
  final List<NoteBlock> blocks;
  final String answer;
}

enum NoteScript { none, sub, sup }

/// A stretch of text in one style.
typedef NoteRun = ({String text, bool isBold, NoteScript script});

List<NoteRun> parseNoteText(String source) {
  final runs = <NoteRun>[];
  var isBold = false;
  var at = 0;

  void add(String text, [NoteScript script = NoteScript.none]) {
    if (text.isEmpty) return;
    runs.add((text: text, isBold: isBold, script: script));
  }

  for (final mark in _mark.allMatches(source)) {
    add(source.substring(at, mark.start));
    at = mark.end;
    if (mark[0] == '**') {
      isBold = !isBold;
    } else {
      add(mark[2]!, mark[1] == '_' ? NoteScript.sub : NoteScript.sup);
    }
  }
  add(source.substring(at));
  return runs;
}

final _mark = RegExp(r'\*\*|([_^])\{([^}]*)\}');
