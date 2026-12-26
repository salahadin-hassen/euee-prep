import '../../../exams/domain/models/published_paper.dart';
import '../services/paper_access_policy.dart';

/// How much of a subject's papers a student can use.
class SubjectAccess {
  const SubjectAccess({this.open = 0, this.locked = 0});

  final int open;
  final int locked;

  bool get isLocked => locked > 0 && open == 0;

  /// Something to try, beside papers that have to be paid for.
  bool get isTrial => locked > 0 && open > 0;

  /// "1 free paper, 4 locked", "5 papers".
  String get text {
    String papers(int count) => count == 1 ? 'paper' : 'papers';
    if (isLocked) return '$locked ${papers(locked)}';
    if (isTrial) return '$open free ${papers(open)}, $locked locked';
    return '$open ${papers(open)}';
  }

  /// [installed] holds the papers on this phone, each with the tier it was
  /// downloaded with. One the server no longer lists counts too.
  static Map<String, SubjectAccess> bySubject(
    Iterable<PublishedPaper> papers, {
    required Iterable<InstalledPaper> installed,
    required bool hasLifetimeAccess,
  }) {
    final result = <String, SubjectAccess>{};
    void add(String slug, {required bool isLocked}) {
      final now = result[slug] ?? const SubjectAccess();
      result[slug] = SubjectAccess(
        open: now.open + (isLocked ? 0 : 1),
        locked: now.locked + (isLocked ? 1 : 0),
      );
    }

    // The same rules as the list of papers (Decision 046).
    final offered = {for (final paper in papers) paper.packId: paper};
    for (final paper in installed) {
      final access = offered.remove(paper.packId)?.access;
      add(
        paper.subjectSlug,
        isLocked: !PaperAccessPolicy.canOpen(
              paper.tier,
              hasLifetimeAccess: hasLifetimeAccess,
            ) &&
            (access == null || access == PaperAccess.paid),
      );
    }
    for (final paper in offered.values) {
      add(
        paper.subjectSlug,
        isLocked: PaperAccessPolicy.isLocked(
          paper.access,
          hasLifetimeAccess: hasLifetimeAccess,
        ),
      );
    }
    return result;
  }
}

typedef InstalledPaper = ({
  String subjectSlug,
  String? packId,
  PaperAccess? tier,
});
