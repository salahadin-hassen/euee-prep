import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/app_button.dart';
import '../../../core/design/tokens.dart';
import '../../../core/design/widgets/app_header.dart';
import '../../../core/design/widgets/status_message.dart';
import '../../../core/providers.dart';
import '../../account/presentation/unlock_screen.dart';
import '../../practice/presentation/practice_launcher.dart';
import '../../progress/domain/models/study_overview.dart';
import '../data/chapter_index_provider.dart';
import '../data/unit_note_provider.dart';
import '../domain/models/subject.dart';
import '../domain/models/unit_note.dart';
import 'notes_screen.dart';
import 'widgets/mind_map_layout.dart';
import 'widgets/mind_map_view.dart';
import 'widgets/note_view.dart';
import 'widgets/notes_access_cards.dart';

/// The mind map of one grade: arrows open branches and boxes explain themselves.
class MindMapScreen extends ConsumerStatefulWidget {
  const MindMapScreen({
    super.key,
    required this.subject,
    required this.grade,
    required this.overview,
  });

  final Subject subject;
  final int grade;
  final StudyOverview overview;

  @override
  ConsumerState<MindMapScreen> createState() => _MindMapScreenState();
}

class _MindMapScreenState extends ConsumerState<MindMapScreen> {
  static const _rootId = '';

  Set<String> _open = const {_rootId};
  String _focusId = _rootId;

  List<UnitNote>? _units;
  MapNode? _root;

  MapNode _rootOf(List<UnitNote> units) {
    if (!identical(units, _units)) {
      _units = units;
      _root = MapNode.grade(
        '${widget.subject.title} Grade ${widget.grade}',
        units,
      );
    }
    return _root!;
  }

  void _toggle(MapNode node) {
    if (node.isLocked) {
      unawaited(_getLocked());
      return;
    }
    setState(() {
      if (_open.contains(node.id)) {
        _open = {..._open}..removeAll(node.withDescendants.map((n) => n.id));
      } else {
        _open = {..._open, node.id};
      }
      _focusId = node.id;
    });
  }

  void _tap(MapNode node) {
    // A unit has nothing to say that its topics do not say better.
    if (node.topic == null) return _toggle(node);
    if (!_open.contains(node.id) && node.children.isNotEmpty) _toggle(node);
    unawaited(_explain(node));
  }

  Future<void> _getLocked() async {
    if (!(ref.read(lifetimeAccessProvider).valueOrNull ?? false)) {
      return openLifetimeUnlock(context);
    }
    await showModalBottomSheet<void>(
      context: context,
      backgroundColor: AppColors.colorBackground,
      isScrollControlled: true,
      builder: (_) => _DownloadSheet(subject: widget.subject),
    );
  }

