/// What one row of the Subjects tab shows.
class SubjectUiModel {
  const SubjectUiModel({
    required this.subjectId,
    required this.name,
    required this.detail,
    required this.isOpen,
    this.progress,
    this.isLocked = false,
  });

  /// The subject's slug.
  final String subjectId;
  final String name;

  /// e.g. "5 papers, 2 downloaded".
  final String detail;

  /// Whether this row can be opened right now — the row's own answer from
  /// `AccessPolicy`, not the stream-level entitlement flag.
  final bool isOpen;

  /// Share of the downloaded questions answered, 0.0–1.0.
  final double? progress;

  /// Before the unlock: all its papers are locked. It still opens, to show
  /// what is in it.
  final bool isLocked;
}
