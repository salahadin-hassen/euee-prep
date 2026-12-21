import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/app_button.dart';
import '../../../core/design/tokens.dart';
import '../../../core/providers.dart';
import '../../progress/data/study_store.dart';
import '../../progress/domain/models/attempt.dart';
import 'exam_navigator_sheet.dart';
import 'exam_review_screen.dart';
import 'models/practice_models.dart';
import 'session_summary_screen.dart';
import 'widgets/bottom_actions.dart';
import 'widgets/practice_app_bar.dart';
import 'widgets/practice_timer.dart';
import 'widgets/question_list.dart';

/// Answering questions, in practice (feedback after each one) or under exam
/// conditions (a clock, and answers only at the end).
///
/// Both modes show the whole paper on one page to scroll through. Practice answers
/// are stored as they are checked; exam answers when the exam is handed in,
/// with a draft kept on the phone until then.
class PracticeScreen extends ConsumerStatefulWidget {
  const PracticeScreen({
    super.key,
    required this.mode,
    required this.questions,
    required this.title,
    this.examId,
    this.subjectId,
    this.durationSeconds,
    this.initialStates,
    this.initialIndex = 0,
    this.startsNewRun = false,
    this.draft,
  });

  final PracticeMode mode;
  final List<QuestionUiModel> questions;

  /// What is being practised, e.g. "Biology 2017".
  final String title;

  /// The paper and subject, for questions that don't name their own.
  final int? examId;
  final int? subjectId;

  /// Paper duration; null falls back to [ExamPacingConfig].
  final int? durationSeconds;

  /// Answers already given, when a paper is picked up again.
  final List<QuestionAttemptState>? initialStates;
  final int initialIndex;

  /// The first stored answer starts the paper over (see [StudyStore]).
  final bool startsNewRun;

  /// An interrupted exam to carry on with.
  final ExamDraft? draft;

  @override
  ConsumerState<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends ConsumerState<PracticeScreen> {
  late final List<QuestionAttemptState> _states;
  final _list = QuestionListController();
  late int _currentIndex;
  late final DateTime _startedAt;
  late final DateTime _deadline;
  late int _remainingSeconds;
  late final int _totalSeconds = widget.durationSeconds ??
      ExamPacingConfig.sessionTimeSeconds(widget.questions.length);

  bool _showElapsed = false;
  bool _runStarted = false;
  bool _isFinished = false;
  Timer? _ticker;

  bool get _isExam => widget.mode == PracticeMode.exam;

  @override
  void initState() {
    super.initState();
    final draft = widget.draft;
    _states = widget.initialStates ??
        [
          for (final q in widget.questions)
            QuestionAttemptState(
              selectedIndex: draft?.answers[q.dbQuestionId],
              isSubmitted: draft?.answers.containsKey(q.dbQuestionId) ?? false,
              isFlagged:
                  draft?.flaggedQuestionIds.contains(q.dbQuestionId) ?? false,
            ),
        ];
    _currentIndex = (draft?.currentIndex ?? widget.initialIndex)
        .clamp(0, widget.questions.length - 1);
    _startedAt = draft?.startedAt ?? clock.now();
    _deadline =
        draft?.deadline ?? _startedAt.add(Duration(seconds: _totalSeconds));
    _remainingSeconds = _secondsLeft();
    if (_isExam) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
      _saveDraft();
    }
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  // --- Clock ---

  /// Counted against a deadline, not ticks: timers pause in the background.
  int _secondsLeft() {
    final left = _deadline.difference(clock.now()).inMilliseconds;
    return left <= 0 ? 0 : (left / 1000).ceil();
  }

  void _tick() {
    if (!_isExam) {
      setState(() {});
      return;
    }
    setState(() => _remainingSeconds = _secondsLeft());
    if (_remainingSeconds == 0) _handleTimeUp();
  }

  void _handleTimeUp() {
    _ticker?.cancel();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Time is up. Your exam was handed in.')),
    );
    // Close the question list, review screen or leave dialog if one is open.
    final route = ModalRoute.of(context);
    Navigator.of(context).popUntil((r) => r == route);
    _submitExam();
  }

  void _toggleElapsed() {
    setState(() => _showElapsed = !_showElapsed);
    _ticker?.cancel();
    if (_showElapsed) {
      _ticker = Timer.periodic(const Duration(seconds: 1), (_) => _tick());
    }
  }

