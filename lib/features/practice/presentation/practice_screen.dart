import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/design/app_button.dart';
import '../../../core/design/tokens.dart';
import '../../../core/providers.dart';
import '../../progress/domain/models/attempt.dart';
import 'answer_review_screen.dart';
import 'exam_navigator_sheet.dart';
import 'exam_review_screen.dart';
import 'models/practice_models.dart';
import 'session_summary_screen.dart';
import 'widgets/practice_app_bar.dart';
import 'widgets/practice_timer.dart';
import 'widgets/question_card.dart';

/// One practice engine, three interaction experiences (Learn/Practice/
/// Exam) — see the Practice/Exam UX spec (v3) for full mode reasoning.
///
/// Question data comes from the real database via the caller.
/// Each submitted answer is persisted via [AttemptRepository].
class PracticeScreen extends ConsumerStatefulWidget {
  const PracticeScreen({
    super.key,
    required this.mode,
    required this.questions,
    required this.chapterId,
    required this.chapterTitle,
    this.examId,
    this.subjectId,
    this.durationSeconds,
  });

  final PracticeMode mode;
  final List<QuestionUiModel> questions;
  final String chapterId;
  final String chapterTitle;
  final int? examId;
  final int? subjectId;

  /// Paper duration; null falls back to [ExamPacingConfig].
  final int? durationSeconds;

  @override
  ConsumerState<PracticeScreen> createState() => _PracticeScreenState();
}

class _PracticeScreenState extends ConsumerState<PracticeScreen> {
  late final List<QuestionAttemptState> _states =
      List.generate(widget.questions.length, (_) => QuestionAttemptState());

  int _currentIndex = 0;

  bool _practiceTimerOn = false;
  bool _examTimerCollapsed = false;

  Timer? _countdownTicker;
  late final int _totalSeconds = widget.durationSeconds ??
      ExamPacingConfig.sessionTimeSeconds(widget.questions.length);
  late int _remainingSeconds = _totalSeconds;
  final DateTime _startedAt = clock.now();
  bool _isFinished = false;

  @override
  void initState() {
    super.initState();
    if (widget.mode == PracticeMode.exam) _startCountdown();
  }

  @override
  void dispose() {
    _countdownTicker?.cancel();
    super.dispose();
  }

  void _startCountdown() {
    _countdownTicker?.cancel();
    // Count against a deadline, not ticks: timers pause in the background.
    final deadline = clock.now().add(Duration(seconds: _remainingSeconds));
    _countdownTicker = Timer.periodic(const Duration(seconds: 1), (_) {
      final left = deadline.difference(clock.now()).inMilliseconds;
      setState(() => _remainingSeconds = left <= 0 ? 0 : (left / 1000).ceil());
      if (left > 0) return;
      _countdownTicker?.cancel();
      if (widget.mode == PracticeMode.exam) _handleTimeUp();
    });
  }

