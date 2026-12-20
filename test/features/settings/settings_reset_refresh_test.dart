import 'package:drift/native.dart';
import 'package:euee_prep/core/database/app_database.dart';
import 'package:euee_prep/core/providers.dart';
import 'package:euee_prep/features/settings/presentation/settings_screen.dart';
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
}
