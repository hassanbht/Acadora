import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/jalali_utils.dart';
import '../../../academic/data/academic_repository.dart';
import '../../../academic/presentation/course_management_screen.dart';
import '../../../academic/presentation/widgets/teacher_management_dialog.dart';
import '../../data/crm_repository.dart';

final leadSourceProvider =
    StateProvider.autoDispose<LeadSource>((ref) => LeadSource.instagram);
final leadAssignedStaffProvider =
    StateProvider.autoDispose<String?>((ref) => null);
final leadCourseTitleProvider =
    StateProvider.autoDispose<String?>((ref) => null);

class QuickCreateLeadDialog extends ConsumerStatefulWidget {
  final Function({
    required String fullName,
    required String phoneNumber,
    required LeadSource source,
    required String interestedCourseTitle,
    required String assignedStaffName,
    required String nextFollowupJalali,
    String? notes,
  }) onSubmit;

  const QuickCreateLeadDialog({
    super.key,
    required this.onSubmit,
  });

  @override
  ConsumerState<QuickCreateLeadDialog> createState() => _QuickCreateLeadDialogState();
}

class _QuickCreateLeadDialogState extends ConsumerState<QuickCreateLeadDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _followupController = TextEditingController(text: 'فردا ساعت ۱۱:۰۰');
  final _notesController = TextEditingController();

  @override
  void initState() {
    super.initState();
    final availableCourses = AcademicRepository.instance.courses;
    final initialCourse = availableCourses.isNotEmpty ? availableCourses.first.title : null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && initialCourse != null) {
        ref.read(leadCourseTitleProvider.notifier).state = initialCourse;
      }
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _followupController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(academicRepositoryProvider); // listen to changes in courses/teachers
    final availableCourses = AcademicRepository.instance.courses;
    final availableTeachers = AcademicRepository.instance.teachers;
    final selectedSource = ref.watch(leadSourceProvider);
    final assignedStaff = ref.watch(leadAssignedStaffProvider);
    final selectedCourseTitle = ref.watch(leadCourseTitleProvider);

    final effectiveCourseValue = availableCourses.any((c) => c.title == selectedCourseTitle)
        ? selectedCourseTitle
        : (availableCourses.isNotEmpty ? availableCourses.first.title : null);

    final effectiveStaffValue = availableTeachers.any((t) => t.fullName == assignedStaff)
        ? assignedStaff
        : (availableTeachers.isNotEmpty ? availableTeachers.first.fullName : null);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: 520,
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0D9488).withOpacity(0.12),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.person_add_alt_1, color: Color(0xFF0D9488), size: 24),
                    ),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text(
                        'ثبت سریع مشتری بالقوه (Lead Capture)',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                      ),
                    ),
                    IconButton(onPressed: () => Navigator.pop(context), icon: const Icon(Icons.close)),
                  ],
                ),

                const Divider(height: 20),

                TextFormField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    labelText: 'نام و نام‌خانوادگی *',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty) ? 'نام الزامی است' : null,
                ),

                const SizedBox(height: 10),

                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  inputFormatters: [
                    const IranDigitsOnlyFormatter(maxLength: 11),
                  ],
                  decoration: InputDecoration(
                    labelText: 'شماره تماس *',
                    hintText: '۰۹۱۲۰۰۰۰۰۰۰',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  ),
                  validator: (v) => JalaliUtils.validateIranianMobile(v),
                ),

                const SizedBox(height: 10),

                DropdownButtonFormField<LeadSource>(
                  value: selectedSource,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'منبع ورودی لید',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  ),
                  items: const [
                    DropdownMenuItem(value: LeadSource.instagram, child: Text('اینستاگرام')),
                    DropdownMenuItem(value: LeadSource.website, child: Text('وب‌سایت')),
                    DropdownMenuItem(value: LeadSource.referral, child: Text('معرفی هنرجو')),
                    DropdownMenuItem(value: LeadSource.walkin, child: Text('مراجعه حضوری')),
                    DropdownMenuItem(value: LeadSource.phoneCall, child: Text('تماس تلفنی')),
                  ],
                  onChanged: (val) {
                    if (val != null) ref.read(leadSourceProvider.notifier).state = val;
                  },
                ),

                const SizedBox(height: 10),

                // انتخاب دوره با اعتبارسنجی اجباری و دکمه تعریف دوره جدید
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: effectiveCourseValue,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: 'دوره مورد علاقه (انتخاب از دوره‌ها) *',
                          hintText: availableCourses.isEmpty
                              ? 'هیچ دوره‌ای تعریف نشده است'
                              : 'انتخاب دوره',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                        items: availableCourses.map((c) {
                          return DropdownMenuItem<String>(
                            value: c.title,
                            child: Text(
                              '${c.title} (${c.code})',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 13),
                            ),
                          );
                        }).toList(),
                        validator: (v) {
                          if (availableCourses.isEmpty) {
                            return 'ابتدا باید حداقل یک دوره در سیستم تعریف کنید';
                          }
                          if (v == null || v.trim().isEmpty) {
                            return 'انتخاب دوره الزامی است';
                          }
                          return null;
                        },
                        onChanged: availableCourses.isEmpty
                            ? null
                            : (val) {
                                if (val != null) ref.read(leadCourseTitleProvider.notifier).state = val;
                              },
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      icon: const Icon(Icons.add_circle_outline, color: Color(0xFF0D9488)),
                      tooltip: 'تعریف دوره جدید',
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const CourseManagementScreen()),
                        ).then((_) => setState(() {}));
                      },
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                // کارشناس پیگیری با دکمه تعریف استاد جدید
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: effectiveStaffValue,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: 'کارشناس پیگیری / استاد',
                          hintText: availableTeachers.isEmpty
                              ? 'هیچ استادی تعریف نشده است'
                              : 'انتخاب استاد',
                          border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                        ),
                        items: availableTeachers
                            .map((t) => DropdownMenuItem(value: t.fullName, child: Text(t.fullName)))
                            .toList(),
                        onChanged: availableTeachers.isEmpty
                            ? null
                            : (val) {
                                if (val != null) ref.read(leadAssignedStaffProvider.notifier).state = val;
                              },
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      icon: const Icon(Icons.person_add_alt_1, color: Color(0xFF0D9488)),
                      tooltip: 'تعریف استاد جدید',
                      onPressed: () {
                        showDialog(
                          context: context,
                          builder: (_) => TeacherManagementDialog(
                            onTeacherCreated: (newTeacher) {
                              setState(() {
                                ref.read(leadAssignedStaffProvider.notifier).state = newTeacher.fullName;
                              });
                            },
                          ),
                        );
                      },
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                TextFormField(
                  controller: _followupController,
                  decoration: InputDecoration(
                    labelText: 'زمان پیگیری بعدی',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.access_time, color: Color(0xFF0D9488)),
                      tooltip: 'انتخاب ساعت با ویجت ساعت',
                      onPressed: () async {
                        final time = await JalaliUtils.showPersianTimePicker(context);
                        if (time != null) {
                          _followupController.text = 'امروز ساعت $time';
                        }
                      },
                    ),
                  ),
                ),

                const SizedBox(height: 12),

                TextFormField(
                  controller: _notesController,
                  maxLines: 2,
                  decoration: InputDecoration(
                    labelText: 'یادداشت اولیه / درخواست متقاضی',
                    hintText: 'توضیحات مشاوره، سوابق قبلی یا شرایط اختصاصی...',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.all(12),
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
                      onPressed: () {
                        if (availableCourses.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('ثبت لید امکان‌پذیر نیست؛ لطفاً ابتدا حداقل یک دوره آموزشی تعریف نمایید.'),
                              backgroundColor: Colors.red,
                            ),
                          );
                          return;
                        }
                        if (_formKey.currentState!.validate()) {
                          final courseToSave = effectiveCourseValue ??
                              ref.read(leadCourseTitleProvider) ??
                              (availableCourses.isNotEmpty ? availableCourses.first.title : '');
                          widget.onSubmit(
                            fullName: _nameController.text.trim(),
                            phoneNumber: _phoneController.text.trim(),
                            source: ref.read(leadSourceProvider),
                            interestedCourseTitle: courseToSave,
                            assignedStaffName: effectiveStaffValue ?? ref.read(leadAssignedStaffProvider) ?? 'مسئول ثبت‌نام',
                            nextFollowupJalali: _followupController.text.trim(),
                            notes: _notesController.text.trim().isNotEmpty ? _notesController.text.trim() : null,
                          );
                          Navigator.pop(context);
                        }
                      },
                      icon: const Icon(Icons.check, size: 18),
                      label: const Text('ذخیره و ورود به پایپ‌لاین', style: TextStyle(fontSize: 12)),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0D9488),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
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
