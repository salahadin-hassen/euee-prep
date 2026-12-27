import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:path_provider/path_provider.dart';

import '../../../core/config/app_config.dart';
import '../../../core/database/app_database.dart';
import '../../../core/network/network_client.dart';
import '../../../core/providers.dart';
import '../../exams/presentation/paper_download_controller.dart';
import '../domain/models/unit_note.dart';
import 'note_store.dart';

const _titles = 'assets/notes/';
const _trial = 'assets/trial/';

/// The free units, and the titles of the paid ones, by subject. They ship in
/// the app as `<subject>-<grade>.json`: the titles in one folder, and the text
/// of the free units in another, which this public repository does not hold.
/// Built without it, the app shows every unit as locked.
final sampleNotesProvider =
    FutureProvider<Map<String, SubjectNotes>>((ref) async {
  final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
  final grades = <String, Map<int, List<UnitNote>>>{};
  final assets = manifest.listAssets().toSet();
  Future<List<UnitNote>> units(String path) async => SubjectNotes.unitsFrom(
        jsonDecode(await rootBundle.loadString(path)) as Map<String, dynamic>,
      );
  for (final path in assets) {
    if (!path.startsWith(_titles) || !path.endsWith('.json')) continue;
    final file = path.substring(_titles.length);
    final name = file.substring(0, file.length - '.json'.length);
    final dash = name.lastIndexOf('-');
    final free = {
      if (assets.contains('$_trial$file'))
        for (final unit in await units('$_trial$file')) unit.number: unit,
    };
    grades.putIfAbsent(
      name.substring(0, dash),
      () => {},
    )[int.parse(name.substring(dash + 1))] = [
      for (final unit in await units(path)) free[unit.number] ?? unit,
    ];
  }
  return grades.map((slug, notes) => MapEntry(slug, SubjectNotes(notes)));
});

final noteStoreProvider = Provider<NoteStore>(
  (ref) => NoteStore(
    network: ref.watch(networkClientProvider),
    baseUrl: AppConfig.apiBaseUrl,
    protection: ref.watch(contentProtectionProvider),
    folder: getApplicationSupportDirectory,
    temporaryDirectory: ref.watch(temporaryDirectoryProvider),
    installId: () => ref.read(installIdProvider.future),
    accessToken: () => ref.read(accountRepositoryProvider).accessToken(),
    deviceId: () => ref.read(deviceIdProvider.future),
  ),
);

/// What this student can read of a subject: the free units, and with the
/// lifetime unlock the downloaded notes too. Works offline.
final subjectNotesProvider =
    FutureProvider.family<SubjectNotes, String>((ref, slug) async {
  final free = (await ref.watch(sampleNotesProvider.future))[slug] ??
      const SubjectNotes({});
  if (!await ref.watch(lifetimeAccessProvider.future)) return free;
  final paid = await ref.watch(noteStoreProvider).read(slug);
  if (paid == null) return free;
  return SubjectNotes({...free.grades, ...paid.grades}, version: paid.version);
});

/// The downloads the server offers, by subject.
final notePacksProvider = FutureProvider.autoDispose<Map<String, NotePack>>(
  (ref) async => {
    for (final pack in await ref.watch(noteStoreProvider).available())
      pack.subjectSlug: pack,
  },
);

final noteDownloadProvider =
    NotifierProvider<NoteDownloadController, NoteDownloadState>(
  NoteDownloadController.new,
);

typedef NoteDownloadState = ({
  String? subjectSlug,
  bool isRunning,

  /// Null while the size is unknown.
  double? progress,
  String? error,
});

/// One download at a time.
class NoteDownloadController extends Notifier<NoteDownloadState> {
  @override
  NoteDownloadState build() =>
      (subjectSlug: null, isRunning: false, progress: null, error: null);

  Future<void> download(NotePack pack) async {
    if (state.isRunning) return;
    void show({bool isRunning = false, double? progress, String? error}) =>
        state = (
          subjectSlug: pack.subjectSlug,
          isRunning: isRunning,
          progress: progress,
          error: error,
        );

    show(isRunning: true);
    try {
      await ref.read(noteStoreProvider).download(
            pack,
            onProgress: (progress) => show(isRunning: true, progress: progress),
          );
      ref.invalidate(subjectNotesProvider(pack.subjectSlug));
      show();
    } catch (e) {
      if (e case HttpStatusException(statusCode: 401 || 403)) {
        await resyncAccess(ref);
      }
      show(error: _explain(e));
    }
  }

  static String _explain(Object error) => switch (error) {
        NetworkRequestException() =>
          'No connection. Check your internet, then try again.',
        HttpStatusException(statusCode: 401) =>
          'Sign in to download these notes. Open Account in the menu.',
        HttpStatusException(statusCode: 403) =>
          'These notes are part of the full unlock. Free units stay open.',
        HttpStatusException(statusCode: 429) =>
          'Many downloads from your network right now. Try again in a few '
              'minutes.',
        HttpStatusException() =>
          'The download server did not answer. Try again in a moment.',
        InsufficientStorageException() =>
          'Your phone is out of space. Free some, then try again.',
        FormatException() =>
          'The notes could not be opened. Update the app, then try again.',
        _ => 'The notes could not be saved. Try downloading them again.',
      };
}

/// How much larger than usual the student reads notes, kept on the phone.
final noteTextScaleProvider =
    AsyncNotifierProvider<NoteTextScale, double>(NoteTextScale.new);

class NoteTextScale extends AsyncNotifier<double> {
  static const normal = 1.0;
  static const options = [
    ('Small', 0.9),
    ('Normal', normal),
    ('Large', 1.15),
    ('Largest', 1.3),
  ];
  static const _key = 'note_text_scale';

  @override
  Future<double> build() async {
    final saved = await ref.watch(databaseProvider).getSetting(_key);
    final scale = double.tryParse(saved ?? '');
    return options.any((o) => o.$2 == scale) ? scale! : normal;
  }

  Future<void> choose(double scale) async {
    state = AsyncData(scale);
    await ref.read(databaseProvider).setSetting(_key, '$scale');
  }
}
