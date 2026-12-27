import 'dart:convert';
import 'dart:io';

import 'package:euee_prep/features/subjects/domain/models/unit_note.dart';

List<UnitNote> _read(File file) => SubjectNotes.unitsFrom(
      jsonDecode(file.readAsStringSync()) as Map<String, dynamic>,
    );

/// What the public repository holds, by "biology-12": titles and counts.
Map<String, List<UnitNote>> publicUnits() => {
      for (final file in Directory('assets/notes').listSync().cast<File>())
        file.uri.pathSegments.last.split('.').first: _read(file),
    };

/// The same units as the app shows them, with the text of the free ones. That
/// text is not in the repository, so on GitHub these are only the titles.
Map<String, List<UnitNote>> shippedUnits() => publicUnits().map((key, units) {
      final file = File('assets/trial/$key.json');
      final free = {
        if (file.existsSync())
          for (final unit in _read(file)) unit.number: unit,
      };
      return MapEntry(key, [for (final u in units) free[u.number] ?? u]);
    });

/// Whether this copy has the free text.
final hasTrial = File('assets/trial/exam-0.json').existsSync();

/// Free in full for Grade 12, and in every mind map (Decision 060).
const trialSubjects = {'mathematics', 'physics', 'geography'};
