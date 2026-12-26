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
import '../data/map_progress_provider.dart';
import '../data/unit_note_provider.dart';
import '../domain/models/subject.dart';
import '../domain/models/unit_note.dart';
import 'notes_screen.dart';
import 'widgets/mind_map_layout.dart';
import 'widgets/mind_map_view.dart';
import 'widgets/note_view.dart';
import 'widgets/notes_access_cards.dart';

/// The mind map of one grade: arrows open branches, boxes explain themselves,
/// and "Test myself" covers the facts until the student has said them.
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

/// Facts in the order they are asked.
class _Test {
  _Test(this.facts);

  final List<MapNode> facts;
  final notYet = <MapNode>[];
  int at = 0;
  bool isShown = false;

  MapNode get fact => facts[at];

  /// Everything still to come in the topic on screen.
  Set<String> get hidden => {
        for (final (i, fact) in facts.indexed)
          if (i > at || (i == at && !isShown)) fact.id,
      };
}

class _MindMapScreenState extends ConsumerState<MindMapScreen> {
  static const _rootId = '';

  Set<String> _open = const {_rootId};
  String _focusId = _rootId;
  bool _isOverview = false;
  _Test? _test;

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

  MapKey get _progressKey =>
      (subjectSlug: widget.subject.slug, grade: widget.grade);

  void _toggle(MapNode node) {
    if (node.isLocked) {
      unawaited(_getLocked());
      return;
    }
    setState(() {
      _isOverview = false;
      if (_open.contains(node.id)) {
        _open = {..._open}..removeAll(node.withDescendants.map((n) => n.id));
      } else {
        _open = {..._open, node.id};
      }
      _focusId = node.id;
    });
  }

  void _tap(MapNode node) {
    if (_test case final test?) {
      if (node.id == test.fact.id && !test.isShown) {
        setState(() => test.isShown = true);
      } else if (node.fact != null && !test.hidden.contains(node.id)) {
        unawaited(_explain(node));
      }
      return;
    }
    // A unit has nothing to say that its topics do not say better.
    if (node.topic == null) return _toggle(node);
    if (!_open.contains(node.id) && node.children.isNotEmpty) _toggle(node);
    unawaited(_explain(node));
  }

  void _toggleAll(MapNode root) => setState(() {
        _focusId = _rootId;
        _isOverview = _open.length == 1;
        _open = {
          _rootId,
          if (_isOverview)
            for (final node in root.withDescendants)
              if (node.children.isNotEmpty) node.id,
        };
      });

  /// Asks the topic or unit opened last, or else the whole grade.
  void _startTest(MapNode root, {List<MapNode>? facts}) {
    final scope = root.withDescendants.firstWhere(
      (node) => node.id == _focusId && _open.contains(node.id),
      orElse: () => root,
    );
    final asked = facts ??
        [
          for (final node in scope.withDescendants)
            if (node.fact != null) node,
        ];
    if (asked.isEmpty) return;
    setState(() {
      _test = _Test(asked);
      _showAsked();
    });
  }

  void _showAsked() {
    final id = _test!.fact.id;
    final topic = id.substring(0, id.lastIndexOf('/'));
    _isOverview = false;
    _open = {_rootId, '${_test!.fact.unit!.number}', topic};
    _focusId = topic;
  }