  void _handleTimeUp() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text("Time's up — exam submitted.")),
    );
    // Close the navigator, review screen or leave dialog if one is open.
    final route = ModalRoute.of(context);
    Navigator.of(context).popUntil((r) => r == route);
    _submitExam();
  }

  // --- Learn/Practice: select then explicit submit ---

  void _handleSelectOption(int index) {
    final mode = widget.mode;
    setState(() {
      _states[_currentIndex].selectedIndex = index;
      if (mode == PracticeMode.exam) {
        // Answers stay revisable, so attempts are recorded on submit.
        _states[_currentIndex].isSubmitted = true;
      }
    });
  }

  void _handleSubmitAnswer() {
    setState(() => _states[_currentIndex].isSubmitted = true);
    _persistAttempt(_currentIndex);
  }

  void _persistAttempt(int index) {
    final state = _states[index];
    if (state.selectedIndex == null) return;

    final question = widget.questions[index];
    final isCorrect = state.selectedIndex == question.correctIndex;

    final attemptRepo = ref.read(attemptRepositoryProvider);
    attemptRepo.insert(
      Attempt(
        id: 0, // auto-increment
        questionId: question.dbQuestionId,
        selectedChoiceIndex: state.selectedIndex!,
        isCorrect: isCorrect,
        attemptedAt: DateTime.now().toUtc().toIso8601String(),
        // Decision 030: the stored value set is practice | simulation.
        mode: widget.mode == PracticeMode.exam ? 'simulation' : 'practice',
        subjectId: widget.subjectId,
        examId: widget.examId,
      ),
    );
  }

  void _handleContinue() {
    if (_currentIndex >= widget.questions.length - 1) {
      _goToSummary();
      return;
    }
    setState(() => _currentIndex += 1);
  }

  // --- Exam: free navigation ---

  void _goToIndex(int index) {
    setState(() => _currentIndex = index.clamp(0, widget.questions.length - 1));
  }

  Future<void> _openNavigator() async {
    final selected = await showExamNavigator(
      context: context,
      states: _states,
      currentIndex: _currentIndex,
    );
    if (selected != null) _goToIndex(selected);
  }

  Future<void> _openReview() async {
    final action = await Navigator.of(context).push<_ReviewAction>(
      MaterialPageRoute(
        builder: (context) => ExamReviewScreen(
          states: _states,
          remainingSeconds: _remainingSeconds,
          onReviewQuestions: () =>
              Navigator.of(context).pop(_ReviewAction.reviewQuestions),
          onSubmitExam: () => Navigator.of(context).pop(_ReviewAction.submit),
        ),
      ),
    );
    if (action == _ReviewAction.submit && mounted) _submitExam();
  }

  void _submitExam() {
    if (_isFinished) return;
    _isFinished = true;
    _countdownTicker?.cancel();
    for (var i = 0; i < _states.length; i++) {
      _persistAttempt(i);
    }
    _goToSummary();
  }

  // --- Mark for Review (Exam) ---

  void _toggleFlag() {
    setState(() {
      _states[_currentIndex].isFlagged = !_states[_currentIndex].isFlagged;
    });
  }

  // --- Exit / completion ---

  Future<bool> _handleBackPressed() async {
    final hasAnyProgress = _states.any((s) => s.isAnswered);
    if (!hasAnyProgress) return true;

    final isExam = widget.mode == PracticeMode.exam;
    final shouldLeave = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(isExam ? 'Leave exam?' : 'Leave practice?'),
        content: Text(
          isExam
              ? 'This attempt will be discarded and your answers lost.'
              : 'The answers you submitted are saved.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Stay'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Leave'),
          ),
        ],
      ),
    );
    return shouldLeave ?? false;
  }

  void _goToSummary() {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(
        builder: (context) => SessionSummaryScreen(
          mode: widget.mode,
          questions: widget.questions,
          states: _states,
          totalTimeSeconds: clock.now().difference(_startedAt).inSeconds,
          timeRemainingSeconds:
              widget.mode == PracticeMode.exam ? _remainingSeconds : null,
          onRetryWrong: (wrongQuestions) {
            Navigator.of(context).pushReplacement(
              MaterialPageRoute(
                builder: (context) => PracticeScreen(
                  mode: PracticeMode.practice,
                  questions: wrongQuestions,
                  chapterId: widget.chapterId,
                  chapterTitle: widget.chapterTitle,
                  examId: widget.examId,
                  subjectId: widget.subjectId,
                ),
              ),
            );
          },
          onReviewAnswers: () {
            // The time's-up message would cover the review buttons.
            ScaffoldMessenger.of(context).hideCurrentSnackBar();
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => AnswerReviewScreen(
                  questions: widget.questions,
                  states: _states,
                ),
              ),
            );
          },
          onBackToChapter: () => Navigator.of(context).pop(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        if (await _handleBackPressed()) {
          if (mounted) Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: AppColors.colorBackground,
        appBar: _buildAppBar(),
        body: SafeArea(child: _buildBody()),
      ),
    );
  }

  PracticeAppBar _buildAppBar() {
    Widget? timerWidget;
    if (widget.mode == PracticeMode.exam) {
      timerWidget = PracticeTimer(
        remainingSeconds: _remainingSeconds,
        totalSeconds: _totalSeconds,
        isCollapsed: _examTimerCollapsed,
        onToggleCollapsed: () =>
            setState(() => _examTimerCollapsed = !_examTimerCollapsed),
      );
    } else if (widget.mode == PracticeMode.practice) {
      timerWidget = _practiceTimerOn
          ? PracticeTimer(
              remainingSeconds: _remainingSeconds,
              totalSeconds: _totalSeconds,
              isCollapsed: false,
              onToggleCollapsed: () {
                setState(() => _practiceTimerOn = false);
                _countdownTicker?.cancel();
              },
            )
          : IconButton(
              icon: const Icon(Icons.timer_outlined,
                  color: AppColors.colorTextSecondary),
              tooltip: 'Show timer',
              onPressed: () {
                setState(() => _practiceTimerOn = true);
                _startCountdown();
              },
            );
    }

    return PracticeAppBar(
      mode: widget.mode,
      currentIndex: _currentIndex,
      totalQuestions: widget.questions.length,
      answeredCount: _states.where((s) => s.isAnswered).length,
      flaggedCount: _states.where((s) => s.isFlagged).length,
      onBack: () async {
        if (await _handleBackPressed() && mounted) Navigator.of(context).pop();
      },
      timerWidget: timerWidget,
      isCurrentFlagged: _states[_currentIndex].isFlagged,
      onToggleFlag: _toggleFlag,
      onOpenNavigator: _openNavigator,
      onOpenReview: _openReview,
    );
  }

  Widget _buildBody() {
    final question = widget.questions[_currentIndex];
    final state = _states[_currentIndex];
    final showFeedback = widget.mode != PracticeMode.exam && state.isSubmitted;

    return Column(
      children: [
        Expanded(
          child: QuestionCard(
            question: question,
            attemptState: state,
            showFeedback: showFeedback,
            onSelectOption: _handleSelectOption,
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(AppSpacing.spaceMd),
          child: widget.mode == PracticeMode.exam
              ? _buildExamNavRow()
              : _buildLinearActionButton(state),
        ),
      ],
    );
  }

  Widget _buildLinearActionButton(QuestionAttemptState state) {
    return AppButton(
      label: state.isSubmitted ? 'Continue →' : 'Submit Answer',
      isFullWidth: true,
      onPressed: state.isSubmitted
          ? _handleContinue
          : (state.isAnswered ? _handleSubmitAnswer : null),
    );
  }

  Widget _buildExamNavRow() {
    final isLast = _currentIndex == widget.questions.length - 1;
    return Row(
      children: [
        Expanded(
          child: AppButton(
            label: 'Previous',
            variant: AppButtonVariant.secondary,
            isFullWidth: true,
            onPressed:
                _currentIndex > 0 ? () => _goToIndex(_currentIndex - 1) : null,
          ),
        ),
        const SizedBox(width: AppSpacing.spaceMd),
        Expanded(
          child: AppButton(
            label: isLast ? 'Finish' : 'Next',
            isFullWidth: true,
            onPressed:
                isLast ? _openReview : () => _goToIndex(_currentIndex + 1),
          ),
        ),
      ],
    );
  }
}

enum _ReviewAction { reviewQuestions, submit }
