import 'package:euee_prep/features/practice/presentation/models/practice_models.dart';
import 'package:euee_prep/features/practice/presentation/widgets/question_card.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('a reading passage is shown apart from the question and folds',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: QuestionCard(
          question: const QuestionUiModel(
            dbQuestionId: 1,
            questionId: 'q1',
            topicIds: [],
            prompt: 'Chimps are apes.\n\nThey are social.\n\n'
                'Question: What are chimps?',
            options: ['Apes', 'Birds', 'Fish', 'Cats'],
            correctIndex: 0,
            explanation: '',
          ),
          attemptState: QuestionAttemptState(),
          showFeedback: false,
          onSelectOption: (_) {},
        ),
      ),
    ));

    expect(find.text('Chimps are apes.\n\nThey are social.'), findsOneWidget);
    expect(find.text('What are chimps?'), findsOneWidget);

    await tester.tap(find.text('Passage'));
    await tester.pumpAndSettle();
    expect(find.text('Chimps are apes.\n\nThey are social.'), findsNothing);
    expect(find.text('What are chimps?'), findsOneWidget);
  });

  test('a prompt without a passage is left alone', () {
    expect(splitPassage('Question: why?'), (null, 'Question: why?'));
  });
}
