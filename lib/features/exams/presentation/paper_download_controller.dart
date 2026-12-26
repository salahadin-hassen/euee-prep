import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers.dart';
import '../domain/models/published_paper.dart';
import '../domain/services/paper_download_service.dart';

/// Lifecycle of one download as the Past Papers UI sees it:
/// Downloading (with progress) → installed / failed. Availability itself
/// (Available / Installed / Update available) comes from
/// `papersWithStatusProvider`.
enum PaperDownloadPhase { idle, downloading, installed, failed }

/// Immutable snapshot exposed by [PaperDownloadController].
class PaperDownloadState {
  const PaperDownloadState._({
    required this.phase,
    this.paper,
    this.receivedBytes = 0,
    this.totalBytes,
    this.failure,
    this.message,
    this.installedVersion,
    this.alreadyInstalled = false,
    this.queued = const {},
  });

  const PaperDownloadState.idle() : this._(phase: PaperDownloadPhase.idle);

  factory PaperDownloadState.downloading(
    PublishedPaper paper, {
    int receivedBytes = 0,
    int? totalBytes,
  }) =>
      PaperDownloadState._(
        phase: PaperDownloadPhase.downloading,
        paper: paper,
        receivedBytes: receivedBytes,
        totalBytes: totalBytes ?? paper.sizeBytes,
      );

  factory PaperDownloadState.installed(
    PublishedPaper paper, {
    required String installedVersion,
    required bool alreadyInstalled,
  }) =>
      PaperDownloadState._(
        phase: PaperDownloadPhase.installed,
        paper: paper,
        installedVersion: installedVersion,
        alreadyInstalled: alreadyInstalled,
      );

  factory PaperDownloadState.failed(
    PublishedPaper paper, {
    required PaperDownloadFailure failure,
    required String message,
  }) =>
      PaperDownloadState._(
        phase: PaperDownloadPhase.failed,
        paper: paper,
        failure: failure,
        message: message,
      );

  final PaperDownloadPhase phase;
  final PublishedPaper? paper;
  final int receivedBytes;
  final int? totalBytes;
  final PaperDownloadFailure? failure;
  final String? message;
  final String? installedVersion;
  final bool alreadyInstalled;

  /// `0.0`–`1.0`, or `null` when unknown.
  double? get progress {
    final total = totalBytes;
    if (total == null || total <= 0) return null;
    return (receivedBytes / total).clamp(0.0, 1.0);
  }

  bool get isDownloading => phase == PaperDownloadPhase.downloading;

  /// `packVersionId`s waiting for their turn in a "Download all".
  final Set<String> queued;

  PaperDownloadState withQueue(Set<String> queued) => PaperDownloadState._(
        phase: phase,
        paper: paper,
        receivedBytes: receivedBytes,
        totalBytes: totalBytes,
        failure: failure,
        message: message,
        installedVersion: installedVersion,
        alreadyInstalled: alreadyInstalled,
        queued: queued,
      );

  /// What went wrong, in words a student can act on.
  String? get failureText => switch (failure) {
        null => null,
        PaperDownloadFailure.network =>
          'No connection. Check your internet, then try again.',
        PaperDownloadFailure.http =>
          'The download server did not answer. Try again in a moment.',
        PaperDownloadFailure.rateLimited =>
          'Many downloads from your network right now. Try again in a few minutes.',
        PaperDownloadFailure.insufficientStorage =>
          'Your phone is out of space. Free some, then try again.',
        PaperDownloadFailure.incompatibleAppVersion =>
          'This paper needs a newer version of the app.',
        PaperDownloadFailure.signInRequired =>
          'Sign in to download this paper. Open Account in the menu.',
        PaperDownloadFailure.notEntitled =>
          'This paper is part of the full unlock. Free papers stay open.',
        _ => 'The paper could not be saved. Try downloading it again.',
      };
}

