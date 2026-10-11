import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/academic_repository.dart';
import '../../../core/jalali_utils.dart';
import '../../branches/application/branches_controller.dart';
import '../../users/application/user_management_controller.dart';
import 'widgets/class_schedule_form_dialog.dart';
import 'weekly_schedule_report_screen.dart';
import '../../../core/widgets/rich_text_viewer.dart';

class CourseDetailsScreen extends ConsumerStatefulWidget {
  final String? preselectedCourseId;

  const CourseDetailsScreen({
    super.key,
    this.preselectedCourseId,
  });

  @override
  ConsumerState<CourseDetailsScreen> createState() =>
      _CourseDetailsScreenState();
}

class _CourseDetailsScreenState extends ConsumerState<CourseDetailsScreen> {
  AcademicRepository get _repo => ref.read(academicRepositoryProvider);

  @override
  void initState() {
    super.initState();
    final activeBranch = ref.read(branchesControllerProvider).currentBranch;
    if (activeBranch != null) {
      _repo.setActiveBranchId(activeBranch.branchId);
    }
    // همگام‌سازی از سرور هنگام باز شدن صفحه
    _repo.reload();
    Future.microtask(() {
      if (mounted) {
        ref.read(userManagementControllerProvider.notifier).loadUsers();
      }
    });
  }

  void _showAddOrEditOfferingDialog(
      {CourseOfferingDetailItem? offeringToEdit}) {
    showDialog(
      context: context,
      builder: (context) => ClassScheduleFormDialog(
        offeringToEdit: offeringToEdit,
        preselectedCourseId: widget.preselectedCourseId,
      ),
    );
  }

