import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:smartlearn_ai/core/network/api_client.dart';

final curriculumRepositoryProvider = Provider<CurriculumRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return CurriculumRepository(apiClient);
});

class CurriculumSubjectModel {
  final int id;
  final String name;
  final String code;
  final String gradeLevel;
  final String stream;
  final String? description;
  final String? icon;
  final String colorHex;
  final int unitsCount;
  final int resourcesCount;
  final bool isOfficial;
  final String verificationStatus;

  CurriculumSubjectModel({
    required this.id,
    required this.name,
    required this.code,
    required this.gradeLevel,
    required this.stream,
    this.description,
    this.icon,
    this.colorHex = '#4338CA',
    this.unitsCount = 4,
    this.resourcesCount = 2,
    this.isOfficial = true,
    this.verificationStatus = 'Verified MoE',
  });

  factory CurriculumSubjectModel.fromJson(Map<String, dynamic> json) {
    return CurriculumSubjectModel(
      id: json['id'] ?? 0,
      name: json['name'] ?? '',
      code: json['code'] ?? '',
      gradeLevel: json['grade_level'] ?? '',
      stream: json['stream'] ?? 'General',
      description: json['description'],
      icon: json['icon'],
      colorHex: json['color_hex'] ?? '#4338CA',
      unitsCount: json['units_count'] ?? 4,
      resourcesCount: json['resources_count'] ?? 2,
      isOfficial: json['is_official'] ?? true,
      verificationStatus: json['verification_status'] ?? 'Verified MoE',
    );
  }
}

class CurriculumUnitModel {
  final int id;
  final int unitNumber;
  final String title;
  final String? description;
  final String? competencies;
  final int estimatedPeriods;
  final List<CurriculumLessonModel> lessons;

  CurriculumUnitModel({
    required this.id,
    required this.unitNumber,
    required this.title,
    this.description,
    this.competencies,
    this.estimatedPeriods = 12,
    this.lessons = const [],
  });

  factory CurriculumUnitModel.fromJson(Map<String, dynamic> json) {
    var rawLessons = json['lessons'] as List? ?? [];
    return CurriculumUnitModel(
      id: json['id'] ?? 0,
      unitNumber: json['unit_number'] ?? 1,
      title: json['title'] ?? '',
      description: json['description'],
      competencies: json['competencies'],
      estimatedPeriods: json['estimated_periods'] ?? 12,
      lessons: rawLessons.map((l) => CurriculumLessonModel.fromJson(l as Map<String, dynamic>)).toList(),
    );
  }
}

class CurriculumLessonModel {
  final int id;
  final int lessonNumber;
  final String title;
  final String? contentSummary;
  final String? keyConcepts;

  CurriculumLessonModel({
    required this.id,
    required this.lessonNumber,
    required this.title,
    this.contentSummary,
    this.keyConcepts,
  });

  factory CurriculumLessonModel.fromJson(Map<String, dynamic> json) {
    return CurriculumLessonModel(
      id: json['id'] ?? 0,
      lessonNumber: json['lesson_number'] ?? 1,
      title: json['title'] ?? '',
      contentSummary: json['content_summary'],
      keyConcepts: json['key_concepts'],
    );
  }
}

class CurriculumResourceModel {
  final int id;
  final String title;
  final String author;
  final String resourceType;
  final String resourceUrl;
  final String? filePath;
  final double fileSizeMb;
  final String verificationStatus;
  final double qualityRating;
  final int publicationYear;

  CurriculumResourceModel({
    required this.id,
    required this.title,
    required this.author,
    required this.resourceType,
    required this.resourceUrl,
    this.filePath,
    this.fileSizeMb = 2.5,
    this.verificationStatus = 'Verified Official',
    this.qualityRating = 4.9,
    this.publicationYear = 2024,
  });

  factory CurriculumResourceModel.fromJson(Map<String, dynamic> json) {
    return CurriculumResourceModel(
      id: json['id'] ?? 0,
      title: json['title'] ?? 'Textbook',
      author: json['author'] ?? 'Ministry of Education',
      resourceType: json['resource_type'] ?? 'Textbook',
      resourceUrl: json['resource_url'] ?? '',
      filePath: json['file_path'],
      fileSizeMb: (json['file_size_mb'] as num?)?.toDouble() ?? 2.5,
      verificationStatus: json['verification_status'] ?? 'Verified Official',
      qualityRating: (json['quality_rating'] as num?)?.toDouble() ?? 4.9,
      publicationYear: json['publication_year'] ?? 2024,
    );
  }
}

class UniversityCourseModel {
  final int id;
  final String courseCode;
  final String courseTitle;
  final double creditHours;
  final int yearLevel;
  final int semester;
  final String? prerequisites;
  final String? courseDescription;
  final bool isCommonCourse;

  UniversityCourseModel({
    required this.id,
    required this.courseCode,
    required this.courseTitle,
    required this.creditHours,
    required this.yearLevel,
    required this.semester,
    this.prerequisites,
    this.courseDescription,
    this.isCommonCourse = false,
  });

