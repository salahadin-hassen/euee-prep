import '../../../streams/domain/repositories/stream_repository.dart';
import '../models/subject.dart';
import '../repositories/subject_repository.dart';

/// The fixed EUEE subjects (Decision 009).
///
/// Papers are downloaded from inside a subject, so subjects must exist before
/// any paper does. Slugs and titles must match what Content Studio publishes
/// (`content-studio/lib/subjects.ts`): the catalog is queried by slug and the
/// importer rejects a changed title.
class SubjectCatalog {
  const SubjectCatalog._();

  static const _shared = {
    'english': 'English',
    'mathematics': 'Mathematics',
    'sat-aptitude': 'SAT (Aptitude)',
  };

  static const byStream = <String, Map<String, String>>{
    'natural_science': {
      ..._shared,
      'physics': 'Physics',
      'chemistry': 'Chemistry',
      'biology': 'Biology',
    },
    'social_science': {
      ..._shared,
      'geography': 'Geography',
      'history': 'History',
      'economics': 'Economics',
    },
  };

  /// "Time allowed" printed on the official 2016 E.C. EAES papers, in seconds.
  /// Null for a subject outside the catalog.
  static int? officialDurationSeconds(String slug) => switch (slug) {
        'english' || 'sat-aptitude' => 120 * 60,
        'mathematics' => 180 * 60,
        'physics' ||
        'chemistry' ||
        'biology' ||
        'geography' ||
        'history' ||
        'economics' =>
          150 * 60,
        _ => null,
      };

  /// Adds any missing subject to its stream. Safe to run on every launch.
  static Future<void> ensureSeeded(
    StreamRepository streams,
    SubjectRepository subjects,
  ) async {
    final existing = await subjects.getAll();
    var nextId = existing.fold(0, (max, s) => s.id > max ? s.id : max) + 1;
    for (final stream in await streams.getAll()) {
      final present = {
        for (final s in existing)
          if (s.streamId == stream.id) s.slug,
      };
      for (final entry in (byStream[stream.slug] ?? const {}).entries) {
        if (present.contains(entry.key)) continue;
        await subjects.insert(
          Subject(
            id: nextId++,
            streamId: stream.id,
            slug: entry.key,
            title: entry.value,
          ),
        );
      }
    }
  }
}
