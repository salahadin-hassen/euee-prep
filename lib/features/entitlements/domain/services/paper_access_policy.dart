import '../../../exams/domain/models/published_paper.dart';

/// The one place the app decides whether a paper can be downloaded or opened
/// (Decision 046). It only mirrors the server: the server refuses to hand out
/// a paid paper without the lifetime unlock, whatever the app decides.
///
/// [hasLifetimeAccess] is the cached entitlement of the signed-in account. It
/// is refreshed when online and kept offline, so a purchased paper keeps
/// opening without a connection.
class PaperAccessPolicy {
  const PaperAccessPolicy._();

  static bool canDownload(PaperAccess access, {required bool hasLifetimeAccess}) =>
      access != PaperAccess.paid || hasLifetimeAccess;

  /// [installedAccess] is what the paper was when it was downloaded. Papers
  /// downloaded while everything was free (no record, or [PaperAccess.open])
  /// keep opening: downloads that worked are never taken away.
  static bool canOpen(PaperAccess? installedAccess, {required bool hasLifetimeAccess}) =>
      installedAccess != PaperAccess.paid || hasLifetimeAccess;

  /// Shown on a card: locked only when the server says paid and the account
  /// has no unlock.
  static bool isLocked(PaperAccess access, {required bool hasLifetimeAccess}) =>
      !canDownload(access, hasLifetimeAccess: hasLifetimeAccess);
}
