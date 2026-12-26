import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/models/published_paper.dart';

/// Every paper there is, as it was when the app was built: what the lists show
/// while the server's own list can't be read. It holds names, counts and sizes,
/// no questions, and its papers can't be downloaded: only the server's can.
///
/// `tool/papers/build_list.py` writes the file.
final paperListProvider = FutureProvider<List<PublishedPaper>>((ref) async {
  final text = await rootBundle.loadString('assets/papers/papers.json');
  return parsePaperList(text);
});

List<PublishedPaper> parsePaperList(String text) => [
      for (final Map<String, dynamic> entry
          in ((jsonDecode(text) as Map<String, dynamic>)['papers'] as List)
              .cast())
        _paper(entry),
    ];

final _id = RegExp(r'^([a-z]+)-(\d{4})-([a-z_]+?)(?:-r\d+)?$');

PublishedPaper _paper(Map<String, dynamic> entry) {
  final id = entry['id'] as String;
  final match = _id.firstMatch(id)!;
  final slug = match[1]!;
  return PublishedPaper(
    packId: id,
    subjectSlug: slug,
    subjectTitle: slug,
    stream: match[3]!,
    year: int.parse(match[2]!),
    title: id,
    questionCount: entry['questions'] as int,
    packVersion: '1.0.0',
    sizeBytes: entry['size'] as int,
    storagePath: '',
    publishedAt: '',
    minimumAppVersion: '1.0.0',
    updatedAt: '',
    downloadUrl: '',
    access: entry['free'] == true ? PaperAccess.trial : PaperAccess.paid,
  );
}
