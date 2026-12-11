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
      id: (json['id'] as num?)?.toInt() ?? 0,
      optionText: json['option_text']?.toString() ?? '',
    );
  }
}

class QuizQuestionModel {
  final int id;
  final String questionText;
  final String questionType;
  final double marks;
  final String? explanation;
  final List<QuizOptionModel> options;

  QuizQuestionModel({
    required this.id,
    required this.questionText,
    required this.questionType,
    required this.marks,
    this.explanation,
    required this.options,
  });

  factory QuizQuestionModel.fromJson(Map<String, dynamic> json) {
    final rawOpts = json['options'] as List? ?? [];
    return QuizQuestionModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      questionText: json['question_text']?.toString() ?? '',
      questionType: json['question_type']?.toString() ?? 'single_choice',
      marks: (json['marks'] as num?)?.toDouble() ?? 1.0,
      explanation: json['explanation']?.toString(),
      options: rawOpts
          .whereType<Map>()
          .map((o) => QuizOptionModel.fromJson(Map<String, dynamic>.from(o)))
          .toList(),
    );
  }
}

class QuizModel {
  final int id;
  final int? courseId;
  final String? courseTitle;
  final String? teacherName;
  final String title;
  final String? instructions;
  final String? topic;
  final String? gradeLevel;
  final String difficulty;
  final String language;
  final String status;
  final int timeLimitMinutes;
  final double passPercentage;
  final int maxAttempts;
  final DateTime? dueAt;
  final int attemptsUsed;
  final int effectiveMaxAttempts;
  final DateTime? effectiveDueAt;
  final int? lastAttemptId;
  final String? lastAttemptStatus;
  final double? lastAttemptPercentage;
  final bool canAttempt;
  final List<QuizQuestionModel> questions;

  QuizModel({
    required this.id,
    this.courseId,
    this.courseTitle,
    this.teacherName,
    required this.title,
    this.instructions,
    this.topic,
    this.gradeLevel,
    this.difficulty = 'medium',
    this.language = 'en',
    this.status = 'published',
    required this.timeLimitMinutes,
    required this.passPercentage,
    this.maxAttempts = 1,
    this.dueAt,
    this.attemptsUsed = 0,
    this.effectiveMaxAttempts = 1,
    this.effectiveDueAt,
    this.lastAttemptId,
    this.lastAttemptStatus,
    this.lastAttemptPercentage,
    this.canAttempt = true,
    required this.questions,
  });

  factory QuizModel.fromJson(Map<String, dynamic> json) {
    final rawQuestions = json['questions'] as List? ?? [];
    final maxAtt = (json['max_attempts'] as num?)?.toInt() ?? 1;
    final effMaxAtt = (json['effective_max_attempts'] as num?)?.toInt() ?? maxAtt;
    final parsedDue = json['due_at'] != null ? DateTime.tryParse(json['due_at'].toString()) : null;
    final parsedEffDue = json['effective_due_at'] != null
        ? DateTime.tryParse(json['effective_due_at'].toString())
        : parsedDue;
    return QuizModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      courseId: (json['course_id'] as num?)?.toInt(),
      courseTitle: json['course_title']?.toString(),
      teacherName: json['teacher_name']?.toString(),
      title: json['title']?.toString() ?? 'Untitled Quiz',
      instructions: json['instructions']?.toString(),
      topic: json['topic']?.toString(),
      gradeLevel: json['grade_level']?.toString(),
      difficulty: json['difficulty']?.toString() ?? 'medium',
      language: json['language']?.toString() ?? 'en',
      status: json['status']?.toString() ?? 'published',
      timeLimitMinutes: (json['time_limit_minutes'] as num?)?.toInt() ?? 15,
      passPercentage: (json['pass_percentage'] as num?)?.toDouble() ?? 70.0,
      maxAttempts: maxAtt,
      dueAt: parsedDue,
      attemptsUsed: (json['attempts_used'] as num?)?.toInt() ?? 0,
      effectiveMaxAttempts: effMaxAtt,
      effectiveDueAt: parsedEffDue,
      lastAttemptId: (json['last_attempt_id'] as num?)?.toInt(),
      lastAttemptStatus: json['last_attempt_status']?.toString(),
      lastAttemptPercentage: (json['last_attempt_percentage'] as num?)?.toDouble(),
      canAttempt: json['can_attempt'] as bool? ?? true,
      questions: rawQuestions
          .whereType<Map>()
          .map((q) => QuizQuestionModel.fromJson(Map<String, dynamic>.from(q)))
          .toList(),
    );
  }
}

