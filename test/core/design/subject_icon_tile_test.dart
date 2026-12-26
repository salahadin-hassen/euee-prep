import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:euee_prep/core/design/subject_palette.dart';
import 'package:euee_prep/core/design/widgets/subject_icon_tile.dart';
import 'package:euee_prep/features/subjects/domain/services/subject_catalog.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every subject has a picture in the app', () async {
    for (final subjects in SubjectCatalog.byStream.values) {
      for (final slug in subjects.keys) {
        final picture = SubjectPalette.pictureOf(slug);
        expect(picture, isNotNull, reason: slug);
        expect((await rootBundle.load(picture!)).lengthInBytes, isPositive,
            reason: slug);
      }
    }
  });

  testWidgets('a locked subject is grey', (tester) async {
    Future<void> pump({required bool locked}) => tester.pumpWidget(
          MaterialApp(home: SubjectIconTile(slug: 'biology', locked: locked)),
        );
    final grey = find.descendant(
      of: find.byType(SubjectIconTile),
      matching: find.byType(ColorFiltered),
    );
    await pump(locked: false);
    expect(grey, findsNothing);
    await pump(locked: true);
    expect(grey, findsOneWidget);
  });

  testWidgets('a subject without a picture still gets an icon', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(home: SubjectIconTile(slug: 'new_subject')),
    );
    expect(find.byIcon(Icons.school_rounded), findsOneWidget);
  });
}