  factory UniversityCourseModel.fromJson(Map<String, dynamic> json) {
    return UniversityCourseModel(
      id: json['id'] ?? 0,
      courseCode: json['course_code'] ?? '',
      courseTitle: json['course_title'] ?? '',
      creditHours: (json['credit_hours'] as num?)?.toDouble() ?? 3.0,
      yearLevel: json['year_level'] ?? 1,
      semester: json['semester'] ?? 1,
      prerequisites: json['prerequisites'],
      courseDescription: json['course_description'],
      isCommonCourse: json['is_common_course'] ?? false,
    );
  }
}

class CurriculumRepository {
  final ApiClient _apiClient;

  CurriculumRepository(this._apiClient);

  Future<List<CurriculumSubjectModel>> getSubjects({
    String? gradeLevel,
    String? stream,
    String? search,
  }) async {
    try {
      final res = await _apiClient.dio.get('/curriculum/subjects', queryParameters: {
        if (gradeLevel != null) 'grade_level': gradeLevel,
        if (stream != null) 'stream': stream,
        if (search != null) 'search': search,
      });

      if (res.data is List) {
        return (res.data as List)
            .map((e) => CurriculumSubjectModel.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {
      // Offline fallback
    }
    return _getOfflineSubjects(gradeLevel: gradeLevel, stream: stream);
  }

  Future<Map<String, dynamic>> getSubjectDetail(int subjectId) async {
    try {
      final res = await _apiClient.dio.get('/curriculum/subjects/$subjectId');
      if (res.data is Map) {
        return Map<String, dynamic>.from(res.data as Map);
      }
    } catch (_) {}
    return _getOfflineSubjectDetail(subjectId);
  }

  Future<List<UniversityCourseModel>> getUniversityCourses({int? yearLevel}) async {
    try {
      final res = await _apiClient.dio.get('/curriculum/universities/programs/1/courses', queryParameters: {
        if (yearLevel != null) 'year_level': yearLevel,
      });
      if (res.data is List) {
        return (res.data as List)
            .map((e) => UniversityCourseModel.fromJson(e as Map<String, dynamic>))
            .toList();
      }
    } catch (_) {}
    return _getOfflineUniversityCourses();
  }

  List<CurriculumSubjectModel> _getOfflineSubjects({String? gradeLevel, String? stream}) {
    final all = [
      CurriculumSubjectModel(
        id: 1,
        name: 'Mathematics for Natural Science',
        code: 'MATH-G12-NAT',
        gradeLevel: 'Grade 12',
        stream: 'Natural Science',
        colorHex: '#1E3A8A',
        description: 'Limits, differential calculus, integral calculus, and EUEE exam prep.',
      ),
      CurriculumSubjectModel(
        id: 2,
        name: 'Physics for Natural Science',
        code: 'PHYS-G12-NAT',
        gradeLevel: 'Grade 12',
        stream: 'Natural Science',
        colorHex: '#581C87',
        description: 'Electromagnetism, electromagnetic induction, AC circuits, and quantum physics.',
      ),
      CurriculumSubjectModel(
        id: 3,
        name: 'Biology for Natural Science',
        code: 'BIOL-G12-NAT',
        gradeLevel: 'Grade 12',
        stream: 'Natural Science',
        colorHex: '#14532D',
        description: 'Cellular respiration, molecular genetics, biotechnology, and evolution.',
      ),
      CurriculumSubjectModel(
        id: 4,
        name: 'Mathematics (Grade 11)',
        code: 'MATH-G11-NAT',
        gradeLevel: 'Grade 11',
        stream: 'Natural Science',
        colorHex: '#1D4ED8',
        description: 'Trigonometric identities, complex numbers, sequences and series.',
      ),
      CurriculumSubjectModel(
        id: 5,
        name: 'Economics (Grade 12)',
        code: 'ECON-G12',
        gradeLevel: 'Grade 12',
        stream: 'Social Science',
        colorHex: '#B45309',
        description: 'Macroeconomics, national income accounting, monetary policy, and development.',
      ),
      CurriculumSubjectModel(
        id: 6,
        name: 'History (Grade 12)',
        code: 'HIST-G12',
        gradeLevel: 'Grade 12',
        stream: 'Social Science',
        colorHex: '#78350F',
        description: 'Modern Ethiopian history, Battle of Adwa, World Wars, and contemporary politics.',
      ),
      CurriculumSubjectModel(
        id: 7,
        name: 'Mathematics (Grade 10)',
        code: 'MATH-G10',
        gradeLevel: 'Grade 10',
        stream: 'General Curriculum',
        colorHex: '#2563EB',
        description: 'Polynomial functions, logarithms, conic sections, and coordinate vectors.',
      ),
      CurriculumSubjectModel(
        id: 8,
        name: 'Physics (Grade 9)',
        code: 'PHYS-G09',
        gradeLevel: 'Grade 9',
        stream: 'General Curriculum',
        colorHex: '#7C3AED',
        description: 'Physical quantities, 1D motion, and Newton’s laws of motion.',
      ),
    ];

    return all.where((s) {
      if (gradeLevel != null && !s.gradeLevel.contains(gradeLevel)) return false;
      if (stream != null && stream != 'All' && !s.stream.contains(stream)) return false;
      return true;
    }).toList();
  }

  Map<String, dynamic> _getOfflineSubjectDetail(int subjectId) {
    return {
      'id': subjectId,
      'name': 'Mathematics for Natural Science (Grade 12)',
      'code': 'MATH-G12-NAT',
      'grade_level': 'Grade 12',
      'stream': 'Natural Science',
      'color_hex': '#1E3A8A',
      'description': 'Advanced preparatory calculus and EUEE national entrance exam preparation.',
      'verification_status': 'Verified MoE',
      'units': [
        {
          'id': 1,
          'unit_number': 1,
          'title': 'Unit 1: Limits and Continuity',
          'competencies': 'Evaluate one-sided limits, limits at infinity, and prove continuity using delta-epsilon concepts.',
          'estimated_periods': 14,
          'lessons': [
            {'id': 1, 'lesson_number': 1, 'title': '1.1 Intuitive Definition and Properties of Limits'},
            {'id': 2, 'lesson_number': 2, 'title': '1.2 Limits of Algebraic and Trigonometric Functions'},
          ]
        },
        {
          'id': 2,
          'unit_number': 2,
          'title': 'Unit 2: Differential Calculus',
          'competencies': 'Master derivative rules (product, quotient, chain rule) and implicit differentiation.',
          'estimated_periods': 18,
          'lessons': [
            {'id': 3, 'lesson_number': 1, 'title': '2.1 Definition of the Derivative and Differentiability'},
            {'id': 4, 'lesson_number': 2, 'title': '2.2 Derivatives of Trigonometric, Exponential & Logarithmic Functions'},
          ]
        },
        {
          'id': 3,
          'unit_number': 3,
          'title': 'Unit 3: Integral Calculus',
          'competencies': 'Compute indefinite and definite integrals, integration by parts, and area between curves.',
          'estimated_periods': 16,
          'lessons': [
            {'id': 5, 'lesson_number': 1, 'title': '3.1 Antiderivatives and the Fundamental Theorem of Calculus'},
            {'id': 6, 'lesson_number': 2, 'title': '3.2 Techniques of Integration and Applications'},
          ]
        },
      ],
      'resources': [
        {
          'id': 1,
          'title': 'Official Grade 12 Mathematics Student Textbook (MoE)',
          'author': 'Ethiopian Ministry of Education',
          'resource_type': 'Textbook',
          'resource_url': 'https://moe.gov.et/curriculum/grade12/math.pdf',
          'verification_status': 'Verified Official',
          'quality_rating': 4.95,
          'publication_year': 2024,
        },
        {
          'id': 2,
          'title': 'EUEE National Entrance Exam Solved Past Papers (2018-2024)',
          'author': 'National Educational Assessment and Examinations Agency (NEAEA)',
          'resource_type': 'Past Exam',
          'resource_url': 'https://moe.gov.et/exams/math_euee.pdf',
          'verification_status': 'Verified Official',
          'quality_rating': 5.0,
          'publication_year': 2024,
        },
      ]
    };
  }

  List<UniversityCourseModel> _getOfflineUniversityCourses() {
    return [
      UniversityCourseModel(
        id: 1,
        courseCode: 'CoSc2011',
        courseTitle: 'Data Structures and Algorithms',
        creditHours: 4.0,
        yearLevel: 2,
        semester: 1,
        prerequisites: 'CoSc1012: Fundamentals of Programming II',
        courseDescription: 'Arrays, linked lists, binary search trees, heaps, graphs, hashing, and asymptotic Big-O analysis.',
      ),
      UniversityCourseModel(
        id: 2,
        courseCode: 'CoSc2022',
        courseTitle: 'Object-Oriented Programming (Java)',
        creditHours: 3.0,
        yearLevel: 2,
        semester: 1,
        courseDescription: 'Classes, encapsulation, inheritance, polymorphism, design patterns, and GUI programming.',
      ),
      UniversityCourseModel(
        id: 3,
        courseCode: 'CoSc2031',
        courseTitle: 'Database Systems & SQL',
        creditHours: 4.0,
        yearLevel: 2,
        semester: 2,
        courseDescription: 'Relational data modeling, SQL queries, normalization, indexing, and transaction management.',
      ),
      UniversityCourseModel(
        id: 4,
        courseCode: 'CoSc3022',
        courseTitle: 'Artificial Intelligence & Machine Learning',
        creditHours: 4.0,
        yearLevel: 3,
        semester: 2,
        prerequisites: 'CoSc2011: Data Structures and Algorithms',
        courseDescription: 'A* search, knowledge representation, deep learning, backpropagation, and natural language processing.',
      ),
    ];
  }
}
