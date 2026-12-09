import 'dart:ui' as ui;

import 'package:admin_dashboard/core/widgets/app_error_widget.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/utils/app_error_handler.dart';
import '../../../core/utils/app_formatters.dart';
import '../../../core/utils/responsive.dart';
import '../../../core/widgets/reset_password_dialog.dart';
import '../../compensation/data/compensation_repository.dart';
import '../data/users_repository.dart';

enum _UserFilter { all, loginStaff, trainers, nonLoginStaff }

class UsersScreen extends ConsumerStatefulWidget {
  const UsersScreen({super.key});

  @override
  ConsumerState<UsersScreen> createState() => _UsersScreenState();
}

class _UsersScreenState extends ConsumerState<UsersScreen> {
  _UserFilter _filter = _UserFilter.all;

  void _invalidateRelatedProviders() {
    ref.invalidate(usersProvider);
    ref.invalidate(compensationTrainersProvider);
    ref.invalidate(compensationStaffProvider);
  }

  List<Map<String, dynamic>> _applyFilter(List<Map<String, dynamic>> users) {
    switch (_filter) {
      case _UserFilter.all:
        return users;
      case _UserFilter.loginStaff:
        return users
            .where((u) => u['role'] == 'admin' || u['role'] == 'reception')
            .toList();
      case _UserFilter.trainers:
        return users.where((u) => u['role'] == 'trainer').toList();
      case _UserFilter.nonLoginStaff:
        return users.where((u) => u['role'] == 'staff').toList();
    }
  }