class QuizAttemptAnswerDetail {
  final int id;
  final int questionId;
  final String? questionText;
  final String? questionType;
  final int? selectedOptionId;
  final String? textAnswer;
  final double marksObtained;
  final double maxMarks;
  final bool? isCorrect;
  final bool needsManualReview;
  final String? teacherComment;
  final String? explanation;
  final String? correctAnswerText;

  const QuizAttemptAnswerDetail({
    required this.id,
    required this.questionId,
    this.questionText,
    this.questionType,
    this.selectedOptionId,
    this.textAnswer,
    this.marksObtained = 0.0,
    this.maxMarks = 1.0,
    this.isCorrect,
    this.needsManualReview = false,
    this.teacherComment,
    this.explanation,
    this.correctAnswerText,
  });

  factory QuizAttemptAnswerDetail.fromJson(Map<String, dynamic> json) {
    return QuizAttemptAnswerDetail(
      id: (json['id'] as num?)?.toInt() ?? 0,
      questionId: (json['question_id'] as num?)?.toInt() ?? 0,
      questionText: json['question_text']?.toString(),
      questionType: json['question_type']?.toString(),
      selectedOptionId: (json['selected_option_id'] as num?)?.toInt(),
      textAnswer: json['text_answer']?.toString(),
      marksObtained: (json['marks_obtained'] as num?)?.toDouble() ?? 0.0,
      maxMarks: (json['max_marks'] as num?)?.toDouble() ?? 1.0,
      isCorrect: json['is_correct'] as bool?,
      needsManualReview: json['needs_manual_review'] as bool? ?? false,
      teacherComment: json['teacher_comment']?.toString(),
      explanation: json['explanation']?.toString(),
      correctAnswerText: json['correct_answer_text']?.toString(),
    );
  }
}

class QuizResultModel {
  final int id;
  final int quizId;
  final String? quizTitle;
  final String? courseTitle;
  final int? studentId;
  final String? studentName;
  final String status;
  final double score;
  final double maxScore;
  final double percentage;
  final bool isPassed;
  final String? teacherFeedback;
  final DateTime? submittedAt;
  final List<QuizAttemptAnswerDetail> answers;

  QuizResultModel({
    required this.id,
    this.quizId = 0,
    this.quizTitle,
    this.courseTitle,
    this.studentId,
    this.studentName,
    this.status = 'submitted',
    required this.score,
    required this.maxScore,
    required this.percentage,
    required this.isPassed,
    this.teacherFeedback,
    this.submittedAt,
    this.answers = const [],
  });

  factory QuizResultModel.fromJson(Map<String, dynamic> json) {
    return QuizResultModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      quizId: (json['quiz_id'] as num?)?.toInt() ?? 0,
      quizTitle: json['quiz_title']?.toString(),
      courseTitle: json['course_title']?.toString(),
      studentId: (json['student_id'] as num?)?.toInt(),
      studentName: json['student_name']?.toString(),
      status: json['status']?.toString() ?? 'submitted',
      score: (json['score'] as num?)?.toDouble() ?? 0.0,
      maxScore: (json['max_score'] as num?)?.toDouble() ?? 0.0,
      percentage: (json['percentage'] as num?)?.toDouble() ?? 0.0,
      isPassed: json['is_passed'] as bool? ?? false,
      teacherFeedback: json['teacher_feedback']?.toString(),
      submittedAt: json['submitted_at'] != null
          ? DateTime.tryParse(json['submitted_at'].toString())
          : null,
      answers: (json['answers'] as List<dynamic>? ?? [])
          .whereType<Map>()
          .map((e) => QuizAttemptAnswerDetail.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }
}

class TeacherQuizOptionDraft {
  int? id;
  String optionText;
  bool isCorrect;

