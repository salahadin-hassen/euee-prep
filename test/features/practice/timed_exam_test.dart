import 'package:drift/native.dart';
import 'package:euee_prep/core/database/app_database.dart' as db;
import 'package:euee_prep/core/providers.dart';
import 'package:euee_prep/features/practice/presentation/models/practice_models.dart';
import 'package:euee_prep/features/practice/presentation/practice_screen.dart';
import 'package:euee_prep/features/progress/domain/models/attempt.dart';
import 'package:euee_prep/features/progress/domain/repositories/attempt_repository.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _RecordingAttempts implements AttemptRepository {
  final inserted = <Attempt>[];

  @override
  Future<Attempt> insert(Attempt attempt) async {
    inserted.add(attempt);
    return attempt;
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

QuestionUiModel _question(int n) => QuestionUiModel(
      dbQuestionId: n,
      questionId: 'q$n',
      topicIds: const [],
      prompt: 'Prompt $n',
      options: const ['one', 'two', 'three', 'four'],
      correctIndex: 1,
      explanation: 'Because $n',
    );

void main() {
  late _RecordingAttempts attempts;
  late db.AppDatabase database;

  Future<void> pumpExam(WidgetTester tester) async {
    attempts = _RecordingAttempts();
    database = db.AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          attemptRepositoryProvider.overrideWithValue(attempts),
          databaseProvider.overrideWithValue(database),
        ],
        child: MaterialApp(
          home: PracticeScreen(
            mode: PracticeMode.exam,
            questions: [_question(1), _question(2)],
            title: 'Physics 2016',
            examId: 7,
            subjectId: 3,
            durationSeconds: 60,
          ),
        ),
      ),
    );
    await tester.pump();
  }

  testWidgets('records only the final answer, once, as a simulation',
      (tester) async {
    await pumpExam(tester);
    await tester.tap(find.text('one').first);
    await tester.pump();
    await tester.tap(find.text('two').first);
    await tester.pump();
    expect(attempts.inserted, isEmpty);
    expect(find.text('Because 1'), findsNothing);

    await tester.tap(find.byTooltip('Hand in'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Hand in exam'));
    await tester.pumpAndSettle();

    expect(attempts.inserted, hasLength(1));
    final attempt = attempts.inserted.single;
    expect(attempt.selectedChoiceIndex, 1);
    expect(attempt.isCorrect, isTrue);
    expect(attempt.mode, 'simulation');
    expect(attempt.examId, 7);
  });

  testWidgets('time running out submits even from the review screen, '
      'then every answer can be reviewed', (tester) async {
    await pumpExam(tester);
    await tester.tap(find.text('one').first);
    await tester.pump();
    await tester.tap(find.byTooltip('Hand in'));
    await tester.pumpAndSettle();

    for (var i = 0; i < 62; i++) {
      await tester.pump(const Duration(seconds: 1));
    }
    await tester.pumpAndSettle();

    expect(attempts.inserted, hasLength(1));
    expect(find.text('Hand in exam'), findsNothing);

    await tester.ensureVisible(find.text('Review answers'));
    await tester.tap(find.text('Review answers'));
    await tester.pumpAndSettle();
    expect(find.text('Because 1'), findsNothing);
    await tester.tap(find.text('Show explanation').first);
    await tester.pumpAndSettle();
    expect(find.text('Because 1'), findsOneWidget);
    await tester.drag(find.byType(CustomScrollView), const Offset(0, -900));
    await tester.pumpAndSettle();
    expect(find.text('Not answered'), findsOneWidget);
    expect(find.text('Because 2'), findsNothing);
    expect(find.text('Show explanation'), findsWidgets);
  });

  test('streams are open while payments are off, locked when on', () async {
    final database = db.AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    for (final enabled in [false, true]) {
      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(database),
          paymentsEnabledProvider.overrideWithValue(enabled),
        ],
      );
      addTearDown(container.dispose);
      container.listen(streamAccessProvider(1), (_, __) {});
      expect(
        await container.read(streamAccessProvider(1).future),
        !enabled,
      );
    }
  });
}