  Future<void> _explain(MapNode node) async {
    final topic = node.topic!;
    final papers = (await currentOverview(ref, widget.overview))
        .papers
        .where((p) => p.subject.id == widget.subject.id);
    final index = await ref.read(chapterIndexProvider.future);
    final locked = await lockedExamIds(ref, papers.map((p) => p.exam));
    if (!mounted) return;
    final questionIds = index.questionIdsAt(
      topic.asked,
      papers.where((p) => !locked.contains(p.exam.id)),
    );
    final choice = await showModalBottomSheet<_Next>(
      context: context,
      backgroundColor: AppColors.colorSurface,
      isScrollControlled: true,
      builder: (_) => _Explanation(
        node: node,
        questionCount: questionIds.length,
      ),
    );
    if (!mounted) return;
    switch (choice) {
      case null:
        break;
      case _Next.note:
        await openUnitNote(
          context,
          ref,
          overview: widget.overview,
          subject: widget.subject,
          grade: widget.grade,
          unit: node.unit!.number,
          section: node.fact?.section ?? topic.section,
        );
      case _Next.questions:
        await openUnitPractice(
          context,
          ref,
          widget.overview,
          questionIds: questionIds,
          title: topic.title,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = subjectNotesProvider(widget.subject.slug);
    // A phone on its side has no height to spare for a header.
    final isShort = MediaQuery.sizeOf(context).height < 480;
    return Scaffold(
      backgroundColor: AppColors.colorSurface,
      body: Column(
        children: [
          if (!isShort)
            AppHeader(
              title: widget.subject.title,
              subtitle: 'Grade ${widget.grade} mind map',
              leading: HeaderLeading.back,
            ),
          Expanded(
            child: AsyncView(
              value: ref.watch(provider),
              onRetry: () => ref.invalidate(provider),
              data: (notes) => _map(
                _rootOf(notes.grades[widget.grade] ?? const []),
                isShort: isShort,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _map(MapNode root, {required bool isShort}) {
    final map = MindMapView(
      root: root,
      open: _open,
      focusId: _focusId,
      onToggle: _toggle,
      onTap: _tap,
    );
    if (!isShort) return map;
    return SafeArea(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 20),
            color: AppColors.colorPrimary,
            tooltip: 'Back',
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          Expanded(child: map),
        ],
      ),
    );
  }
}

enum _Next { note, questions }

/// What a box means, and where to read or practise it.
class _Explanation extends StatelessWidget {
  const _Explanation({required this.node, required this.questionCount});

  final MapNode node;

  /// Of the topic, on this phone.
  final int questionCount;

  @override
  Widget build(BuildContext context) {
    final fact = node.fact;
    final topic = node.topic!;
    final careful = fact == null ? topic.careful : fact.careful;
    return _Sheet(
      children: [
        Text(
          node.title,
          style: AppTypography.typeHeading2
              .copyWith(fontFamilyFallback: [AppTypography.fontReading]),
        ),
        if (fact != null) ...[
          const SizedBox(height: AppSpacing.spaceXs),
          Text(
            fact.fact,
            style: AppTypography.typeHeading3
                .copyWith(fontFamilyFallback: [AppTypography.fontReading]),
          ),
        ],
        const SizedBox(height: AppSpacing.spaceMs),
        NoteText(fact?.text ?? topic.text),
        if (careful != null) ...[
          const SizedBox(height: AppSpacing.spaceMd),
          DecoratedBox(
            decoration: BoxDecoration(
              color: AppColors.colorAccentTint,
              borderRadius: BorderRadius.circular(AppRadius.radiusMd),
            ),
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.spaceMs),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'Watch out',
                    style: AppTypography.typeHeading3
                        .copyWith(color: AppColors.colorWarning),
                  ),
                  const SizedBox(height: AppSpacing.spaceXs),
                  NoteText(careful),
                ],
              ),
            ),
          ),
        ],
        const SizedBox(height: AppSpacing.screen),
        if (questionCount > 0) ...[
          AppButton(
            label: questionCount == 1
                ? 'Practise 1 question on this topic'
                : 'Practise $questionCount questions on this topic',
            onPressed: () => Navigator.of(context).pop(_Next.questions),
          ),
          const SizedBox(height: AppSpacing.spaceSm),
        ],
        AppButton(
          label: 'Read it in the note',
          variant: AppButtonVariant.secondary,
          onPressed: () => Navigator.of(context).pop(_Next.note),
        ),
      ],
    );
  }
}

class _DownloadSheet extends ConsumerWidget {
  const _DownloadSheet({required this.subject});

  final Subject subject;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = subjectNotesProvider(subject.slug);
    ref.listen(provider, (_, notes) {
      if (notes.valueOrNull?.version != null) Navigator.of(context).pop();
    });
    final notes = ref.watch(provider).valueOrNull;
    return _Sheet(
      children: [
        if (notes != null)
          NotesDownloadCard(
            subject: subject,
            notes: notes,
            pack: ref.watch(notePacksProvider).valueOrNull?[subject.slug],
          ),
      ],
    );
  }
}

class _Sheet extends StatelessWidget {
  const _Sheet({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(AppSpacing.screen),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: children,
        ),
      ),
    );
  }
}
