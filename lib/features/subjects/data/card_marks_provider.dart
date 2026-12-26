import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/database/app_database.dart';
import '../../../core/providers.dart';
import '../domain/services/card_deck.dart';

/// When each flashcard of a subject comes back, by the card's id. Kept on the
/// phone.
final cardMarksProvider =
    AsyncNotifierProvider.family<CardMarks, Map<String, CardMark>, String>(
  CardMarks.new,
);

class CardMarks extends FamilyAsyncNotifier<Map<String, CardMark>, String> {
  String get _key => 'flashcards_$arg';

  @override
  Future<Map<String, CardMark>> build(String arg) async {
    final saved = await ref.watch(databaseProvider).getSetting(_key);
    if (saved == null) return const {};
    return {
      for (final MapEntry(:key, :value)
          in (jsonDecode(saved) as Map<String, dynamic>).entries)
        if (value case [final int due, final int gap])
          key: (due: due, gap: gap),
    };
  }

  Future<void> seen(String cardId, {required int today}) async {
    final before = await future;
    final marks = {...before, cardId: markSeen(before[cardId], today)};
    state = AsyncData(marks);
    await ref.read(databaseProvider).setSetting(
          _key,
          jsonEncode(marks.map((id, m) => MapEntry(id, [m.due, m.gap]))),
        );
  }
}
