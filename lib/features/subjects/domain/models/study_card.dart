/// One flashcard: a question to answer in the head, and then to turn over.
/// Texts are in the marks of a note.
class StudyCard {
  const StudyCard({
    required this.topic,
    required this.question,
    required this.answer,
    required this.text,
    this.careful,
    this.chain = const [],
    this.mixups = const [],
  });

  factory StudyCard.fromJson(Map<String, dynamic> json) => StudyCard(
        topic: json['topic'] as String,
        question: json['question'] as String,
        answer: json['answer'] as String,
        text: json['text'] as String,
        careful: json['careful'] as String?,
        chain: (json['chain'] as List? ?? const <String>[]).cast<String>(),
        mixups: [
          for (final pair in json['mixups'] as List? ?? const <Object>[])
            if ((pair as List).cast<String>() case [final wrong, final why])
              (wrong: wrong, why: why)
            else
              throw FormatException('Expected two texts: $pair'),
        ],
      );

  /// The title of a topic of the unit's mind map, or of a section in a guide,
  /// which has no map.
  final String topic;
  final String question;
  final String answer;

  /// Why the answer is so.
  final String text;

  /// A mistake that costs marks.
  final String? careful;

  /// Steps in their order, drawn as a chain.
  final List<String> chain;

  /// Wrong answers that students give, and what each of them really is.
  final List<({String wrong, String why})> mixups;
}
