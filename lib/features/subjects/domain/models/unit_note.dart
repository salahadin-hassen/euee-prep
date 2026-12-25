/// A short study note for one textbook unit, as shipped in
/// `assets/notes/<subject>-<grade>-<unit>.json`.
///
/// Text may hold `**bold**`, `_{subscript}` and `^{superscript}`.
class UnitNote {
  const UnitNote(this.blocks);

  factory UnitNote.fromJson(Map<String, dynamic> json) =>
      UnitNote(_blocks(json['blocks']));

  final List<NoteBlock> blocks;

  /// The name a unit's note is filed under.
  static String keyOf(String subjectSlug, int grade, int unit) =>
      '$subjectSlug-$grade-$unit';
}

List<NoteBlock> _blocks(Object? json) =>
    [for (final b in json as List) _block(b as Map<String, dynamic>)];

List<String> _strings(Object? json) => (json as List).cast<String>();

NoteBlock _block(Map<String, dynamic> json) => switch (json) {
      {'heading': final String text} => NoteHeading(text),
      {'text': final String text} => NoteParagraph(text),
      {'formula': final List<dynamic> lines} => NoteFormula(_strings(lines)),
      {'bullets': final List<dynamic> items} => NoteList(_strings(items)),
      {'steps': final List<dynamic> items} =>
        NoteList(_strings(items), isNumbered: true),
      {'table': final List<dynamic> rows} =>
        NoteTable([for (final row in rows) _strings(row)]),
      {'card': final String title, 'blocks': final List<dynamic> blocks} =>
        NoteCard(title, _blocks(blocks)),
      _ => throw FormatException('Unknown note block: ${json.keys}'),
    };

sealed class NoteBlock {
  const NoteBlock();
}

class NoteHeading extends NoteBlock {
  const NoteHeading(this.text);
  final String text;
}

class NoteParagraph extends NoteBlock {
  const NoteParagraph(this.text);
  final String text;
}

class NoteFormula extends NoteBlock {
  const NoteFormula(this.lines);
  final List<String> lines;
}

class NoteList extends NoteBlock {
  const NoteList(this.items, {this.isNumbered = false});
  final List<String> items;
  final bool isNumbered;
}

/// The first row names the columns.
class NoteTable extends NoteBlock {
  const NoteTable(this.rows);
  final List<List<String>> rows;
}

class NoteCard extends NoteBlock {
  const NoteCard(this.title, this.blocks);
  final String title;
  final List<NoteBlock> blocks;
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
