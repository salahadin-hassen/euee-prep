import 'dart:ui' as ui;

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:euee_prep/core/database/app_database.dart' as db;
import 'package:euee_prep/core/design/app_theme.dart';
import 'package:euee_prep/core/design/tokens.dart';
import 'package:euee_prep/core/design/widgets/app_header.dart';
import 'package:euee_prep/core/navigation/app_shell.dart';
import 'package:euee_prep/core/providers.dart';
import 'package:euee_prep/main.dart';

void main() {
  late db.AppDatabase database;
  setUp(() => database = db.AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => database.close());

  testWidgets('the header stays solid navy while tabs change', (tester) async {
    final boundary = GlobalKey();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(database)],
        child: RepaintBoundary(
          key: boundary,
          child: MaterialApp(theme: buildAppTheme(), home: const AppShell()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // The top-right corner of the header: navy, with no text over it.
    Future<Color> corner() async {
      final render =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      return (await tester.runAsync(() async {
        final image = await render.toImage();
        final bytes =
            await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        final at = (4 * image.width + image.width - 5) * 4;
        image.dispose();
        return Color.fromARGB(255, bytes!.getUint8(at), bytes.getUint8(at + 1),
            bytes.getUint8(at + 2));
      }))!;
    }

    expect(await corner(), AppColors.colorPrimary);
    for (final tab in ['Subjects', 'Progress', 'More', 'Home']) {
      await tester.tap(find.bySemanticsLabel(tab).last);
      for (var frame = 0; frame < 5; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        expect(await corner(), AppColors.colorPrimary,
            reason: '$tab, frame $frame');
      }
      await tester.pumpAndSettle();
      expect(find.text('EUEE Prep'), findsOneWidget, reason: '$tab header');
    }
  });

  testWidgets('no pale strip opens under the header on Home', (tester) async {
    await database.setSetting('preferred_stream_id', '1');
    final boundary = GlobalKey();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [databaseProvider.overrideWithValue(database)],
        child: RepaintBoundary(
          key: boundary,
          child: const EueePrepApp(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Try a whole paper free'), findsOneWidget);
    final below = tester.getRect(find.byType(AppHeader)).bottom.round() + 3;

    Future<Color> underHeader() async {
      final render =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      return (await tester.runAsync(() async {
        final image = await render.toImage();
        final bytes =
            await image.toByteData(format: ui.ImageByteFormat.rawRgba);
        final at = (below * image.width + 4) * 4;
        image.dispose();
        return Color.fromARGB(255, bytes!.getUint8(at), bytes.getUint8(at + 1),
            bytes.getUint8(at + 2));
      }))!;
    }

    expect(await underHeader(), AppColors.colorPrimary);
    await tester.tap(find.bySemanticsLabel('Subjects').last);
    await tester.pumpAndSettle();
    // The trial comes before what is locked.
    expect(find.text('Free to try').hitTestable(), findsOneWidget);
    expect(find.text('Unlock everything').hitTestable(), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Home').last);
    for (var frame = 0; frame < 5; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      expect(await underHeader(), AppColors.colorPrimary,
          reason: 'frame $frame');
    }
    await tester.pumpAndSettle();
  });
}
