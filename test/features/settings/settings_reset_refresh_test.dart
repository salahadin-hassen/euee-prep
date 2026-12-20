import 'package:drift/native.dart';
import 'package:euee_prep/core/database/app_database.dart';
import 'package:euee_prep/core/providers.dart';
import 'package:euee_prep/features/settings/presentation/settings_screen.dart';
import 'package:euee_prep/features/streams/domain/models/stream_model.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('resetting Preferred Stream refreshes screens watching it',
      (tester) async {
    final db = AppDatabase.forTesting(NativeDatabase.memory());
    addTearDown(db.close);
    await db.setSetting('preferred_stream_id', '1');

    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(db)],
        child: MaterialApp(
          home: Consumer(
            builder: (context, ref, _) => Column(
              children: [
                Text('stream: ${ref.watch(preferredStreamIdProvider).value}'),
                TextButton(
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => const SettingsScreen(),
                    ),
                  ),
                  child: const Text('open'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('stream: 1'), findsOneWidget);

    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Reset Preferred Stream'));
    await tester.pumpAndSettle();

    expect(find.text('stream: null'), findsOneWidget);
  });

  for (final paymentsOn in [false, true]) {
    testWidgets(
        'the other stream is ${paymentsOn ? 'locked' : 'open'} when payments '
        'are ${paymentsOn ? 'on' : 'off'}', (tester) async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      await db.setSetting('preferred_stream_id', '1');
      final container = ProviderContainer(
        overrides: [
          databaseProvider.overrideWithValue(db),
          paymentsEnabledProvider.overrideWithValue(paymentsOn),
        ],
      );
      addTearDown(container.dispose);
      final streams = container.read(streamRepositoryProvider);
      await streams.insert(const StreamModel(id: 1, slug: 'natural_science'));
      await streams.insert(const StreamModel(id: 2, slug: 'social_science'));

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: SettingsScreen()),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Social Science'), findsOneWidget);
      expect(
        find.text('Locked — unlock required'),
        paymentsOn ? findsOneWidget : findsNothing,
      );
      expect(
        find.text('Unlocked — tap to set as preferred'),
        paymentsOn ? findsNothing : findsOneWidget,
      );
    });
  }
}
