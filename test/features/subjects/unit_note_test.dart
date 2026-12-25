import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:euee_prep/features/subjects/domain/models/unit_note.dart';
import 'package:euee_prep/features/subjects/presentation/widgets/note_view.dart';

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
        'intro': [
          {'txt': 'x'},
        ],
        'sections': <Object>[],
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

  final units = (jsonDecode(
    File('assets/chapters/chapters.json').readAsStringSync(),
  ) as Map<String, dynamic>)['units'] as Map<String, dynamic>;

  for (final file in Directory('assets/notes').listSync().cast<File>()) {
    final key = file.uri.pathSegments.last.replaceFirst('.json', '');

    testWidgets('$key belongs to a unit and fits a small phone with big text',
        (tester) async {
      final [slug, grade, unit] = key.split('-');
      final titles = (units[slug] as Map<String, dynamic>)[grade] as List;
      expect(int.parse(unit), inInclusiveRange(1, titles.length));

      final note = UnitNote.fromJson(
        jsonDecode(file.readAsStringSync()) as Map<String, dynamic>,
      );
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
        expect(shown, isNot(contains(RegExp(r'\*\*|[_^{}]'))));
      }
    });
  }
}
