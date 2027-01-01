import 'package:euee_prep/core/database/app_database.dart';

/// The rows a stored exam result points at.
Future<void> seedExam(AppDatabase db,
    {int examId = 7, int subjectId = 3}) async {
  for (final sql in [
    "INSERT INTO streams (id, slug) VALUES (1, 'natural_science')",
    "INSERT INTO subjects (id, stream_id, slug, title) VALUES ($subjectId, 1, 'physics', 'Physics')",
    "INSERT INTO content_packs VALUES ('physics-2016#1.0.0', 'physics-2016', "
        "$subjectId, '1.0.0', '3', '2026-01-01', 'x', '1.0.0', '2026-01-01')",
    "INSERT INTO exams (id, source_pack_id, pack_local_id, subject_id, exam_year_ec) "
        "VALUES ($examId, 'physics-2016#1.0.0', 'paper', $subjectId, 2016)",
  ]) {
    await db.customStatement(sql);
  }
}