  @override
  Widget build(BuildContext context) {
    final usersAsync = ref.watch(usersProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      body: Padding(
        padding: EdgeInsets.all(Responsive.spacing(context, 24)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'المستخدمون والكادر',
                  style: TextStyle(
                    fontSize: Responsive.fontSize(context, 28),
                    fontWeight: FontWeight.w900,
                    color: AppColors.gold,
                    fontFamily: 'Cairo',
                  ),
                ),
                const Spacer(),
                ElevatedButton.icon(
                  onPressed: () => _showAddUserDialog(context),
                  icon: const Icon(Icons.person_add),
                  label: const Text(
                    'إضافة عضو',
                    style: TextStyle(fontFamily: 'Cairo'),
                  ),
                ),
              ],
            ),
            SizedBox(height: Responsive.spacing(context, 16)),
            Expanded(
              child: usersAsync.when(
                loading: () => const Center(
                  child: CircularProgressIndicator(color: AppColors.gold),
                ),
                error: (e, _) => AppErrorWidget(
                  message: AppErrorHandler.friendlyMessage(e),
                  onRetry: () => ref.invalidate(usersProvider),
                ),
                data: (users) {
                  final loginCount = users
                      .where((u) =>
                          u['role'] == 'admin' || u['role'] == 'reception')
                      .length;
                  final trainersCount =
                      users.where((u) => u['role'] == 'trainer').length;
                  final staffCount =
                      users.where((u) => u['role'] == 'staff').length;
                  final filtered = _applyFilter(users);

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          ChoiceChip(
                            label: Text(
                              'الكل (${users.length})',
                              style: const TextStyle(fontFamily: 'Cairo'),
                            ),
                            selected: _filter == _UserFilter.all,
                            onSelected: (_) =>
                                setState(() => _filter = _UserFilter.all),
                          ),
                          ChoiceChip(
                            label: Text(
                              'الإدارة والاستقبال ($loginCount)',
                              style: const TextStyle(fontFamily: 'Cairo'),
                            ),
                            selected: _filter == _UserFilter.loginStaff,
                            onSelected: (_) => setState(
                                () => _filter = _UserFilter.loginStaff),
                          ),
                          ChoiceChip(
                            label: Text(
                              'المدربون ($trainersCount)',
                              style: const TextStyle(fontFamily: 'Cairo'),
                            ),
                            selected: _filter == _UserFilter.trainers,
                            onSelected: (_) =>
                                setState(() => _filter = _UserFilter.trainers),
                          ),
                          ChoiceChip(
                            label: Text(
                              'موظفو الكادر ($staffCount)',
                              style: const TextStyle(fontFamily: 'Cairo'),
                            ),
                            selected: _filter == _UserFilter.nonLoginStaff,
                            onSelected: (_) => setState(
                                () => _filter = _UserFilter.nonLoginStaff),
                          ),
                        ],
                      ),
                      SizedBox(height: Responsive.spacing(context, 16)),
                      Expanded(
                        child: filtered.isEmpty
                            ? Center(
                                child: Text(
                                  users.isEmpty
                                      ? 'لا يوجد أعضاء بعد'
                                      : 'لا توجد عناصر مطابقة لهذا التصنيف',
                                  style: TextStyle(
                                    color: AppColors.textSecondary,
                                    fontFamily: 'Cairo',
                                    fontSize: Responsive.fontSize(context, 16),
                                  ),
                                ),
                              )
                            : ListView.separated(
                                itemCount: filtered.length,
                                separatorBuilder: (_, __) => SizedBox(
                                    height: Responsive.spacing(context, 8)),
                                itemBuilder: (context, index) {
                                  final u = filtered[index];
                                  final hasLogin = u['has_login'] != false;
                                  return _UserCard(
                                    user: u,
                                    onToggle: (isActive) async {
                                      await ref
                                          .read(usersRepositoryProvider)
                                          .toggleUserStatus(
                                            u['id'],
                                            isActive,
                                            hasLogin: hasLogin,
                                          );
                                      _invalidateRelatedProviders();
                                    },
                                    onRoleChange: (role) async {
                                      await ref
                                          .read(usersRepositoryProvider)
                                          .updateUserRole(
                                            u['id'],
                                            role,
                                            hasLogin: hasLogin,
                                          );
                                      _invalidateRelatedProviders();
                                    },
                                    onResetPassword: (password) => ref
                                        .read(usersRepositoryProvider)
                                        .resetUserPassword(u['id'], password),
                                    onEditProfile: (fullName, phone) async {
                                      await ref
                                          .read(usersRepositoryProvider)
                                          .updateProfile(
                                            userId: u['id'],
                                            fullName: fullName,
                                            phone: phone,
                                          );
                                      _invalidateRelatedProviders();
                                    },
                                  );
                                },
                              ),
                      ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddUserDialog(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (_) => _AddUserDialog(
        onAdded: _invalidateRelatedProviders,
      ),
    );
  }
}

class _UserCard extends StatefulWidget {
  final Map<String, dynamic> user;
  final Future<void> Function(bool) onToggle;
  final Future<void> Function(String) onRoleChange;
  final Future<void> Function(String) onResetPassword;
  final Future<void> Function(String fullName, String phone) onEditProfile;

  const _UserCard({
    required this.user,
    required this.onToggle,
    required this.onRoleChange,
    required this.onResetPassword,
    required this.onEditProfile,
  });

  @override
  State<_UserCard> createState() => _UserCardState();
}

class _UserCardState extends State<_UserCard> {
  bool _isLoading = false;

  Future<void> _handleAction(Future<void> Function() action) async {
    if (_isLoading) return;
    setState(() => _isLoading = true);
    try {
      await action();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(AppErrorHandler.friendlyMessage(e)),
            backgroundColor: AppColors.error,
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _openResetDialog() {
    showDialog<void>(
      context: context,
      builder: (_) => ResetPasswordDialog(
        targetName: widget.user['full_name'] as String? ?? '',
        whatsappNumber: widget.user['phone'] as String?,
        onSubmit: widget.onResetPassword,
      ),
    );
  }

  void _openEditDialog() {
    showDialog<void>(
      context: context,
      builder: (_) => _EditProfileDialog(
        initialName: widget.user['full_name']?.toString() ?? '',
        initialPhone: widget.user['phone']?.toString() ?? '',
        onSave: widget.onEditProfile,
      ),
    );
  }

  Color _avatarBg(String role) {
    switch (role) {
      case 'admin':
        return AppColors.gold.withValues(alpha: 0.15);
      case 'trainer':
        return AppColors.success.withValues(alpha: 0.15);
      case 'staff':
        return AppColors.silver.withValues(alpha: 0.15);
      default:
        return AppColors.darkGreen.withValues(alpha: 0.5);
    }
  }

  Color _avatarFg(String role) {
    switch (role) {
      case 'admin':
        return AppColors.gold;
      case 'trainer':
        return AppColors.success;
      case 'staff':
        return AppColors.silver;
      default:
        return Colors.white;
    }
  }

  @override
  Widget build(BuildContext context) {
    final isActive = widget.user['is_active'] ?? true;
    final role = widget.user['role']?.toString() ?? 'reception';
    final hasLogin = widget.user['has_login'] != false;
    final email = widget.user['email']?.toString().trim() ?? '';
    final phone = widget.user['phone']?.toString().trim() ?? '';
    final date = DateTime.tryParse(widget.user['created_at']?.toString() ?? '');
    final fullName = widget.user['full_name']?.toString() ?? '';

    final roleItems = hasLogin
        ? const [
            DropdownMenuItem(
              value: 'admin',
              child: Text(
                'مدير',
                style: TextStyle(color: AppColors.gold, fontFamily: 'Cairo'),
              ),
            ),
            DropdownMenuItem(
              value: 'reception',
              child: Text(
                'استقبال',
                style: TextStyle(
                    color: AppColors.textPrimary, fontFamily: 'Cairo'),
              ),
            ),
          ]
        : const [
            DropdownMenuItem(
              value: 'trainer',
              child: Text(
                'مدرب',
                style:
                    TextStyle(color: AppColors.success, fontFamily: 'Cairo'),
              ),
            ),
            DropdownMenuItem(
              value: 'staff',
              child: Text(
                'موظف كادر',
                style:
                    TextStyle(color: AppColors.textPrimary, fontFamily: 'Cairo'),
              ),
            ),
          ];

    final validDropdownValue = roleItems.any((item) => item.value == role)
        ? role
        : roleItems.first.value!;

    return Container(
      padding: EdgeInsets.all(Responsive.spacing(context, 16)),
      decoration: BoxDecoration(
        color: AppColors.cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isActive
              ? AppColors.gold.withValues(alpha: 0.3)
              : AppColors.divider,
        ),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: _avatarBg(role),
            radius: 24,
            child: Text(
              fullName.isNotEmpty ? fullName[0] : '?',
              style: TextStyle(
                color: _avatarFg(role),
                fontWeight: FontWeight.w900,
                fontFamily: 'Cairo',
                fontSize: 18,
              ),
            ),
          ),
          SizedBox(width: Responsive.spacing(context, 16)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  fullName,
                  style: TextStyle(
                    fontSize: Responsive.fontSize(context, 15),
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                    fontFamily: 'Cairo',
                  ),
                ),
                Text(
                  hasLogin
                      ? (email.isNotEmpty ? email : 'حساب دخول')
                      : 'ملف تعريفي (بدون حساب دخول)',
                  style: TextStyle(
                    fontSize: Responsive.fontSize(context, 12),
                    color: hasLogin ? AppColors.textSecondary : AppColors.gold,
                    fontFamily: 'Cairo',
                  ),
                ),
                if (phone.isNotEmpty || date != null)
                  Text(
                    [
                      if (phone.isNotEmpty) phone,
                      if (date != null)
                        'أُضيف: ${AppFormatters.dateOnly.format(date)}',
                    ].join(' • '),
                    style: TextStyle(
                      fontSize: Responsive.fontSize(context, 11),
                      color: AppColors.textSecondary,
                      fontFamily: 'Cairo',
                    ),
                  ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              if (_isLoading)
                const Padding(
                  padding: EdgeInsets.all(12.0),
                  child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: AppColors.gold,
                    ),
                  ),
                )
              else ...[
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      tooltip: 'تعديل الاسم والهاتف',
                      padding: EdgeInsets.zero,
                      constraints: const BoxConstraints(),
                      icon: const Icon(
                        Icons.edit_outlined,
                        color: AppColors.textSecondary,
                        size: 20,
                      ),
                      onPressed: _openEditDialog,
                    ),
                    if (isActive && hasLogin) ...[
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'إعادة تعيين كلمة المرور',
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(),
                        icon: const Icon(
                          Icons.lock_reset,
                          color: AppColors.gold,
                          size: 20,
                        ),
                        onPressed: _openResetDialog,
                      ),
                    ],
                  ],
                ),
                DropdownButton<String>(
                  value: validDropdownValue,
                  dropdownColor: AppColors.cardBg,
                  underline: const SizedBox(),
                  style: const TextStyle(
                    color: AppColors.gold,
                    fontFamily: 'Cairo',
                    fontSize: 13,
                  ),
                  items: roleItems,
                  onChanged: (v) {
                    if (v != null && v != role) {
                      _handleAction(() => widget.onRoleChange(v));
                    }
                  },
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      isActive ? 'نشط' : 'موقوف',
                      style: TextStyle(
                        fontSize: Responsive.fontSize(context, 12),
                        color: isActive ? AppColors.success : AppColors.error,
                        fontFamily: 'Cairo',
                      ),
                    ),
                    Switch(
                      value: isActive,
                      onChanged: (v) {
                        _handleAction(() => widget.onToggle(v));
                      },
                      activeThumbColor: AppColors.gold,
                    ),
                  ],
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _EditProfileDialog extends StatefulWidget {
  final String initialName;
  final String initialPhone;
  final Future<void> Function(String fullName, String phone) onSave;

  const _EditProfileDialog({
    required this.initialName,
    required this.initialPhone,
    required this.onSave,
  });

  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  late final TextEditingController _nameCtrl;
  late final TextEditingController _phoneCtrl;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _nameCtrl = TextEditingController(text: widget.initialName);
    _phoneCtrl = TextEditingController(text: widget.initialPhone);
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _phoneCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('يرجى إدخال الاسم الكامل'),
          backgroundColor: AppColors.error,
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      await widget.onSave(name, _phoneCtrl.text.trim());
      if (!mounted) return;
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم تحديث البيانات بنجاح ✓'),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(AppErrorHandler.friendlyMessage(e)),
          backgroundColor: AppColors.error,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.cardBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Padding(
          padding: EdgeInsets.all(Responsive.spacing(context, 24)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'تعديل البيانات',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 18,
                  fontWeight: FontWeight.w700,
                  color: AppColors.gold,
                ),
              ),
              const Divider(color: AppColors.divider),
              const SizedBox(height: 12),
              TextField(
                controller: _nameCtrl,
                style: const TextStyle(color: AppColors.textPrimary),
                decoration: InputDecoration(
                  labelText: 'الاسم الكامل *',
                  labelStyle: const TextStyle(
                    color: AppColors.textSecondary,
                    fontFamily: 'Cairo',
                  ),
                  prefixIcon:
                      const Icon(Icons.person_outline, color: AppColors.gold),
                  filled: true,
                  fillColor: AppColors.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.divider),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _phoneCtrl,
                style: const TextStyle(color: AppColors.textPrimary),
                decoration: InputDecoration(
                  labelText: 'رقم الهاتف',
                  labelStyle: const TextStyle(
                    color: AppColors.textSecondary,
                    fontFamily: 'Cairo',
                  ),
                  prefixIcon:
                      const Icon(Icons.phone_outlined, color: AppColors.gold),
                  filled: true,
                  fillColor: AppColors.surface,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.divider),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _saving ? null : () => Navigator.pop(context),
                      child: const Text('إلغاء',
                          style: TextStyle(fontFamily: 'Cairo')),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _saving ? null : _save,
                      child: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.black,
                              ),
                            )
                          : const Text('حفظ',
                              style: TextStyle(fontFamily: 'Cairo')),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _AddUserDialog extends ConsumerStatefulWidget {
  final VoidCallback onAdded;
  const _AddUserDialog({required this.onAdded});

  @override
  ConsumerState<_AddUserDialog> createState() => _AddUserDialogState();
}

class _AddUserDialogState extends ConsumerState<_AddUserDialog> {
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  String _role = 'trainer';
  bool _obscure = true;
  bool _loading = false;

