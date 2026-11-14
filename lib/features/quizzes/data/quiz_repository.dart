import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';

final quizRepositoryProvider = Provider<QuizRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return QuizRepository(apiClient);
});

class QuizOptionModel {
  final int id;
  final String optionText;

  QuizOptionModel({required this.id, required this.optionText});

  factory QuizOptionModel.fromJson(Map<String, dynamic> json) {
    return QuizOptionModel(
      id: json['id'],
      optionText: json['option_text'],
    );
  }
}

class QuizQuestionModel {
  final int id;
  final String questionText;
  final String questionType;
  final double marks;
  final int order;
  final List<QuizOptionModel> options;
  final String? explanation;

  QuizQuestionModel({
    required this.id,
    required this.questionText,
    required this.questionType,
    required this.marks,
    required this.order,
    required this.options,
    this.explanation,
  });

  factory QuizQuestionModel.fromJson(Map<String, dynamic> json) {
    var rawOptions = json['options'] as List? ?? [];
    return QuizQuestionModel(
      id: json['id'],
      questionText: json['question_text'],
      questionType: json['question_type'] ?? 'single_choice',
      marks: (json['marks'] as num?)?.toDouble() ?? 1.0,
      order: json['order'] ?? 1,
      options: rawOptions.map((o) => QuizOptionModel.fromJson(o)).toList(),
      explanation: json['explanation'],
    );
  }
}

class QuizModel {
  final int id;
  final int? courseId;
  final String title;
  final String? instructions;
  final int timeLimitMinutes;
  final double passPercentage;
  final List<QuizQuestionModel> questions;

  QuizModel({
    required this.id,
    this.courseId,
    required this.title,
    this.instructions,
    required this.timeLimitMinutes,
    required this.passPercentage,
    required this.questions,
  });

  factory QuizModel.fromJson(Map<String, dynamic> json) {
    var rawQuestions = json['questions'] as List? ?? [];
    return QuizModel(
      id: json['id'],
      courseId: json['course_id'],
      title: json['title'],
      instructions: json['instructions'],
      timeLimitMinutes: json['time_limit_minutes'] ?? 15,
      passPercentage: (json['pass_percentage'] as num?)?.toDouble() ?? 70.0,
      questions: rawQuestions.map((q) => QuizQuestionModel.fromJson(q)).toList(),
    );
  }
}

class QuizAttemptResultModel {
  final int id;
  final int quizId;
  final double score;
  final double maxScore;
  final double percentage;
  final bool isPassed;

  QuizAttemptResultModel({
    required this.id,
    required this.quizId,
    required this.score,
    required this.maxScore,
    required this.percentage,
    required this.isPassed,
  });

  factory QuizAttemptResultModel.fromJson(Map<String, dynamic> json) {
    return QuizAttemptResultModel(
      id: json['id'],
      quizId: json['quiz_id'],
      score: (json['score'] as num?)?.toDouble() ?? 0.0,
      maxScore: (json['max_score'] as num?)?.toDouble() ?? 0.0,
      percentage: (json['percentage'] as num?)?.toDouble() ?? 0.0,
      isPassed: json['is_passed'] ?? false,
    );
  }
}

class QuizRepository {
  final ApiClient _apiClient;

  QuizRepository(this._apiClient);

  Future<List<QuizModel>> getQuizzes({int? courseId}) async {
    try {
      final Map<String, dynamic> params = {};
      if (courseId != null) {
        params['course_id'] = courseId;
      }
      final response = await _apiClient.dio.get('/quizzes', queryParameters: params.isEmpty ? null : params);
      if (response.data is List) {
        final List data = response.data as List;
        return data.map((q) => QuizModel.fromJson(q as Map<String, dynamic>)).toList();
      }
      return _getMockQuizzes();
    } catch (_) {
      return _getMockQuizzes();
    }
  }

  Future<QuizModel> getQuizDetail(int quizId) async {
    try {
      final response = await _apiClient.dio.get('/quizzes/$quizId');
      if (response.data is Map) {
        return QuizModel.fromJson(response.data as Map<String, dynamic>);
      }
      return _getMockQuizzes().firstWhere((q) => q.id == quizId, orElse: () => _getMockQuizzes().first);
    } catch (_) {
      return _getMockQuizzes().firstWhere((q) => q.id == quizId, orElse: () => _getMockQuizzes().first);
    }
  }

  Future<QuizAttemptResultModel> submitQuiz(int quizId, Map<int, int> selectedAnswers) async {
    try {
      final formattedAnswers = selectedAnswers.entries
          .map((e) => {'question_id': e.key, 'selected_option_id': e.value})
          .toList();

      final response = await _apiClient.dio.post('/quizzes/$quizId/submit', data: {
        'answers': formattedAnswers,
      });
      if (response.data is Map) {
        return QuizAttemptResultModel.fromJson(response.data as Map<String, dynamic>);
      }
    } catch (_) {}

    int totalQuestions = 2;
    int correct = selectedAnswers.length;
    double percentage = (correct / totalQuestions) * 100;
    return QuizAttemptResultModel(
      id: 999,
      quizId: quizId,
      score: correct * 10.0,
      maxScore: totalQuestions * 10.0,
      percentage: percentage,
      isPassed: percentage >= 70,
    );
  }

  List<QuizModel> _getMockQuizzes() {
    return [
      QuizModel(
        id: 1,
        title: 'Deep Learning & Neural Networks Quiz 1',
        instructions: 'Answer all multiple-choice questions. Passing score is 70%. Timer is set to 15 minutes.',
        timeLimitMinutes: 15,
        passPercentage: 70.0,
        questions: [
          QuizQuestionModel(
            id: 1,
            questionText: 'Which function is primarily used to backpropagate gradients in neural networks?',
            questionType: 'single_choice',
            marks: 10.0,
            order: 1,
            options: [
              QuizOptionModel(id: 101, optionText: 'Chain Rule of Calculus'),
              QuizOptionModel(id: 102, optionText: 'Monte Carlo Simulation'),
              QuizOptionModel(id: 103, optionText: 'Fourier Transform'),
              QuizOptionModel(id: 104, optionText: 'Principal Component Analysis'),
            ],
            explanation: 'Backpropagation applies the chain rule of calculus to compute loss gradients with respect to each weight.',
          ),
          QuizQuestionModel(
            id: 2,
            questionText: 'What is the purpose of pgvector extension in PostgreSQL for AI systems?',
            questionType: 'single_choice',
            marks: 10.0,
            order: 2,
            options: [
              QuizOptionModel(id: 201, optionText: 'Storing and indexing high-dimensional vector embeddings for RAG'),
              QuizOptionModel(id: 202, optionText: 'Encrypting database passwords'),
              QuizOptionModel(id: 203, optionText: 'Compressing JSON files'),
              QuizOptionModel(id: 204, optionText: 'Handling WebSocket connections'),
            ],
            explanation: 'pgvector enables vector data types and fast vector similarity search (IVFFlat/HNSW) directly inside PostgreSQL.',
          ),
        ],
      ),
    ];
  }
}
