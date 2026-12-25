import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/providers.dart';
import '../domain/models/unit_note.dart';

const _folder = 'assets/notes/';

/// The units that have a note, by [UnitNote.keyOf].
final unitNoteKeysProvider = FutureProvider<Set<String>>((ref) async {
  final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
  return {
    for (final path in manifest.listAssets())
      if (path.startsWith(_folder) && path.endsWith('.json'))
        path.substring(_folder.length, path.length - '.json'.length),
  };
});

final unitNoteProvider =
    FutureProvider.autoDispose.family<UnitNote, String>((ref, key) async {
  final text = await rootBundle.loadString('$_folder$key.json');
  return UnitNote.fromJson(jsonDecode(text) as Map<String, dynamic>);
});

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