  // --- Answering ---

  void _selectOption(int index, int option) {
    HapticFeedback.selectionClick();
    setState(() {
      final state = _states[index];
      // In an exam an answer can be taken back, as it can be rubbed out on
      // the real sheet.
      state.selectedIndex =
          _isExam && state.selectedIndex == option ? null : option;
      // Exam answers stay revisable, so they are recorded on submit.
      if (_isExam) state.isSubmitted = state.isAnswered;
    });
    _saveDraft();
  }

  void _checkAnswer(int index) {
    final state = _states[index];
    final isCorrect =
        state.selectedIndex == widget.questions[index].correctIndex;
    isCorrect ? HapticFeedback.lightImpact() : HapticFeedback.heavyImpact();
    _list.followGrowth(index);
    setState(() => state.isSubmitted = true);
    _persist(index);
  }

  void _persist(int index) {
    final state = _states[index];
    if (state.selectedIndex == null) return;
    final question = widget.questions[index];

    _startRunOnce();
    ref.read(attemptRepositoryProvider).insert(
          Attempt(
            id: 0, // auto-increment
            questionId: question.dbQuestionId,
            selectedChoiceIndex: state.selectedIndex!,
            isCorrect: state.selectedIndex == question.correctIndex,
            attemptedAt: clock.now().toUtc().toIso8601String(),
            // Decision 030: the stored value set is practice | simulation.
            mode: _isExam ? 'simulation' : 'practice',
            subjectId: question.subjectId ?? widget.subjectId,
            examId: question.examId ?? widget.examId,
          ),
        );
  }

  void _startRunOnce() {
    if (!widget.startsNewRun || _runStarted || widget.examId == null) return;
    _runStarted = true;
    ref.read(studyStoreProvider).startRun(widget.examId!, _startedAt);
  }

  void _saveDraft() {
    if (!_isExam || _isFinished || widget.examId == null) return;
    ref.read(studyStoreProvider).setExamDraft(
          ExamDraft(
            examId: widget.examId!,
            startedAt: _startedAt,
            deadline: _deadline,
            currentIndex: _currentIndex,
            answers: {
              for (var i = 0; i < _states.length; i++)
                if (_states[i].isAnswered)
                  widget.questions[i].dbQuestionId: _states[i].selectedIndex!,
            },
            flaggedQuestionIds: {
              for (var i = 0; i < _states.length; i++)
                if (_states[i].isFlagged) widget.questions[i].dbQuestionId,
            },
          ),
        );
  }

  /// Lets the tabs underneath pick up what was just stored.
  void _refreshProgress() => ref.read(studyRevisionProvider.notifier).state++;

  // --- Moving around ---

  void _goTo(int index) {
    _list.jumpTo(index);
    _saveDraft();
  }

  void _toggleFlag(int index) {
    setState(() => _states[index].isFlagged = !_states[index].isFlagged);
    _saveDraft();
  }

  Future<void> _openNavigator() async {
    final action = await showQuestionNavigator(
      context: context,
      isExam: _isExam,
      questions: widget.questions,
      states: _states,
      currentIndex: _currentIndex,
      isTimerShown: _showElapsed,
    );
    if (!mounted || action == null) return;
    switch (action) {
      case GoToQuestion(:final index):
        _goTo(index);
      case FinishSession():
        _isExam ? _openReview() : _finish();
      case ToggleTimer():
        _toggleElapsed();
    }
  }

  // --- Finishing ---

  Future<void> _openReview() async {
    final result = await Navigator.of(context).push<ExamReviewResult>(
      MaterialPageRoute(
        builder: (_) => ExamReviewScreen(states: _states, deadline: _deadline),
      ),
    );
    if (!mounted || result == null) return;
    switch (result) {
      case ReviewQuestion(:final index):
        _goTo(index);
      case SubmitExam():
        _submitExam();
    }
  }

  void _submitExam() {
    if (_isFinished) return;
    _isFinished = true;
    _ticker?.cancel();
    // Recorded even when nothing was answered, so the score is this exam's.
    _startRunOnce();
    for (var i = 0; i < _states.length; i++) {
      _persist(i);
    }
    ref.read(studyStoreProvider).setExamDraft(null);
    _goToSummary();
  }

