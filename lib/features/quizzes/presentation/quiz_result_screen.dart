import 'package:flutter/material.dart';
import 'package:smartlearn_ai/features/quizzes/data/quiz_repository.dart';

class QuizResultScreen extends StatelessWidget {
  final QuizModel quiz;
  final QuizAttemptResultModel result;
  final Map<int, int> selectedAnswers;

  const QuizResultScreen({
    super.key,
    required this.quiz,
    required this.result,
    required this.selectedAnswers,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Exam Results'),
        automaticallyImplyLeading: false,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20.0),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Status Card
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: result.isPassed ? Colors.green.withValues(alpha: 0.1) : Colors.red.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: result.isPassed ? Colors.green : Colors.red, width: 2),
              ),
              child: Column(
                children: [
                  Icon(
                    result.isPassed ? Icons.check_circle : Icons.cancel,
                    size: 72,
                    color: result.isPassed ? Colors.green : Colors.red,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    result.isPassed ? 'CONGRATULATIONS! PASSED' : 'NOT PASSED',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: result.isPassed ? Colors.green : Colors.red,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Score: ${result.score} / ${result.maxScore} (${result.percentage}%)',
                    style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  Text('Passing Threshold: ${quiz.passPercentage}%'),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Question Explanations & Review
            const Text('Exam Review & AI Explanations', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),

            ...quiz.questions.map((q) {
              final selectedOptId = selectedAnswers[q.id];
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(q.questionText, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                      const SizedBox(height: 8),
                      Text(
                        'Your Selected Answer ID: ${selectedOptId ?? "Unanswered"}',
                        style: TextStyle(color: Colors.grey[700], fontSize: 13),
                      ),
                      const SizedBox(height: 8),
                      if (q.explanation != null)
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: Colors.indigo.withValues(alpha: 0.08),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.psychology, color: Colors.indigo, size: 20),
                              const SizedBox(width: 8),
                              Expanded(child: Text('AI Explanation: ${q.explanation}', style: const TextStyle(fontSize: 12))),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              );
            }),

            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Return to Course Dashboard'),
            ),
          ],
        ),
      ),
    );
  }
}
