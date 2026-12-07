import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../domain/survey_model.dart';

class SurveysRepository {
  final SupabaseClient? _injectedClient;

  SurveysRepository({SupabaseClient? client}) : _injectedClient = client;

  SupabaseClient get _client => _injectedClient ?? Supabase.instance.client;

  Future<List<SurveyTemplate>> getTemplates() async {
    final response = await _client.from('survey_templates').select('''
          *,
          courses!survey_templates_target_course_id_fkey(name),
          cohorts!survey_templates_target_cohort_id_fkey(
            name,
            courses!cohorts_course_id_fkey(name)
          )
        ''').order('created_at', ascending: false);
    return (response as List)
        .map((e) => SurveyTemplate.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  Future<void> addTemplate({
    required String title,
    required List<Map<String, dynamic>> questions,
    int? triggerAfterSessions,
    SurveyTargetType targetType = SurveyTargetType.all,
    String? targetCourseId,
    String? targetCohortId,
  }) async {
    await _client.from('survey_templates').insert({
      'title': title,
      'questions': questions,
      'trigger_after_sessions': triggerAfterSessions,
      'target_type': targetType.dbValue,
      'target_course_id':
          targetType == SurveyTargetType.course ? targetCourseId : null,
      'target_cohort_id':
          targetType == SurveyTargetType.cohort ? targetCohortId : null,
      'created_by': _client.auth.currentUser!.id,
    });
  }

  Future<void> toggleTemplate(String id, bool isActive) async {
    await _client
        .from('survey_templates')
        .update({'is_active': isActive}).eq('id', id);
  }

  Future<List<SurveyDispatch>> getDispatches() async {
    final response = await _client.from('survey_dispatches').select('''
          *,
          survey_templates(title, questions),
          enrollments!survey_dispatches_enrollment_id_fkey(
            trainees!enrollments_trainee_id_fkey(
              users!trainees_user_id_fkey(full_name)
            ),
            cohorts!enrollments_cohort_id_fkey(
              name,
              courses!cohorts_course_id_fkey(name)
            )
          ),
          survey_responses(answers, submitted_at)
        ''').order('dispatched_at', ascending: false);
    return (response as List)
        .map((e) => SurveyDispatch.fromMap(Map<String, dynamic>.from(e as Map)))
        .toList();
  }

  /// يرسل استبياناً إلى الفئة المستهدفة المحددة (أو استهداف القالب الافتراضي).
  Future<int> dispatchSurvey({
    required String templateId,
    SurveyTargetType? targetType,
    String? targetCourseId,
    String? targetCohortId,
  }) async {
    final response = await _client.rpc(
      'dispatch_survey',
      params: {
        'p_template_id': templateId,
        'p_target_type': targetType?.dbValue,
        'p_target_course_id':
            targetType == SurveyTargetType.course ? targetCourseId : null,
        'p_target_cohort_id':
            targetType == SurveyTargetType.cohort ? targetCohortId : null,
      },
    );
    return (response as num?)?.toInt() ?? 0;
  }

  Future<int> sendSurveyToAll(String templateId) {
    return dispatchSurvey(templateId: templateId);
  }

  Future<Map<String, dynamic>> getSurveyStats(String templateId) async {
    final response = await _client
        .from('survey_statistics')
        .select()
        .eq('survey_title', templateId)
        .maybeSingle();
    return response ?? {};
  }
}

final surveysRepositoryProvider = Provider((_) => SurveysRepository());

final surveyTemplatesProvider = FutureProvider<List<SurveyTemplate>>((ref) {
  return ref.watch(surveysRepositoryProvider).getTemplates();
});

final surveyDispatchesProvider = FutureProvider<List<SurveyDispatch>>((ref) {
  return ref.watch(surveysRepositoryProvider).getDispatches();
});
