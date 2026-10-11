import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/jalali_utils.dart';
import '../../../core/widgets/thousands_separator_input_formatter.dart';
import '../../auth/application/auth_controller.dart';
import '../data/academic_repository.dart';
import 'course_details_screen.dart';
import 'weekly_schedule_report_screen.dart';

class CourseManagementScreen extends ConsumerStatefulWidget {
  const CourseManagementScreen({super.key});

  @override
  ConsumerState<CourseManagementScreen> createState() =>
      _CourseManagementScreenState();
}

class _CourseManagementScreenState
    extends ConsumerState<CourseManagementScreen> {
  AcademicRepository get _repo => ref.read(academicRepositoryProvider);
  bool _isRefreshing = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _refreshCourses();
      }
    });
  }

  Future<void> _refreshCourses() async {
    setState(() {
      _isRefreshing = true;
    });
    final res = await _repo.loadCoursesFromApi();
    if (mounted) {
      setState(() {
        _isRefreshing = false;
      });
      if (res.isFailure && _repo.courses.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('خطا در دریافت دوره‌ها: ${res.error.message}'),
            backgroundColor: Colors.red.shade700,
          ),
        );
      }
    }
  }

  void _showAddOrEditCourseDialog({CourseItem? courseToEdit}) {
    final formKey = GlobalKey<FormState>();
    final isEditing = courseToEdit != null;
    final titleController =
        TextEditingController(text: isEditing ? courseToEdit.title : '');
    final codeController =
        TextEditingController(text: isEditing ? courseToEdit.code : '');
    final capacityController = TextEditingController(
        text: isEditing
            ? JalaliUtils.formatNumber(courseToEdit.capacity,
                persianDigits: false)
            : '12');
    final feeController = TextEditingController(
        text: isEditing && courseToEdit.tuitionFeeTomans > 0
            ? JalaliUtils.formatNumber(courseToEdit.tuitionFeeTomans,
                persianDigits: false)
            : '');
    final descController =
        TextEditingController(text: isEditing ? courseToEdit.description : '');
    final syllabusController =
        TextEditingController(text: isEditing ? (courseToEdit.syllabus ?? '') : '');

    bool isSubmitting = false;
    String? dialogError;

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Dialog(
              shape:
                  RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              child: Container(
                width: 520,
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: formKey,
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
                              child: Icon(
                                isEditing ? Icons.edit_note : Icons.school,
                                color: const Color(0xFF0D9488),
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                isEditing
                                    ? 'ویرایش مشخصات دوره'
                                    : 'تعریف دوره جدید',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 16),
                              ),
                            ),
                            IconButton(
                              onPressed: () => Navigator.pop(context),
                              icon: const Icon(Icons.close),
                            ),
                          ],
                        ),
                        if (dialogError != null) ...[
                          const SizedBox(height: 12),
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: Colors.red.shade50,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: Colors.red.shade200),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.error_outline, color: Colors.red, size: 18),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    dialogError!,
                                    style: const TextStyle(color: Colors.red, fontSize: 13),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                        const Divider(height: 24),
                        TextFormField(
                          controller: titleController,
                          decoration: InputDecoration(
                            labelText: 'نام دوره *',
                            hintText: 'مثال: دوره جامع انیمیشن و تصویرسازی',
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12)),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 12),
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'نام دوره الزامی است'
                              : null,
                        ),
                        const SizedBox(height: 14),
                        Row(
                          children: [
                            Expanded(
                              flex: 1,
                              child: TextFormField(
                                controller: codeController,
                                decoration: InputDecoration(
                                  labelText: 'شناسه / کد دوره *',
                                  hintText: 'مثال: ART-105',
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12)),
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 12),
                                ),
                                validator: (v) => (v == null || v.trim().isEmpty)
                                    ? 'شناسه دوره الزامی است'
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 1,
                              child: TextFormField(
                                controller: capacityController,
                                keyboardType: TextInputType.number,
                                inputFormatters: [
                                  ThousandsSeparatorInputFormatter()
                                ],
                                decoration: InputDecoration(
                                  labelText: 'ظرفیت استاندارد (نفر) *',
                                  hintText: '۱۲',
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12)),
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 12),
                                ),
                                validator: (v) {
                                  if (v == null || v.trim().isEmpty) {
                                    return 'ظرفیت الزامی است';
                                  }
                                  final val =
                                      ThousandsSeparatorInputFormatter.toInt(v);
                                  if (val <= 0) {
                                    return 'عدد معتبر وارد کنید';
                                  }
                                  return null;
                                },
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: feeController,
                          keyboardType: TextInputType.number,
                          inputFormatters: [ThousandsSeparatorInputFormatter()],
                          decoration: InputDecoration(
                            labelText: 'هزینه دوره / شهریه مصوب (تومان) *',
                            hintText: 'مثال: ۳,۵۰۰,۰۰۰',
                            prefixIcon: const Icon(Icons.payments_outlined,
                                color: Color(0xFF0D9488)),
                            helperText:
                                'این هزینه مبنای ثبت‌نام و صدور فاکتور در کلاس‌ها خواهد بود',
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12)),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 12),
                          ),
                          validator: (v) {
                            if (v == null || v.trim().isEmpty) {
                              return 'شهریه دوره الزامی است';
                            }
                            final clean = JalaliUtils.cleanNumber(v);
                            if (clean.isEmpty || int.tryParse(clean) == null) {
                              return 'مبلغ معتبر وارد کنید';
                            }
                            return null;
                          },
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: syllabusController,
                          maxLines: 3,
                          decoration: InputDecoration(
                            labelText: 'سرفصل‌های آموزشی دوره (اختیاری)',
                            hintText: 'عناوین و سرفصل‌های مصوب دوره...',
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12)),
                            contentPadding: const EdgeInsets.all(12),
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextFormField(
                          controller: descController,
                          maxLines: 2,
                          decoration: InputDecoration(
                            labelText: 'توضیحات کلی دوره',
                            hintText: 'خلاصه‌ای از اهداف آموزشی و مخاطبان دوره...',
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12)),
                            contentPadding: const EdgeInsets.all(12),
                          ),
                        ),
                        const SizedBox(height: 20),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            TextButton(
                              onPressed: isSubmitting ? null : () => Navigator.pop(context),
                              child: const Text('انصراف'),
                            ),
                            const SizedBox(width: 8),
                            ElevatedButton.icon(
                              onPressed: isSubmitting
                                  ? null
                                  : () async {
                                      if (formKey.currentState!.validate()) {
                                        final parsedCapacity =
                                            ThousandsSeparatorInputFormatter.toInt(
                                                capacityController.text, 12);
                                        final parsedFee =
                                            ThousandsSeparatorInputFormatter.toInt(
                                                feeController.text, 0);

                                        setDialogState(() {
                                          isSubmitting = true;
                                          dialogError = null;
                                        });

                                        final result = isEditing
                                            ? await _repo.updateCourseAsync(
                                                courseId: courseToEdit.id,
                                                title: titleController.text,
                                                code: codeController.text,
                                                capacity: parsedCapacity,
                                                tuitionFeeTomans: parsedFee,
                                                description: descController.text.isNotEmpty
                                                    ? descController.text
                                                    : null,
                                                syllabus: syllabusController.text.trim().isNotEmpty
                                                    ? syllabusController.text.trim()
                                                    : null,
                                              )
                                            : await _repo.addCourseAsync(
                                                title: titleController.text,
                                                code: codeController.text,
                                                capacity: parsedCapacity,
                                                tuitionFeeTomans: parsedFee,
                                                description: descController.text.isNotEmpty
                                                    ? descController.text
                                                    : null,
                                                syllabus: syllabusController.text.trim().isNotEmpty
                                                    ? syllabusController.text.trim()
                                                    : null,
                                              );

                                        if (result.isSuccess) {
                                          if (mounted) {
                                            Navigator.pop(context);
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              SnackBar(
                                                content: Text(isEditing
                                                    ? 'دوره با موفقیت به روزرسانی شد'
                                                    : 'دوره جدید با موفقیت ثبت شد'),
                                                backgroundColor: const Color(0xFF0D9488),
                                              ),
                                            );
                                          }
                                        } else {
                                          setDialogState(() {
                                            isSubmitting = false;
                                            dialogError = result.error.message;
                                          });
                                        }
                                      }
                                    },
                              icon: isSubmitting
                                  ? const SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2, color: Colors.white),
                                    )
                                  : const Icon(Icons.check, size: 18),
                              label: Text(isEditing ? 'ذخیره تغییرات' : 'ثبت دوره'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0D9488),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 16, vertical: 12),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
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
          },
        );
      },
    );
  }

  void _confirmDeleteCourse(CourseItem item) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.warning_amber_rounded, color: Colors.red),
              const SizedBox(width: 8),
              Text('حذف دوره «${item.title}»',
                  style: const TextStyle(fontSize: 16)),
            ],
          ),
          content: const Text(
              'آیا از حذف این دوره اطمینان دارید؟\nدر صورت وجود جزئیات اجرایی یا هنرجوی ثبت‌نامی، سیستم از حذف آن جلوگیری خواهد کرد.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('انصراف'),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(context);
                final res = await _repo.deleteCourseAsync(item.id);
                if (res.isFailure) {
                  if (mounted) {
                    showDialog(
                      context: context,
                      builder: (context) => AlertDialog(
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                        title: const Row(
                          children: [
                            Icon(Icons.block, color: Colors.red),
                            SizedBox(width: 8),
                            Text('عدم امکان حذف دوره',
                                style: TextStyle(
                                    fontSize: 16, fontWeight: FontWeight.bold)),
                          ],
                        ),
                        content:
                            Text(res.error.message, style: const TextStyle(fontSize: 14)),
                        actions: [
                          ElevatedButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('متوجه شدم'),
                          ),
                        ],
                      ),
                    );
                  }
                } else {
                  if (mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('دوره با موفقیت حذف گردید'),
                        backgroundColor: Colors.red,
                      ),
                    );
                  }
                }
              },
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red, foregroundColor: Colors.white),
              child: const Text('حذف دوره'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final academicRepo = ref.watch(academicRepositoryProvider);
    final courses = academicRepo.courses;
    final isLoading = _isRefreshing || academicRepo.isLoadingCourses;
    final errorMessage = academicRepo.coursesLoadError;

    return Scaffold(
      appBar: AppBar(
        title: const Text('تعریف و مدیریت دوره‌ها '),
        actions: [
          IconButton(
            icon: isLoading
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.refresh),
            tooltip: 'به‌روزرسانی دوره‌ها از سرور',
            onPressed: isLoading ? null : _refreshCourses,
          ),
          IconButton(
            icon: const Icon(Icons.calendar_month),
            tooltip: 'برنامه هفتگی و گزارش کلاس‌ها',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (context) => const WeeklyScheduleReportScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.playlist_add_check),
            tooltip: 'تعریف جزئیات دوره (استاد، ساعت، سرفصل)',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (context) => const CourseDetailsScreen()),
              );
            },
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          // Header Card
          Container(
            width: double.infinity,
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  const Color(0xFF0D9488),
                  const Color(0xFF0D9488).withOpacity(0.8)
                ],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0D9488).withOpacity(0.25),
                  blurRadius: 12,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.menu_book_sharp,
                      color: Colors.white, size: 30),
                ),
                const SizedBox(width: 16),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'کاتالوگ دوره‌های آموزشگاه',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'تعریف عناوین و شناسه دوره‌های آموزشی و مدیریت دوره‌ها',
                        style: TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () => _showAddOrEditCourseDialog(),
                  icon: const Icon(Icons.add, size: 20),
                  label: const Text('تعریف دوره جدید',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF0D9488),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),
          ),

          // Course List
          Expanded(
            child: RefreshIndicator(
              onRefresh: _refreshCourses,
              color: const Color(0xFF0D9488),
              child: isLoading && courses.isEmpty
                  ? const Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          CircularProgressIndicator(color: Color(0xFF0D9488)),
                          SizedBox(height: 12),
                          Text('در حال دریافت اطلاعات دوره‌ها از سرور...',
                              style: TextStyle(color: Colors.grey)),
                        ],
                      ),
                    )
                  : (errorMessage != null && courses.isEmpty)
                      ? ListView(
                          children: [
                            const SizedBox(height: 60),
                            Center(
                              child: Padding(
                                padding: const EdgeInsets.all(24),
                                child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    const Icon(Icons.cloud_off,
                                        size: 48, color: Colors.grey),
                                    const SizedBox(height: 12),
                                    const Text(
                                      'خطا در دریافت دوره‌ها از سرور',
                                      style: TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 16),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      errorMessage,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                          color: Colors.red, fontSize: 13),
                                    ),
                                    const SizedBox(height: 16),
                                    Wrap(
                                      spacing: 8,
                                      runSpacing: 8,
                                      alignment: WrapAlignment.center,
                                      children: [
                                        ElevatedButton.icon(
                                          onPressed: _refreshCourses,
                                          icon: const Icon(Icons.refresh),
                                          label: const Text('تلاش مجدد'),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor:
                                                const Color(0xFF0D9488),
                                            foregroundColor: Colors.white,
                                          ),
                                        ),
                                        if (errorMessage.contains('منقضی') ||
                                            errorMessage.contains('401') ||
                                            errorMessage.contains('احراز'))
                                          ElevatedButton.icon(
                                            onPressed: () {
                                              ref
                                                  .read(authControllerProvider
                                                      .notifier)
                                                  .logout();
                                            },
                                            icon: const Icon(Icons.login),
                                            label: const Text(
                                                'ورود مجدد به حساب کاربری'),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor:
                                                  Colors.amber.shade800,
                                              foregroundColor: Colors.white,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ],
                        )
                      : courses.isEmpty
                          ? ListView(
                              children: const [
                                SizedBox(height: 80),
                                Center(
                                    child: Text('هیچ دوره‌ای تعریف نشده است')),
                              ],
                            )
                          : ListView.builder(
                              physics: const AlwaysScrollableScrollPhysics(),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 16, vertical: 8),
                              itemCount: courses.length,
                              itemBuilder: (context, index) {
                                final item = courses[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                        elevation: 1.5,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF0D9488)
                                          .withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      item.code,
                                      style: const TextStyle(
                                        color: Color(0xFF0D9488),
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Text(
                                      item.title,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15),
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.edit_outlined,
                                        color: Colors.indigo, size: 20),
                                    tooltip: 'ویرایش دوره',
                                    onPressed: () => _showAddOrEditCourseDialog(
                                        courseToEdit: item),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline,
                                        color: Colors.red, size: 20),
                                    tooltip: 'حذف دوره',
                                    onPressed: () => _confirmDeleteCourse(item),
                                  ),
                                  const SizedBox(width: 4),
                                  OutlinedButton.icon(
                                    onPressed: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) =>
                                              CourseDetailsScreen(
                                                  preselectedCourseId: item.id),
                                        ),
                                      );
                                    },
                                    icon: const Icon(Icons.settings, size: 16),
                                    label: const Text('تعریف جزئیات',
                                        style: TextStyle(fontSize: 12)),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: const Color(0xFF0D9488),
                                      side: const BorderSide(
                                          color: Color(0xFF0D9488)),
                                      shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(10)),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Wrap(
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: Colors.blueGrey.shade50,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                          color: Colors.blueGrey.shade200),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(Icons.people_alt_outlined,
                                            size: 14,
                                            color: Colors.blueGrey.shade700),
                                        const SizedBox(width: 4),
                                         Text(
                                           'ظرفیت: ${JalaliUtils.formatNumber(item.capacity)} نفر',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: Colors.blueGrey.shade800,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: item.tuitionFeeTomans > 0
                                          ? const Color(0xFF0D9488)
                                              .withOpacity(0.08)
                                          : Colors.orange.shade50,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: item.tuitionFeeTomans > 0
                                            ? const Color(0xFF0D9488)
                                                .withOpacity(0.35)
                                            : Colors.orange.shade200,
                                      ),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Icon(
                                          Icons.payments_outlined,
                                          size: 14,
                                          color: item.tuitionFeeTomans > 0
                                              ? const Color(0xFF0D9488)
                                              : Colors.orange.shade800,
                                        ),
                                        const SizedBox(width: 4),
                                        Text(
                                          item.tuitionFeeTomans > 0
                                              ? 'شهریه: ${JalaliUtils.formatPrice(item.tuitionFeeTomans)} تومان'
                                              : 'شهریه: تعیین‌نشده',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700,
                                            color: item.tuitionFeeTomans > 0
                                                ? const Color(0xFF0D9488)
                                                : Colors.orange.shade900,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                              // Teacher & Schedule information
                              Builder(builder: (context) {
                                final teachersFormatted =
                                    academicRepo.getTeachersFormattedForCourse(item.id);
                                final scheduleFormatted =
                                    academicRepo.getScheduleFormattedForCourse(item.id);
                                final relatedClasses =
                                    academicRepo.getClassesForCourse(item.id);
                                final isConfigured =
                                    teachersFormatted != 'تعیین نشده' ||
                                    scheduleFormatted != 'تعیین نشده';

                                return Container(
                                  margin: const EdgeInsets.only(top: 10),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: isConfigured
                                        ? const Color(0xFF0D9488).withOpacity(0.06)
                                        : Colors.amber.shade50.withOpacity(0.6),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: isConfigured
                                          ? const Color(0xFF0D9488).withOpacity(0.2)
                                          : Colors.amber.shade200,
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.person,
                                            size: 16,
                                            color: isConfigured
                                                ? Colors.purple.shade700
                                                : Colors.amber.shade800,
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: RichText(
                                              text: TextSpan(
                                                style: const TextStyle(
                                                    fontFamily: 'Vazirmatn',
                                                    fontSize: 13,
                                                    color: Colors.black87),
                                                children: [
                                                  const TextSpan(
                                                    text: 'استاد / مدرس دوره: ',
                                                    style: TextStyle(
                                                        fontWeight: FontWeight.bold),
                                                  ),
                                                  TextSpan(
                                                    text: teachersFormatted,
                                                    style: TextStyle(
                                                      fontWeight: isConfigured
                                                          ? FontWeight.bold
                                                          : FontWeight.normal,
                                                      color: isConfigured
                                                          ? Colors.purple.shade900
                                                          : Colors.grey.shade700,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 6),
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.access_time_filled,
                                            size: 16,
                                            color: isConfigured
                                                ? const Color(0xFF0D9488)
                                                : Colors.amber.shade800,
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: RichText(
                                              text: TextSpan(
                                                style: const TextStyle(
                                                    fontFamily: 'Vazirmatn',
                                                    fontSize: 13,
                                                    color: Colors.black87),
                                                children: [
                                                  const TextSpan(
                                                    text: 'روزها و ساعت برگزاری: ',
                                                    style: TextStyle(
                                                        fontWeight: FontWeight.bold),
                                                  ),
                                                  TextSpan(
                                                    text: scheduleFormatted,
                                                    style: TextStyle(
                                                      fontWeight: isConfigured
                                                          ? FontWeight.w600
                                                          : FontWeight.normal,
                                                      color: isConfigured
                                                          ? const Color(0xFF0F766E)
                                                          : Colors.grey.shade700,
                                                    ),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      if (relatedClasses.isNotEmpty) ...[
                                        const SizedBox(height: 6),
                                        Row(
                                          crossAxisAlignment: CrossAxisAlignment.center,
                                          children: [
                                            Icon(Icons.meeting_room_outlined,
                                                size: 15, color: Colors.blueGrey.shade700),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                'کلاس‌های دایر: ${relatedClasses.map((c) => "${c.title}${c.roomName.isNotEmpty ? ' (${c.roomName})' : ''}").join(" • ")}',
                                                style: TextStyle(
                                                    fontSize: 12,
                                                    color: Colors.blueGrey.shade800),
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                      if (!isConfigured) ...[
                                        const SizedBox(height: 4),
                                        Text(
                                          'برای تخصیص استاد و ساعت برگزاری، دکمه «تعریف جزئیات» را انتخاب فرمایید.',
                                          style: TextStyle(
                                              fontSize: 11,
                                              color: Colors.amber.shade900),
                                        ),
                                      ],
                                    ],
                                  ),
                                );
                              }),
                              if (item.description != null &&
                                  item.description!.isNotEmpty) ...[
                                const SizedBox(height: 8),
                                Text(
                                  item.description!,
                                  style: const TextStyle(
                                      color: Colors.grey, fontSize: 13),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
                builder: (context) => const WeeklyScheduleReportScreen()),
          );
        },
        icon: const Icon(Icons.calendar_month),
        label: const Text('مشاهده برنامه هفتگی و کلاس‌ها'),
        backgroundColor: const Color(0xFF0D9488),
        foregroundColor: Colors.white,
      ),
    );
  }
}
