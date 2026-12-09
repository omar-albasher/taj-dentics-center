import 'package:admin_dashboard/features/compensation/data/compensation_repository.dart';
import 'package:admin_dashboard/features/compensation/domain/compensation_models.dart';
import 'package:admin_dashboard/features/courses/data/courses_repository.dart';
import 'package:admin_dashboard/features/courses/domain/cohort_model.dart';
import 'package:admin_dashboard/features/courses/domain/cohort_seat_status.dart';
import 'package:admin_dashboard/features/courses/domain/course_model.dart';
import 'package:admin_dashboard/features/courses/domain/waitlist_entry_model.dart';
import 'package:admin_dashboard/features/courses/presentation/course_detail_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeCoursesRepository implements CoursesRepository {
  final CourseModel course;
  final List<CohortModel> cohorts;
  String? lastAssignedCohortId;
  String? lastAssignedTrainerId;

  _FakeCoursesRepository({
    required this.course,
    required this.cohorts,
  });

  @override
  Future<CourseModel?> getCourseById(String id) async => course;

  @override
  Future<List<CohortModel>> getCohortsByCourse(String courseId) async =>
      cohorts;

  @override
  Future<List<CohortSeatStatus>> getCohortSeatStatus({String? courseId}) async =>
      const [];

  @override
  Future<void> assignCohortTrainer({
    required String cohortId,
    required String trainerId,
  }) async {
    lastAssignedCohortId = cohortId;
    lastAssignedTrainerId = trainerId;
  }

  @override
  Future<List<CourseModel>> getCourses() async => [course];

  @override
  Future<List<Map<String, dynamic>>> getAllActiveCohorts() async => const [];

  @override
  Future<void> addCourse({
    required String name,
    required int totalSessions,
    required double price,
    String? description,
  }) async {}

  @override
  Future<void> addCohort({
    required String courseId,
    required String name,
    required String trainerId,
    DateTime? startsAt,
    int? capacity,
  }) async {}

  @override
  Future<void> updateCohortCapacity({
    required String cohortId,
    required int? capacity,
  }) async {}

  @override
  Future<void> updateCourse({
    required String id,
    required String name,
    required int totalSessions,
    required double price,
    String? description,
    required bool isActive,
  }) async {}

  @override
  Future<List<WaitlistEntryModel>> getActiveWaitlist(String cohortId) async =>
      const [];

  @override
  Future<Map<String, dynamic>> joinWaitlist({
    required String cohortId,
    String? traineeId,
  }) async =>
      const {};

  @override
  Future<Map<String, dynamic>> cancelWaitlist(String waitlistId) async =>
      const {};

  @override
  Future<Map<String, dynamic>> promoteWaitlist({
    required String waitlistId,
    required double totalDue,
    double discountAmount = 0,
    String currency = 'SYP',
    String? referralCode,
    double referralDiscountAmount = 0,
  }) async =>
      const {};

  @override
  Future<void> enrollTrainee({
    required String traineeId,
    required String cohortId,
    required double totalDue,
    required double discountAmount,
    required String currency,
    String? referralCode,
    double referralDiscountAmount = 0,
  }) async {}

  @override
  Future<List<Map<String, dynamic>>> getCohortEnrollments(
          String cohortId) async =>
      const [];

  @override
  Future<Map<String, dynamic>> shiftCohortSessions({
    required String cohortId,
    required DateTime newStartDate,
  }) async =>
      const {};
}

void main() {
  group('CompensationUser & CohortModel trainer parsing', () {
    test('CompensationUser.roleAr translates staff and trainer properly', () {
      expect(
        const CompensationUser(
                id: '1', fullName: 'موظف', role: 'staff', isActive: true)
            .roleAr,
        'موظف كادر',
      );
      expect(
        const CompensationUser(
                id: '2', fullName: 'مدرب', role: 'trainer', isActive: true)
            .roleAr,
        'مدرب',
      );
      expect(
        const CompensationUser(
                id: '3', fullName: 'استقبال', role: 'reception', isActive: true)
            .roleAr,
        'استقبال',
      );
      expect(
        const CompensationUser(
                id: '4', fullName: 'مدير', role: 'admin', isActive: true)
            .roleAr,
        'إدارة',
      );
    });

    test('CohortModel.fromMap reads nested trainer full_name safely', () {
      final withTrainer = CohortModel.fromMap({
        'id': 'coh-1',
        'course_id': 'crs-1',
        'trainer_id': 'tr-1',
        'name': 'الفوج الصباحي',
        'is_active': true,
        'courses': {'name': 'دورة الزراعة'},
        'users': {'full_name': 'د. خالد'},
      });

      expect(withTrainer.trainerName, 'د. خالد');
      expect(withTrainer.courseName, 'دورة الزراعة');

      final withoutTrainerObj = CohortModel.fromMap({
        'id': 'coh-2',
        'course_id': 'crs-1',
        'trainer_id': 'tr-2',
        'name': 'الفوج المسائي',
        'is_active': true,
      });

      expect(withoutTrainerObj.trainerName, '');
    });
  });

  group('CourseDetailScreen cohort trainer assignment', () {
    testWidgets('shows assigned trainer name and reassigns cohort trainer',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(1280, 900));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      final course = CourseModel(
        id: 'crs-1',
        name: 'كورس التعويضات السنية',
        totalSessions: 10,
        price: 1500000,
        isActive: true,
        createdAt: DateTime(2026, 11, 1),
      );
      const cohort = CohortModel(
        id: 'coh-1',
        courseId: 'crs-1',
        courseName: 'كورس التعويضات السنية',
        trainerId: 'tr-1',
        trainerName: 'د. أحمد الأول',
        name: 'الفوج الأول',
        isActive: true,
      );
      final fakeRepo = _FakeCoursesRepository(
        course: course,
        cohorts: const [cohort],
      );
      const trainers = [
        CompensationUser(
          id: 'tr-1',
          fullName: 'د. أحمد الأول',
          role: 'trainer',
          isActive: true,
        ),
        CompensationUser(
          id: 'tr-2',
          fullName: 'د. مازن الثاني',
          role: 'trainer',
          isActive: true,
        ),
      ];

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            coursesRepositoryProvider.overrideWithValue(fakeRepo),
            compensationTrainersProvider
                .overrideWith((_) async => trainers),
          ],
          child: MaterialApp(
            home: Directionality(
              textDirection: TextDirection.rtl,
              child: CourseDetailScreen(
                courseId: course.id,
                course: course,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('المدرب: د. أحمد الأول'), findsOneWidget);
      expect(find.text('المدرب'), findsOneWidget);

      await tester.tap(find.text('المدرب'));
      await tester.pumpAndSettle();

      expect(find.text('تعيين المدرب — الفوج الأول'), findsOneWidget);

      await tester.tap(find.text('د. أحمد الأول').last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('د. مازن الثاني').last);
      await tester.pumpAndSettle();

      await tester.tap(find.text('حفظ'));
      await tester.pumpAndSettle();

      expect(fakeRepo.lastAssignedCohortId, 'coh-1');
      expect(fakeRepo.lastAssignedTrainerId, 'tr-2');
      expect(find.text('تم تعيين مدرب المجموعة بنجاح ✓'), findsOneWidget);
    });
  });
}
