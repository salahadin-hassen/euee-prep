import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:euee_prep/core/design/app_theme.dart';
import 'package:euee_prep/core/design/tokens.dart';
import 'package:euee_prep/features/practice/presentation/models/practice_models.dart';
import 'package:euee_prep/features/practice/presentation/widgets/question_card.dart';

void main() {
  testWidgets('a question is outlined, as the page is nearly white too',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: buildAppTheme(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: QuestionCard(
              number: 1,
              question: const QuestionUiModel(
                dbQuestionId: 1,
                questionId: 'q1',
                topicIds: [],
                prompt: 'Sample?',
                options: ['One', 'Two'],
                correctIndex: 0,
                explanation: '',
              ),
              attemptState: QuestionAttemptState(),
              showFeedback: false,
              onSelectOption: (_) {},
            ),
          ),
        ),
      ),
    );
    final card = tester.widget<Material>(find
        .descendant(
          of: find.byType(QuestionCard),
          matching: find.byType(Material),
        )
        .first);
    expect((card.shape! as RoundedRectangleBorder).side.color,
        AppColors.colorBorder);
  });
}
