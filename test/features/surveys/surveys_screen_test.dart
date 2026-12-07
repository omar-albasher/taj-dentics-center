import 'package:admin_dashboard/features/courses/data/courses_repository.dart';
import 'package:admin_dashboard/features/courses/domain/course_model.dart';
import 'package:admin_dashboard/features/surveys/data/surveys_repository.dart';
import 'package:admin_dashboard/features/surveys/domain/survey_model.dart';
import 'package:admin_dashboard/features/surveys/presentation/surveys_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeSurveysRepository implements SurveysRepository {
  List<SurveyTemplate> templates;
  List<SurveyDispatch> dispatches;

  String? lastAddedTitle;
  List<Map<String, dynamic>>? lastAddedQuestions;
  int? lastAddedTrigger;
  SurveyTargetType? lastAddedTargetType;
  String? lastAddedCourseId;
  String? lastAddedCohortId;

  String? lastDispatchedTemplateId;
  SurveyTargetType? lastDispatchedTargetType;
  String? lastDispatchedCourseId;
  String? lastDispatchedCohortId;

  _FakeSurveysRepository({
    required this.templates,
    required this.dispatches,
  });

  @override
  Future<List<SurveyTemplate>> getTemplates() async => templates;

  @override
  Future<List<SurveyDispatch>> getDispatches() async => dispatches;

  @override
  Future<void> addTemplate({
    required String title,
    required List<Map<String, dynamic>> questions,
    int? triggerAfterSessions,
    SurveyTargetType targetType = SurveyTargetType.all,
    String? targetCourseId,
    String? targetCohortId,
  }) async {
    lastAddedTitle = title;
    lastAddedQuestions = questions;
    lastAddedTrigger = triggerAfterSessions;
    lastAddedTargetType = targetType;
    lastAddedCourseId = targetCourseId;
    lastAddedCohortId = targetCohortId;
  }

  @override
  Future<int> dispatchSurvey({
    required String templateId,
    SurveyTargetType? targetType,
    String? targetCourseId,
    String? targetCohortId,
  }) async {
    lastDispatchedTemplateId = templateId;
    lastDispatchedTargetType = targetType;
    lastDispatchedCourseId = targetCourseId;
    lastDispatchedCohortId = targetCohortId;
    return 12;
  }

  @override
  Future<int> sendSurveyToAll(String templateId) =>
      dispatchSurvey(templateId: templateId);

  @override
  Future<void> toggleTemplate(String id, bool isActive) async {}

  @override
  Future<Map<String, dynamic>> getSurveyStats(String templateId) async => {};
}

