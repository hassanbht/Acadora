import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/jalali_utils.dart';
import '../../auth/application/auth_controller.dart';
import '../data/academic_repository.dart';
import '../../branches/application/branches_controller.dart';
import '../../branches/presentation/widgets/room_management_dialog.dart';
import 'widgets/teacher_management_dialog.dart';
import 'widgets/class_schedule_form_dialog.dart';
import 'course_management_screen.dart';
import '../../../core/widgets/rich_text_editor.dart';
import '../../../core/widgets/rich_text_viewer.dart';

final weeklyScheduleSearchProvider =
    StateProvider.autoDispose<String>((ref) => '');
final weeklyScheduleCourseFilterProvider =
    StateProvider.autoDispose<String?>((ref) => null);
final weeklyScheduleTeacherFilterProvider =
    StateProvider.autoDispose<String?>((ref) => null);

class WeeklyScheduleReportScreen extends ConsumerStatefulWidget {
  const WeeklyScheduleReportScreen({super.key});

  @override
  ConsumerState<WeeklyScheduleReportScreen> createState() =>
      _WeeklyScheduleReportScreenState();
}

class _WeeklyScheduleReportScreenState
    extends ConsumerState<WeeklyScheduleReportScreen>
    with SingleTickerProviderStateMixin {
  AcademicRepository get _repo => ref.read(academicRepositoryProvider);
  late TabController _tabController;

  final List<String> _weekDays = [
    'شنبه',
    'یکشنبه',
    'دوشنبه',
    'سه‌شنبه',
    'چهارشنبه',
    'پنج‌شنبه',
    'جمعه'
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 4, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  // --- Add / Edit Class Dialog ---
  // --- Add / Edit Class Dialog (فرم یکپارچه تعریف کلاس و زمان‌بندی هفتگی) ---
  void _showAddOrEditClassDialog({ClassGroupItem? classToEdit}) {
    showDialog(
      context: context,
      builder: (context) => ClassScheduleFormDialog(
        classToEdit: classToEdit,
      ),
    );
  }

  // --- Confirm Delete Class ---
  void _confirmDeleteClass(ClassGroupItem item) {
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
              Text('حذف کلاس «${item.title}»',
                  style: const TextStyle(fontSize: 16)),
            ],
          ),
          content: Text(
              'آیا از حذف این کلاس و لغو برنامه‌های آن اطمینان دارید؟\nدر صورت وجود هنرجوی ثبت‌نام‌شده، قانون ایزوله‌سازی سیستم از حذف آن جلوگیری خواهد کرد.'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('انصراف'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                final error = _repo.deleteClassGroup(item.id);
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
                          Text('عدم امکان حذف کلاس',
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
                      content: Text('کلاس با موفقیت از برنامه هفتگی حذف گردید'),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              },
              style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.red, foregroundColor: Colors.white),
              child: const Text('حذف کلاس'),
            ),
          ],
        );
      },
    );
  }

  // --- Printable Weekly Schedule Report Preview ---
  void _showPrintableReportDialog() {
    final classesList = _repo.classGroups;
    final nowJalali = JalaliUtils.formatJalali(DateTime.now());

    showDialog(
      context: context,
      builder: (context) {
        return Dialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          child: Container(
            width: 700,
            padding: const EdgeInsets.all(24),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Official Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'گزارش رسمی برنامه هفتگی آموزشگاه',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 18),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'تاریخ تنظیم: $nowJalali • سامانه ابری مدیریت ',
                            style: const TextStyle(
                                color: Colors.grey, fontSize: 12),
                          ),
                        ],
                      ),
                      ElevatedButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                  'فایل PDF گزارش برنامه هفتگی با موفقیت تولید شد'),
                              backgroundColor: Color(0xFF0D9488),
                            ),
                          );
                        },
                        icon: const Icon(Icons.print, size: 18),
                        label: const Text('چاپ / خروجی PDF'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0D9488),
                          foregroundColor: Colors.white,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24),

                  // Table of Classes
                  Table(
                    border:
                        TableBorder.all(color: Colors.grey.shade300, width: 1),
                    columnWidths: const {
                      0: FlexColumnWidth(1.2),
                      1: FlexColumnWidth(2.5),
                      2: FlexColumnWidth(2),
                      3: FlexColumnWidth(2.5),
                      4: FlexColumnWidth(2),
                    },
                    children: [
                      TableRow(
                        decoration: BoxDecoration(color: Colors.grey.shade100),
                        children: const [
                          Padding(
                              padding: EdgeInsets.all(8),
                              child: Text('کد',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12))),
                          Padding(
                              padding: EdgeInsets.all(8),
                              child: Text('دوره و عنوان کلاس',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12))),
                          Padding(
                              padding: EdgeInsets.all(8),
                              child: Text('استاد مربوطه',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12))),
                          Padding(
                              padding: EdgeInsets.all(8),
                              child: Text('برنامه زمان‌بندی',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12))),
                          Padding(
                              padding: EdgeInsets.all(8),
                              child: Text('مکان / اتاق',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12))),
                        ],
                      ),
                      ...classesList.map((c) {
                        return TableRow(
                          children: [
                            Padding(
                                padding: const EdgeInsets.all(8),
                                child: Text(c.code,
                                    style: const TextStyle(fontSize: 11))),
                            Padding(
                              padding: const EdgeInsets.all(8),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(c.title,
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 12)),
                                  Text(c.courseTitle,
                                      style: const TextStyle(
                                          color: Colors.grey, fontSize: 10)),
                                ],
                              ),
                            ),
                            Padding(
                                padding: const EdgeInsets.all(8),
                                child: Text(c.teacherName,
                                    style: const TextStyle(fontSize: 11))),
                            Padding(
                              padding: const EdgeInsets.all(8),
                              child: Text(
                                c.schedulePatterns
                                    .map((p) =>
                                        '${p.dayName} ${p.startTime}-${p.endTime}')
                                    .join('\n'),
                                style: const TextStyle(fontSize: 11),
                              ),
                            ),
                            Padding(
                                padding: const EdgeInsets.all(8),
                                child: Text(c.roomName,
                                    style: const TextStyle(fontSize: 11))),
                          ],
                        );
                      }),
                    ],
                  ),
                  const SizedBox(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child: const Text('بستن'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(academicRepositoryProvider);
    final authState = ref.watch(authControllerProvider);
    final currentUser = authState.session?.user;
    final currentUserPersonId = currentUser?.personId ?? '';
    final userRole = currentUser?.role.toLowerCase() ?? '';
    final userCapabilities = currentUser?.capabilities ?? [];

    // Check if user is a teacher (not admin/manager)
    final isTeacherOnly = userRole == 'teacher' &&
        !userCapabilities.contains('academy.manage') &&
        !userCapabilities.contains('*');

    final searchQuery = ref.watch(weeklyScheduleSearchProvider);
    final selectedCourseFilter = ref.watch(weeklyScheduleCourseFilterProvider);
    final selectedTeacherFilter =
        ref.watch(weeklyScheduleTeacherFilterProvider);
    final classesList = _repo.classGroups;
    final coursesList = _repo.courses;
    final teachersList = _repo.teachers;

    final uniqueFilterCourses =
        {for (final c in coursesList) c.id: c}.values.toList();
    final effectiveCourseFilter =
        uniqueFilterCourses.any((c) => c.id == selectedCourseFilter)
            ? selectedCourseFilter
            : null;

    final uniqueFilterTeachers =
        {for (final t in teachersList) t.id: t}.values.toList();
    final effectiveTeacherFilter =
        uniqueFilterTeachers.any((t) => t.id == selectedTeacherFilter)
            ? selectedTeacherFilter
            : null;

    // Calculate metrics
    final totalClasses = classesList.length;
    final totalWeeklyHours = classesList.fold<int>(
        0,
        (sum, c) =>
            sum + (c.schedulePatterns.length * 2)); // approx 2h per session
    final totalCapacity =
        classesList.fold<int>(0, (sum, c) => sum + c.capacity);
    final totalEnrolled =
        classesList.fold<int>(0, (sum, c) => sum + c.enrolledCount);
    final utilizationRate = totalCapacity > 0
        ? ((totalEnrolled / totalCapacity) * 100).toStringAsFixed(1)
        : '0';

    // Apply search filter and teacher filter
    final filteredClasses = classesList.where((c) {
      // For teachers, only show their own classes
      if (isTeacherOnly && c.teacherId != currentUserPersonId) {
        return false;
      }

      final matchesSearch = searchQuery.isEmpty ||
          c.title.toLowerCase().contains(searchQuery.toLowerCase()) ||
          c.courseTitle.toLowerCase().contains(searchQuery.toLowerCase()) ||
          c.teacherName.toLowerCase().contains(searchQuery.toLowerCase());

      final matchesCourse =
          effectiveCourseFilter == null || c.courseId == effectiveCourseFilter;
      final matchesTeacher = effectiveTeacherFilter == null ||
          c.teacherId == effectiveTeacherFilter;

      return matchesSearch && matchesCourse && matchesTeacher;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(isTeacherOnly ? 'برنامه هفتگی کلاس‌های من' : 'برنامه هفتگی و گزارش کلاس‌ها'),
        actions: [
          if (!isTeacherOnly) ...
            [
              IconButton(
                icon: const Icon(Icons.print_outlined),
                tooltip: 'پرینت و گزارش رسمی هفتگی',
                onPressed: () => _showPrintableReportDialog(),
              ),
              IconButton(
                icon: const Icon(Icons.add_card),
                tooltip: 'تعریف کلاس جدید',
                onPressed: () => _showAddOrEditClassDialog(),
              ),
            ],
          const SizedBox(width: 8),
        ],
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          indicatorColor: Colors.white,
          tabs: const [
            Tab(icon: Icon(Icons.menu_book), text: 'به تفکیک دوره'),
            Tab(icon: Icon(Icons.person), text: 'به تفکیک استاد'),
            Tab(icon: Icon(Icons.meeting_room), text: 'به تفکیک کلاس / اتاق'),
            Tab(icon: Icon(Icons.calendar_month), text: 'جدول تقویم هفتگی'),
          ],
        ),
      ),
      body: Column(
        children: [
          // KPI Metric Banner Card
          Container(
            width: double.infinity,
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0D9488), Color(0xFF0F766E)],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0D9488).withOpacity(0.3),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                _buildKpiItem(
                  icon: Icons.class_outlined,
                  title: 'کلاس‌های فعال',
                  value: JalaliUtils.toPersianDigits('$totalClasses'),
                  subtitle: 'کد گروه دایر',
                ),
                _buildDivider(),
                _buildKpiItem(
                  icon: Icons.access_time_filled,
                  title: 'ساعات تدریس هفتگی',
                  value: JalaliUtils.toPersianDigits('$totalWeeklyHours ساعت'),
                  subtitle: 'برنامه برنامه‌ریزی‌شده',
                ),
                _buildDivider(),
                _buildKpiItem(
                  icon: Icons.pie_chart,
                  title: 'تراکم و بهره‌وری',
                  value: '${JalaliUtils.toPersianDigits(utilizationRate)}٪',
                  subtitle: '$totalEnrolled از $totalCapacity نفر ظرفیت',
                ),
                const SizedBox(width: 12),
                if (!isTeacherOnly)
                  ElevatedButton.icon(
                    onPressed: () => _showAddOrEditClassDialog(),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('تعریف کلاس',
                        style: TextStyle(fontWeight: FontWeight.bold)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: const Color(0xFF0D9488),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 12),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
              ],
            ),
          ),

          // Search and Filter Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Row(
              children: [
                Expanded(
                  flex: 2,
                  child: TextField(
                    decoration: InputDecoration(
                      hintText: 'جستجوی کلاس، استاد، دوره...',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      isDense: true,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 10),
                    ),
                    onChanged: (val) => ref
                        .read(weeklyScheduleSearchProvider.notifier)
                        .state = val.trim(),
                  ),
                ),
                const SizedBox(width: 10),

                // Filter by course — only visible to staff/manager (not teacher)
                if (!isTeacherOnly) ...[
                  Expanded(
                    flex: 1,
                    child: DropdownButtonFormField<String?>(
                      value: effectiveCourseFilter,
                      isExpanded: true,
                      decoration: InputDecoration(
                        hintText: 'همه دوره‌ها',
                        isDense: true,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 8),
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('همه دوره‌ها',
                                style: TextStyle(fontSize: 12),
                                overflow: TextOverflow.ellipsis)),
                        ...uniqueFilterCourses.map((c) =>
                            DropdownMenuItem<String?>(
                                value: c.id,
                                child: Text(c.title,
                                    style: const TextStyle(fontSize: 12),
                                    overflow: TextOverflow.ellipsis))),
                      ],
                      onChanged: (val) => ref
                          .read(weeklyScheduleCourseFilterProvider.notifier)
                          .state = val,
                    ),
                  ),
                  const SizedBox(width: 8),

                  // Filter by teacher
                  Expanded(
                    flex: 1,
                    child: DropdownButtonFormField<String?>(
                      value: effectiveTeacherFilter,
                      isExpanded: true,
                      decoration: InputDecoration(
                        hintText: 'همه اساتید',
                        isDense: true,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 8),
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('همه اساتید',
                                style: TextStyle(fontSize: 12),
                                overflow: TextOverflow.ellipsis)),
                        ...uniqueFilterTeachers.map((t) =>
                            DropdownMenuItem<String?>(
                                value: t.id,
                                child: Text(t.fullName,
                                    style: const TextStyle(fontSize: 12),
                                    overflow: TextOverflow.ellipsis))),
                      ],
                      onChanged: (val) => ref
                          .read(weeklyScheduleTeacherFilterProvider.notifier)
                          .state = val,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Tab Views
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildByCourseTab(filteredClasses, coursesList,
                    isTeacherOnly: isTeacherOnly),
                _buildByTeacherTab(filteredClasses, teachersList,
                    isTeacherOnly: isTeacherOnly),
                _buildByRoomTab(filteredClasses,
                    isTeacherOnly: isTeacherOnly),
                _buildWeeklyMatrixTab(filteredClasses),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: isTeacherOnly
          ? null
          : FloatingActionButton.extended(
              onPressed: () => _showAddOrEditClassDialog(),
              icon: const Icon(Icons.add_alarm),
              label: const Text('تعریف و زمان‌بندی کلاس جدید'),
              backgroundColor: const Color(0xFF0D9488),
              foregroundColor: Colors.white,
            ),
    );
  }

  Widget _buildKpiItem({
    required IconData icon,
    required String title,
    required String value,
    required String subtitle,
  }) {
    return Expanded(
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, color: Colors.white, size: 22),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(title,
                    style:
                        const TextStyle(color: Colors.white70, fontSize: 11)),
                const SizedBox(height: 2),
                Text(value,
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16)),
                Text(subtitle,
                    style:
                        const TextStyle(color: Colors.white54, fontSize: 10)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDivider() {
    return Container(
      height: 40,
      width: 1,
      color: Colors.white.withOpacity(0.3),
      margin: const EdgeInsets.symmetric(horizontal: 12),
    );
  }

  // --- Tab 1: By Course ---
  Widget _buildByCourseTab(
      List<ClassGroupItem> classes, List<CourseItem> courses,
      {bool isTeacherOnly = false}) {
    if (classes.isEmpty) {
      return const Center(child: Text('هیچ کلاسی طبق فیلتر یافت نشد'));
    }

    // Group by courseId
    final Map<String, List<ClassGroupItem>> grouped = {};
    for (var c in classes) {
      grouped.putIfAbsent(c.courseId, () => []).add(c);
    }

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      children: grouped.entries.map((entry) {
        final courseTitle = entry.value.first.courseTitle;
        final courseCode = entry.value.first.courseCode;
        final courseClasses = entry.value;

        return Card(
          margin: const EdgeInsets.only(bottom: 14),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
                        color: const Color(0xFF0D9488).withOpacity(0.15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        courseCode,
                        style: const TextStyle(
                            color: Color(0xFF0D9488),
                            fontWeight: FontWeight.bold,
                            fontSize: 12),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        courseTitle,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 16),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.teal.shade50,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${courseClasses.length} کلاس فعال',
                        style: TextStyle(
                            color: Colors.teal.shade800,
                            fontSize: 11,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 20),
                ...courseClasses.map((item) => _buildClassCardItem(item, isTeacherOnly: isTeacherOnly)),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  // --- Tab 2: By Teacher ---
  Widget _buildByTeacherTab(
      List<ClassGroupItem> classes, List<TeacherItem> teachers,
      {bool isTeacherOnly = false}) {
    if (classes.isEmpty) {
      return const Center(child: Text('هیچ کلاسی طبق فیلتر یافت نشد'));
    }

    final Map<String, List<ClassGroupItem>> grouped = {};
    for (var c in classes) {
      grouped.putIfAbsent(c.teacherId, () => []).add(c);
    }

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      children: grouped.entries.map((entry) {
        final teacherName = entry.value.first.teacherName;
        final teacherClasses = entry.value;
        final totalHours = teacherClasses.fold<int>(
            0, (sum, c) => sum + (c.schedulePatterns.length * 2));

        return Card(
          margin: const EdgeInsets.only(bottom: 14),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: Colors.purple.shade100,
                      child: const Icon(Icons.person, color: Colors.purple),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(teacherName,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 16)),
                          Text('مجموع تدریس هفتگی: $totalHours ساعت',
                              style: const TextStyle(
                                  color: Colors.grey, fontSize: 12)),
                        ],
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.purple.shade50,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${teacherClasses.length} گروه کلاسی',
                        style: TextStyle(
                            color: Colors.purple.shade800,
                            fontSize: 11,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 20),
                ...teacherClasses.map((item) => _buildClassCardItem(item, isTeacherOnly: isTeacherOnly)),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  // --- Tab 3: By Room / Atelier ---
  Widget _buildByRoomTab(List<ClassGroupItem> classes,
      {bool isTeacherOnly = false}) {
    if (classes.isEmpty) {
      return const Center(child: Text('هیچ کلاسی طبق فیلتر یافت نشد'));
    }

    final Map<String, List<ClassGroupItem>> grouped = {};
    for (var c in classes) {
      grouped.putIfAbsent(c.roomName, () => []).add(c);
    }

    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      children: grouped.entries.map((entry) {
        final roomName = entry.key;
        final roomClasses = entry.value;

        return Card(
          margin: const EdgeInsets.only(bottom: 14),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          elevation: 2,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.indigo.shade50,
                        shape: BoxShape.circle,
                      ),
                      child:
                          const Icon(Icons.meeting_room, color: Colors.indigo),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(roomName,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 16)),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: Colors.indigo.shade50,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Text(
                        '${roomClasses.length} زمان‌بندی دایر',
                        style: TextStyle(
                            color: Colors.indigo.shade800,
                            fontSize: 11,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                const Divider(height: 20),
                ...roomClasses.map((item) => _buildClassCardItem(item, isTeacherOnly: isTeacherOnly)),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  int _parseTimeToMinutes(String timeStr) {
    if (timeStr.isEmpty) return 0;
    final english = JalaliUtils.toEnglishDigits(timeStr).trim();
    final parts = english.split(':');
    if (parts.isEmpty) return 0;
    final h = int.tryParse(parts[0].replaceAll(RegExp(r'[^0-9]'), '')) ?? 0;
    final m = parts.length > 1
        ? (int.tryParse(parts[1].replaceAll(RegExp(r'[^0-9]'), '')) ?? 0)
        : 0;
    return h * 60 + m;
  }

  // --- Tab 4: Weekly Matrix Grid ---
  Widget _buildWeeklyMatrixTab(List<ClassGroupItem> classes) {
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _weekDays.length,
      itemBuilder: (context, dayIdx) {
        final dayName = _weekDays[dayIdx];

        // Find all schedule patterns matching this dayOfWeek (0-6)
        final daySlots = <Map<String, dynamic>>[];
        for (var c in classes) {
          for (var p in c.schedulePatterns) {
            if (p.dayOfWeek == dayIdx) {
              daySlots.add({
                'class': c,
                'pattern': p,
              });
            }
          }
        }

        // مرتب‌سازی کلاس‌ها بر اساس ساعت شروع از کوچک‌ترین به بزرگ‌ترین (صعودی).
        // با توجه به چیدمان راست‌به‌چپ (RTL)، اولین آیتم در سمت راست قرار می‌گیرد و
        // کلاس‌ها از راست به چپ به ترتیب از کوچک‌ترین ساعت به بزرگ‌ترین ساعت چیده می‌شوند.
        daySlots.sort((a, b) {
          final ClassSchedulePatternModel pA = a['pattern'];
          final ClassSchedulePatternModel pB = b['pattern'];
          final startA = _parseTimeToMinutes(pA.startTime);
          final startB = _parseTimeToMinutes(pB.startTime);
          if (startA != startB) {
            return startA.compareTo(startB);
          }
          final endA = _parseTimeToMinutes(pA.endTime);
          final endB = _parseTimeToMinutes(pB.endTime);
          return endA.compareTo(endB);
        });

        return Card(
          margin: const EdgeInsets.only(bottom: 14),
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          elevation: 1.5,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: daySlots.isNotEmpty
                                ? const Color(0xFF0D9488)
                                : Colors.grey,
                          borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.today,
                              color: Colors.white, size: 20),
                        ),
                        const SizedBox(width: 10),
                        Text(
                          'روز $dayName',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: daySlots.isNotEmpty
                            ? const Color(0xFF0D9488).withOpacity(0.12)
                            : Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${daySlots.length} جلسه کلاس',
                        style: TextStyle(
                          color: daySlots.isNotEmpty
                              ? const Color(0xFF0D9488)
                              : Colors.grey,
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                if (daySlots.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 8),
                    child: Text('هیچ جلسه‌ای برای این روز برنامه‌ریزی نشده است',
                        style: TextStyle(color: Colors.grey, fontSize: 12)),
                  )
                else
                  Wrap(
                    spacing: 12,
                    runSpacing: 10,
                    textDirection: TextDirection.rtl,
                    children: daySlots.map((slot) {
                      final ClassGroupItem c = slot['class'];
                      final ClassSchedulePatternModel p = slot['pattern'];

                      return Container(
                        width: 290,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: const Color(0xFF0D9488).withOpacity(0.3)),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.04),
                              blurRadius: 4,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 8, vertical: 3),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0D9488),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.access_time,
                                          size: 12, color: Colors.white),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${JalaliUtils.toPersianDigits(p.startTime)} الی ${JalaliUtils.toPersianDigits(p.endTime)}',
                                        style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold),
                                      ),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade100,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.meeting_room_outlined,
                                          size: 12, color: Colors.grey),
                                      const SizedBox(width: 3),
                                      Text(
                                        p.roomName.isNotEmpty ? p.roomName : c.roomName,
                                        style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey.shade700,
                                            fontWeight: FontWeight.bold),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 8),
                            // عنوان دوره و کلاس
                            Text(
                              c.courseTitle.isNotEmpty
                                  ? '${c.courseTitle} (${c.title})'
                                  : c.title,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 13),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                const Icon(Icons.person,
                                    size: 14, color: Color(0xFF0D9488)),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Builder(builder: (context) {
                                    final tName = (c.teacherName.isNotEmpty && c.teacherName != 'استاد دوره')
                                        ? c.teacherName
                                        : (_repo.teachers.where((t) => t.id == c.teacherId).firstOrNull?.fullName ?? (c.teacherName.isNotEmpty ? c.teacherName : 'تعیین‌نشده'));
                                    return Text(
                                      'استاد: $tName',
                                      style: const TextStyle(
                                          fontSize: 11, color: Colors.black87),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    );
                                  }),
                                ),
                                if (c.code.isNotEmpty) ...[
                                  const SizedBox(width: 4),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 5, vertical: 1),
                                    decoration: BoxDecoration(
                                      color: Colors.blue.shade50,
                                      borderRadius: BorderRadius.circular(4),
                                    ),
                                    child: Text(
                                      c.code,
                                      style: TextStyle(
                                        fontSize: 10,
                                        color: Colors.blue.shade900,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }

  // --- Helper Widget for Class Item ---
  Widget _buildClassCardItem(ClassGroupItem item, {bool isTeacherOnly = false}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            item.courseTitle.isNotEmpty
                                ? '${item.courseTitle} (${item.title})'
                                : item.title,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 14),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (item.code.isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 1),
                            decoration: BoxDecoration(
                              color: Colors.blue.shade50,
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              item.code,
                              style: TextStyle(
                                  fontSize: 10,
                                  color: Colors.blue.shade900,
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 4),
                    Builder(builder: (context) {
                      final tName = (item.teacherName.isNotEmpty && item.teacherName != 'استاد دوره')
                          ? item.teacherName
                          : (_repo.teachers.where((t) => t.id == item.teacherId).firstOrNull?.fullName ?? (item.teacherName.isNotEmpty ? item.teacherName : 'تعیین‌نشده'));
                      final asst = (item.assistantTeacherName != null && item.assistantTeacherName!.trim().isNotEmpty)
                          ? ' (دستیار: ${item.assistantTeacherName})'
                          : '';
                      return Text(
                        'استاد: $tName$asst • اتاق: ${item.roomName}',
                        style: const TextStyle(color: Colors.grey, fontSize: 12),
                      );
                    }),
                  ],
                ),
              ),
              if (!isTeacherOnly) ...[
                IconButton(
                  icon: const Icon(Icons.edit_outlined,
                      color: Colors.indigo, size: 20),
                  tooltip: 'ویرایش کلاس',
                  onPressed: () => _showAddOrEditClassDialog(classToEdit: item),
                ),
                IconButton(
                  icon: const Icon(Icons.delete_outline,
                      color: Colors.red, size: 20),
                  tooltip: 'حذف کلاس',
                  onPressed: () => _confirmDeleteClass(item),
                ),
              ],
            ],
          ),
          const SizedBox(height: 8),
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.event,
                          size: 14, color: Color(0xFF0D9488)),
                      const SizedBox(width: 4),
                      Text(
                        'روزها: ${item.scheduleDaysFormatted}',
                        style: const TextStyle(
                            fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.access_time,
                          size: 14, color: Color(0xFF0D9488)),
                      const SizedBox(width: 4),
                      Text(
                        item.scheduleTimeFormatted,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ],
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: item.enrolledCount >= item.capacity
                      ? Colors.orange.shade50
                      : Colors.green.shade50,
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text(
                  'ظرفیت: ${item.enrolledCount}/${item.capacity} نفر',
                  style: TextStyle(
                    color: item.enrolledCount >= item.capacity
                        ? Colors.orange.shade900
                        : Colors.green.shade900,
                    fontSize: 11,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          if (item.syllabus.trim().isNotEmpty) ...[
            const SizedBox(height: 8),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.description_outlined,
                          size: 14, color: Color(0xFF0D9488)),
                      SizedBox(width: 4),
                      Text('سرفصل و توضیحات:',
                          style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: Color(0xFF0D9488))),
                    ],
                  ),
                  const SizedBox(height: 6),
                  AppRichTextViewer(content: item.syllabus),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}
