import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/app_button.dart';
import '../../../core/design/tokens.dart';
import '../../../core/design/widgets/app_card.dart';
import '../../../core/design/widgets/status_message.dart';
import '../../../core/providers.dart';
import '../../practice/presentation/models/practice_models.dart';
import '../../practice/presentation/practice_launcher.dart';
import '../../practice/presentation/widgets/question_card.dart';
import '../data/saved_questions.dart';
import '../domain/models/study_overview.dart';

/// Questions the student bookmarked, newest first.
class SavedQuestionsScreen extends ConsumerStatefulWidget {
  const SavedQuestionsScreen({super.key, required this.overview});

  final StudyOverview overview;

  @override
  ConsumerState<SavedQuestionsScreen> createState() =>
      _SavedQuestionsScreenState();
}

class _SavedQuestionsScreenState extends ConsumerState<SavedQuestionsScreen> {
  late final Future<List<QuestionUiModel>> _loaded = _load();

  Future<List<QuestionUiModel>> _load() async => loadQuestionSet(
        ref,
        await ref.read(savedQuestionIdsProvider.future),
        widget.overview,
      );

  Future<void> _remove(QuestionUiModel question) async {
    final store = ref.read(studyStoreProvider);
    await removeSavedQuestion(
      store,
      await ref.read(versionAliasesProvider.future),
      question.dbQuestionId,
    );
    if (!mounted) return;
    ref.invalidate(savedQuestionIdsProvider);
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('Removed from saved questions'),
          action: SnackBarAction(
            label: 'Undo',
            textColor: AppColors.colorAccent,
            onPressed: () async {
              await store.setSaved(question.dbQuestionId, saved: true);
              if (mounted) ref.invalidate(savedQuestionIdsProvider);
            },
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final savedIds =
        ref.watch(savedQuestionIdsProvider).valueOrNull?.toSet() ?? const {};
    return Scaffold(
      backgroundColor: AppColors.colorBackground,
      appBar: AppBar(
        backgroundColor: AppColors.colorBackground,
        surfaceTintColor: Colors.transparent,
        elevation: 0,
        title: const Text('Saved questions', style: AppTypography.typeHeading3),
      ),
      body: FutureBuilder(
        future: _loaded,
        builder: (context, snapshot) {
          if (snapshot.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          final questions = [
            for (final q in snapshot.data ?? const <QuestionUiModel>[])
              if (savedIds.contains(q.dbQuestionId)) q,
          ];
          if (questions.isEmpty) {
            return const StatusMessage(
              icon: Icons.bookmark_border_rounded,
              title: 'No saved questions',
              message: 'Tap the bookmark on a question to keep it here.',
            );
          }
          return Column(
            children: [
              Expanded(
                child: ListView.separated(
                  padding: const EdgeInsets.all(AppSpacing.screen),
                  itemCount: questions.length,
                  separatorBuilder: (_, __) =>
                      const SizedBox(height: AppSpacing.spaceMs),
                  itemBuilder: (context, index) => _SavedCard(
                    question: questions[index],
                    onOpen: () => openQuestions(
                      context,
                      [questions[index]],
                      title: 'Saved question',
                    ),
                    onRemove: () => _remove(questions[index]),
                  ),
                ),
              ),
              Container(
                decoration: const BoxDecoration(
                  color: AppColors.colorSurface,
                  border: Border(top: BorderSide(color: AppColors.colorBorder)),
                ),
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.screen,
                  vertical: AppSpacing.spaceMs,
                ),
                child: SafeArea(
                  top: false,
                  child: AppButton(
                    label: questions.length == 1
                        ? 'Practise this question'
                        : 'Practise all ${questions.length}',
                    isFullWidth: true,
                    onPressed: () => openQuestions(
                      context,
                      questions,
                      title: 'Saved questions',
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SavedCard extends StatelessWidget {
  const _SavedCard({
    required this.question,
    required this.onOpen,
    required this.onRemove,
  });

  final QuestionUiModel question;
  final VoidCallback onOpen;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      onTap: onOpen,
      padding: const EdgeInsets.fromLTRB(AppSpacing.spaceMd, 6, 4, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  question.source ?? '',
                  style: AppTypography.typeCaption,
                ),
              ),
              IconButton(
                icon: const Icon(
                  Icons.bookmark_rounded,
                  color: AppColors.colorAccent,
                ),
                tooltip: 'Remove from saved',
                onPressed: onRemove,
              ),
            ],
          ),
          Padding(
            padding: const EdgeInsets.only(right: AppSpacing.spaceMs),
            child: Text(
              splitPassage(question.prompt).$2,
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.typeReading,
            ),
          ),
        ],
      ),
    );
  }
}
