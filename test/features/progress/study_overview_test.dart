import 'package:drift/native.dart';
import 'package:euee_prep/core/database/app_database.dart' as db;
import 'package:euee_prep/features/content/domain/models/exam.dart';
import 'package:euee_prep/features/progress/domain/models/attempt.dart';
import 'package:euee_prep/features/progress/domain/models/study_overview.dart';
import 'package:euee_prep/features/subjects/domain/models/subject.dart';
import 'package:flutter_test/flutter_test.dart';

const _biology = Subject(id: 1, streamId: 1, slug: 'biology', title: 'Biology');

Exam _exam(int id, {String pack = 'bio#1.0.0', List<int>? questions}) => Exam(
      id: id,
      sourcePackId: pack,
      packLocalId: 'paper',
      subjectId: 1,
      examYearEc: 2017,
      questionIds: questions ?? [1, 2, 3],
    );

Attempt _attempt(int question, bool correct, String at, {int exam = 1}) =>
    Attempt(
      id: 0,
      questionId: question,
      selectedChoiceIndex: 0,
      isCorrect: correct,
      attemptedAt: at,
      examId: exam,
    );

void main() {
  test('the latest answer counts, and only wrong ones stay to practise', () {
    final overview = StudyOverview.compute(
      subjects: const [_biology],
      exams: [_exam(1)],
      attempts: [
        _attempt(1, false, '2026-01-01T00:00:00Z'),
        _attempt(2, false, '2026-01-02T00:00:00Z'),
        _attempt(1, true, '2026-01-03T00:00:00Z'),
      ],
    );
    expect(overview.questionsAnswered, 2);
    expect(overview.accuracy, 0.5);
    expect(overview.mistakeQuestionIds, [2]);
    expect(overview.paperToContinue!.nextIndex, 2);
  });

  test('starting a paper again clears it but keeps what was learnt', () {
    final overview = StudyOverview.compute(
      subjects: const [_biology],
      exams: [_exam(1)],
      attempts: [
        for (var q = 1; q <= 3; q++)
          _attempt(q, true, '2026-01-0${q}T00:00:00Z'),
        _attempt(1, false, '2026-02-01T00:00:01Z'),
      ],
      runStarts: const {1: '2026-02-01T00:00:00Z'},
    );
    expect(overview.papers.single.answered, 1);
    expect(overview.questionsAnswered, 3);
  });

  test('answers from the other stream are not counted', () {
    final overview = StudyOverview.compute(
      subjects: const [_biology],
      exams: [_exam(1)],
      attempts: [_attempt(99, true, '2026-01-01T00:00:00Z', exam: 9)],
    );
    expect(overview.questionsAnswered, 0);
    expect(overview.papersStarted, 0);
  });

  test('an updated paper replaces the version before it', () {
    final overview = StudyOverview.compute(
      subjects: const [_biology],
      exams: [_exam(1), _exam(2, pack: 'bio#1.1.0', questions: [4, 5])],
      attempts: const [],
    );
    expect(overview.papers.single.exam.id, 2);
  });

  test('an install from before v13 gets its SAT subject back', () async {
    final old = db.AppDatabase.forTesting(
      NativeDatabase.memory(
        setup: (raw) {
          raw.execute('CREATE TABLE subjects (id INTEGER PRIMARY KEY, '
              'stream_id INTEGER, slug TEXT, title TEXT)');
          raw.execute("INSERT INTO subjects VALUES "
              "(1, 1, 'sat-aptitude', 'SAT (Aptitude)'), "
              "(2, 2, 'sat-aptitude', 'SAT (Aptitude)'), (3, 2, 'sat', 'SAT')");
          raw.execute('PRAGMA user_version = 12');
        },
      ),
    );
    final rows = await old.customSelect('SELECT id, slug, title FROM subjects').get();
    expect(
      {for (final r in rows) r.read<int>('id'): r.read<String>('slug')},
      {1: 'sat', 3: 'sat'},
    );
    expect(rows.every((r) => r.read<String>('title') == 'SAT'), isTrue);
    await old.close();
  });
}
