import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:euee_prep/features/subjects/domain/models/unit_note.dart';
import 'package:euee_prep/features/subjects/presentation/widgets/note_view.dart';

import 'support/shipped_notes.dart';

void main() {
  test('bold, subscripts and superscripts become runs', () {
    expect(parseNoteText('**One H^{+}.** K_{a}'), [
      (text: 'One H', isBold: true, script: NoteScript.none),
      (text: '+', isBold: true, script: NoteScript.sup),
      (text: '.', isBold: true, script: NoteScript.none),
      (text: ' K', isBold: false, script: NoteScript.none),
      (text: 'a', isBold: false, script: NoteScript.sub),
    ]);
  });

  test('an unknown block is an error, not a gap in the note', () {
    expect(
      () => UnitNote.fromJson({
        'unit': 1,
        'title': 'One',
        'intro': [
          {'txt': 'x'},
        ],
      }),
      throwsFormatException,
    );
  });

  testWidgets('a line never breaks inside a chemical formula', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Align(
        alignment: Alignment.topLeft,
        // Room for "salt NH" but not for "salt NH4Cl".
        child: SizedBox(width: 130, child: NoteText('salt NH_{4}Cl')),
      ),
    ));
    expect(tester.getTopLeft(find.text('4')).dx, greaterThan(20));
    expect(tester.getTopLeft(find.text('4')).dy, greaterThan(20));
  });

  testWidgets('a crowded table gets smaller text, not words cut in two',
      (tester) async {
    // The test font is far wider than the one the app uses.
    final font = File('assets/fonts/HankenGrotesk.ttf').readAsBytesSync();
    await (FontLoader('HankenGrotesk')
          ..addFont(Future.value(ByteData.sublistView(font))))
        .load();
    await tester.pumpWidget(const MaterialApp(
      home: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 280,
          child: NoteView(blocks: [
            NoteTable([
              ['', 'Solution', 'Colloid', 'Suspension'],
              ['Filtered?', 'no', 'no', 'yes'],
            ]),
          ]),
        ),
      ),
    ));
    for (final word in ['Solution', 'Colloid', 'Suspension', 'Filtered?']) {
      final shown = tester.renderObject<RenderParagraph>(
        find.byWidgetPredicate(
          (widget) => widget is RichText && widget.text.toPlainText() == word,
        ),
      );
      expect(shown.getMinIntrinsicWidth(double.infinity),
          lessThanOrEqualTo(shown.size.width),
          reason: word);
    }
  });

  final units = (jsonDecode(
    File('assets/chapters/chapters.json').readAsStringSync(),
  ) as Map<String, dynamic>)['units'] as Map<String, dynamic>;

  testWidgets('an answer is hidden until it is asked for', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(
        body: NoteView(blocks: [
          NoteQuiz([('Why?', 'Because.')]),
        ]),
      ),
    ));
    expect(find.text('Because.'), findsNothing);
    await tester.tap(find.text('Show answer'));
    await tester.pump();
    expect(find.text('Because.'), findsOneWidget);
  });

  test('the public repository holds titles, never text', () {
    for (final MapEntry(:key, value: units) in publicUnits().entries) {
      for (final unit in units) {
        expect(unit.isLocked, isTrue, reason: '$key ${unit.number}');
        expect(unit.isMapLocked, isTrue, reason: '$key ${unit.number}');
        expect(unit.cards, isEmpty, reason: '$key ${unit.number}');
      }
    }
  });

  for (final MapEntry(:key, value: notes) in shippedUnits().entries) {

    test('$key has the right units, some free and the rest without text', () {
      final [slug, grade] = key.split('-');
      if (int.parse(grade) == SubjectNotes.guide) {
        // Only what follows no textbook has a guide.
        expect(units, isNot(contains(slug)));
      } else {
        expect(
          [for (final unit in notes) unit.title],
          (units[slug] as Map<String, dynamic>)[grade],
        );
      }
      expect([for (final unit in notes) unit.number],
          List.generate(notes.length, (i) => i + 1));
      // Paid text must never ship in the app.
      // The exam guide is free as a whole, and Grade 12 of the trial subjects
      // (Decision 060).
      expect(
        notes.where((unit) => !unit.isLocked),
        hasLength(
          slug == SubjectNotes.examSlug ||
                  (trialSubjects.contains(slug) && grade == '12')
              ? notes.length
              : 1,
        ),
        skip: !hasTrial,
      );
    });

    for (final note in notes.where((unit) => !unit.isLocked)) {
      testWidgets('$key unit ${note.number} fits a small phone with big text',
          (tester) async {
        tester.view
          ..physicalSize = const Size(320, 640)
          ..devicePixelRatio = 1;
        addTearDown(tester.view.reset);
        await tester.pumpWidget(MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.6)),
            child: Scaffold(
              body: SingleChildScrollView(
                child: Column(
                  children: [
                    NoteView(blocks: note.intro),
                    for (final section in note.sections)
                      NoteSectionView(number: 1, section: section),
                  ],
                ),
              ),
            ),
          ),
        ));
        expect(tester.takeException(), isNull);

        for (final text in tester.widgetList<Text>(find.byType(Text))) {
          final shown = text.data ?? text.textSpan!.toPlainText();
          // Braces alone are fine: Mathematics writes sets as {1, 2, 3}.
          expect(shown, isNot(contains(RegExp(r'\*\*|[_^]'))));
        }
      });
    }
  }
}
