enum SurveyTargetType {
  all,
  course,
  cohort;

  static SurveyTargetType fromDb(String? raw) {
    switch (raw?.trim()) {
      case 'course':
        return SurveyTargetType.course;
      case 'cohort':
        return SurveyTargetType.cohort;
      default:
        return SurveyTargetType.all;
    }
  }

  String get dbValue {
    switch (this) {
      case SurveyTargetType.all:
        return 'all';
      case SurveyTargetType.course:
        return 'course';
      case SurveyTargetType.cohort:
        return 'cohort';
    }
  }

  String get label {
    switch (this) {
      case SurveyTargetType.all:
        return 'جميع الدفعات';
      case SurveyTargetType.course:
        return 'دورة محددة';
      case SurveyTargetType.cohort:
        return 'فوج محدد';
    }
  }
}

class SurveyQuestion {
  final String id;
  final String text;
  final String type;
  final bool required;

  const SurveyQuestion({
    required this.id,
    required this.text,
    required this.type,
    required this.required,
  });

  factory SurveyQuestion.fromMap(Map<String, dynamic> map, {int index = 0}) {
    final id = map['id']?.toString().trim();
    final rawText = map['text'] ?? map['question'] ?? map['label'] ?? '';
    final rawType = map['type']?.toString().trim();

    return SurveyQuestion(
      id: (id != null && id.isNotEmpty) ? id : 'q${index + 1}',
      text: rawText.toString().trim(),
      type: (rawType != null && rawType.isNotEmpty) ? rawType : 'text',
      required: map['required'] == true,
    );
  }
}

class SurveyAnswerDetail {
  final String questionId;
  final String questionText;
  final String questionType;
  final dynamic value;
  final bool isKnownQuestion;

  const SurveyAnswerDetail({
    required this.questionId,
    required this.questionText,
    required this.questionType,
    required this.value,
    this.isKnownQuestion = true,
  });

  int? get ratingValue {
    if (questionType != 'rating') return null;
    int? parsed;
    if (value is num) {
      parsed = (value as num).round();
    } else if (value is String) {
      parsed = int.tryParse(value.trim());
    }
    if (parsed == null || parsed < 1 || parsed > 5) return null;
    return parsed;
  }

  String get displayValue {
    if (value == null) return 'لم يُجب';
    final text = value.toString().trim();
    return text.isEmpty ? 'لم يُجب' : text;
  }
}

class SurveyTemplate {
  final String id;
  final String title;
  final List<Map<String, dynamic>> questions;
  final int? triggerAfterSessions;
  final SurveyTargetType targetType;
  final String? targetCourseId;
  final String? targetCourseName;
  final String? targetCohortId;
  final String? targetCohortName;
  final String? targetCohortCourseName;
  final bool isActive;
  final DateTime createdAt;

  const SurveyTemplate({
    required this.id,
    required this.title,
    required this.questions,
    required this.triggerAfterSessions,
    this.targetType = SurveyTargetType.all,
    this.targetCourseId,
    this.targetCourseName,
    this.targetCohortId,
    this.targetCohortName,
    this.targetCohortCourseName,
    required this.isActive,
    required this.createdAt,
  });

  bool get isPeriodic =>
      triggerAfterSessions != null && triggerAfterSessions! > 0;

  List<SurveyQuestion> get parsedQuestions => List<SurveyQuestion>.generate(
        questions.length,
        (i) => SurveyQuestion.fromMap(questions[i], index: i),
      );

  String get targetSummary {
    switch (targetType) {
      case SurveyTargetType.all:
        return 'جميع الدفعات';
      case SurveyTargetType.course:
        final name = targetCourseName?.trim();
        return (name != null && name.isNotEmpty) ? 'دورة: $name' : 'دورة محددة';
      case SurveyTargetType.cohort:
        final cohort = targetCohortName?.trim();
        final course = targetCohortCourseName?.trim();
        if (cohort != null && cohort.isNotEmpty) {
          if (course != null && course.isNotEmpty) {
            return 'فوج: $cohort ($course)';
          }
          return 'فوج: $cohort';
        }
        return 'فوج محدد';
    }
  }

  String get scheduleSummary => isPeriodic
      ? 'تلقائي كل $triggerAfterSessions جلسات'
      : 'إرسال يدوي فقط';

  factory SurveyTemplate.fromMap(Map<String, dynamic> map) {
    final rawQuestions = map['questions'] as List? ?? const [];
    final questions = rawQuestions
        .whereType<Map>()
        .map((q) => Map<String, dynamic>.from(q))
        .toList();

    final rawCourse = map['courses'] as Map?;
    final rawCohort = map['cohorts'] as Map?;
    final rawCohortCourse = rawCohort?['courses'] as Map?;

    final rawTrigger = (map['trigger_after_sessions'] as num?)?.toInt();

    return SurveyTemplate(
      id: map['id']?.toString() ?? '',
      title: map['title']?.toString() ?? '',
      questions: questions,
      triggerAfterSessions:
          (rawTrigger != null && rawTrigger > 0) ? rawTrigger : null,
      targetType: SurveyTargetType.fromDb(map['target_type']?.toString()),
      targetCourseId: map['target_course_id']?.toString(),
      targetCourseName: rawCourse?['name']?.toString(),
      targetCohortId: map['target_cohort_id']?.toString(),
      targetCohortName: rawCohort?['name']?.toString(),
      targetCohortCourseName: rawCohortCourse?['name']?.toString(),
      isActive: map['is_active'] ?? true,
      createdAt:
          DateTime.tryParse(map['created_at']?.toString() ?? '')?.toLocal() ??
              DateTime.now(),
    );
  }
}

