/// One topic of a unit on the mind map, with the facts to know about it.
class MapTopic {
  const MapTopic({
    required this.title,
    required this.text,
    required this.section,
    required this.facts,
    this.careful,
    this.asked = const {},
  });

  factory MapTopic.fromJson(Map<String, dynamic> json) => MapTopic(
        title: json['title'] as String,
        text: json['text'] as String,
        careful: json['careful'] as String?,
        section: json['section'] as int,
        asked: {
          for (final MapEntry(:key, :value)
              in (json['asked'] as Map<String, dynamic>).entries)
            key: (value as List).cast<int>(),
        },
        facts: [
          for (final fact in json['facts'] as List)
            MapFact.fromJson(fact as Map<String, dynamic>),
        ],
      );

  /// Plain text, as every title, cue and fact.
  final String title;

  /// What ties the facts together, in the marks of a note.
  final String text;
  final String? careful;

  /// The section of the unit's note that explains it, from 1.
  final int section;

  /// The past questions on this topic: by pack id, their numbers in the paper.
  final Map<String, List<int>> asked;
  final List<MapFact> facts;

  int get askedCount =>
      asked.values.fold(0, (sum, numbers) => sum + numbers.length);
}

class MapFact {
  const MapFact({
    required this.cue,
    required this.fact,
    required this.text,
    this.careful,
    this.section,
  });

  factory MapFact.fromJson(Map<String, dynamic> json) => MapFact(
        cue: json['cue'] as String,
        fact: json['fact'] as String,
        text: json['text'] as String,
        careful: json['careful'] as String?,
        section: json['section'] as int?,
      );

  /// Always visible; in a test the student answers it with the [fact].
  final String cue;
  final String fact;

  /// Why it is so, or how to remember it.
  final String text;

  /// A trap in exam questions.
  final String? careful;

  /// Null when it is the topic's.
  final int? section;
}
