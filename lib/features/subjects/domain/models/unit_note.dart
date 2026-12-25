/// A short study note for one textbook unit, as shipped in
/// `assets/notes/<subject>-<grade>-<unit>.json`.
///
/// Text may hold `**bold**`, `_{subscript}` and `^{superscript}`.
class UnitNote {
  const UnitNote({this.intro = const [], required this.sections});

  factory UnitNote.fromJson(Map<String, dynamic> json) => UnitNote(
        intro: _blocks(json['intro']),
        sections: [
          for (final section in json['sections'] as List)
            NoteSection(
              (section as Map<String, dynamic>)['title'] as String,
              _blocks(section['blocks']),
            ),
        ],
      );

  /// Before the first section.
  final List<NoteBlock> intro;
  final List<NoteSection> sections;

  /// The name a unit's note is filed under.
  static String keyOf(String subjectSlug, int grade, int unit) =>
      '$subjectSlug-$grade-$unit';
}

List<NoteBlock> _blocks(Object? json) =>
    [for (final b in json as List) _block(b as Map<String, dynamic>)];

List<String> _strings(Object? json) => (json as List).cast<String>();

NoteBlock _block(Map<String, dynamic> json) => switch (json) {
      {'text': final String text} => NoteParagraph(text),
      {'exam': final String text} => NoteExam(text),
      {'formula': final List<dynamic> lines, 'label': final String label} =>
        NoteFormula(label, _strings(lines)),
      {'bullets': final List<dynamic> items} => NoteList(_strings(items)),
      {'steps': final List<dynamic> items} =>
        NoteList(_strings(items), isNumbered: true),
      {'points': final List<dynamic> points} => NotePoints([
          for (final point in points)
            if (_strings(point) case [final title, final detail])
              (title: title, detail: detail)
            else
              throw FormatException('A point is a title and a detail: $point'),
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

/// Terms or mistakes, each with a line of explanation.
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
