import 'dart:async';
import 'dart:math';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/app_button.dart';
import '../../../core/design/tokens.dart';
import '../../../core/providers.dart';
import '../../../core/utilities/elapsed_clock.dart';
import '../../progress/data/study_store.dart';
import '../../progress/domain/models/attempt.dart';
import '../../progress/domain/models/exam_result.dart';
import 'exam_navigator_sheet.dart';
import 'exam_review_screen.dart';
import 'models/practice_models.dart';
import 'session_summary_screen.dart';
import 'widgets/save_question_button.dart';
import 'widgets/practice_app_bar.dart';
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
  late int _remainingSeconds;
  late final int _totalSeconds = widget.durationSeconds ??
      ExamPacingConfig.sessionTimeSeconds(widget.questions.length);

  bool _showElapsed = false;
  bool _isClockHidden = false;
  bool _runStarted = false;
  bool _isFinished = false;
  Timer? _ticker;

  /// The time left when the exam was opened, by the date and time, which is
  /// all that keeps running while the app is closed.
  late final DateTime _openedAt;
  late final Duration _leftAtOpening;

  /// The first reading of [elapsedClockProvider]. From then on only that
  /// clock counts, so changing the phone's time neither ends nor extends the
  /// exam.
  Duration? _elapsedAtOpening;

  /// The deadline in the last stored draft.
  DateTime? _savedDeadline;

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
    _openedAt = clock.now();
    final total = Duration(seconds: _totalSeconds);
    final left = draft?.deadline.difference(_openedAt) ?? total;
    _leftAtOpening = left > total ? total : left;
    _remainingSeconds = _secondsLeft(null);
    if (_isExam) {
      _tick();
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

  /// Counted from the opening, not in ticks: timers pause in the background.
  int _secondsLeft(Duration? elapsed) {
    if (elapsed != null) _elapsedAtOpening ??= elapsed;
    final since = _elapsedAtOpening;
    final passed = elapsed != null && since != null
        ? elapsed - since
        : clock.now().difference(_openedAt);
    final left = (_leftAtOpening - passed).inMilliseconds;
    return left <= 0 ? 0 : min((left / 1000).ceil(), _totalSeconds);
  }

  Future<void> _tick() async {
    if (!_isExam) {
      setState(() {});
      return;
    }
    final elapsed = await ref.read(elapsedClockProvider)();
    if (!mounted || _isFinished) return;
    setState(() => _remainingSeconds = _secondsLeft(elapsed));
    if (_remainingSeconds == 0) return _handleTimeUp();
    // The phone's clock was changed: the stored deadline follows it.
    final drift = _savedDeadline?.difference(_deadline).inSeconds.abs() ?? 0;
    if (drift > 5) _saveDraft();
  }

  DateTime get _deadline =>
      clock.now().add(Duration(seconds: _remainingSeconds));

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
    if (_isExam) {
      // The exam clock keeps running; only its figures are hidden.
      setState(() => _isClockHidden = !_isClockHidden);
      return;
    }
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

  Future<void> _persist(int index) async {
    final isNewRun = widget.startsNewRun && !_runStarted;
    _runStarted = true;
    try {
      await ref.read(studyStoreProvider).recordAnswers(
        ref.read(attemptRepositoryProvider),
        [_attemptAt(index)],
        newRunOf: isNewRun ? widget.examId : null,
      );
    } catch (_) {
      if (isNewRun) _runStarted = false;
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          const SnackBar(
            content: Text(
              'This answer could not be saved. Your phone may be out of space.',
            ),
          ),
        );
    }
  }

  Attempt _attemptAt(int index) {
    final question = widget.questions[index];
    final selected = _states[index].selectedIndex!;
    return Attempt(
      id: 0, // auto-increment
      questionId: question.dbQuestionId,
      selectedChoiceIndex: selected,
      isCorrect: selected == question.correctIndex,
      attemptedAt: clock.now().toUtc().toIso8601String(),
      // Decision 030: the stored value set is practice | simulation.
      mode: _isExam ? 'simulation' : 'practice',
      subjectId: question.subjectId ?? widget.subjectId,
      examId: question.examId ?? widget.examId,
    );
  }

  void _saveDraft() {
    if (!_isExam || _isFinished || widget.examId == null) return;
    final deadline = _savedDeadline = _deadline;
    ref.read(studyStoreProvider).setExamDraft(
          ExamDraft(
            examId: widget.examId!,
            startedAt: _startedAt,
            deadline: deadline,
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
        builder: (_) => ExamReviewScreen(
          states: _states,
          secondsLeft: () => _remainingSeconds,
          totalSeconds: _totalSeconds,
        ),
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

  Future<void> _submitExam() async {
    if (_isFinished) return;
    _isFinished = true;
    _ticker?.cancel();
    // Until this succeeds the draft stays, so the answers are never lost.
    while (!await _storeExam()) {
      if (!mounted) return;
      final again = await _confirm(
        title: 'Your exam could not be saved',
        message: 'Your phone may be out of space. Your answers are kept: free '
            'some space and try again, or hand the exam in later from Home.',
        stay: 'Later',
        leave: 'Try again',
      );
      if (!mounted) return;
      if (!again) {
        _refreshProgress();
        Navigator.of(context).pop();
        return;
      }
    }
    if (mounted) _goToSummary();
  }

  ExamResult? _examResult() {
    final examId = widget.examId;
    if (examId == null) return null;
    final answered = [
      for (var i = 0; i < _states.length; i++)
        if (_states[i].isAnswered) _attemptAt(i),
    ];
    return ExamResult(
      examId: examId,
      handedInAt: clock.now().toUtc().toIso8601String(),
      answers: {for (final a in answered) a.questionId: a.selectedChoiceIndex},
      correct: answered.where((a) => a.isCorrect).length,
      total: widget.questions.length,
      secondsUsed: _totalSeconds - _remainingSeconds,
    );
  }

  Future<bool> _storeExam() async {
    try {
      await ref.read(studyStoreProvider).recordAnswers(
        ref.read(attemptRepositoryProvider),
        [
          for (var i = 0; i < _states.length; i++)
            if (_states[i].isAnswered) _attemptAt(i),
        ],
        // Also when nothing was answered, so the score is this exam's.
        newRunOf: widget.startsNewRun ? widget.examId : null,
        endsExam: true,
        examResult: _examResult(),
      );
      return true;
    } catch (_) {
      return false;
    }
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
          totalTimeSeconds: isResumed
              ? null
              : _isExam
                  ? _totalSeconds - _remainingSeconds
                  : clock.now().difference(_startedAt).inSeconds,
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
        body: Column(
          children: [
            PracticeAppBar(
              title: widget.title,
              currentIndex: _currentIndex,
              totalQuestions: total,
              answeredCount: answered,
              onClose: _leave,
              onOpenNavigator: _openNavigator,
              seconds: _isExam
                  ? _remainingSeconds
                  : clock.now().difference(_startedAt).inSeconds,
              totalSeconds: _isExam ? _totalSeconds : null,
              isTimerShown: _isExam ? !_isClockHidden : _showElapsed,
              onToggleTimer: _toggleElapsed,
              onFinish: _isExam ? _openReview : _finish,
              finishTooltip: _isExam ? 'Hand in' : 'Finish',
            ),
            Expanded(
              child: SafeArea(
                top: false,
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
                  footerBuilder: (i) => _isExam
                      ? _examFooter(i)
                      : _states[i].isSubmitted || !_states[i].isAnswered
                          ? null
                          : _checkFooter(i),
                  onCurrentChanged: (i) => setState(() => _currentIndex = i),
                  onScrollEnd: _saveDraft,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Practice: the chosen letter and the button that marks it.
  Widget _checkFooter(int index) {
    final letter = String.fromCharCode(65 + _states[index].selectedIndex!);
    return Padding(
      padding: const EdgeInsets.only(top: AppSpacing.spaceXs),
      child: Row(
        children: [
          Expanded(
            child: Text(
              'You chose $letter. Check it, or pick another.',
              style: AppTypography.typeCaption,
            ),
          ),
          const SizedBox(width: AppSpacing.spaceSm),
          AppButton(
            label: 'Check answer',
            isCompact: true,
            onPressed: () => _checkAnswer(index),
          ),
        ],
      ),
    );
  }

  /// Exam: rub an answer out again.
  Widget? _examFooter(int index) {
    if (!_states[index].isAnswered) return null;
    return Align(
      alignment: Alignment.centerRight,
      child: TextButton.icon(
        onPressed: () => _selectOption(index, _states[index].selectedIndex!),
        icon:
            const Icon(Icons.backspace_outlined, size: AppIconSize.iconSizeSm),
        label: const Text('Clear answer'),
        style: TextButton.styleFrom(
          foregroundColor: AppColors.colorTextSecondary,
          visualDensity: VisualDensity.compact,
        ),
      ),
    );
  }

  Widget _flagButton(int index) {
    final isFlagged = _states[index].isFlagged;
    return Tooltip(
      message: isFlagged ? 'Remove flag' : 'Flag for later',
      child: TextButton.icon(
        onPressed: () => _toggleFlag(index),
        icon: Icon(
          isFlagged ? Icons.flag_rounded : Icons.outlined_flag_rounded,
          size: AppIconSize.iconSizeMd,
        ),
        label: Text(isFlagged ? 'Unflag' : 'Flag'),
        style: TextButton.styleFrom(
          foregroundColor:
              isFlagged ? AppColors.colorWarning : AppColors.colorTextSecondary,
          visualDensity: VisualDensity.compact,
        ),
      ),
    );
  }
}
