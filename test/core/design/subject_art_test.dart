import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:euee_prep/core/design/subject_art.dart';
import 'package:euee_prep/core/design/subject_palette.dart';
import 'package:euee_prep/core/design/widgets/subject_icon_tile.dart';
import 'package:euee_prep/features/subjects/domain/services/subject_catalog.dart';

void main() {
  final slugs = {
    for (final subjects in SubjectCatalog.byStream.values) ...subjects.keys,
  };

  test('every subject has its own drawing, clear on its tile', () {
    for (final slug in slugs) {
      expect(SubjectArt.has(slug), isTrue, reason: slug);
      final tile = SubjectPalette.tileOf(slug).computeLuminance();
      expect(1.05 / (tile + 0.05), greaterThan(4.5), reason: slug);
    }
  });

  testWidgets('tiles draw open, locked and for an unknown subject',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Wrap(
          children: [
            for (final slug in [...slugs, 'new_subject'])
              for (final locked in [false, true])
                SubjectIconTile(slug: slug, locked: locked),
          ],
        ),
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.byType(SubjectIconTile), findsNWidgets(slugs.length * 2 + 2));
  });
}