  TeacherQuizOptionDraft({
    this.id,
    required this.optionText,
    this.isCorrect = false,
  });

  factory TeacherQuizOptionDraft.fromJson(Map<String, dynamic> json) {
    return TeacherQuizOptionDraft(
      id: (json['id'] as num?)?.toInt(),
      optionText: json['option_text']?.toString() ?? '',
      isCorrect: json['is_correct'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
        'option_text': optionText,
        'is_correct': isCorrect,
      };
}

class TeacherQuizQuestionDraft {
  int? id;
  String questionText;
  String questionType;
  double marks;
  int order;
  String? explanation;
  String? correctAnswerText;
  String? sourceReference;
  bool isAiGenerated;
  List<TeacherQuizOptionDraft> options;

  TeacherQuizQuestionDraft({
    this.id,
    required this.questionText,
    this.questionType = 'single_choice',
    this.marks = 1.0,
    this.order = 1,
    this.explanation,
    this.correctAnswerText,
    this.sourceReference,
    this.isAiGenerated = false,
    this.options = const [],
  });

  factory TeacherQuizQuestionDraft.fromJson(Map<String, dynamic> json) {
    return TeacherQuizQuestionDraft(
      id: (json['id'] as num?)?.toInt(),
      questionText: json['question_text']?.toString() ?? '',
      questionType: json['question_type']?.toString() ?? 'single_choice',
      marks: (json['marks'] as num?)?.toDouble() ?? 1.0,
      order: (json['order'] as num?)?.toInt() ?? 1,
      explanation: json['explanation']?.toString(),
      correctAnswerText: json['correct_answer_text']?.toString(),
      sourceReference: json['source_reference']?.toString(),
      isAiGenerated: json['is_ai_generated'] as bool? ?? false,
      options: (json['options'] as List<dynamic>? ?? [])
          .whereType<Map>()
          .map((e) => TeacherQuizOptionDraft.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'question_text': questionText,
        'question_type': questionType,
        'marks': marks,
        'order': order,
        if (explanation != null) 'explanation': explanation,
        if (correctAnswerText != null) 'correct_answer_text': correctAnswerText,
        if (sourceReference != null) 'source_reference': sourceReference,
        'options': options.map((o) => o.toJson()).toList(),
      };
}

class TeacherQuizModel {
  final int id;
  final int? courseId;
  final String? courseTitle;
  final String title;
  final String? instructions;
  final String? topic;
  final String? gradeLevel;
  final String difficulty;
  final String language;
  final String? sourceReference;
  final String status;
  final bool isPublished;
  final bool isAiGenerated;
  final int versionNumber;
  final int timeLimitMinutes;
  final double passPercentage;
  final int maxAttempts;
  final DateTime? dueAt;
  final bool showAnswersAfterSubmit;
  final int submissionsCount;
  final int pendingReviewsCount;
  final List<String> assignedTargetsSummary;
  final List<TeacherQuizQuestionDraft> questions;
  final DateTime? createdAt;

  const TeacherQuizModel({
    required this.id,
    this.courseId,
    this.courseTitle,
    required this.title,
    this.instructions,
    this.topic,
    this.gradeLevel,
    this.difficulty = 'medium',
    this.language = 'en',
    this.sourceReference,
    this.status = 'draft',
    this.isPublished = false,
    this.isAiGenerated = false,
    this.versionNumber = 1,
    this.timeLimitMinutes = 15,
    this.passPercentage = 70.0,
    this.maxAttempts = 1,
    this.dueAt,
    this.showAnswersAfterSubmit = true,
    this.submissionsCount = 0,
    this.pendingReviewsCount = 0,
    this.assignedTargetsSummary = const [],
    this.questions = const [],
    this.createdAt,
  });

  factory TeacherQuizModel.fromJson(Map<String, dynamic> json) {
    return TeacherQuizModel(
      id: (json['id'] as num?)?.toInt() ?? 0,
      courseId: (json['course_id'] as num?)?.toInt(),
      courseTitle: json['course_title']?.toString(),
      title: json['title']?.toString() ?? 'Untitled Quiz',
      instructions: json['instructions']?.toString(),
      topic: json['topic']?.toString(),
      gradeLevel: json['grade_level']?.toString(),
      difficulty: json['difficulty']?.toString() ?? 'medium',
      language: json['language']?.toString() ?? 'en',
      sourceReference: json['source_reference']?.toString(),
      status: json['status']?.toString() ?? 'draft',
      isPublished: json['is_published'] as bool? ?? false,
      isAiGenerated: json['is_ai_generated'] as bool? ?? false,
      versionNumber: (json['version_number'] as num?)?.toInt() ?? 1,
      timeLimitMinutes: (json['time_limit_minutes'] as num?)?.toInt() ?? 15,
      passPercentage: (json['pass_percentage'] as num?)?.toDouble() ?? 70.0,
      maxAttempts: (json['max_attempts'] as num?)?.toInt() ?? 1,
      dueAt: json['due_at'] != null ? DateTime.tryParse(json['due_at'].toString()) : null,
      showAnswersAfterSubmit: json['show_answers_after_submit'] as bool? ?? true,
      submissionsCount: (json['submissions_count'] as num?)?.toInt() ?? 0,
      pendingReviewsCount: (json['pending_reviews_count'] as num?)?.toInt() ?? 0,
      assignedTargetsSummary: (json['assigned_targets_summary'] as List<dynamic>? ?? [])
          .map((e) => e.toString())
          .toList(),
      questions: (json['questions'] as List<dynamic>? ?? [])
          .whereType<Map>()
          .map((e) => TeacherQuizQuestionDraft.fromJson(Map<String, dynamic>.from(e)))
          .toList(),
      createdAt: json['created_at'] != null
          ? DateTime.tryParse(json['created_at'].toString())
          : null,
    );
  }
}

class QuizRepository {
  final ApiClient _apiClient;

  QuizRepository(this._apiClient);

  String _extractError(DioException e, String fallback) {
    final data = e.response?.data;
    if (data is Map) {
      final detail = data['detail'];
      if (detail is String && detail.isNotEmpty) return detail;
      if (detail is Map && detail['detail'] != null) return detail['detail'].toString();
      if (detail is List && detail.isNotEmpty && detail.first is Map) {
        final msg = (detail.first as Map)['msg']?.toString();
        if (msg != null && msg.isNotEmpty) return msg;
      }
    }
    return fallback;
  }

  Future<List<QuizModel>> getQuizzes({int? courseId}) async {
    try {
      final response = await _apiClient.dio.get(
        '/quizzes/',
        queryParameters: courseId != null ? {'course_id': courseId} : null,
      );
      if (response.data is List) {
        final List data = response.data as List;
        return data
            .whereType<Map>()
            .map((q) => QuizModel.fromJson(Map<String, dynamic>.from(q)))
            .toList();
      }
      return const [];
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load quizzes from server.'));
    }
  }

  Future<QuizModel> getQuizDetail(int quizId) async {
    try {
      final response = await _apiClient.dio.get('/quizzes/$quizId');
      return QuizModel.fromJson(Map<String, dynamic>.from(response.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load quiz details.'));
    }
  }

  Future<QuizResultModel> submitQuiz(int quizId, Map<int, int> answers) async {
    return submitQuizDetailed(quizId, selectedOptions: answers);
  }

  Future<QuizResultModel> submitQuizDetailed(
    int quizId, {
    Map<int, int> selectedOptions = const {},
    Map<int, String> textAnswers = const {},
  }) async {
    final qIds = <int>{...selectedOptions.keys, ...textAnswers.keys};
    final formattedAnswers = qIds.map((qid) {
      return {
        'question_id': qid,
        if (selectedOptions[qid] != null) 'selected_option_id': selectedOptions[qid],
        if (textAnswers[qid] != null && textAnswers[qid]!.trim().isNotEmpty)
          'text_answer': textAnswers[qid]!.trim(),
      };
    }).toList();

    try {
      final response = await _apiClient.dio.post(
        '/quizzes/$quizId/submit',
        data: {'answers': formattedAnswers},
      );
      return QuizResultModel.fromJson(Map<String, dynamic>.from(response.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Failed to submit quiz answers.'));
    }
  }

  Future<List<QuizResultModel>> getMyAttempts() async {
    try {
      final res = await _apiClient.dio.get('/quizzes/my-attempts');
      final list = res.data as List<dynamic>;
      return list
          .whereType<Map>()
          .map((e) => QuizResultModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load quiz attempts.'));
    }
  }

  // ---- Teacher & Admin endpoints ----

  Future<List<TeacherQuizModel>> getTeacherQuizzes({int? courseId}) async {
    try {
      final res = await _apiClient.dio.get(
        '/quizzes/teacher/mine',
        queryParameters: courseId != null ? {'course_id': courseId} : null,
      );
      final list = res.data as List<dynamic>;
      return list
          .whereType<Map>()
          .map((e) => TeacherQuizModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load your quizzes.'));
    }
  }

  Future<TeacherQuizModel> getTeacherQuizPreview(int quizId) async {
    try {
      final res = await _apiClient.dio.get('/quizzes/$quizId/teacher-preview');
      return TeacherQuizModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load quiz preview.'));
    }
  }

  Future<TeacherQuizModel> generateAiQuiz({
    required int courseId,
    required String topic,
    String? gradeLevel,
    String difficulty = 'medium',
    int questionCount = 5,
    String language = 'en',
    String? sourceMaterial,
    int? sourceResourceId,
    bool includeShortAnswer = true,
    bool includeTrueFalse = true,
  }) async {
    try {
      final res = await _apiClient.dio.post('/quizzes/ai-generate', data: {
        'course_id': courseId,
        'topic': topic.trim(),
        if (gradeLevel != null && gradeLevel.isNotEmpty) 'grade_level': gradeLevel,
        'difficulty': difficulty,
        'question_count': questionCount,
        'language': language,
        if (sourceMaterial != null && sourceMaterial.trim().isNotEmpty)
          'source_material': sourceMaterial.trim(),
        if (sourceResourceId != null) 'source_resource_id': sourceResourceId,
        'include_short_answer': includeShortAnswer,
        'include_true_false': includeTrueFalse,
      });
      return TeacherQuizModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'AI quiz generator is unavailable. You can create a quiz manually.'));
    }
  }

  Future<TeacherQuizModel> createManualQuiz({
    int? courseId,
    required String title,
    String? instructions,
    String? topic,
    String? gradeLevel,
    String difficulty = 'medium',
    String language = 'en',
    int timeLimitMinutes = 15,
    double passPercentage = 70.0,
    int maxAttempts = 1,
    DateTime? dueAt,
    bool showAnswersAfterSubmit = true,
    required List<TeacherQuizQuestionDraft> questions,
  }) async {
    try {
      final res = await _apiClient.dio.post('/quizzes/', data: {
        if (courseId != null) 'course_id': courseId,
        'title': title.trim(),
        if (instructions != null && instructions.trim().isNotEmpty)
          'instructions': instructions.trim(),
        if (topic != null && topic.trim().isNotEmpty) 'topic': topic.trim(),
        if (gradeLevel != null && gradeLevel.isNotEmpty) 'grade_level': gradeLevel,
        'difficulty': difficulty,
        'language': language,
        'time_limit_minutes': timeLimitMinutes,
        'pass_percentage': passPercentage,
        'max_attempts': maxAttempts,
        if (dueAt != null) 'due_at': dueAt.toUtc().toIso8601String(),
        'show_answers_after_submit': showAnswersAfterSubmit,
        'questions': questions.map((q) => q.toJson()).toList(),
      });
      return TeacherQuizModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not create quiz draft.'));
    }
  }

  Future<TeacherQuizModel> updateTeacherQuiz(
    int quizId, {
    int? courseId,
    String? title,
    String? instructions,
    String? topic,
    String? difficulty,
    String? language,
    int? timeLimitMinutes,
    double? passPercentage,
    int? maxAttempts,
    DateTime? dueAt,
    bool? showAnswersAfterSubmit,
    String? changeSummary,
    List<TeacherQuizQuestionDraft>? questions,
  }) async {
    try {
      final res = await _apiClient.dio.put('/quizzes/$quizId', data: {
        if (courseId != null) 'course_id': courseId,
        if (title != null) 'title': title.trim(),
        if (instructions != null) 'instructions': instructions.trim(),
        if (topic != null && topic.trim().isNotEmpty) 'topic': topic.trim(),
        if (difficulty != null) 'difficulty': difficulty,
        if (language != null) 'language': language,
        if (timeLimitMinutes != null) 'time_limit_minutes': timeLimitMinutes,
        if (passPercentage != null) 'pass_percentage': passPercentage,
        if (maxAttempts != null) 'max_attempts': maxAttempts,
        if (dueAt != null) 'due_at': dueAt.toUtc().toIso8601String(),
        if (showAnswersAfterSubmit != null) 'show_answers_after_submit': showAnswersAfterSubmit,
        if (changeSummary != null) 'change_summary': changeSummary,
        if (questions != null) 'questions': questions.map((q) => q.toJson()).toList(),
      });
      return TeacherQuizModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not update quiz.'));
    }
  }

  Future<TeacherQuizModel> approveQuiz(int quizId) async {
    try {
      final res = await _apiClient.dio.post('/quizzes/$quizId/approve');
      return TeacherQuizModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not approve and publish quiz.'));
    }
  }

  Future<TeacherQuizModel> unpublishQuiz(int quizId) async {
    try {
      final res = await _apiClient.dio.post('/quizzes/$quizId/unpublish');
      return TeacherQuizModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not unpublish quiz.'));
    }
  }

  Future<void> deleteQuiz(int quizId) async {
    try {
      await _apiClient.dio.delete('/quizzes/$quizId');
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not delete quiz.'));
    }
  }

  Future<List<QuizResultModel>> getTeacherGradingQueue({String statusFilter = 'all'}) async {
    try {
      final res = await _apiClient.dio.get(
        '/quizzes/teacher/grading-queue',
        queryParameters: statusFilter != 'all' ? {'status_filter': statusFilter} : null,
      );
      final list = res.data as List<dynamic>;
      return list
          .whereType<Map>()
          .map((e) => QuizResultModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load grading queue.'));
    }
  }

  Future<void> assignQuiz(
    int quizId, {
    int? courseId,
    int? groupId,
    DateTime? dueAt,
    int maxAttempts = 1,
  }) async {
    try {
      await _apiClient.dio.post('/quizzes/$quizId/assign', data: {
        if (courseId != null) 'course_id': courseId,
        if (groupId != null) 'group_id': groupId,
        if (dueAt != null) 'due_at': dueAt.toUtc().toIso8601String(),
        'max_attempts': maxAttempts,
      });
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not assign quiz.'));
    }
  }

  Future<List<QuizResultModel>> getQuizAttempts(int quizId) async {
    try {
      final res = await _apiClient.dio.get('/quizzes/$quizId/attempts');
      final list = res.data as List<dynamic>;
      return list
          .whereType<Map>()
          .map((e) => QuizResultModel.fromJson(Map<String, dynamic>.from(e)))
          .toList();
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load student attempts.'));
    }
  }

  Future<QuizResultModel> getAttemptDetail(int attemptId) async {
    try {
      final res = await _apiClient.dio.get('/quizzes/attempts/$attemptId');
      return QuizResultModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Unable to load attempt details.'));
    }
  }

  Future<QuizResultModel> gradeAttempt(
    int attemptId, {
    required List<Map<String, dynamic>> grades,
    String? overallFeedback,
  }) async {
    try {
      final res = await _apiClient.dio.post('/quizzes/attempts/$attemptId/grade', data: {
        'grades': grades,
        if (overallFeedback != null && overallFeedback.trim().isNotEmpty)
          'teacher_feedback': overallFeedback.trim(),
      });
      return QuizResultModel.fromJson(Map<String, dynamic>.from(res.data as Map));
    } on DioException catch (e) {
      throw Exception(_extractError(e, 'Could not save quiz grades.'));
    }
  }
}
