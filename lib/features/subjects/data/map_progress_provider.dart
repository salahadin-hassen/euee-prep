import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/providers.dart';

typedef MapKey = ({String subjectSlug, int grade});

/// How the student last did on each fact of a mind map: true for "I knew it",
/// false for "Not yet". Kept on the phone, by the fact's id.
final mapProgressProvider =
    AsyncNotifierProvider.family<MapProgress, Map<String, bool>, MapKey>(
  MapProgress.new,
);

class MapProgress extends FamilyAsyncNotifier<Map<String, bool>, MapKey> {
  String get _key => 'mind_map_${arg.subjectSlug}_${arg.grade}';

  @override
  Future<Map<String, bool>> build(MapKey arg) async {
    final saved = await ref.watch(databaseProvider).getSetting(_key);
    return saved == null
        ? const {}
        : (jsonDecode(saved) as Map<String, dynamic>).cast<String, bool>();
  }

  Future<void> mark(String factId, {required bool knewIt}) async {
    final marks = {...await future, factId: knewIt};
    state = AsyncData(marks);
    await ref.read(databaseProvider).setSetting(_key, jsonEncode(marks));
  }
}
