import 'package:admin_dashboard/features/users/data/users_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('UsersRepository.resetUserPassword (#40.1)', () {
    test('invokes manage-user with reset_password payload', () async {
      String? functionName;
      Map<String, dynamic>? body;

      final repo = UsersRepository(invoke: (name, payload) async {
        functionName = name;
        body = payload;
        return {'success': true};
      });

      await repo.resetUserPassword('user-1', 'Taj@123456');

      expect(functionName, 'manage-user');
      expect(body, {
        'action': 'reset_password',
        'user_id': 'user-1',
        'new_password': 'Taj@123456',
      });
    });

    test('surfaces the Edge Function Arabic error', () async {
      final repo = UsersRepository(
        invoke: (_, __) async => {'error': 'يمكن للاستقبال إعادة تعيين كلمات مرور المتدربين فقط'},
      );

      expect(
        () => repo.resetUserPassword('user-1', 'Taj@123456'),
        throwsA(predicate(
            (e) => e.toString().contains('يمكن للاستقبال إعادة تعيين'))),
      );
    });
  });

  group('UsersRepository role & login guardrails', () {
    test('updateUserRole rejects admin/reception when hasLogin is false',
        () async {
      var invoked = false;
      final repo = UsersRepository(invoke: (_, __) async {
        invoked = true;
        return {};
      });

      await expectLater(
        () => repo.updateUserRole('u-1', 'admin', hasLogin: false),
        throwsA(predicate(
            (e) => e.toString().contains('لا يمكن تحويل ملف بدون حساب دخول'))),
      );
      await expectLater(
        () => repo.updateUserRole('u-1', 'reception', hasLogin: false),
        throwsA(isA<Exception>()),
      );
      expect(invoked, isFalse);
    });

    test('updateUserRole rejects trainer/staff when hasLogin is true',
        () async {
      var invoked = false;
      final repo = UsersRepository(invoke: (_, __) async {
        invoked = true;
        return {};
      });

      await expectLater(
        () => repo.updateUserRole('u-1', 'trainer', hasLogin: true),
        throwsA(predicate(
            (e) => e.toString().contains('تقتصر على المدير والاستقبال'))),
      );
      await expectLater(
        () => repo.updateUserRole('u-1', 'staff', hasLogin: true),
        throwsA(isA<Exception>()),
      );
      expect(invoked, isFalse);
    });

    test('updateUserRole invokes manage-user for login roles', () async {
      String? fn;
      Map<String, dynamic>? payload;
      final repo = UsersRepository(invoke: (name, body) async {
        fn = name;
        payload = body;
        return {'success': true};
      });

      await repo.updateUserRole('u-2', 'admin', hasLogin: true);

      expect(fn, 'manage-user');
      expect(payload, {
        'action': 'set_role',
        'user_id': 'u-2',
        'role': 'admin',
      });
    });

    test('toggleUserStatus invokes manage-user when hasLogin is true',
        () async {
      String? fn;
      Map<String, dynamic>? payload;
      final repo = UsersRepository(invoke: (name, body) async {
        fn = name;
        payload = body;
        return {'success': true};
      });

      await repo.toggleUserStatus('u-3', false, hasLogin: true);

      expect(fn, 'manage-user');
      expect(payload, {
        'action': 'set_active',
        'user_id': 'u-3',
        'is_active': false,
      });
    });

    test('addNonLoginProfile rejects login roles', () async {
      final repo = UsersRepository(invoke: (_, __) async => {});

      await expectLater(
        () => repo.addNonLoginProfile(
          fullName: 'مستخدم إداري',
          phone: '0911111111',
          role: 'admin',
        ),
        throwsA(predicate((e) => e.toString().contains('نوع الملف غير صالح'))),
      );
      await expectLater(
        () => repo.addNonLoginProfile(
          fullName: 'موظف استقبال',
          phone: '0911111111',
          role: 'reception',
        ),
        throwsA(isA<Exception>()),
      );
    });
  });
}