  bool get _isNonLoginRole => UsersRepository.nonLoginRoles.contains(_role);

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      _showError('يرجى إدخال الاسم الكامل');
      return;
    }

    if (!_isNonLoginRole &&
        (_emailCtrl.text.trim().isEmpty || _passwordCtrl.text.isEmpty)) {
      _showError('يرجى تعبئة البريد الإلكتروني وكلمة المرور');
      return;
    }

    setState(() => _loading = true);
    try {
      await ref.read(usersRepositoryProvider).addUser(
            fullName: name,
            email: _emailCtrl.text.trim(),
            phone: _phoneCtrl.text.trim(),
            password: _passwordCtrl.text,
            role: _role,
          );

      if (!mounted) return;
      Navigator.pop(context);
      widget.onAdded();

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _isNonLoginRole
                ? 'تم إضافة الملف بنجاح ✓'
                : 'تم إضافة المستخدم بنجاح ✓',
            style: const TextStyle(fontFamily: 'Cairo'),
          ),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      _showError(AppErrorHandler.friendlyMessage(e));
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message, style: const TextStyle(fontFamily: 'Cairo')),
        backgroundColor: AppColors.error,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      backgroundColor: AppColors.cardBg,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: Padding(
          padding: EdgeInsets.all(Responsive.spacing(context, 24)),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.manage_accounts, color: AppColors.gold),
                    SizedBox(width: Responsive.spacing(context, 8)),
                    Expanded(
                      child: Text(
                        'إضافة عضو / مستخدم جديد',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: Responsive.fontSize(context, 18),
                          fontWeight: FontWeight.w700,
                          color: AppColors.gold,
                          fontFamily: 'Cairo',
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close,
                          color: AppColors.textSecondary),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                const Divider(color: AppColors.divider),
                SizedBox(height: Responsive.spacing(context, 14)),
                DropdownButtonFormField<String>(
                  initialValue: _role,
                  isExpanded: true,
                  dropdownColor: AppColors.cardBg,
                  decoration: InputDecoration(
                    labelText: 'الدور والصلاحية',
                    labelStyle: const TextStyle(
                      color: AppColors.textSecondary,
                      fontFamily: 'Cairo',
                    ),
                    prefixIcon:
                        const Icon(Icons.badge_outlined, color: AppColors.gold),
                    filled: true,
                    fillColor: AppColors.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.divider),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: AppColors.divider),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide:
                          const BorderSide(color: AppColors.gold, width: 2),
                    ),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: 'trainer',
                      child: Text(
                        'مدرب (ملف بدون حساب دخول)',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: AppColors.success, fontFamily: 'Cairo'),
                      ),
                    ),
                    DropdownMenuItem(
                      value: 'staff',
                      child: Text(
                        'موظف كادر (ملف بدون حساب دخول)',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: AppColors.textPrimary, fontFamily: 'Cairo'),
                      ),
                    ),
                    DropdownMenuItem(
                      value: 'reception',
                      child: Text(
                        'استقبال (حساب دخول)',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: AppColors.textPrimary, fontFamily: 'Cairo'),
                      ),
                    ),
                    DropdownMenuItem(
                      value: 'admin',
                      child: Text(
                        'مدير (حساب دخول)',
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: AppColors.gold, fontFamily: 'Cairo'),
                      ),
                    ),
                  ],
                  onChanged: (v) => setState(() => _role = v ?? 'trainer'),
                ),
                if (_isNonLoginRole) ...[
                  SizedBox(height: Responsive.spacing(context, 10)),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: AppColors.gold.withValues(alpha: 0.1),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppColors.gold.withValues(alpha: 0.3),
                      ),
                    ),
                    child: Text(
                      _role == 'trainer'
                          ? 'ملف مدرب للدورات والأفواج وأتعاب المدربين — لا ينشئ حساب دخول.'
                          : 'ملف موظف للرواتب والسلف والمكافآت — لا ينشئ حساب دخول.',
                      style: const TextStyle(
                        fontFamily: 'Cairo',
                        fontSize: 12,
                        color: AppColors.gold,
                      ),
                    ),
                  ),
                ],
                SizedBox(height: Responsive.spacing(context, 12)),
                _buildField(_nameCtrl, 'الاسم الكامل *', Icons.person_outline),
                SizedBox(height: Responsive.spacing(context, 12)),
                _buildField(_phoneCtrl, 'رقم الهاتف', Icons.phone_outlined),
                if (!_isNonLoginRole) ...[
                  SizedBox(height: Responsive.spacing(context, 12)),
                  _buildField(
                    _emailCtrl,
                    'البريد الإلكتروني *',
                    Icons.email_outlined,
                    isLtr: true,
                  ),
                  SizedBox(height: Responsive.spacing(context, 12)),
                  TextField(
                    controller: _passwordCtrl,
                    obscureText: _obscure,
                    style: const TextStyle(color: AppColors.textPrimary),
                    decoration: InputDecoration(
                      labelText: 'كلمة المرور *',
                      labelStyle: const TextStyle(
                        color: AppColors.textSecondary,
                        fontFamily: 'Cairo',
                      ),
                      prefixIcon: const Icon(Icons.lock_outlined,
                          color: AppColors.gold),
                      suffixIcon: IconButton(
                        icon: Icon(
                          _obscure ? Icons.visibility_off : Icons.visibility,
                          color: AppColors.textSecondary,
                        ),
                        onPressed: () => setState(() => _obscure = !_obscure),
                      ),
                      filled: true,
                      fillColor: AppColors.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide:
                            const BorderSide(color: AppColors.divider),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide:
                            const BorderSide(color: AppColors.divider),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide:
                            const BorderSide(color: AppColors.gold, width: 2),
                      ),
                    ),
                  ),
                ],
                SizedBox(height: Responsive.spacing(context, 24)),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.textSecondary,
                          side: const BorderSide(color: AppColors.divider),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12)),
                          padding: const EdgeInsets.symmetric(vertical: 14),
                        ),
                        child: const Text('إلغاء',
                            style: TextStyle(fontFamily: 'Cairo')),
                      ),
                    ),
                    SizedBox(width: Responsive.spacing(context, 12)),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _loading ? null : _submit,
                        child: _loading
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(
                                  color: Colors.black,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Text('إضافة',
                                style: TextStyle(fontFamily: 'Cairo')),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildField(
    TextEditingController ctrl,
    String label,
    IconData icon, {
    bool isLtr = false,
  }) {
    return TextField(
      controller: ctrl,
      textDirection: isLtr ? ui.TextDirection.ltr : ui.TextDirection.rtl,
      style: const TextStyle(color: AppColors.textPrimary),
      decoration: InputDecoration(
        labelText: label,
        labelStyle: const TextStyle(
          color: AppColors.textSecondary,
          fontFamily: 'Cairo',
        ),
        prefixIcon: Icon(icon, color: AppColors.gold),
        filled: true,
        fillColor: AppColors.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.divider),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.divider),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.gold, width: 2),
        ),
      ),
    );
  }
}
