import 'dart:convert';

import 'package:drift/native.dart';
import 'package:euee_prep/core/database/app_database.dart' as db;
import 'package:euee_prep/core/providers.dart';
import 'package:euee_prep/features/content/domain/models/content_pack_file.dart';
import 'package:euee_prep/features/content/domain/services/content_import_checksum.dart';
import 'package:euee_prep/features/practice/presentation/models/practice_models.dart';
import 'package:euee_prep/features/practice/presentation/widgets/question_card.dart';
import 'package:euee_prep/features/practice/presentation/models/question_mapper.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// 1x1 transparent PNG.
const _png = 'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk'
    '+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';

String _pack(String image) {
  final pack = <String, dynamic>{
    'schema_version': '3',
    'pack_id': 'physics-2016-natural_science',
    'pack_version': '1.0.0',
    'generated_at': '2026-12-20T00:00:00.000Z',
    'minimum_app_version': '1.0.0',
    'stream': 'natural_science',
    'subject': {'slug': 'physics', 'title': 'Physics'},
    'paper': {'year': 2016, 'title': 'Physics 2016', 'question_count': 1},
    'questions': [
      {
        'id': 'q1',
        'number': 7,
        'prompt': 'The effective resistance of the circuit is',
        'choices': ['11.0 Ω', '1.0 Ω', '11.0 kΩ', '1.0 kΩ'],
        'correct_choice_index': 3,
        'image': image,
      },
    ],
    'checksum': '',
  };
  pack['checksum'] = ContentChecksum.compute(ContentPackFile.fromJson(pack));
  return jsonEncode(pack);
}

void main() {
  testWidgets('a pack image is imported, stored and shown', (tester) async {
    final database = db.AppDatabase.forTesting(NativeDatabase.memory());
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(database)],
    );
    addTearDown(() async {
      container.dispose();
      await database.close();
    });

    final result = await container
        .read(contentImportServiceProvider)
        .import(_pack('data:image/png;base64,$_png'));
    expect(result.isSuccess, isTrue, reason: '${result.issues}');

    final stored =
        (await container.read(questionRepositoryProvider).getAll()).single;
    final question = questionUiModelFrom(stored);
    expect(question.image, base64Decode(_png));

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: QuestionCard(
            question: question,
            attemptState: QuestionAttemptState(),
            showFeedback: false,
            onSelectOption: (_) {},
          ),
        ),
      ),
    );
    expect(find.bySemanticsLabel('Figure for this question'), findsOneWidget);
  });

  test('a malformed image is rejected before anything is written', () async {
    final database = db.AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(database.close);
    final container = ProviderContainer(
      overrides: [databaseProvider.overrideWithValue(database)],
    );
    addTearDown(container.dispose);

    final result = await container
        .read(contentImportServiceProvider)
        .import(_pack('https://example.com/figure.png'));
    expect(result.isSuccess, isFalse);
    expect(await container.read(questionRepositoryProvider).getAll(), isEmpty);
  });
}