  void _confirmDeleteOffering(CourseOfferingDetailItem item) {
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
              Text('حذف جزئیات دوره «${item.courseTitle}»',
                  style: const TextStyle(fontSize: 16)),
            ],
          ),
          content: Text(
              'آیا از حذف این کلاس/دوره اجرایی (استاد: ${item.teacherName}) اطمینان دارید؟\nدر صورت وجود هنرجوی ثبت‌نام‌شده، سیستم از حذف آن جلوگیری خواهد کرد.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('انصراف'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                final error = _repo.deleteOfferingDetail(item.id);
                if (error != null) {
                  showDialog(
                    context: context,
                    builder: (context) => AlertDialog(
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16)),
                      title: const Row(
                        children: [
                          Icon(Icons.block, color: Colors.red),
                          SizedBox(width: 8),
                          Text('عدم امکان حذف جزئیات دوره',
                              style: TextStyle(
                                  fontSize: 16, fontWeight: FontWeight.bold)),
                        ],
                      ),
                      content:
                          Text(error, style: const TextStyle(fontSize: 14)),
                      actions: [
                        ElevatedButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('متوجه شدم'),
                        ),
                      ],
                    ),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('جزئیات دوره با موفقیت حذف گردید'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red, foregroundColor: Colors.white),
              child: const Text('حذف جزئیات'),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final offerings = ref.watch(academicRepositoryProvider).offerings;

    return Scaffold(
      appBar: AppBar(
        title: const Text('جزئیات و مشخصات دوره '),
        actions: [
          IconButton(
            icon: const Icon(Icons.calendar_month),
            tooltip: 'برنامه هفتگی و کلاس‌ها',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (context) => const WeeklyScheduleReportScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.add_task),
            onPressed: () => _showAddOrEditOfferingDialog(),
            tooltip: 'تعریف کلاس و زمان‌بندی جدید',
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: Column(
        children: [
          // Banner
          Container(
            width: double.infinity,
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.indigo.shade800, Colors.indigo.shade600],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: Colors.indigo.withOpacity(0.25),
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
                  child: const Icon(Icons.tune, color: Colors.white, size: 30),
                ),
                const SizedBox(width: 16),
                const Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'جزئیات اجرایی دوره‌ها و برنامه کلاس‌ها',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'تعریف مدرس، دستیار/منتور، زمان‌بندی هفتگی، سرفصل‌ها و اتاق برگزاری',
                        style: TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () => _showAddOrEditOfferingDialog(),
                  icon: const Icon(Icons.add, size: 20),
                  label: const Text('ثبت جزئیات و کلاس جدید',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: Colors.indigo.shade900,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 12),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),
          ),

          // Offerings List
          Expanded(
            child: offerings.isEmpty
                ? const Center(child: Text('هیچ جزئیاتی ثبت نشده است'))
                : ListView.builder(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                    itemCount: offerings.length,
                    itemBuilder: (context, index) {
                      final item = offerings[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                        elevation: 2,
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
                                      color: Colors.indigo.shade50,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      item.courseCode,
                                      style: TextStyle(
                                        color: Colors.indigo.shade800,
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      item.courseTitle,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 15),
                                    ),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.edit_outlined,
                                        color: Colors.indigo, size: 20),
                                    tooltip: 'ویرایش جزئیات و زمان‌بندی',
                                    onPressed: () =>
                                        _showAddOrEditOfferingDialog(
                                            offeringToEdit: item),
                                  ),
                                  IconButton(
                                    icon: const Icon(Icons.delete_outline,
                                        color: Colors.red, size: 20),
                                    tooltip: 'حذف جزئیات',
                                    onPressed: () =>
                                        _confirmDeleteOffering(item),
                                  ),
                                ],
                              ),
                              const Divider(height: 20),
                              Wrap(
                                spacing: 16,
                                runSpacing: 8,
                                children: [
                                  Builder(builder: (context) {
                                    final tName = (item.teacherName.isNotEmpty && item.teacherName != 'استاد دوره')
                                        ? item.teacherName
                                        : (_repo.teachers.where((t) => t.id == item.teacherId).firstOrNull?.fullName ?? (item.teacherName.isNotEmpty ? item.teacherName : 'تعیین‌نشده'));
                                    return _buildInfoChip(
                                        Icons.person,
                                        'استاد: $tName',
                                        Colors.purple);
                                  }),
                                  if (item.assistantTeacherName != null &&
                                      item.assistantTeacherName!.trim().isNotEmpty)
                                    _buildInfoChip(
                                        Icons.supervised_user_circle,
                                        'دستیار/منتور: ${item.assistantTeacherName}',
                                        Colors.indigo),
                                  _buildInfoChip(
                                      Icons.access_time,
                                      'مدت: ${item.durationHours} ساعت',
                                      Colors.blue),
                                  _buildInfoChip(
                                      Icons.calendar_today,
                                      'تاریخ شروع: ${item.startDateJalali}',
                                      Colors.amber.shade900),
                                  _buildInfoChip(
                                      Icons.groups,
                                      'ظرفیت: ${item.capacity} نفر',
                                      Colors.teal),
                                  if (item.roomName != null &&
                                      item.roomName!.trim().isNotEmpty)
                                    _buildInfoChip(
                                        Icons.meeting_room_outlined,
                                        'اتاق: ${item.roomName}',
                                        Colors.teal.shade800),
                                  if (item.schedulePatterns != null &&
                                      item.schedulePatterns!.isNotEmpty)
                                    _buildInfoChip(
                                        Icons.schedule,
                                        'جلسات: ${item.schedulePatterns!.map((p) => "${JalaliUtils.toPersianDayName(p.dayName)} (${JalaliUtils.toPersianDigits(p.startTime)} الی ${JalaliUtils.toPersianDigits(p.endTime)})").join("، ")}',
                                        Colors.deepOrange),
                                ],
                              ),
                              const SizedBox(height: 12),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.end,
                                children: [
                                  TextButton.icon(
                                    onPressed: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                            builder: (context) =>
                                                const WeeklyScheduleReportScreen()),
                                      );
                                    },
                                    icon: const Icon(Icons.calendar_month,
                                        size: 16, color: Color(0xFF0D9488)),
                                    label: const Text(
                                      'مشاهده در برنامه هفتگی',
                                      style: TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFF0D9488),
                                          fontWeight: FontWeight.bold),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade50,
                                  borderRadius: BorderRadius.circular(12),
                                  border:
                                      Border.all(color: Colors.grey.shade200),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Row(
                                      children: [
                                        Icon(Icons.format_list_bulleted,
                                            size: 16, color: Color(0xFF0D9488)),
                                        SizedBox(width: 6),
                                        Text('سرفصل‌های آموزشی دوره:',
                                            style: TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 12)),
                                      ],
                                    ),
                                    const SizedBox(height: 6),
                                    AppRichTextViewer(
                                      content: item.syllabus,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoChip(IconData icon, String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 16, color: color),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.bold,
              color: Colors.grey.shade800),
        ),
      ],
    );
  }
}
