import 'package:euee_prep/features/entitlements/domain/models/subject_access.dart';
import 'package:euee_prep/features/exams/data/paper_list_provider.dart';
import 'package:euee_prep/features/exams/domain/models/published_paper.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final papers = parsePaperList('''{"papers": [
    {"id": "physics-2016-natural_science", "questions": 60, "size": 1, "free": true},
    {"id": "physics-2017-natural_science", "questions": 60, "size": 1},
    {"id": "biology-2016-natural_science", "questions": 99, "size": 1},
    {"id": "biology-2017-natural_science", "questions": 99, "size": 1}
  ]}''');
  Map<String, SubjectAccess> access({
    Map<String, PaperAccess?> installed = const {},
    bool hasLifetimeAccess = false,
  }) =>
      SubjectAccess.bySubject(
        papers,
        installed: [
          for (final MapEntry(key: id, value: tier) in installed.entries)
            (subjectSlug: id.split('-').first, packId: id, tier: tier),
        ],
        hasLifetimeAccess: hasLifetimeAccess,
      );

  test('a subject with a free paper is a trial, one without is locked', () {
    final all = access();
    expect(all['physics']!.isTrial, isTrue);
    expect(all['physics']!.text, '1 free paper, 1 locked');
    expect(all['biology']!.isLocked, isTrue);
    expect(all['biology']!.text, '2 papers');
  });

  test('the unlock opens everything', () {
    for (final subject in access(hasLifetimeAccess: true).values) {
      expect(subject.locked, 0);
      expect(subject.isTrial, isFalse);
    }
  });

  test('a paper downloaded while it was free keeps its subject open', () {
    const id = 'biology-2016-natural_science';
    expect(access(installed: {id: null})['biology']!.isTrial, isTrue);
    expect(
        access(installed: {id: PaperAccess.paid})['biology']!.isLocked, isTrue);
    // Taken off the server's list, but still on the phone.
    const old = 'biology-2010-natural_science';
    expect(
      access(installed: {old: null})['biology']!.text,
      '1 free paper, 2 locked',
    );
  });
}
