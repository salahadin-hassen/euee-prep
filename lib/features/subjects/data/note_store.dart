import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:path/path.dart' as p;

import '../../../core/network/network_client.dart';
import '../../../core/security/content_cipher.dart';
import '../../../core/security/content_protection.dart';
import '../domain/models/unit_note.dart';

/// A subject's notes as the server offers them.
class NotePack {
  const NotePack({
    required this.subjectSlug,
    required this.version,
    required this.sizeBytes,
  });

  factory NotePack.fromJson(Map<String, dynamic> json) => NotePack(
        subjectSlug: json['subject_slug'] as String,
        version: json['version'] as String,
        sizeBytes: json['size_bytes'] as int,
      );

  final String subjectSlug;
  final String version;
  final int sizeBytes;
}

/// Paid notes: one download per subject, sealed on the phone with the same
/// key as the papers (Decision 050). The server decides who may download.
class NoteStore {
  NoteStore({
    required NetworkClient network,
    required String baseUrl,
    required ContentProtection protection,
    required Future<Directory> Function() folder,
    required Future<Directory> Function() temporaryDirectory,
    required Future<String?> Function() installId,
    required Future<String?> Function() accessToken,
  })  : _network = network,
        _base = baseUrl.replaceFirst(RegExp(r'/$'), ''),
        _protection = protection,
        _folder = folder,
        _temporaryDirectory = temporaryDirectory,
        _installId = installId,
        _accessToken = accessToken;

  static const _entryName = 'notes.json';

  final NetworkClient _network;
  final String _base;
  final ContentProtection _protection;
  final Future<Directory> Function() _folder;
  final Future<Directory> Function() _temporaryDirectory;
  final Future<String?> Function() _installId;
  final Future<String?> Function() _accessToken;

  Future<List<NotePack>> available() async {
    final json = jsonDecode(await _network.getString(_uri('/api/notes')));
    return [
      for (final pack in (json as Map<String, dynamic>)['notes'] as List)
        NotePack.fromJson(pack as Map<String, dynamic>),
    ];
  }

  /// Replaces the notes on the phone only once the new ones have been read
  /// through. Throws what [NetworkClient.downloadToFile] throws, and
  /// [FormatException] for a file this version of the app cannot show.
  Future<void> download(
    NotePack pack, {
    void Function(double? progress)? onProgress,
  }) async {
    final staging =
        await (await _temporaryDirectory()).createTemp('note_download_');
    try {
      final zip = File(p.join(staging.path, 'notes.zip'));
      await _network.downloadToFile(
        // Built here, never taken from the list: the sign-in token goes to
        // this server only, and the network client drops it on a redirect.
        _uri('/api/notes/${pack.subjectSlug}/${pack.version}/download'),
        destination: zip,
        headers: {
          if (await _installId() case final id?) 'X-Install-Id': id,
          if (await _accessToken() case final token?)
            'Authorization': 'Bearer $token',
        },
        onProgress: (received, total) =>
            onProgress?.call(received / (total ?? pack.sizeBytes)),
      );
      final text = _unzip(await zip.readAsBytes());
      if (_parse(text, pack.subjectSlug).version != pack.version) {
        throw const FormatException('Not the version that was asked for');
      }

      final cipher = await _protection.cipher();
      final file = await _file(pack.subjectSlug);
      await file.parent.create(recursive: true);
      final part = File('${file.path}.part');
      await part.writeAsString(
        cipher?.seal(text, _context(pack.subjectSlug)) ?? text,
        flush: true,
      );
      await part.rename(file.path);
    } finally {
      await staging.delete(recursive: true);
    }
  }

  /// The downloaded notes, or null when there are none this phone can open:
  /// a changed file, or one copied from another phone, counts as none.
  Future<SubjectNotes?> read(String subjectSlug) async {
    final file = await _file(subjectSlug);
    if (!await file.exists()) return null;
    try {
      final stored = await file.readAsString();
      final cipher = await _protection.cipher();
      return _parse(
        // Without a Keystore, notes are stored as papers are: unsealed.
        cipher?.open(stored, _context(subjectSlug)) ?? stored,
        subjectSlug,
      );
    } on ContentSealException {
      return null;
    } on FormatException {
      return null;
    }
  }

  Uri _uri(String path) => _base.isEmpty
      ? throw NetworkRequestException(Uri(path: path), 'no API_BASE_URL')
      : Uri.parse('$_base$path');

  Future<File> _file(String subjectSlug) async =>
      File(p.join((await _folder()).path, 'notes', '$subjectSlug.sealed'));

  static String _context(String subjectSlug) => 'notes|$subjectSlug';

  static String _unzip(List<int> bytes) {
    final Archive archive;
    try {
      archive = ZipDecoder().decodeBytes(bytes);
    } catch (e) {
      throw FormatException('Not a ZIP: $e');
    }
    final entry = archive.findFile(_entryName);
    if (entry == null) throw const FormatException('No $_entryName inside');
    return utf8.decode(entry.content as List<int>);
  }

  static SubjectNotes _parse(String text, String subjectSlug) {
    final json = jsonDecode(text);
    if (json is! Map<String, dynamic> || json['subject'] != subjectSlug) {
      throw const FormatException('Notes of another subject');
    }
    return SubjectNotes.fromJson(json);
  }
}
