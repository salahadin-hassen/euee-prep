import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import 'core/design/app_theme.dart';
import 'core/design/widgets/status_message.dart';
import 'core/navigation/app_intro.dart';
import 'core/logging/error_reporter.dart';
import 'core/navigation/app_shell.dart';
import 'core/network/network_client.dart';
import 'core/providers.dart';
import 'features/account/presentation/sign_up_screen.dart';
import 'features/streams/domain/models/stream_model.dart';
import 'features/streams/presentation/onboarding_screen.dart';
import 'features/subjects/domain/services/subject_catalog.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    for (final font in ['HankenGrotesk', 'STIXTwoText']) {
      yield LicenseEntryWithLineBreaks(
        [font],
        await rootBundle.loadString('assets/fonts/$font-OFL.txt'),
      );
    }
  });
  ErrorReporter(
    network: IoNetworkClient(),
    file: () async => File(
        '${(await getApplicationSupportDirectory()).path}/app_errors.json'),
  ).install();
  final intro = await IntroArt.load();
  runApp(ProviderScope(child: EueePrepApp(intro: intro)));
}

class EueePrepApp extends StatelessWidget {
  const EueePrepApp({super.key, this.intro});

  /// Plays the intro over the opening app; null opens it at once.
  final IntroArt? intro;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'EUEE Prep',
      debugShowCheckedModeBanner: false,
      theme: buildAppTheme(),
      home: switch (intro) {
        null => const _AppHome(),
        final art => AppIntro(
            art: art,
            content: _firstScreenProvider,
            child: const _AppHome(),
          ),
      },
    );
  }
}

/// Seeds the streams and subjects if they don't exist.
final _seedStreamsProvider = FutureProvider<void>((ref) async {
  final streamRepo = ref.read(streamRepositoryProvider);
  final streams = await streamRepo.getAll();
  if (streams.isEmpty) {
    await streamRepo.insert(
      const StreamModel(id: 1, slug: 'natural_science'),
    );
    await streamRepo.insert(
      const StreamModel(id: 2, slug: 'social_science'),
    );
  }
  await SubjectCatalog.ensureSeeded(
    streamRepo,
    ref.read(subjectRepositoryProvider),
  );
});

/// Loaded once the first screen has all it shows.
final _firstScreenProvider = FutureProvider.autoDispose<void>((ref) async {
  await ref.watch(_seedStreamsProvider.future);
  final streamId = await ref.watch(preferredStreamIdProvider.future);
  if (streamId == null) return;
  await (
    ref.watch(studyOverviewProvider(streamId).future),
    ref.watch(examDraftProvider.future),
    ref.watch(streamAccessProvider(streamId).future),
  ).wait;
});

/// Sign-up (which can be skipped) and onboarding until a Preferred Stream is
/// chosen, then the tabs.
class _AppHome extends ConsumerStatefulWidget {
  const _AppHome();

  @override
  ConsumerState<_AppHome> createState() => _AppHomeState();
}

class _AppHomeState extends ConsumerState<_AppHome> {
  bool _isPastSignUp = false;

  @override
  void initState() {
    super.initState();
    unawaited(_comeBack());
  }

  /// A student who signed up on this phone before never has to again
  /// (Decision 068). Nothing waits for the answer.
  Future<void> _comeBack() async {
    final account = ref.read(accountRepositoryProvider);
    if (!await account.comeBack()) return;
    final name = (await account.current())?.name;
    if (!mounted) return;
    setState(() => _isPastSignUp = true);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(name == null ? 'Welcome back' : 'Welcome back, $name'),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final seeded = ref.watch(_seedStreamsProvider);
    final streamId = ref.watch(preferredStreamIdProvider);
    if (seeded.hasError || streamId.hasError) {
      return Scaffold(
        body: StatusMessage(
          icon: Icons.refresh_rounded,
          title: 'The app could not open its data',
          message: 'Check that your phone has free space, then try again.',
          actionLabel: 'Try again',
          onAction: () {
            ref.invalidate(_seedStreamsProvider);
            ref.invalidate(preferredStreamIdProvider);
          },
        ),
      );
    }
    if (!seeded.hasValue || !streamId.hasValue) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }
    if (streamId.value != null) return const AppShell();
    if (_isPastSignUp) return const OnboardingScreen();
    return SignUpScreen(onDone: () => setState(() => _isPastSignUp = true));
  }
}
