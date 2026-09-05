import 'dart:convert';
import 'package:drift/drift.dart' show Value;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/database/app_database.dart';
import '../../../../core/database/local_database.dart';
import '../../../../core/jalali_utils.dart';
import '../../data/academic_repository.dart';

class TeacherManagementDialog extends ConsumerStatefulWidget {
  final Function(TeacherItem createdTeacher)? onTeacherCreated;

  const TeacherManagementDialog({
    super.key,
    this.onTeacherCreated,
  });

  @override
  ConsumerState<TeacherManagementDialog> createState() => _TeacherManagementDialogState();
}

class _TeacherManagementDialogState extends ConsumerState<TeacherManagementDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _mobileController = TextEditingController();
  final _skillsController = TextEditingController();

  @override
  void dispose() {
    _nameController.dispose();
    _mobileController.dispose();
    _skillsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: 460,
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0D9488).withOpacity(0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.person_add, color: Color(0xFF0D9488), size: 24),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'تعریف پرونده استاد جدید',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const Divider(height: 24),

                TextFormField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    labelText: 'نام و نام‌خانوادگی استاد *',
                    hintText: 'مثال: استاد علیرضا کاظمی',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'نام استاد الزامی است' : null,
                ),
                const SizedBox(height: 12),

                TextFormField(
                  controller: _mobileController,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    labelText: 'شماره همراه *',
                    hintText: '۰۹۱۲۰۰۰۰۰۰۰',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  ),
                  validator: (v) => JalaliUtils.validateIranianMobile(v, isRequired: true),
                ),
                const SizedBox(height: 12),

                TextFormField(
                  controller: _skillsController,
                  decoration: InputDecoration(
                    labelText: 'تخصص / مهارت‌های تدریس',
                    hintText: 'مثال: انیمیشن ۲D، Procreate، نقاشی دیجیتال',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  ),
                ),
                const SizedBox(height: 20),

                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('انصراف'),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: () async {
                        if (_formKey.currentState!.validate()) {
                          final name = _nameController.text.trim();
                          final phone = _mobileController.text.trim();

                          final teacher = AcademicRepository.instance.addTeacher(
                            fullName: name,
                            mobile: phone,
                            skills: _skillsController.text.isNotEmpty ? _skillsController.text : null,
                          );

                          // Register in LocalAppDatabase as user with role 'teacher'
                          final cleanPhoneEng = JalaliUtils.toEnglishDigits(phone);
                          final username = 'tch_${cleanPhoneEng.length >= 4 ? cleanPhoneEng.substring(cleanPhoneEng.length - 4) : cleanPhoneEng}';
                          final userId = 'usr-tch-${DateTime.now().millisecondsSinceEpoch}';

                          final db = ref.read(localDatabaseProvider);
                          await db.upsertUser(
                            LocalUsersCompanion.insert(
                              userId: userId,
                              username: username,
                              password: '123456',
                              fullName: name,
                              phoneNumber: phone,
                              role: const Value('teacher'),
                              capabilitiesJson: Value(jsonEncode([
                                'attendance.mark',
                                'attendance.finalize',
                                'course.manage',
                              ])),
                              isInitialPassword: const Value(true),
                              createdAtUtc: DateTime.now().toUtc(),
                              updatedAtUtc: DateTime.now().toUtc(),
                            ),
                          );

                          if (widget.onTeacherCreated != null) {
                            widget.onTeacherCreated!(teacher);
                          }

                          if (context.mounted) {
                            Navigator.pop(context);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('استاد «$name» با موفقیت تعریف و در مدیریت کاربران ایجاد شد (رمز اولیه: ۱۲۳۴۵۶).'),
                                backgroundColor: const Color(0xFF0D9488),
                                duration: const Duration(seconds: 4),
                              ),
                            );
                          }
                        }
                      },
                      icon: const Icon(Icons.check, size: 18),
                      label: const Text('ثبت پرونده استاد'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0D9488),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
}