  Future<void> _answer(MapNode root, {required bool knewIt}) async {
    final test = _test!;
    unawaited(
      ref
          .read(mapProgressProvider(_progressKey).notifier)
          .mark(test.fact.id, knewIt: knewIt),
    );
    if (!knewIt) test.notYet.add(test.fact);
    if (test.at + 1 < test.facts.length) {
      setState(() {
        test
          ..at += 1
          ..isShown = false;
        _showAsked();
      });
      return;
    }
    setState(() => _test = null);
    final again = await showModalBottomSheet<bool>(
      context: context,
      backgroundColor: AppColors.colorSurface,
      isScrollControlled: true,
      builder: (_) => _Result(
        total: test.facts.length,
        notYet: test.notYet.length,
      ),
    );
    if ((again ?? false) && mounted) _startTest(root, facts: test.notYet);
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
    final papers =
        widget.overview.papers.where((p) => p.subject.id == widget.subject.id);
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
    final test = _test;
    // A phone on its side has no height to spare for a header and a bar.
    final isShort = MediaQuery.sizeOf(context).height < 480;
    return PopScope(
      canPop: test == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) setState(() => _test = null);
      },
      child: Scaffold(
        backgroundColor: AppColors.colorSurface,
        body: Column(
          children: [
            if (!isShort)
              AppHeader(
                title: test == null
                    ? widget.subject.title
                    : test.fact.topic!.title,
                subtitle: test == null
                    ? 'Grade ${widget.grade} mind map'
                    : 'Say it, then check. '
                        '${test.at + 1} of ${test.facts.length}',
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
      ),
    );
  }

  Widget _map(MapNode root, {required bool isShort}) {
    final test = _test;
    final map = MindMapView(
      root: root,
      open: _open,
      focusId: _focusId,
      isOverview: _isOverview,
      marks:
          ref.watch(mapProgressProvider(_progressKey)).valueOrNull ?? const {},
      hidden: test?.hidden ?? const {},
      currentId: test?.fact.id,
      onToggle: test == null ? _toggle : (_) {},
      onTap: _tap,
    );
    final buttons = [
      if (test == null) ...[
        AppButton(
          label: _open.length == 1 ? 'Open all' : 'Close all',
          variant: AppButtonVariant.secondary,
          isCompact: isShort,
          onPressed: () => _toggleAll(root),
        ),
        AppButton(
          label: 'Test myself',
          isCompact: isShort,
          onPressed: () => _startTest(root),
        ),
      ] else if (!test.isShown)
        AppButton(
          label: 'Show the answer',
          isCompact: isShort,
          onPressed: () => setState(() => test.isShown = true),
        )
      else ...[
        AppButton(
          label: 'Not yet',
          variant: AppButtonVariant.secondary,
          isCompact: isShort,
          onPressed: () => _answer(root, knewIt: false),
        ),
        AppButton(
          label: 'I knew it',
          isCompact: isShort,
          onPressed: () => _answer(root, knewIt: true),
        ),
      ],
    ];
    if (isShort) {
      return SafeArea(
        child: Row(
          children: [
            SizedBox(
              width: 132,
              child: Padding(
                padding: const EdgeInsets.all(AppSpacing.spaceSm),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Align(
                      alignment: Alignment.centerLeft,
                      child: IconButton(
                        icon: const Icon(
                          Icons.arrow_back_ios_new_rounded,
                          size: 20,
                        ),
                        color: AppColors.colorPrimary,
                        tooltip: 'Back',
                        onPressed: () => Navigator.of(context).maybePop(),
                      ),
                    ),
                    if (test != null)
                      Padding(
                        padding: const EdgeInsets.all(AppSpacing.spaceSm),
                        child: Text(
                          '${test.at + 1} of ${test.facts.length}',
                          style: AppTypography.typeHeading3,
                        ),
                      ),
                    // Large text on a very low screen scrolls.
                    Expanded(
                      child: SingleChildScrollView(
                        reverse: true,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: buttons,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const VerticalDivider(width: 1, color: AppColors.colorBorder),
            Expanded(child: map),
          ],
        ),
      );
    }
    return Column(
      children: [
        Expanded(child: map),
        DecoratedBox(
          decoration: const BoxDecoration(
            color: AppColors.colorSurface,
            border: Border(top: BorderSide(color: AppColors.colorBorder)),
          ),
          child: SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.all(AppSpacing.spaceMs),
              child: Row(
                spacing: AppSpacing.spaceMs,
                children: [
                  for (final button in buttons) Expanded(child: button),
                ],
              ),
            ),
          ),
        ),
      ],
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

class _Result extends StatelessWidget {
  const _Result({required this.total, required this.notYet});

  final int total;
  final int notYet;

  @override
  Widget build(BuildContext context) {
    return _Sheet(
      children: [
        Text(
          'You knew ${total - notYet} of $total',
          style: AppTypography.typeHeading1,
        ),
        const SizedBox(height: AppSpacing.spaceSm),
        Text(
          notYet == 0
              ? 'Come back to this in a few days, to see what has stayed.'
              : 'The ones to learn are marked on the map. Going over them '
                  'now helps the most.',
          style: AppTypography.typeBody,
        ),
        const SizedBox(height: AppSpacing.screen),
        if (notYet > 0) ...[
          AppButton(
            label: notYet == 1 ? 'Go over it again' : 'Go over the $notYet',
            onPressed: () => Navigator.of(context).pop(true),
          ),
          const SizedBox(height: AppSpacing.spaceSm),
        ],
        AppButton(
          label: 'Back to the map',
          variant: AppButtonVariant.secondary,
          onPressed: () => Navigator.of(context).pop(false),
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
