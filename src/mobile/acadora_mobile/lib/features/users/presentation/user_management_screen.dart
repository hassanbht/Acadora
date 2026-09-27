import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../academic/presentation/course_management_screen.dart';
import '../application/user_management_controller.dart';
import '../data/users_repository.dart';
import '../../../core/jalali_utils.dart';

class UserManagementScreen extends ConsumerStatefulWidget {
  const UserManagementScreen({super.key});

  @override
  ConsumerState<UserManagementScreen> createState() => _UserManagementScreenState();
}

class _UserManagementScreenState extends ConsumerState<UserManagementScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _showCreateUserDialog() {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController();
    final userCtrl = TextEditingController();
    final phoneCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    String selectedRole = 'staff';
    bool isSubmitting = false;
    String? dialogError;

    showDialog(
      context: context,
      barrierDismissible: !isSubmitting,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: const Row(
              children: [
                Icon(Icons.person_add_alt_1_rounded, color: Color(0xFF0D9488)),
                SizedBox(width: 8),
                Text('تعریف کاربر جدید با رمز اولیه', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
              ],
            ),
            content: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (dialogError != null) ...[
                      Container(
                        padding: const EdgeInsets.all(10),
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.red.shade300),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.error_outline, size: 20, color: Colors.red.shade800),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                dialogError!,
                                style: TextStyle(fontSize: 12, color: Colors.red.shade800),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    TextFormField(
                      controller: nameCtrl,
                      decoration: InputDecoration(
                        labelText: 'نام و نام خانوادگی',
                        hintText: 'مثال: علیرضا حسینی',
                        prefixIcon: const Icon(Icons.badge_outlined),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (val) => val == null || val.trim().isEmpty ? 'نام را وارد نمایید' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: userCtrl,
                      textDirection: TextDirection.ltr,
                      decoration: InputDecoration(
                        labelText: 'نام کاربری (شناسه ورود)',
                        hintText: 'hosseini',
                        prefixIcon: const Icon(Icons.alternate_email),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (val) => val == null || val.trim().isEmpty ? 'نام کاربری را وارد نمایید' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: phoneCtrl,
                      keyboardType: TextInputType.phone,
                      textDirection: TextDirection.ltr,
                      inputFormatters: [
                        const IranDigitsOnlyFormatter(maxLength: 11),
                      ],
                      decoration: InputDecoration(
                        labelText: 'شماره همراه',
                        hintText: '۰۹۱۲۳۴۵۶۷۸۹',
                        prefixIcon: const Icon(Icons.phone_android),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (val) => JalaliUtils.validateIranianMobile(val),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: selectedRole,
                      decoration: InputDecoration(
                        labelText: 'نقش کاربری',
                        prefixIcon: const Icon(Icons.security),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'staff', child: Text('کارمند / پذیرش (Staff)')),
                        DropdownMenuItem(value: 'teacher', child: Text('استاد / مربی (Teacher)')),
                        DropdownMenuItem(value: 'parent', child: Text('ولی / خانواده (Parent)')),
                        DropdownMenuItem(value: 'student', child: Text('هنرجو / دانش‌آموز (Student)')),
                        DropdownMenuItem(value: 'manager', child: Text('مدیر داخلی (Manager)')),
                      ],
                      onChanged: (val) {
                        if (val != null) setDialogState(() => selectedRole = val);
                      },
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: passCtrl,
                      textDirection: TextDirection.ltr,
                      decoration: InputDecoration(
                        labelText: 'رمز عبور اولیه',
                        hintText: 'حداقل ۸ کاراکتر',
                        prefixIcon: const Icon(Icons.key),
                        helperText: 'رمز عبور باید حداقل ۸ کاراکتر باشد.',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (val) {
                        if (val == null || val.trim().isEmpty) {
                          return 'رمز اولیه را مشخص نمایید';
                        }
                        if (val.trim().length < 8) {
                          return 'رمز عبور باید حداقل ۸ کاراکتر باشد';
                        }
                        return null;
                      },
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: isSubmitting ? null : () => Navigator.pop(ctx),
                child: const Text('انصراف'),
              ),
              ElevatedButton(
                onPressed: isSubmitting
                    ? null
                    : () async {
                        if (!formKey.currentState!.validate()) return;
                        setDialogState(() {
                          isSubmitting = true;
                          dialogError = null;
                        });

                        final result = await ref
                            .read(userManagementControllerProvider.notifier)
                            .createUser(
                              username: userCtrl.text.trim(),
                              fullName: nameCtrl.text.trim(),
                              phoneNumber: phoneCtrl.text.trim(),
                              role: selectedRole,
                              initialPassword: passCtrl.text.trim(),
                            );

                        if (!dialogCtx.mounted) return;

                        if (result.isSuccess) {
                          Navigator.pop(ctx);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('کاربر «${nameCtrl.text.trim()}» با موفقیت تعریف شد.'),
                                backgroundColor: const Color(0xFF0D9488),
                              ),
                            );
                          }
                        } else {
                          setDialogState(() {
                            isSubmitting = false;
                            dialogError = result.error.message;
                          });
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(result.error.message),
                                backgroundColor: Colors.red.shade700,
                              ),
                            );
                          }
                        }
                      },
                child: isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('ایجاد کاربر'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showResetPasswordDialog(UserModel user) {
    final formKey = GlobalKey<FormState>();
    final passCtrl = TextEditingController();
    bool isSubmitting = false;
    String? dialogError;

    showDialog(
      context: context,
      barrierDismissible: !isSubmitting,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Row(
              children: [
                const Icon(Icons.lock_reset, color: Colors.amber),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'بازنشانی رمز عبور برای «${user.fullName}»',
                    style: const TextStyle(fontSize: 15),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            content: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'لطفاً رمز عبور اولیه جدید را برای این کاربر تعیین نمایید:',
                    style: TextStyle(fontSize: 13),
                  ),
                  const SizedBox(height: 12),
                  if (dialogError != null) ...[
                    Container(
                      padding: const EdgeInsets.all(10),
                      margin: const EdgeInsets.only(bottom: 12),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.red.shade300),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.error_outline, size: 18, color: Colors.red.shade800),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              dialogError!,
                              style: TextStyle(fontSize: 12, color: Colors.red.shade800),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  TextFormField(
                    controller: passCtrl,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(
                      labelText: 'رمز عبور جدید',
                      hintText: 'حداقل ۸ کاراکتر',
                      helperText: 'رمز عبور باید حداقل ۸ کاراکتر باشد.',
                      prefixIcon: const Icon(Icons.password),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    validator: (val) {
                      if (val == null || val.trim().isEmpty) {
                        return 'رمز عبور جدید را وارد نمایید';
                      }
                      if (val.trim().length < 8) {
                        return 'رمز عبور باید حداقل ۸ کاراکتر باشد';
                      }
                      return null;
                    },
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: isSubmitting ? null : () => Navigator.pop(ctx),
                child: const Text('انصراف'),
              ),
              ElevatedButton(
                onPressed: isSubmitting
                    ? null
                    : () async {
                        if (!formKey.currentState!.validate()) return;
                        final newPass = passCtrl.text.trim();
                        setDialogState(() {
                          isSubmitting = true;
                          dialogError = null;
                        });

                        final result = await ref
                            .read(userManagementControllerProvider.notifier)
                            .resetPassword(user.userId, newPass);

                        if (!dialogCtx.mounted) return;

                        if (result.isSuccess) {
                          Navigator.pop(ctx);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('رمز عبور کاربر «${user.fullName}» به «$newPass» بازنشانی شد.'),
                                backgroundColor: const Color(0xFF0D9488),
                              ),
                            );
                          }
                        } else {
                          setDialogState(() {
                            isSubmitting = false;
                            dialogError = result.error.message;
                          });
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(result.error.message),
                                backgroundColor: Colors.red.shade700,
                              ),
                            );
                          }
                        }
                      },
                child: isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('ثبت بازنشانی'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showEditUserDialog(UserModel user) {
    final formKey = GlobalKey<FormState>();
    final nameCtrl = TextEditingController(text: user.fullName);
    final userCtrl = TextEditingController(text: user.username);
    final phoneCtrl = TextEditingController(text: user.phoneNumber);
    String selectedRole = user.role;
    bool isSubmitting = false;
    String? dialogError;

    showDialog(
      context: context,
      barrierDismissible: !isSubmitting,
      builder: (ctx) => StatefulBuilder(
        builder: (dialogCtx, setDialogState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            title: Row(
              children: [
                const Icon(Icons.edit_note_rounded, color: Color(0xFF0D9488)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'ویرایش کاربر «${user.fullName}»',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (dialogError != null) ...[
                      Container(
                        padding: const EdgeInsets.all(10),
                        margin: const EdgeInsets.only(bottom: 12),
                        decoration: BoxDecoration(
                          color: Colors.red.shade50,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.red.shade300),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.error_outline, size: 20, color: Colors.red.shade800),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                dialogError!,
                                style: TextStyle(fontSize: 12, color: Colors.red.shade800),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    TextFormField(
                      controller: nameCtrl,
                      decoration: InputDecoration(
                        labelText: 'نام و نام خانوادگی',
                        prefixIcon: const Icon(Icons.badge_outlined),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (val) => val == null || val.trim().isEmpty ? 'نام را وارد نمایید' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: userCtrl,
                      textDirection: TextDirection.ltr,
                      decoration: InputDecoration(
                        labelText: 'نام کاربری (شناسه ورود)',
                        prefixIcon: const Icon(Icons.alternate_email),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (val) => val == null || val.trim().isEmpty ? 'نام کاربری را وارد نمایید' : null,
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: phoneCtrl,
                      keyboardType: TextInputType.phone,
                      textDirection: TextDirection.ltr,
                      inputFormatters: [
                        const IranDigitsOnlyFormatter(maxLength: 11),
                      ],
                      decoration: InputDecoration(
                        labelText: 'شماره همراه',
                        prefixIcon: const Icon(Icons.phone_android),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      validator: (val) => JalaliUtils.validateIranianMobile(val),
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: ['staff', 'teacher', 'parent', 'student', 'manager', 'admin'].contains(selectedRole) ? selectedRole : 'staff',
                      decoration: InputDecoration(
                        labelText: 'نقش کاربری',
                        prefixIcon: const Icon(Icons.security),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      items: const [
                        DropdownMenuItem(value: 'staff', child: Text('کارمند / پذیرش (Staff)')),
                        DropdownMenuItem(value: 'teacher', child: Text('استاد / مربی (Teacher)')),
                        DropdownMenuItem(value: 'parent', child: Text('ولی / خانواده (Parent)')),
                        DropdownMenuItem(value: 'student', child: Text('هنرجو / دانش‌آموز (Student)')),
                        DropdownMenuItem(value: 'manager', child: Text('مدیر داخلی (Manager)')),
                        DropdownMenuItem(value: 'admin', child: Text('مدیر ارشد (Admin)')),
                      ],
                      onChanged: (val) {
                        if (val != null) setDialogState(() => selectedRole = val);
                      },
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: isSubmitting ? null : () => Navigator.pop(ctx),
                child: const Text('انصراف'),
              ),
              ElevatedButton(
                onPressed: isSubmitting
                    ? null
                    : () async {
                        if (!formKey.currentState!.validate()) return;
                        setDialogState(() {
                          isSubmitting = true;
                          dialogError = null;
                        });

                        final result = await ref.read(userManagementControllerProvider.notifier).updateUser(
                              userId: user.userId,
                              username: userCtrl.text.trim(),
                              fullName: nameCtrl.text.trim(),
                              phoneNumber: phoneCtrl.text.trim(),
                              role: selectedRole,
                            );

                        if (!dialogCtx.mounted) return;

                        if (result.isSuccess) {
                          Navigator.pop(ctx);
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('اطلاعات کاربر «${nameCtrl.text.trim()}» با موفقیت بروزرسانی شد.'),
                                backgroundColor: const Color(0xFF0D9488),
                              ),
                            );
                          }
                        } else {
                          setDialogState(() {
                            isSubmitting = false;
                            dialogError = result.error.message;
                          });
                          if (mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(result.error.message),
                                backgroundColor: Colors.red.shade700,
                              ),
                            );
                          }
                        }
                      },
                child: isSubmitting
                    ? const SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Text('ذخیره تغییرات'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showDeleteUserDialog(UserModel user) {
    if (user.username.toLowerCase() == 'admin' || user.role.toLowerCase() == 'admin') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('حساب کاربری مدیر ارشد سیستم (admin) تحت هیچ شرایطی قابل حذف نمی‌باشد.'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red),
            SizedBox(width: 8),
            Text('تایید حذف کاربر', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'آیا از حذف کاربر «${user.fullName}» (${user.username}) اطمینان دارید؟',
              style: const TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: Colors.amber.shade300),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, size: 18, color: Colors.amber.shade900),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'طبق قوانین سیستم، کاربران دارای سوابق در سایر جداول (کلاس‌ها، حضور غیاب، تراکنش‌ها) قابل حذف نمی‌باشند.',
                      style: TextStyle(fontSize: 12, color: Colors.amber.shade900),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('انصراف'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red.shade700,
              foregroundColor: Colors.white,
            ),
            onPressed: () async {
              final messenger = ScaffoldMessenger.of(context);
              Navigator.pop(ctx);

              final result = await ref
                  .read(userManagementControllerProvider.notifier)
                  .deleteUser(user.userId);

              if (mounted) {
                if (result.isSuccess) {
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text('کاربر «${user.fullName}» با موفقیت حذف شد.'),
                      backgroundColor: Colors.green.shade700,
                    ),
                  );
                } else {
                  messenger.showSnackBar(
                    SnackBar(
                      content: Text(result.error.message),
                      backgroundColor: Colors.red.shade700,
                      duration: const Duration(seconds: 4),
                    ),
                  );
                }
              }
            },
            child: const Text('حذف کاربر'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(userManagementControllerProvider);
    final theme = Theme.of(context);

    final roles = [
      ('all', 'همه نقش‌ها'),
      ('admin', 'مدیران (Admin)'),
      ('staff', 'کارمندان و پذیرش'),
      ('teacher', 'اساتید و مربیان'),
      ('student', 'هنرجویان'),
      ('parent', 'اولیا'),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('مدیریت کاربران و دسترسی‌ها'),
        elevation: 1,
        actions: [
          IconButton(
            icon: const Icon(Icons.school_outlined),
            tooltip: 'تعریف و مدیریت دوره‌ها',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const CourseManagementScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'بارگذاری مجدد',
            onPressed: () => ref.read(userManagementControllerProvider.notifier).loadUsers(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showCreateUserDialog,
        icon: const Icon(Icons.add),
        label: const Text('تعریف کاربر جدید'),
        backgroundColor: const Color(0xFF0D9488),
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          // Search & Filters Header
          Container(
            padding: const EdgeInsets.all(16),
            color: Colors.white,
            child: Column(
              children: [
                TextField(
                  controller: _searchController,
                  onChanged: (q) =>
                      ref.read(userManagementControllerProvider.notifier).setSearchQuery(q),
                  decoration: InputDecoration(
                    hintText: 'جستجوی نام، نام کاربری یا شماره همراه...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchController.text.isNotEmpty
                        ? IconButton(
                            icon: const Icon(Icons.clear),
                            onPressed: () {
                              _searchController.clear();
                              ref.read(userManagementControllerProvider.notifier).setSearchQuery('');
                            },
                          )
                        : null,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  ),
                ),
                const SizedBox(height: 12),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: roles.map((r) {
                      final isSelected = state.selectedRoleFilter == r.$1;
                      return Padding(
                        padding: const EdgeInsets.only(left: 8),
                        child: ChoiceChip(
                          label: Text(r.$2),
                          selected: isSelected,
                          onSelected: (_) =>
                              ref.read(userManagementControllerProvider.notifier).filterByRole(r.$1),
                          selectedColor: const Color(0xFF0D9488).withOpacity(0.15),
                          labelStyle: TextStyle(
                            color: isSelected ? const Color(0xFF0D9488) : Colors.grey.shade700,
                            fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),

          // User List
          Expanded(
            child: state.isLoading
                ? const Center(child: CircularProgressIndicator())
                : state.filteredUsers.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.person_off_outlined, size: 64, color: Colors.grey.shade400),
                            const SizedBox(height: 12),
                            Text('هیچ کاربری با این مشخصات یافت نشد.',
                                style: TextStyle(color: Colors.grey.shade600)),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.only(left: 16, right: 16, top: 12, bottom: 80),
                        itemCount: state.filteredUsers.length,
                        itemBuilder: (context, index) {
                          final user = state.filteredUsers[index];
                          return _buildUserCard(user, theme);
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildUserCard(UserModel user, ThemeData theme) {
    final roleDetails = _getRoleBadgeDetails(user.role);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 1.5,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          children: [
            CircleAvatar(
              radius: 24,
              backgroundColor: roleDetails.color.withOpacity(0.15),
              child: Icon(roleDetails.icon, color: roleDetails.color, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        user.fullName,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                        decoration: BoxDecoration(
                          color: roleDetails.color.withOpacity(0.12),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          roleDetails.label,
                          style: TextStyle(
                            color: roleDetails.color,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      if (user.username.toLowerCase() == 'admin') ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.purple.shade50,
                            border: Border.all(color: Colors.purple.shade200),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.shield, size: 12, color: Colors.purple.shade700),
                              const SizedBox(width: 3),
                              Text(
                                'حساب محافظت‌شده',
                                style: TextStyle(
                                  color: Colors.purple.shade700,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Icon(Icons.alternate_email, size: 14, color: Colors.grey.shade600),
                      const SizedBox(width: 4),
                      Text(
                        user.username,
                        style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                      ),
                      if (user.phoneNumber.isNotEmpty) ...[
                        const SizedBox(width: 12),
                        Icon(Icons.phone, size: 14, color: Colors.grey.shade600),
                        const SizedBox(width: 4),
                        Text(
                          JalaliUtils.toPersianDigits(user.phoneNumber),
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                        ),
                      ],
                    ],
                  ),
                  if (user.isInitialPassword) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Icon(Icons.key, size: 13, color: Colors.amber.shade800),
                        const SizedBox(width: 4),
                        Text(
                          'دارای رمز عبور اولیه (تغییر نداده)',
                          style: TextStyle(fontSize: 11, color: Colors.amber.shade900),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
              onSelected: (val) {
                if (val == 'edit') {
                  _showEditUserDialog(user);
                } else if (val == 'reset') {
                  _showResetPasswordDialog(user);
                } else if (val == 'delete') {
                  _showDeleteUserDialog(user);
                }
              },
              itemBuilder: (ctx) => [
                const PopupMenuItem(
                  value: 'edit',
                  child: Row(
                    children: [
                      Icon(Icons.edit_outlined, color: Color(0xFF0D9488), size: 20),
                      SizedBox(width: 8),
                      Text('ویرایش مشخصات'),
                    ],
                  ),
                ),
                const PopupMenuItem(
                  value: 'reset',
                  child: Row(
                    children: [
                      Icon(Icons.lock_reset, color: Colors.amber, size: 20),
                      SizedBox(width: 8),
                      Text('بازنشانی کلمه عبور'),
                    ],
                  ),
                ),
                if (user.username.toLowerCase() != 'admin' && user.role.toLowerCase() != 'admin')
                  PopupMenuItem(
                    value: 'delete',
                    child: Row(
                      children: [
                        Icon(Icons.delete_outline, color: Colors.red.shade700, size: 20),
                        const SizedBox(width: 8),
                        Text('حذف کاربر', style: TextStyle(color: Colors.red.shade700)),
                      ],
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  ({String label, Color color, IconData icon}) _getRoleBadgeDetails(String role) {
    return switch (role.toLowerCase()) {
      'admin' => (label: 'مدیر ارشد', color: Colors.purple.shade700, icon: Icons.admin_panel_settings),
      'manager' => (label: 'مدیر داخلی', color: Colors.indigo.shade700, icon: Icons.business_center),
      'staff' => (label: 'پذیرش / کارمند', color: const Color(0xFF0D9488), icon: Icons.badge),
      'teacher' => (label: 'استاد / مربی', color: Colors.teal.shade700, icon: Icons.school),
      'parent' || 'guardian' => (label: 'ولی / خانواده', color: Colors.green.shade700, icon: Icons.family_restroom),
      'student' => (label: 'هنرجو', color: Colors.orange.shade800, icon: Icons.person),
      _ => (label: role, color: Colors.grey.shade700, icon: Icons.person_outline),
    };
  }
}
