import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/tokens.dart';
import '../../../core/design/widgets/app_card.dart';
import '../../../core/design/widgets/app_header.dart';
import '../../../core/providers.dart';
import '../../practice/presentation/practice_launcher.dart';
import '../../progress/presentation/saved_questions_screen.dart';
import '../../subjects/presentation/flashcard_decks_screen.dart';
import '../../subjects/presentation/mind_maps_screen.dart';
import '../../subjects/presentation/notes_screen.dart';

/// The More tab: ways to study beyond working through a paper.
///
/// Tools that are not built yet are shown as coming, and cannot be opened.
class MoreScreen extends ConsumerWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final streamId = ref.watch(preferredStreamIdProvider).valueOrNull;
    final overview = streamId == null
        ? null
        : ref.watch(studyOverviewProvider(streamId)).valueOrNull;
    final saved = ref.watch(savedQuestionIdsProvider).valueOrNull?.length ?? 0;
    final mistakes = overview?.mistakeQuestionIds.length ?? 0;

    return Scaffold(
      backgroundColor: AppColors.colorBackground,
      body: Column(
        children: [
          const AppHeader.tab(),
          Expanded(
            child: TabRise(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.screen,
                  AppSpacing.screen,
                  AppSpacing.screen,
                  AppSpacing.spaceLg,
                ),
                children: [
                  const Text('Your study tools',
                      style: AppTypography.typeHeading2),
                  const SizedBox(height: AppSpacing.spaceXs),
                  Text(
                    'Different ways to review and understand each subject.',
                    style: AppTypography.typeBody
                        .copyWith(color: AppColors.colorTextSecondary),
                  ),
                  const SizedBox(height: AppSpacing.spaceMd),
                  _Grid(
                    tools: [
                      _Tool(
                        isComing: false,
                        icon: Icons.bookmark_outline_rounded,
                        title: 'Saved questions',
                        detail: saved == 1 ? '1 question' : '$saved questions',
                        onTap: overview == null
                            ? null
                            : () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => SavedQuestionsScreen(
                                        overview: overview),
                                  ),
                                ),
                      ),
                      _Tool(
                        isComing: false,
                        icon: Icons.replay_rounded,
                        title: 'Your mistakes',
                        detail: mistakes == 0
                            ? 'Nothing to redo yet'
                            : mistakes == 1
                                ? '1 question to get right'
                                : '$mistakes questions to get right',
                        onTap: overview == null || mistakes == 0
                            ? null
                            : () => openMistakes(context, ref, overview),
                      ),
                      _Tool(
                        isComing: false,
                        icon: Icons.sticky_note_2_outlined,
                        title: 'Notes',
                        detail: 'Every unit, and the exam guide',
                        onTap: overview == null
                            ? null
                            : () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) =>
                                        NotesScreen(overview: overview),
                                  ),
                                ),
                      ),
                      _Tool(
                        isComing: false,
                        icon: Icons.style_outlined,
                        title: 'Flashcards',
                        detail: 'A short round every day',
                        onTap: overview == null
                            ? null
                            : () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) => FlashcardSubjectsScreen(
                                        overview: overview),
                                  ),
                                ),
                      ),
                      _Tool(
                        isComing: false,
                        icon: Icons.account_tree_outlined,
                        title: 'Mind maps',
                        detail: 'A whole grade on one map',
                        onTap: overview == null
                            ? null
                            : () => Navigator.of(context).push(
                                  MaterialPageRoute<void>(
                                    builder: (_) =>
                                        MindMapsScreen(overview: overview),
                                  ),
                                ),
                      ),
                      const _Tool(
                        icon: Icons.menu_book_outlined,
                        title: 'Study resources',
                        detail: 'Browse revision materials',
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.spaceLg),
                  const Text('Online practice',
                      style: AppTypography.typeHeading3),
                  const SizedBox(height: AppSpacing.spaceSm),
                  const _WideTool(
                    icon: Icons.language_rounded,
                    title: 'Pilot exams',
                    detail:
                        'Timed mock exams, taken online with other students',
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Tool {
  const _Tool({
    required this.icon,
    required this.title,
    required this.detail,
    this.onTap,
    this.isComing = true,
  });

  final IconData icon;
  final String title;
  final String detail;
  final VoidCallback? onTap;

  /// Not built yet.
  final bool isComing;
}

/// Tools two to a row, each row as tall as its tallest card.
class _Grid extends StatelessWidget {
  const _Grid({required this.tools});

  final List<_Tool> tools;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        for (var i = 0; i < tools.length; i += 2) ...[
          if (i > 0) const SizedBox(height: AppSpacing.spaceMs),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(child: _ToolCard(tool: tools[i])),
                const SizedBox(width: AppSpacing.spaceMs),
                Expanded(
                  child: i + 1 < tools.length
                      ? _ToolCard(tool: tools[i + 1])
                      : const SizedBox(),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _ToolCard extends StatelessWidget {
  const _ToolCard({required this.tool});

  final _Tool tool;

  bool get _isComing => tool.onTap == null && tool.isComing;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: tool.onTap != null,
      label: _isComing ? '${tool.title}, coming soon' : null,
      child: AppCard(
        onTap: tool.onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppIconBadge(
                  icon: tool.icon,
                  color: _isComing
                      ? AppColors.colorTextSecondary
                      : AppColors.colorSecondary,
                  tint: _isComing
                      ? AppColors.colorSurfaceMuted
                      : AppColors.colorTint,
                ),
                const Spacer(),
                if (_isComing)
                  const _Chip(label: 'Soon')
                else
                  const Icon(
                    Icons.chevron_right_rounded,
                    color: AppColors.colorOutline,
                  ),
              ],
            ),
            const SizedBox(height: AppSpacing.spaceMs),
            Text(tool.title, style: AppTypography.typeHeading3),
            const SizedBox(height: 2),
            Text(tool.detail, style: AppTypography.typeCaption),
          ],
        ),
      ),
    );
  }
}

class _WideTool extends StatelessWidget {
  const _WideTool({
    required this.icon,
    required this.title,
    required this.detail,
  });

  final IconData icon;
  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '$title, coming soon',
      child: AppCard(
        child: Row(
          children: [
            AppIconBadge(
              icon: icon,
              color: AppColors.colorTextSecondary,
              tint: AppColors.colorSurfaceMuted,
            ),
            const SizedBox(width: AppSpacing.spaceMs),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Wrap(
                    spacing: AppSpacing.spaceSm,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text(title, style: AppTypography.typeHeading3),
                      const _Chip(label: 'Online', isBlue: true),
                    ],
                  ),
                  const SizedBox(height: 2),
                  Text(detail, style: AppTypography.typeCaption),
                ],
              ),
            ),
            const SizedBox(width: AppSpacing.spaceSm),
            const _Chip(label: 'Soon'),
          ],
        ),
      ),
    );
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, this.isBlue = false});

  final String label;
  final bool isBlue;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: isBlue ? AppColors.colorTint : AppColors.colorAccentTint,
        borderRadius: BorderRadius.circular(AppRadius.radiusFull),
      ),
      child: Text(
        label,
        style: AppTypography.typeCaption.copyWith(
          fontWeight: FontWeight.w700,
          color: isBlue ? AppColors.colorSecondary : AppColors.colorWarning,
        ),
      ),
    );
  }
}
