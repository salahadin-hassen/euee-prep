import 'package:clock/clock.dart';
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
  test('answers are counted by week, and a thin week gives no share', () {
    final now = DateTime.utc(2026, 3, 30, 12);
    String at(int days) => now.subtract(Duration(days: days)).toIso8601String();
    final overview = withClock(
      Clock.fixed(now),
      () => StudyOverview.compute(
        subjects: const [_biology],
        exams: [_exam(1)],
        attempts: [
          for (var i = 0; i < 10; i++) _attempt(1, i < 6, at(8)),
          for (var i = 0; i < 9; i++) _attempt(1, true, at(6)),
          _attempt(1, true, at(-1)),
          _attempt(1, true, at(35)),
          _attempt(99, true, at(1)),
        ],
      ),
    );
    expect(overview.weeks.map((w) => w.weeksAgo), [4, 3, 2, 1, 0]);
    expect(overview.weeks.map((w) => w.answered), [0, 0, 0, 10, 10]);
    expect(overview.weeks.map((w) => w.accuracy), [null, null, null, 0.6, 1]);
    expect(
      const StudyWeek(weeksAgo: 0, answered: 9, correct: 9).accuracy,
      isNull,
    );
  });

  test('mistakes are also kept by subject', () {
    const physics =
        Subject(id: 2, streamId: 1, slug: 'physics', title: 'Physics');
    final overview = StudyOverview.compute(
      subjects: const [_biology, physics],
      exams: [
        _exam(1),
        Exam(
          id: 2,
          sourcePackId: 'phy#1.0.0',
          packLocalId: 'paper',
          subjectId: 2,
          examYearEc: 2017,
          questionIds: const [4, 5],
        ),
      ],
      attempts: [
        _attempt(1, false, '2026-01-01T00:00:00Z'),
        _attempt(4, false, '2026-01-02T00:00:00Z', exam: 2),
        _attempt(5, true, '2026-01-03T00:00:00Z', exam: 2),
      ],
    );
    expect(overview.mistakesBySubject, {
      1: [1],
      2: [4],
    });
  });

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
      runStarts: const {1: RunStart.at('2026-02-01T00:00:00Z')},
    );
    expect(overview.papers.single.answered, 1);
    expect(overview.questionsAnswered, 3);
  });

  test('a run counts by the order of answers, whatever the clock said', () {
    Attempt stored(int id, int question, String at) => Attempt(
          id: id,
          questionId: question,
          selectedChoiceIndex: 0,
          isCorrect: true,
          attemptedAt: at,
          examId: 1,
        );
    final overview = StudyOverview.compute(
      subjects: const [_biology],
      exams: [_exam(1)],
      attempts: [
        stored(4, 1, '2030-01-01T00:00:00Z'),
        stored(5, 2, '2026-01-01T00:00:00Z'),
      ],
      runStarts: const {1: RunStart.after(4)},
    );
    expect(overview.papers.single.answers.keys, [2]);
    for (final start in [const RunStart.after(4), const RunStart.at('t')]) {
      expect(RunStart.fromJson(start.toJson()).toJson(), start.toJson());
    }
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
      exams: [
        _exam(1),
        _exam(2, pack: 'bio#1.1.0', questions: [4, 5])
      ],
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
    final rows =
        await old.customSelect('SELECT id, slug, title FROM subjects').get();
    expect(
      {for (final r in rows) r.read<int>('id'): r.read<String>('slug')},
      {1: 'sat', 3: 'sat'},
    );
    expect(rows.every((r) => r.read<String>('title') == 'SAT'), isTrue);
    await old.close();
  });

  group('pack updates', () {
    final oldExam = _exam(1, pack: 'bio#1.0.0', questions: [1, 2, 3]);
    final newExam = _exam(2, pack: 'bio#1.0.1', questions: [11, 12, 13]);
    const questions = {
      1: 'bio-q1',
      2: 'bio-q2',
      3: 'bio-q3',
      11: 'bio-q1',
      12: 'bio-q2',
      13: 'bio-q3',
    };
    final aliases = VersionAliases.from([oldExam, newExam], questions);

    test('old ids map to the newest version', () {
      expect(aliases.question(2), 12);
      expect(aliases.question(12), 12);
      expect(aliases.exam(1), 2);
      expect(aliases.question(99), 99);
    });

    test('answers given before an update still count after it', () {
      final overview = StudyOverview.compute(
        subjects: const [_biology],
        exams: [oldExam, newExam],
        attempts: [
          _attempt(1, true, '2026-01-01T00:00:00Z'),
          _attempt(2, false, '2026-01-02T00:00:00Z'),
        ],
        aliases: aliases,
      );
      expect(overview.questionsAnswered, 2);
      expect(overview.mistakeQuestionIds, [12]);
    });
  });
}
