import 'package:admin_dashboard/features/users/data/users_repository.dart';
import 'package:admin_dashboard/features/users/presentation/users_screen.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeUsersRepository implements UsersRepository {
  List<Map<String, dynamic>> users;
  Map<String, dynamic>? lastNonLoginAdded;
  Map<String, dynamic>? lastProfileUpdated;
  Map<String, dynamic>? lastRoleUpdate;
  Map<String, dynamic>? lastStatusToggle;

  _FakeUsersRepository(this.users);

  @override
  Future<List<Map<String, dynamic>>> getUsers() async => users;

  @override
  Future<void> addNonLoginProfile({
    required String fullName,
    required String phone,
    required String role,
  }) async {
    lastNonLoginAdded = {
      'fullName': fullName,
      'phone': phone,
      'role': role,
    };
  }

  @override
  Future<void> addUser({
    required String fullName,
    required String email,
    required String phone,
    required String password,
    required String role,
  }) async {
    if (UsersRepository.nonLoginRoles.contains(role)) {
      await addNonLoginProfile(fullName: fullName, phone: phone, role: role);
    }
  }

  @override
  Future<void> updateProfile({
    required String userId,
    required String fullName,
    required String phone,
  }) async {
    lastProfileUpdated = {
      'userId': userId,
      'fullName': fullName,
      'phone': phone,
    };
  }

  @override
  Future<void> updateUserRole(
    String userId,
    String role, {
    bool hasLogin = true,
  }) async {
    lastRoleUpdate = {
      'userId': userId,
      'role': role,
      'hasLogin': hasLogin,
    };
  }

  @override
  Future<void> toggleUserStatus(
    String userId,
    bool isActive, {
    bool hasLogin = true,
  }) async {
    lastStatusToggle = {
      'userId': userId,
      'isActive': isActive,
      'hasLogin': hasLogin,
    };
  }

  @override
  Future<void> resetUserPassword(String userId, String newPassword) async {}
}

List<Map<String, dynamic>> _sampleUsers() => [
      {
        'id': 'u-admin',
        'full_name': 'مدير المركز',
        'email': 'admin@taj.test',
        'phone': '0911000001',
        'role': 'admin',
        'has_login': true,
        'is_active': true,
        'created_at': '2026-11-01T10:00:00Z',
      },
      {
        'id': 'u-rec',
        'full_name': 'موظفة الاستقبال',
        'email': 'rec@taj.test',
        'phone': '0911000002',
        'role': 'reception',
        'has_login': true,
        'is_active': true,
        'created_at': '2026-11-02T10:00:00Z',
      },
      {
        'id': 'u-tr',
        'full_name': 'د. سامي المدرب',
        'email': null,
        'phone': '0911000003',
        'role': 'trainer',
        'has_login': false,
        'is_active': true,
        'created_at': '2026-11-03T10:00:00Z',
      },
      {
        'id': 'u-st',
        'full_name': 'محمود الكادر',
        'email': null,
        'phone': '0911000004',
        'role': 'staff',
        'has_login': false,
        'is_active': true,
        'created_at': '2026-11-04T10:00:00Z',
      },
    ];

Future<void> _pumpUsersScreen(
  WidgetTester tester,
  _FakeUsersRepository repo,
) async {
  await tester.binding.setSurfaceSize(const Size(1280, 900));
  addTearDown(() => tester.binding.setSurfaceSize(null));

  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        usersRepositoryProvider.overrideWithValue(repo),
      ],
      child: const MaterialApp(
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: UsersScreen(),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  group('UsersScreen (Trainers & Staff Profiles)', () {
    testWidgets('shows role filter chips with counts and filters list',
        (tester) async {
      final repo = _FakeUsersRepository(_sampleUsers());
      await _pumpUsersScreen(tester, repo);

      expect(find.text('المستخدمون والكادر'), findsOneWidget);
      expect(find.text('الكل (4)'), findsOneWidget);
      expect(find.text('الإدارة والاستقبال (2)'), findsOneWidget);
      expect(find.text('المدربون (1)'), findsOneWidget);
      expect(find.text('موظفو الكادر (1)'), findsOneWidget);

      await tester.tap(find.text('المدربون (1)'));
      await tester.pumpAndSettle();
      expect(find.text('د. سامي المدرب'), findsOneWidget);
      expect(find.text('موظفة الاستقبال'), findsNothing);
      expect(find.text('محمود الكادر'), findsNothing);

      await tester.tap(find.text('موظفو الكادر (1)'));
      await tester.pumpAndSettle();
      expect(find.text('محمود الكادر'), findsOneWidget);
      expect(find.text('د. سامي المدرب'), findsNothing);
    });

    testWidgets(
        'non-login cards hide password reset and show profile badge',
        (tester) async {
      final repo = _FakeUsersRepository(_sampleUsers());
      await _pumpUsersScreen(tester, repo);

      // Two login users (admin + reception) have lock_reset; the two non-login
      // profiles do not.
      expect(find.byIcon(Icons.lock_reset), findsNWidgets(2));
      expect(find.byIcon(Icons.edit_outlined), findsNWidgets(4));
      expect(find.text('ملف تعريفي (بدون حساب دخول)'), findsNWidgets(2));
    });

    testWidgets(
        'add member dialog defaults to non-login trainer and hides email/password until login role selected',
        (tester) async {
      final repo = _FakeUsersRepository(_sampleUsers());
      await _pumpUsersScreen(tester, repo);

      await tester.tap(find.text('إضافة عضو'));
      await tester.pumpAndSettle();

      expect(find.text('إضافة عضو / مستخدم جديد'), findsOneWidget);
      expect(find.text('البريد الإلكتروني *'), findsNothing);
      expect(find.text('كلمة المرور *'), findsNothing);

      await tester.enterText(
        find.widgetWithText(TextField, 'الاسم الكامل *'),
        'د. طارق الجديد',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'رقم الهاتف'),
        '0999888777',
      );
      await tester.tap(find.text('إضافة'));
      await tester.pumpAndSettle();

      expect(repo.lastNonLoginAdded, {
        'fullName': 'د. طارق الجديد',
        'phone': '0999888777',
        'role': 'trainer',
      });

      // Re-open dialog and verify switching to a login role reveals email & password.
      await tester.tap(find.text('إضافة عضو'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('مدرب (ملف بدون حساب دخول)'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('استقبال (حساب دخول)').last);
      await tester.pumpAndSettle();

      expect(find.text('البريد الإلكتروني *'), findsOneWidget);
      expect(find.text('كلمة المرور *'), findsOneWidget);
    });

    testWidgets('edit profile dialog saves updated fullName and phone',
        (tester) async {
      final repo = _FakeUsersRepository([_sampleUsers()[2]]);
      await _pumpUsersScreen(tester, repo);

      await tester.tap(find.byIcon(Icons.edit_outlined));
      await tester.pumpAndSettle();

      expect(find.text('تعديل البيانات'), findsOneWidget);

      await tester.enterText(
        find.widgetWithText(TextField, 'الاسم الكامل *'),
        'د. سامي المحدّث',
      );
      await tester.enterText(
        find.widgetWithText(TextField, 'رقم الهاتف'),
        '0955443322',
      );
      await tester.tap(find.text('حفظ'));
      await tester.pumpAndSettle();

      expect(repo.lastProfileUpdated, {
        'userId': 'u-tr',
        'fullName': 'د. سامي المحدّث',
        'phone': '0955443322',
      });
    });
  });
}