void main() {
  group('Survey models (Phase 4A)', () {
    test('parses template targeting and manual vs periodic schedule', () {
      final cohortTemplate = SurveyTemplate.fromMap({
        'id': 'tmpl-1',
        'title': 'تقييم نهاية الفوج',
        'questions': [
          {'id': 'q1', 'text': 'ما تقييمك للمدرب؟', 'type': 'rating'},
        ],
        'trigger_after_sessions': null,
        'target_type': 'cohort',
        'target_cohort_id': 'coh-1',
        'cohorts': {
          'name': 'الفوج الصباحي',
          'courses': {'name': 'دبلوم الزراعة'},
        },
        'is_active': true,
        'created_at': '2026-12-06T10:00:00Z',
      });

      expect(cohortTemplate.targetType, SurveyTargetType.cohort);
      expect(cohortTemplate.isPeriodic, isFalse);
      expect(cohortTemplate.triggerAfterSessions, isNull);
      expect(cohortTemplate.targetSummary, 'فوج: الفوج الصباحي (دبلوم الزراعة)');
      expect(cohortTemplate.scheduleSummary, 'إرسال يدوي فقط');

      final courseTemplate = SurveyTemplate.fromMap({
        'id': 'tmpl-2',
        'title': 'تقييم الخزف',
        'questions': [],
        'trigger_after_sessions': 4,
        'target_type': 'course',
        'target_course_id': 'crs-2',
        'courses': {'name': 'الخزف المتقدم'},
        'is_active': true,
        'created_at': '2026-12-06T10:00:00Z',
      });

      expect(courseTemplate.targetType, SurveyTargetType.course);
      expect(courseTemplate.isPeriodic, isTrue);
      expect(courseTemplate.triggerAfterSessions, 4);
      expect(courseTemplate.targetSummary, 'دورة: الخزف المتقدم');
      expect(courseTemplate.scheduleSummary, 'تلقائي كل 4 جلسات');
    });

    test('maps response keys to full question texts and parses list responses', () {
      final dispatch = SurveyDispatch.fromMap({
        'id': 'disp-1',
        'enrollment_id': 'enr-1',
        'template_id': 'tmpl-1',
        'status': 'answered',
        'dispatched_at': '2026-12-05T09:00:00Z',
        'survey_templates': {
          'title': 'تقييم الجلسة الثالثة',
          'questions': [
            {'id': 'q1', 'text': 'جودة الشرح العملي', 'type': 'rating'},
            {'id': 'q2', 'text': 'ملاحظاتك لتطوير الدورة', 'type': 'text'},
          ],
        },
        'enrollments': {
          'trainees': {
            'users': {'full_name': 'أحمد السالم'},
          },
          'cohorts': {
            'name': 'الفوج الأول',
            'courses': {'name': 'دبلوم الزراعة'},
          },
        },
        'survey_responses': [
          {
            'answers': {
              'q2': 'ممتاز ومفيد جداً',
              'q1': 5,
              'extra_note': 'لا شيء',
            },
            'submitted_at': '2026-12-06T12:30:00Z',
          },
        ],
      });

      expect(dispatch.traineeName, 'أحمد السالم');
      expect(dispatch.courseName, 'دبلوم الزراعة');
      expect(dispatch.cohortName, 'الفوج الأول');
      expect(dispatch.isAnswered, isTrue);
      expect(dispatch.averageRating, 5.0);

      final details = dispatch.responseDetails;
      expect(details.length, 3);
      expect(details[0].questionText, 'جودة الشرح العملي');
      expect(details[0].ratingValue, 5);
      expect(details[1].questionText, 'ملاحظاتك لتطوير الدورة');
      expect(details[1].displayValue, 'ممتاز ومفيد جداً');
      expect(details[2].questionId, 'extra_note');
      expect(details[2].isKnownQuestion, isFalse);
    });
  });

  group('SurveysScreen UI', () {
    late _FakeSurveysRepository repo;
    late List<CourseModel> courses;
    late List<Map<String, dynamic>> cohorts;

    setUp(() {
      courses = [
        CourseModel(
          id: 'crs-1',
          name: 'دبلوم الزراعة',
          totalSessions: 12,
          price: 1000,
          isActive: true,
          createdAt: DateTime(2026, 12, 1),
        ),
      ];
      cohorts = [
        {
          'id': 'coh-1',
          'name': 'الفوج الأول',
          'course_id': 'crs-1',
          'course_name': 'دبلوم الزراعة',
          'price': 1000.0,
        },
      ];
      repo = _FakeSurveysRepository(
        templates: [
          SurveyTemplate(
            id: 'tmpl-1',
            title: 'استبيان الفوج الأول',
            questions: const [
              {'id': 'q1', 'text': 'ما تقييمك للمدرب؟', 'type': 'rating'},
              {'id': 'q2', 'text': 'اقتراحاتك', 'type': 'text'},
            ],
            triggerAfterSessions: null,
            targetType: SurveyTargetType.cohort,
            targetCohortId: 'coh-1',
            targetCohortName: 'الفوج الأول',
            targetCohortCourseName: 'دبلوم الزراعة',
            isActive: true,
            createdAt: DateTime(2026, 12, 5),
          ),
        ],
        dispatches: [
          SurveyDispatch(
            id: 'disp-1',
            enrollmentId: 'enr-1',
            templateId: 'tmpl-1',
            templateTitle: 'استبيان الفوج الأول',
            templateQuestions: const [
              SurveyQuestion(
                id: 'q1',
                text: 'ما تقييمك للمدرب؟',
                type: 'rating',
                required: true,
              ),
              SurveyQuestion(
                id: 'q2',
                text: 'اقتراحاتك',
                type: 'text',
                required: false,
              ),
            ],
            traineeName: 'سارة علي',
            courseName: 'دبلوم الزراعة',
            cohortName: 'الفوج الأول',
            status: 'answered',
            dispatchedAt: DateTime(2026, 12, 5, 10),
            submittedAt: DateTime(2026, 12, 6, 14, 15),
            answers: const {
              'q1': 5,
              'q2': 'التنظيم ممتاز',
            },
          ),
          SurveyDispatch(
            id: 'disp-2',
            enrollmentId: 'enr-2',
            templateId: 'tmpl-1',
            templateTitle: 'استبيان الفوج الأول',
            traineeName: 'محمد حسن',
            courseName: 'دبلوم الزراعة',
            cohortName: 'الفوج الأول',
            status: 'pending',
            dispatchedAt: DateTime(2026, 12, 6, 9, 0),
          ),
        ],
      );
    });

    Future<void> pumpSurveys(WidgetTester tester) async {
      tester.view.physicalSize = const Size(1400, 1000);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            surveysRepositoryProvider.overrideWithValue(repo),
            surveyTemplatesProvider.overrideWith((_) => repo.getTemplates()),
            surveyDispatchesProvider.overrideWith((_) => repo.getDispatches()),
            coursesProvider.overrideWith((_) async => courses),
            allActiveCohortsProvider.overrideWith((_) async => cohorts),
          ],
          child: const MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: SurveysScreen(),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('shows targeting badge and dispatches to template target',
        (tester) async {
      await pumpSurveys(tester);

      expect(find.text('استبيان الفوج الأول'), findsOneWidget);
      expect(find.text('فوج: الفوج الأول (دبلوم الزراعة)'), findsOneWidget);
      expect(find.text('إرسال يدوي فقط'), findsOneWidget);
      expect(find.text('1. ما تقييمك للمدرب؟'), findsOneWidget);
      expect(find.text('2. اقتراحاتك'), findsOneWidget);

      await tester.tap(find.text('إرسال الآن'));
      await tester.pumpAndSettle();

      // Dispatch confirmation dialog also previews template questions before sending.
      expect(find.text('محتوى الاستبيان'), findsOneWidget);
      expect(find.text('1. ما تقييمك للمدرب؟'), findsNWidgets(2));

      await tester.tap(find.text('تأكيد الإرسال'));
      await tester.pumpAndSettle();

      expect(repo.lastDispatchedTemplateId, 'tmpl-1');
      expect(repo.lastDispatchedTargetType, SurveyTargetType.cohort);
      expect(repo.lastDispatchedCohortId, 'coh-1');
      expect(find.textContaining('تم إرسال الاستبيان إلى 12 متدرب'), findsOneWidget);
    });

    testWidgets('creates manual course-targeted template from dialog',
        (tester) async {
      await pumpSurveys(tester);

      await tester.tap(find.text('استبيان جديد'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.widgetWithText(TextField, 'عنوان الاستبيان *'),
        'استبيان الزراعة التخصصي',
      );
      await tester.tap(find.text('دورة محددة'));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(DropdownButtonFormField<String>));
      await tester.pumpAndSettle();
      await tester.tap(find.text('دبلوم الزراعة').last);
      await tester.pumpAndSettle();

      await tester.tap(find.text('إضافة سؤال'));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byWidgetPredicate(
          (w) => w is TextField && w.decoration?.hintText == 'نص السؤال 1',
        ),
        'هل المحاور واضحة؟',
      );

      await tester.tap(find.text('إنشاء'));
      await tester.pumpAndSettle();

      expect(repo.lastAddedTitle, 'استبيان الزراعة التخصصي');
      expect(repo.lastAddedTargetType, SurveyTargetType.course);
      expect(repo.lastAddedCourseId, 'crs-1');
      expect(repo.lastAddedTrigger, isNull);
      expect(repo.lastAddedQuestions, [
        {
          'id': 'q1',
          'text': 'هل المحاور واضحة؟',
          'type': 'rating',
          'required': true,
        },
      ]);
    });

    testWidgets('renders full question texts and stars in Responses tab with filters',
        (tester) async {
      await pumpSurveys(tester);

      await tester.tap(find.text('الردود'));
      await tester.pumpAndSettle();

      expect(find.text('سارة علي'), findsOneWidget);
      expect(find.text('محمد حسن'), findsOneWidget);
      expect(find.text('دبلوم الزراعة — الفوج الأول'), findsNWidgets(2));
      expect(find.text('1. ما تقييمك للمدرب؟'), findsOneWidget);
      expect(find.text('5 / 5'), findsOneWidget);
      expect(find.text('2. اقتراحاتك'), findsOneWidget);
      expect(find.text('التنظيم ممتاز'), findsOneWidget);

      await tester.tap(find.text('تمت الإجابة').first);
      await tester.pumpAndSettle();

      expect(find.text('سارة علي'), findsOneWidget);
      expect(find.text('محمد حسن'), findsNothing);
    });
  });
}
