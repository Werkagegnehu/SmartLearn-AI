import 'package:flutter/material.dart';
import 'package:smartlearn_ai/core/constants/app_colors.dart';
import 'package:smartlearn_ai/core/localization/app_localizations.dart';
import 'package:smartlearn_ai/features/quizzes/data/quiz_repository.dart';

class QuizResultScreen extends StatelessWidget {
  final QuizModel quiz;
  final Map<int, int> selectedAnswers;
  final Map<int, String> textAnswers;
  final QuizResultModel result;

  const QuizResultScreen({
    super.key,
    required this.quiz,
    required this.selectedAnswers,
    this.textAnswers = const {},
    required this.result,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final needsReview = result.status == 'needs_review';
    final answerByQid = {for (final a in result.answers) a.questionId: a};

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC),
      appBar: AppBar(
        title: Text(context.tr('quiz_results')),
        backgroundColor: Colors.transparent,
        elevation: 0,
      ),
      body: SafeArea(
        top: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: needsReview
                    ? Colors.orange.withValues(alpha: 0.1)
                    : (result.isPassed
                        ? Colors.green.withValues(alpha: 0.1)
                        : Colors.red.withValues(alpha: 0.1)),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                  color: needsReview
                      ? Colors.orange
                      : (result.isPassed ? Colors.green : Colors.red),
                  width: 2,
                ),
              ),
              child: Column(
                children: [
                  Icon(
                    needsReview
                        ? Icons.hourglass_top_rounded
                        : (result.isPassed ? Icons.check_circle : Icons.cancel),
                    size: 64,
                    color: needsReview
                        ? Colors.orange
                        : (result.isPassed ? Colors.green : Colors.red),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    needsReview
                        ? 'Submitted for Teacher Review'
                        : (result.isPassed
                            ? context.tr('congratulations_passed')
                            : context.tr('not_passed')),
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.bold,
                      color: needsReview
                          ? Colors.orange
                          : (result.isPassed ? Colors.green : Colors.red),
                    ),
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    context.tr('score_summary_line', {
                      'score': '${result.score}',
                      'max': '${result.maxScore}',
                      'pct': result.percentage.toStringAsFixed(1),
                    }),
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 4),
                  Text(context.tr('passing_threshold_line', {'pct': '${quiz.passPercentage}'})),
                  if (result.teacherFeedback != null && result.teacherFeedback!.trim().isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      'Teacher Feedback: ${result.teacherFeedback}',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontStyle: FontStyle.italic),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: 24),

            Text(
              context.tr('answer_review'),
              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            ...quiz.questions.map((q) {
              final ans = answerByQid[q.id];
              final selectedOptId = selectedAnswers[q.id] ?? ans?.selectedOptionId;
              final selectedOpt = q.options.where((o) => o.id == selectedOptId).firstOrNull;
              final textAns = textAnswers[q.id] ?? ans?.textAnswer;

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                color: isDark ? const Color(0xFF1E293B) : Colors.white,
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              q.questionText,
                              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                            ),
                          ),
                          if (ans != null)
                            Icon(
                              ans.needsManualReview
                                  ? Icons.pending_rounded
                                  : (ans.isCorrect == true ? Icons.check_circle : Icons.cancel),
                              color: ans.needsManualReview
                                  ? Colors.orange
                                  : (ans.isCorrect == true ? Colors.green : Colors.redAccent),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      if (selectedOpt != null)
                        Text(
                          context.tr('your_selection', {'val': selectedOpt.optionText}),
                          style: const TextStyle(fontWeight: FontWeight.w500),
                        )
                      else if (textAns != null && textAns.isNotEmpty)
                        Text('Your Answer: $textAns', style: const TextStyle(fontWeight: FontWeight.w500))
                      else
                        Text(
                          context.tr('not_answered'),
                          style: const TextStyle(color: Colors.grey, fontStyle: FontStyle.italic),
                        ),
                      if (ans?.correctAnswerText != null && ans!.correctAnswerText!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Reference Answer: ${ans.correctAnswerText}',
                          style: const TextStyle(color: Colors.green, fontSize: 13),
                        ),
                      ],
                      if (ans?.explanation != null && ans!.explanation!.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        Text(
                          'Explanation: ${ans.explanation}',
                          style: TextStyle(
                            color: isDark ? Colors.cyanAccent : Colors.blueGrey.shade700,
                            fontSize: 13,
                          ),
                        ),
                      ],
                      if (ans?.teacherComment != null && ans!.teacherComment!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(
                          'Teacher Note: ${ans.teacherComment}',
                          style: const TextStyle(color: Colors.amber, fontSize: 12),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            }),

            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => Navigator.of(context).pop(),
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: Colors.white,
                minimumSize: const Size(double.infinity, 48),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: Text(
                context.tr('back_to_learning'),
                style: const TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ),
      ),
      ),
    );
  }
}
