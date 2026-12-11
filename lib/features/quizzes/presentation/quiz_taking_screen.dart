import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/features/quizzes/data/quiz_repository.dart';
import 'package:smartlearn_ai/features/quizzes/presentation/quiz_provider.dart';
import 'package:smartlearn_ai/features/quizzes/presentation/quiz_result_screen.dart';

class QuizTakingScreen extends ConsumerStatefulWidget {
  final QuizModel quiz;

  const QuizTakingScreen({super.key, required this.quiz});

  @override
  ConsumerState<QuizTakingScreen> createState() => _QuizTakingScreenState();
}

class _QuizTakingScreenState extends ConsumerState<QuizTakingScreen> {
  int _currentIndex = 0;
  final Map<int, int> _selectedAnswers = {};
  final Map<int, String> _textAnswers = {};
  final Map<int, TextEditingController> _textCtrls = {};
  Timer? _timer;
  int _secondsRemaining = 0;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    _secondsRemaining = widget.quiz.timeLimitMinutes * 60;
    for (final q in widget.quiz.questions) {
      if (q.questionType == 'short_answer') {
        _textCtrls[q.id] = TextEditingController();
      }
    }
    _startTimer();
  }

  void _startTimer() {
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted) return;
      if (_secondsRemaining > 0) {
        setState(() => _secondsRemaining--);
      } else {
        timer.cancel();
        _submitQuiz();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    for (final c in _textCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  String get _formattedTime {
    final m = (_secondsRemaining ~/ 60).toString().padLeft(2, '0');
    final s = (_secondsRemaining % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _confirmAndSubmitQuiz() async {
    final questions = widget.quiz.questions;
    int answered = 0;
    for (final q in questions) {
      if (q.questionType == 'short_answer') {
        final t = (_textCtrls[q.id]?.text ?? _textAnswers[q.id] ?? '').trim();
        if (t.isNotEmpty) answered++;
      } else if (_selectedAnswers[q.id] != null) {
        answered++;
      }
    }
    final unanswered = questions.length - answered;
    final proceed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Submit Quiz?'),
        content: Text(
          unanswered > 0
              ? 'You answered $answered of ${questions.length} questions ($unanswered unanswered). Submit now?'
              : 'All ${questions.length} questions answered. Submit your quiz now?',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(context.tr('cancel'))),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(0, 44),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            ),
            onPressed: () => Navigator.pop(ctx, true),
            child: Text(context.tr('submit_quiz')),
          ),
        ],
      ),
    );
    if (proceed == true) {
      await _submitQuiz();
    }
  }

  Future<void> _submitQuiz() async {
    if (_isSubmitting) return;
    _timer?.cancel();
    for (final entry in _textCtrls.entries) {
      _textAnswers[entry.key] = entry.value.text;
    }
    setState(() => _isSubmitting = true);

    try {
      final result = await ref.read(quizRepositoryProvider).submitQuizDetailed(
            widget.quiz.id,
            selectedOptions: _selectedAnswers,
            textAnswers: _textAnswers,
          );
      ref.invalidate(quizzesListProvider(null));
      ref.invalidate(myQuizAttemptsProvider);
      if (mounted) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => QuizResultScreen(
              quiz: widget.quiz,
              selectedAnswers: _selectedAnswers,
              textAnswers: _textAnswers,
              result: result,
            ),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _isSubmitting = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(e.toString().replaceFirst('Exception: ', '')),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final questions = widget.quiz.questions;
    if (questions.isEmpty) {
      return Scaffold(
        appBar: AppBar(title: Text(widget.quiz.title)),
        body: Center(child: Text(context.tr('no_questions_quiz'))),
      );
    }
    final currentQ = questions[_currentIndex];
    final progress = (_currentIndex + 1) / questions.length;
    final isShortAnswer = currentQ.questionType == 'short_answer';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final confirm = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(context.tr('exit_quiz')),
            content: Text(context.tr('exit_quiz_confirm')),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: Text(context.tr('cancel')),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: Text(
                  context.tr('exit'),
                  style: const TextStyle(color: Colors.red),
                ),
              ),
            ],
          ),
        );
        if (confirm == true && context.mounted) {
          Navigator.of(context).pop();
        }
      },
      child: Scaffold(
        backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
        appBar: AppBar(
          title: Text(widget.quiz.title),
          backgroundColor: Colors.transparent,
          elevation: 0,
          actions: [
            Container(
              margin: const EdgeInsets.only(right: 16),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: _secondsRemaining < 60
                    ? Colors.red.withValues(alpha: 0.15)
                    : AppColors.primary.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.timer,
                    size: 16,
                    color: _secondsRemaining < 60 ? Colors.red : AppColors.primary,
                  ),
                  const SizedBox(width: 4),
                  Text(
                    _formattedTime,
                    style: TextStyle(
                      fontWeight: FontWeight.bold,
                      color: _secondsRemaining < 60 ? Colors.red : AppColors.primary,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        body: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LinearProgressIndicator(
                value: progress,
                backgroundColor: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
                color: AppColors.primary,
                minHeight: 8,
                borderRadius: BorderRadius.circular(4),
              ),
              const SizedBox(height: 12),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    context.tr('question_x_of_y', {
                      'x': '${_currentIndex + 1}',
                      'y': '${questions.length}',
                    }),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  Text(
                    context.tr('x_marks', {'marks': '${currentQ.marks}'}),
                    style: TextStyle(
                      color: isDark ? Colors.grey.shade400 : Colors.grey.shade600,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),

              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF1E293B) : Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: isDark ? Colors.grey.shade800 : Colors.grey.shade200,
                  ),
                ),
                child: Text(
                  currentQ.questionText,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.bold, height: 1.4),
                ),
              ),
              const SizedBox(height: 16),

              Expanded(
                child: isShortAnswer
                    ? SingleChildScrollView(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextField(
                              controller: _textCtrls[currentQ.id],
                              maxLines: 5,
                              onChanged: (val) => _textAnswers[currentQ.id] = val,
                              decoration: const InputDecoration(
                                labelText: 'Your Answer (reviewed by teacher / reference check)',
                                border: OutlineInputBorder(),
                              ),
                            ),
                          ],
                        ),
                      )
                    : ListView.separated(
                        itemCount: currentQ.options.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 10),
                        itemBuilder: (context, oIdx) {
                          final option = currentQ.options[oIdx];
                          final isSelected = _selectedAnswers[currentQ.id] == option.id;

                          return InkWell(
                            onTap: () => setState(() => _selectedAnswers[currentQ.id] = option.id),
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                              decoration: BoxDecoration(
                                color: isSelected
                                    ? AppColors.primary.withValues(alpha: 0.14)
                                    : (isDark ? const Color(0xFF1E293B) : Colors.white),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: isSelected
                                      ? AppColors.primary
                                      : (isDark ? Colors.grey.shade800 : Colors.grey.shade300),
                                  width: isSelected ? 2 : 1,
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    isSelected
                                        ? Icons.radio_button_checked
                                        : Icons.radio_button_unchecked,
                                    color: isSelected ? AppColors.primary : Colors.grey,
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      option.optionText,
                                      style: const TextStyle(fontSize: 15),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),

              const SizedBox(height: 12),
              SafeArea(
                top: false,
                child: Row(
                  children: [
                    if (_currentIndex > 0)
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => setState(() => _currentIndex--),
                          style: OutlinedButton.styleFrom(
                            minimumSize: const Size(0, 48),
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          ),
                          child: Text(context.tr('previous')),
                        ),
                      ),
                    if (_currentIndex > 0) const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        onPressed: _isSubmitting
                            ? null
                            : () {
                                if (_currentIndex < questions.length - 1) {
                                  setState(() => _currentIndex++);
                                } else {
                                  _confirmAndSubmitQuiz();
                                }
                              },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          foregroundColor: Colors.white,
                          minimumSize: const Size(0, 48),
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: _isSubmitting
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2),
                              )
                            : Text(
                                _currentIndex < questions.length - 1
                                    ? context.tr('next_question')
                                    : context.tr('submit_quiz'),
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