class SurveyDispatch {
  final String id;
  final String enrollmentId;
  final String templateId;
  final String templateTitle;
  final List<SurveyQuestion> templateQuestions;
  final String traineeName;
  final String courseName;
  final String cohortName;
  final String status;
  final DateTime dispatchedAt;
  final DateTime? submittedAt;
  final Map<String, dynamic>? answers;

  const SurveyDispatch({
    required this.id,
    required this.enrollmentId,
    required this.templateId,
    required this.templateTitle,
    this.templateQuestions = const [],
    required this.traineeName,
    required this.courseName,
    this.cohortName = '',
    required this.status,
    required this.dispatchedAt,
    this.submittedAt,
    this.answers,
  });

  bool get isAnswered => answers != null || status == 'answered';

  DateTime get displayTimestamp => submittedAt ?? dispatchedAt;

  List<SurveyAnswerDetail> get responseDetails {
    final ans = answers;
    if (ans == null || ans.isEmpty) return const [];

    final details = <SurveyAnswerDetail>[];
    final seenIds = <String>{};

    for (final q in templateQuestions) {
      seenIds.add(q.id);
      if (!ans.containsKey(q.id)) continue;
      final value = ans[q.id];
      if (value == null) continue;
      details.add(
        SurveyAnswerDetail(
          questionId: q.id,
          questionText: q.text.isNotEmpty ? q.text : q.id,
          questionType: q.type,
          value: value,
          isKnownQuestion: true,
        ),
      );
    }

    for (final entry in ans.entries) {
      if (seenIds.contains(entry.key) || entry.value == null) continue;
      details.add(
        SurveyAnswerDetail(
          questionId: entry.key,
          questionText: entry.key,
          questionType: 'unknown',
          value: entry.value,
          isKnownQuestion: false,
        ),
      );
    }

    return details;
  }

  double? get averageRating {
    final ratings = responseDetails
        .map((d) => d.ratingValue)
        .whereType<int>()
        .toList();
    if (ratings.isNotEmpty) {
      return ratings.reduce((a, b) => a + b) / ratings.length;
    }
    final fallbackQ1 = answers?['q1'];
    if (fallbackQ1 is num && fallbackQ1 > 0) return fallbackQ1.toDouble();
    if (fallbackQ1 is String) {
      final parsed = double.tryParse(fallbackQ1);
      if (parsed != null && parsed > 0) return parsed;
    }
    return null;
  }

  factory SurveyDispatch.fromMap(Map<String, dynamic> map) {
    final enrollment = map['enrollments'] as Map<String, dynamic>? ?? {};
    final trainee = enrollment['trainees'] as Map<String, dynamic>? ?? {};
    final user = trainee['users'] as Map<String, dynamic>? ?? {};
    final cohort = enrollment['cohorts'] as Map<String, dynamic>? ?? {};
    final course = cohort['courses'] as Map<String, dynamic>? ?? {};
    final template = map['survey_templates'] as Map<String, dynamic>? ?? {};

    final rawResponse = map['survey_responses'];
    Map<String, dynamic>? response;
    if (rawResponse is Map<String, dynamic>) {
      response = rawResponse;
    } else if (rawResponse is Map) {
      response = Map<String, dynamic>.from(rawResponse);
    } else if (rawResponse is List && rawResponse.isNotEmpty) {
      final first = rawResponse.first;
      if (first is Map) response = Map<String, dynamic>.from(first);
    }

    final rawQuestions = template['questions'] as List? ?? const [];
    final templateQuestions = <SurveyQuestion>[];
    for (var i = 0; i < rawQuestions.length; i++) {
      final item = rawQuestions[i];
      if (item is Map) {
        templateQuestions.add(
          SurveyQuestion.fromMap(Map<String, dynamic>.from(item), index: i),
        );
      }
    }

    final rawAnswers = response?['answers'];
    final answers = rawAnswers is Map
        ? Map<String, dynamic>.from(rawAnswers)
        : null;

    return SurveyDispatch(
      id: map['id']?.toString() ?? '',
      enrollmentId: map['enrollment_id']?.toString() ?? '',
      templateId: map['template_id']?.toString() ?? '',
      templateTitle: template['title']?.toString() ?? '',
      templateQuestions: templateQuestions,
      traineeName: user['full_name']?.toString() ?? '',
      courseName: course['name']?.toString() ?? '',
      cohortName: cohort['name']?.toString() ?? '',
      status: map['status']?.toString() ?? 'pending',
      dispatchedAt:
          DateTime.tryParse(map['dispatched_at']?.toString() ?? '')?.toLocal() ??
              DateTime.now(),
      submittedAt:
          DateTime.tryParse(response?['submitted_at']?.toString() ?? '')
              ?.toLocal(),
      answers: answers,
    );
  }
}