/// Drives paper downloads and exposes them as Riverpod state.
///
/// One download at a time. Success bumps [studyRevisionProvider], so every
/// screen that counts or lists papers sees the new one immediately.
class PaperDownloadController extends Notifier<PaperDownloadState> {
  Set<String> _queued = const {};

  /// The download under way. A second tap on the same paper gets this one.
  Future<PaperDownloadResult>? _running;
  String? _runningId;

  /// True for the whole of a "Download all", also between two papers.
  bool _isBatch = false;

  @override
  PaperDownloadState build() => const PaperDownloadState.idle();

  /// Downloads [papers] one after another and stops at the first failure.
  /// Does nothing while another download is under way.
  Future<void> downloadAll(List<PublishedPaper> papers) async {
    if (_isBatch || _running != null) return;
    _isBatch = true;
    try {
      for (var i = 0; i < papers.length; i++) {
        _queued = {for (final p in papers.skip(i + 1)) p.packVersionId};
        final result = await _start(papers[i]);
        if (!result.isSuccess) break;
      }
    } finally {
      _isBatch = false;
      _queued = const {};
      state = state.withQueue(const {});
    }
  }

  /// Null when another paper is being downloaded: this one is not started.
  Future<PaperDownloadResult?> download(PublishedPaper paper) async {
    if (_runningId == paper.packVersionId) return _running;
    if (_isBatch || _running != null) return null;
    return _start(paper);
  }

  Future<PaperDownloadResult> _start(PublishedPaper paper) {
    _runningId = paper.packVersionId;
    return _running = _download(paper).whenComplete(() {
      _running = null;
      _runningId = null;
    });
  }

  Future<PaperDownloadResult> _download(PublishedPaper paper) async {
    _show(PaperDownloadState.downloading(paper));

    var result = await _attempt(paper);
    if (result.failure == PaperDownloadFailure.http) {
      // Download links last an hour. If the list has been open for longer,
      // ask for a fresh link once.
      final fresh = await _refetch(paper);
      if (fresh != null) result = await _attempt(fresh);
    }

    if (result.isSuccess) {
      final pack = result.pack!;
      _show(
        PaperDownloadState.installed(
          paper,
          installedVersion: pack.packVersion,
          alreadyInstalled: result.alreadyInstalled,
        ),
      );
      ref.read(studyRevisionProvider.notifier).state++;
    } else {
      if (result.failure == PaperDownloadFailure.notEntitled ||
          result.failure == PaperDownloadFailure.signInRequired) {
        await resyncAccess(ref);
      }
      _show(
        PaperDownloadState.failed(
          paper,
          failure: result.failure ?? PaperDownloadFailure.unknown,
          message: result.message ?? 'Download failed.',
        ),
      );
    }
    return result;
  }

  void _show(PaperDownloadState next) => state = next.withQueue(_queued);

  Future<PaperDownloadResult> _attempt(PublishedPaper paper) =>
      ref.read(paperDownloadServiceProvider).download(
            paper,
            onProgress: (progress) => _show(
              PaperDownloadState.downloading(
                paper,
                receivedBytes: progress.receivedBytes,
                totalBytes: progress.totalBytes,
              ),
            ),
          );

  Future<PublishedPaper?> _refetch(PublishedPaper paper) async {
    try {
      final papers =
          await ref.read(publishedPaperRepositoryProvider).fetchPapers(
                stream: paper.stream,
                subjectSlug: paper.subjectSlug,
                year: paper.year,
              );
      return papers.where((p) => p == paper).firstOrNull;
    } catch (_) {
      return null;
    }
  }
}

/// The server is the authority: when it refuses a download, bring the cached
/// access in line (a refund or revocation since the last check).
Future<void> resyncAccess(Ref ref) async {
  try {
    await ref.read(accountRepositoryProvider).syncEntitlements();
  } catch (_) {
    // Offline or signed out: the cache stays as it was.
  }
}
