import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/design/tokens.dart';
import '../../../../core/design/widgets/access_marks.dart';
import '../../../../core/design/widgets/app_card.dart';
import '../../../../core/design/widgets/section_title.dart';
import '../../../../core/design/widgets/subject_icon_tile.dart';
import '../../../../core/providers.dart';
import '../../../account/presentation/unlock_screen.dart';
import '../../domain/models/subject.dart';
import '../../domain/models/unit_note.dart';

/// The subjects of Notes, Mind maps and Flashcards. Before the unlock, the
/// ones with a whole free grade come first and in colour; the others are grey,
/// though their first units open too.
class NotesSubjectList extends ConsumerWidget {
  const NotesSubjectList({
    super.key,
    required this.subjects,
    required this.notes,
    required this.emptyText,
    required this.detailOf,
    required this.freeTextOf,
    required this.onOpen,
    this.isUnitLocked = _isNoteLocked,
    this.freeRows = const [],
  });

  final List<Subject> subjects;

  /// The free units, and the titles of the rest.
  final Map<String, SubjectNotes> notes;

  /// Under a subject that has nothing here yet.
  final String emptyText;

  /// What a subject has here, or null for nothing.
  final String? Function(SubjectNotes notes) detailOf;

  /// How much of it is free: "4 of 24 units free".
  final String Function(SubjectNotes notes) freeTextOf;
  final ValueChanged<Subject> onOpen;

  /// Whether this part of a unit needs the unlock.
  final bool Function(UnitNote unit) isUnitLocked;

  static bool _isNoteLocked(UnitNote unit) => unit.isLocked;

  bool _hasLocked(SubjectNotes notes) => notes.units.any(isUnitLocked);

  /// Whether a whole grade can be used as it is.
  bool _hasFreeGrade(SubjectNotes notes) =>
      notes.grades.values.any((units) => !units.any(isUnitLocked));

  /// Rows that are free for everyone, above the subjects.
  final List<Widget> freeRows;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Until it is known, nothing is called locked.
    final hasAccess = ref.watch(lifetimeAccessProvider).valueOrNull ?? true;

    Widget row(Subject subject, {bool? isLocked}) {
      final of = notes[subject.slug];
      final detail = of == null ? null : detailOf(of);
      return AppListRow(
        leading: SubjectIconTile(
          slug: subject.slug,
          locked: detail == null || (isLocked ?? false),
        ),
        title: subject.title,
        subtitle: detail == null
            ? emptyText
            : isLocked == null || !_hasLocked(of!)
                ? detail
                : freeTextOf(of),
        isLocked: isLocked ?? false,
        onTap: detail == null ? null : () => onOpen(subject),
      );
    }

    final locked = [
      if (!hasAccess)
        for (final subject in subjects)
          if (notes[subject.slug] case final of?
              when detailOf(of) != null && _hasLocked(of) && !_hasFreeGrade(of))
            subject,
    ];
    if (hasAccess || !notes.values.any(_hasLocked)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (freeRows.isNotEmpty) ...[
            AppListCard(rows: freeRows),
            const SizedBox(height: AppSpacing.spaceMd),
          ],
          AppListCard(rows: [for (final subject in subjects) row(subject)]),
        ],
      );
    }
    bool isEmpty(Subject subject) => switch (notes[subject.slug]) {
          null => true,
          final of => detailOf(of) == null,
        };
    final free = [
      ...freeRows,
      for (final subject in subjects)
        if (!locked.contains(subject) && !isEmpty(subject))
          row(subject, isLocked: false),
    ];
    final empty = subjects.where(isEmpty);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (free.isNotEmpty) ...[
          const SectionTitle(title: 'Free to try'),
          AppListCard(rows: free),
          const SizedBox(height: AppSpacing.spaceLg),
        ],
        UnlockCard(
          title: 'Open the rest',
          onUnlock: () => openLifetimeUnlock(context),
        ),
        if (locked.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.spaceSm),
          const SectionTitle(title: 'Locked after the free units'),
          AppListCard(
            rows: [
              for (final subject in locked) row(subject, isLocked: true),
            ],
          ),
        ],
        if (empty.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.spaceMd),
          AppListCard(rows: [for (final subject in empty) row(subject)]),
        ],
      ],
    );
  }
}