  Future<void> _finish() async {
    final open = _states.where((s) => !s.isSubmitted).length;
    if (open > 0) {
      final finish = await _confirm(
        title: 'Finish here?',
        message: open == 1
            ? '1 question has no answer yet. You can come back to it later.'
            : '$open questions have no answer yet. You can come back to them '
                'later.',
        stay: 'Keep going',
        leave: 'See results',
      );
      if (!finish || !mounted) return;
    }
    _goToSummary();
  }

  Future<void> _leave() async {
    if (_isExam) {
      final leave = await _confirm(
        title: 'Leave the exam?',
        message: 'This exam will not be marked, and its answers are lost.',
        stay: 'Stay',
        leave: 'Leave exam',
      );
      if (!leave || !mounted) return;
      _isFinished = true;
      _ticker?.cancel();
      await ref.read(studyStoreProvider).setExamDraft(null);
      if (!mounted) return;
    }
    _refreshProgress();
    Navigator.of(context).pop();
  }

  Future<bool> _confirm({
    required String title,
    required String message,
    required String stay,
    required String leave,
  }) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(false),
              child: Text(stay),
            ),
            TextButton(
              onPressed: () => Navigator.of(context).pop(true),
              child: Text(leave),
            ),
          ],
        ),
      ) ??
      false;

  void _goToSummary() {
    _refreshProgress();
    final isResumed = widget.initialStates != null;
    Navigator.of(context).pushReplacement(
      MaterialPageRoute<void>(
        builder: (_) => SessionSummaryScreen(
          title: widget.title,
          questions: widget.questions,
          // An option picked but never checked is not an answer.
          states: [
            for (final s in _states) s.isSubmitted ? s : QuestionAttemptState(),
          ],
          examId: widget.examId,
          subjectId: widget.subjectId,
          totalTimeSeconds:
              isResumed ? null : clock.now().difference(_startedAt).inSeconds,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.questions.length;
    final answered = _states.where((s) => s.isSubmitted).length;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _leave();
      },
      child: Scaffold(
        backgroundColor: AppColors.colorBackground,
        appBar: PracticeAppBar(
          currentIndex: _currentIndex,
          totalQuestions: total,
          answeredCount: answered,
          subtitle: widget.examId == null
              ? widget.questions[_currentIndex].source ?? widget.title
              : widget.title,
          onClose: _leave,
          onOpenNavigator: _openNavigator,
          timer: _isExam
              ? PracticeTimer(
                  seconds: _remainingSeconds,
                  totalSeconds: _totalSeconds,
                )
              : _showElapsed
                  ? PracticeTimer(
                      seconds: clock.now().difference(_startedAt).inSeconds,
                    )
                  : null,
        ),
        body: Column(
          children: [
            Expanded(
              child: QuestionList(
                controller: _list,
                questions: widget.questions,
                states: _states,
                initialIndex: _currentIndex,
                showFeedback: (i) => !_isExam && _states[i].isSubmitted,
                onSelectOption: _selectOption,
                markBuilder: (i) => _isExam
                    ? _flagButton(i)
                    : SaveQuestionButton(
                        questionId: widget.questions[i].dbQuestionId,
                      ),
                footerBuilder: (i) => _isExam ||
                        _states[i].isSubmitted ||
                        !_states[i].isAnswered
                    ? null
                    : Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.spaceXs),
                        child: AppButton(
                          label: 'Check answer',
                          isFullWidth: true,
                          onPressed: () => _checkAnswer(i),
                        ),
                      ),
                onCurrentChanged: (i) => setState(() => _currentIndex = i),
                onScrollEnd: _saveDraft,
              ),
            ),
            BottomActions(
              status: '$answered of $total answered',
              primary: AppButton(
                label: _isExam ? 'Review and hand in' : 'Finish',
                variant: _isExam
                    ? AppButtonVariant.primary
                    : AppButtonVariant.secondary,
                onPressed: _isExam ? _openReview : _finish,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _flagButton(int index) {
    final isFlagged = _states[index].isFlagged;
    return IconButton(
      icon: Icon(
        isFlagged ? Icons.flag_rounded : Icons.outlined_flag,
        color: isFlagged ? AppColors.colorAccent : AppColors.colorTextSecondary,
      ),
      tooltip: isFlagged ? 'Remove flag' : 'Flag for later',
      onPressed: () => _toggleFlag(index),
    );
  }
}
