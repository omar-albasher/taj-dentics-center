import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../core/utils/edge_function_invoke.dart';

class UsersRepository {
  UsersRepository({
    EdgeFunctionInvoke? invoke,
    SupabaseClient? client,
  })  : _invoke = invoke ?? defaultEdgeFunctionInvoke,
        _injectedClient = client;

  final EdgeFunctionInvoke _invoke;
  final SupabaseClient? _injectedClient;
  SupabaseClient get _client => _injectedClient ?? Supabase.instance.client;

  static const loginRoles = {'admin', 'reception'};
  static const nonLoginRoles = {'trainer', 'staff'};

  Future<List<Map<String, dynamic>>> getUsers() async {
    final response = await _client
        .from('users')
        .select()
        .inFilter('role', ['admin', 'reception', 'trainer', 'staff'])
        .order('created_at', ascending: false);
    return List<Map<String, dynamic>>.from(response);
  }

  Future<void> toggleUserStatus(
    String userId,
    bool isActive, {
    bool hasLogin = true,
  }) async {
    if (!hasLogin) {
      await _client
          .from('users')
          .update({'is_active': isActive}).eq('id', userId);
      return;
    }

    await _invokeManageUser({
      'action': 'set_active',
      'user_id': userId,
      'is_active': isActive,
    });
  }

  Future<void> updateUserRole(
    String userId,
    String role, {
    bool hasLogin = true,
  }) async {
    if (!hasLogin) {
      if (!nonLoginRoles.contains(role)) {
        throw Exception('لا يمكن تحويل ملف بدون حساب دخول إلى دور إداري');
      }
      await _client.from('users').update({'role': role}).eq('id', userId);
      return;
    }

    if (!loginRoles.contains(role)) {
      throw Exception('الأدوار الإدارية تقتصر على المدير والاستقبال');
    }

    await _invokeManageUser({
      'action': 'set_role',
      'user_id': userId,
      'role': role,
    });
  }

  Future<void> resetUserPassword(String userId, String newPassword) async {
    await _invokeManageUser({
      'action': 'reset_password',
      'user_id': userId,
      'new_password': newPassword,
    });
  }

  // Role/activation/password changes must go through the Edge Function: it also
  // bans or unbans the auth account and flags the forced password change.
  Future<void> _invokeManageUser(Map<String, dynamic> body) async {
    try {
      final data = await _invoke('manage-user', body);
      if (data is Map && data['error'] != null) {
        throw Exception(data['error']);
      }
    } on FunctionException catch (e) {
      final details = e.details;
      if (details is Map && details['error'] != null) {
        throw Exception(details['error']);
      }
      rethrow;
    }
  }

  Future<void> addUser({
    required String fullName,
    required String email,
    required String phone,
    required String password,
    required String role,
  }) async {
    if (nonLoginRoles.contains(role)) {
      await addNonLoginProfile(
        fullName: fullName,
        phone: phone,
        role: role,
      );
      return;
    }

    final response = await _client.functions.invoke(
      'create-trainee',
      body: {
        'full_name': fullName,
        'email': email,
        'phone': phone,
        'password': password,
        'role': role,
      },
    );

    final data = response.data;
    if (data is Map && data['error'] != null) {
      throw Exception(data['error']);
    }
  }

  Future<void> addNonLoginProfile({
    required String fullName,
    required String phone,
    required String role,
  }) async {
    if (!nonLoginRoles.contains(role)) {
      throw Exception('نوع الملف غير صالح');
    }

    final trimmedPhone = phone.trim();
    await _client.from('users').insert({
      'full_name': fullName.trim(),
      'phone': trimmedPhone.isEmpty ? null : trimmedPhone,
      'role': role,
      'has_login': false,
      'email': null,
      'is_active': true,
      'must_change_password': false,
      'created_by': _client.auth.currentUser?.id,
    });
  }

  Future<void> updateProfile({
    required String userId,
    required String fullName,
    required String phone,
  }) async {
    final trimmedPhone = phone.trim();
    await _client.from('users').update({
      'full_name': fullName.trim(),
      'phone': trimmedPhone.isEmpty ? null : trimmedPhone,
    }).eq('id', userId);
  }
}

final usersRepositoryProvider = Provider((_) => UsersRepository());

final usersProvider = FutureProvider<List<Map<String, dynamic>>>((ref) {
  return ref.watch(usersRepositoryProvider).getUsers();
});
