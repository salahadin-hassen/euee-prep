import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/app_button.dart';
import '../../../core/design/tokens.dart';
import '../../../core/design/widgets/app_card.dart';
import '../../../core/design/widgets/app_header.dart';
import '../data/unit_note_provider.dart';
import '../domain/models/unit_note.dart';
import 'widgets/note_view.dart';

/// One chapter of a grade's note, ending in that unit's questions and the
/// next chapter.
class NoteScreen extends ConsumerWidget {
  const NoteScreen({
    super.key,
    required this.subjectSlug,
    required this.subjectName,
    required this.grade,
    required this.unit,
    required this.questionCount,
    required this.onPractise,
    this.onNext,
    this.openAtSection,
  });

  final String subjectSlug;
  final String subjectName;
  final int grade;
  final UnitNote unit;
  final int questionCount;

  /// Null when none of the unit's questions are on the phone.
  final VoidCallback? onPractise;

  /// Null in the last chapter.
  final VoidCallback? onNext;

  /// Scrolls to this section at once, counted from 1.
  final int? openAtSection;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scale =
        ref.watch(noteTextScaleProvider).valueOrNull ?? NoteTextScale.normal;
    return Scaffold(
      backgroundColor: AppColors.colorBackground,
      body: HeaderPage(
        header: AppHeader(
          title: unit.title,
          subtitle:
              '$subjectName, ${SubjectNotes.unitName(grade, unit.number)}',
          leading: HeaderLeading.back,
          actions: [
            IconButton(
              icon: const Icon(Icons.format_size_rounded),
              color: Colors.white,
              tooltip: 'Text size',
              onPressed: () => showModalBottomSheet<void>(
                context: context,
                backgroundColor: AppColors.colorSurface,
                isScrollControlled: true,
                builder: (_) => const _TextSizeSheet(),
              ),
            ),
          ],
        ),
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(
              MediaQuery.textScalerOf(context).scale(1) * scale,
            ),
          ),
          child: _NoteBody(
            note: unit,
            openAtSection: openAtSection,
            end: [
              if (onPractise != null)
                AppButton(
                  label: questionCount == 1
                      ? 'Practise 1 question'
                      : 'Practise $questionCount questions',
                  isFullWidth: true,
                  onPressed: onPractise,
                ),
              if (onNext != null)
                AppButton(
                  label: grade == SubjectNotes.guide
                      ? 'Next: Part ${unit.number + 1}'
                      : 'Next: Unit ${unit.number + 1}',
                  variant: AppButtonVariant.secondary,
                  isFullWidth: true,
                  onPressed: onNext,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _NoteBody extends StatefulWidget {
  const _NoteBody({
    required this.note,
    required this.end,
    required this.openAtSection,
  });

  final UnitNote note;
  final int? openAtSection;
  final List<Widget> end;

  @override
  State<_NoteBody> createState() => _NoteBodyState();
}

class _NoteBodyState extends State<_NoteBody> {
  /// Wider than this, lines get too long to follow on a tablet.
  static const _maxWidth = 640.0;

  final _read = ValueNotifier<double>(0);
  late final _keys = [for (final _ in widget.note.sections) GlobalKey()];

  @override
  void initState() {
    super.initState();
    if (widget.openAtSection case final section?
        when section >= 1 && section <= _keys.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = _keys[section - 1].currentContext;
        if (target != null) Scrollable.ensureVisible(target);
      });
    }
  }

  @override
  void dispose() {
    _read.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification scroll) {
    final metrics = scroll.metrics;
    if (metrics.axis == Axis.vertical && metrics.maxScrollExtent > 0) {
      _read.value = (metrics.pixels / metrics.maxScrollExtent).clamp(0, 1);
    }
    return false;
  }

  void _goTo(int section) => Scrollable.ensureVisible(
        _keys[section].currentContext!,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );

  @override
  Widget build(BuildContext context) {
    final sections = widget.note.sections;
    return Column(
      children: [
        ExcludeSemantics(
          child: ValueListenableBuilder(
            valueListenable: _read,
            builder: (_, read, __) => LinearProgressIndicator(
              value: read,
              minHeight: 3,
              color: AppColors.colorSecondary,
              backgroundColor: AppColors.colorBorder,
            ),
          ),
        ),
        Expanded(
          child: NotificationListener<ScrollNotification>(
            onNotification: _onScroll,
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.screen,
                AppSpacing.screen,
                AppSpacing.screen,
                AppSpacing.spaceXl,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: _maxWidth),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      NoteView(blocks: widget.note.intro),
                      if (sections.length > 1) ...[
                        const SizedBox(height: AppSpacing.screen),
                        _Contents(sections: sections, onOpen: _goTo),
                      ],
                      for (final (i, section) in sections.indexed)
                        Padding(
                          key: _keys[i],
                          padding: const EdgeInsets.only(
                            top: AppSpacing.spaceXl,
                          ),
                          child: NoteSectionView(
                            number: i + 1,
                            section: section,
                          ),
                        ),
                      if (widget.end.isNotEmpty)
                        const SizedBox(height: AppSpacing.spaceLg),
                      for (final button in widget.end) ...[
                        const SizedBox(height: AppSpacing.spaceMs),
                        button,
                      ],
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// The sections of the note. Tapping one goes there.
class _Contents extends StatelessWidget {
  const _Contents({required this.sections, required this.onOpen});

  final List<NoteSection> sections;
  final ValueChanged<int> onOpen;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.spaceSm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, section) in sections.indexed)
            Semantics(
              button: true,
              child: InkWell(
                onTap: () => onOpen(i),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 48),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.spaceMd,
                      vertical: AppSpacing.spaceSm,
                    ),
                    child: Row(
                      children: [
                        Text(
                          '${i + 1}',
                          style: AppTypography.typeHeading3
                              .copyWith(color: AppColors.colorSecondary),
                        ),
                        const SizedBox(width: AppSpacing.spaceMd),
                        Expanded(
                          child: Text(
                            section.title,
                            style: AppTypography.typeBody.copyWith(
                              fontSize: 16,
                              height: 1.3,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _TextSizeSheet extends ConsumerWidget {
  const _TextSizeSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final chosen =
        ref.watch(noteTextScaleProvider).valueOrNull ?? NoteTextScale.normal;
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.screen),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: AppSpacing.screen),
              child: Text('Text size', style: AppTypography.typeHeading2),
            ),
            const SizedBox(height: AppSpacing.spaceSm),
            for (final (label, scale) in NoteTextScale.options)
              Semantics(
                selected: scale == chosen,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.screen,
                  ),
                  title: Text(
                    label,
                    style: AppTypography.typeNote.copyWith(
                      fontSize: AppTypography.typeNote.fontSize! * scale,
                      height: 1.3,
                    ),
                  ),
                  trailing: scale == chosen
                      ? const Icon(
                          Icons.check_rounded,
                          color: AppColors.colorSecondary,
                        )
                      : null,
                  onTap: () =>
                      ref.read(noteTextScaleProvider.notifier).choose(scale),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
