import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:euee_prep/core/database/app_database.dart' as db;
import 'package:euee_prep/core/network/network_client.dart';
import 'package:euee_prep/core/providers.dart';
import 'package:euee_prep/features/account/data/account_api.dart';
import 'package:euee_prep/main.dart';
import 'package:euee_prep/features/streams/data/local_data_sources/stream_local_data_source.dart';
import 'package:euee_prep/features/streams/data/repositories/stream_repository_impl.dart';
import 'package:euee_prep/features/streams/domain/models/stream_model.dart';
import 'package:euee_prep/features/subjects/data/local_data_sources/subject_local_data_source.dart';
import 'package:euee_prep/features/subjects/data/repositories/subject_repository_impl.dart';
import 'package:euee_prep/features/subjects/domain/models/subject.dart';

import 'features/exams/support/fakes.dart';

void main() {
  testWidgets('EueePrepApp boots without error', (WidgetTester tester) async {
    final testDb = db.AppDatabase.forTesting(NativeDatabase.memory());
    final streamRepo = StreamRepositoryImpl(StreamLocalDataSource(testDb));
    final subjectRepo = SubjectRepositoryImpl(SubjectLocalDataSource(testDb));
    await streamRepo.insert(
      const StreamModel(id: 1, slug: 'natural_science'),
    );
    await subjectRepo.insert(
      const Subject(id: 1, streamId: 1, slug: 'physics', title: 'Physics'),
    );

    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(testDb),
        ],
        child: const EueePrepApp(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));

    expect(find.text('EUEE Prep'), findsOneWidget);

    // A new installation offers an account first; skipping leads on.
    expect(find.text('Create your account'), findsOneWidget);
    await tester.tap(find.text('Skip'));
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Choose your stream'), findsOneWidget);

    await testDb.close();
  });

  testWidgets('a reinstalled app greets the student and asks for no account',
      (tester) async {
    final testDb = db.AppDatabase.forTesting(NativeDatabase.memory());
    final network = FakeNetworkClient();
    network.routes['POST /api/account/return'] = (_, __) => HttpResult(
        200,
        jsonEncode({
          'access_token': 'a',
          'refresh_token': 'r',
          'expires_in': 3600,
          'user': {'id': 'u', 'name': 'Abebe', 'phone': '+251911223344'},
        }));
    network.routes['GET /api/me/entitlements'] =
        (_, __) => const HttpResult(200, '{"entitlements":[]}');
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          databaseProvider.overrideWithValue(testDb),
          accountApiProvider.overrideWithValue(
              AccountApi(network: network, baseUrl: 'https://studio.test')),
        ],
        child: const EueePrepApp(),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump(const Duration(seconds: 1));
    expect(find.text('Create your account'), findsNothing);
    expect(find.text('Choose your stream'), findsOneWidget);
    expect(find.text('Welcome back, Abebe'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    await testDb.close();
  });
}
