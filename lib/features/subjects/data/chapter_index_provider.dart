import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/models/chapter_index.dart';

final chapterIndexProvider = FutureProvider<ChapterIndex>((ref) async {
  final text = await rootBundle.loadString('assets/chapters/chapters.json');
  return ChapterIndex.fromJson(jsonDecode(text) as Map<String, dynamic>);
});
