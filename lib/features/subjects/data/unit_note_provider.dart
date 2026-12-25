import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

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
