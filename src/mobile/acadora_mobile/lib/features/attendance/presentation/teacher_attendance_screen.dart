import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shamsi_date/shamsi_date.dart';
import '../../../core/jalali_utils.dart';
import '../../academic/data/academic_repository.dart';
import '../../auth/application/auth_controller.dart';
import '../application/attendance_controller.dart';
import '../data/attendance_repository.dart';
import '../data/safety_alert_repository.dart';
import 'widgets/student_attendance_row.dart';
import 'widgets/safety_alert_banner.dart';

final attendanceSearchQueryProvider =
    StateProvider.autoDispose<String>((ref) => '');

final attendanceSelectedClassIdProvider =
    StateProvider.autoDispose<String>((ref) => '');

class TeacherAttendanceScreen extends ConsumerStatefulWidget {
  const TeacherAttendanceScreen({super.key});

  @override
  ConsumerState<TeacherAttendanceScreen> createState() =>
      _TeacherAttendanceScreenState();
}

class _TeacherAttendanceScreenState
    extends ConsumerState<TeacherAttendanceScreen> {
  String? _selectedClassId;

  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // یافتن اطلاعات استاد لاگین شده بر اساس نام یا شماره یا شناسه
  TeacherItem _resolveTeacher(
      AuthState authState, List<TeacherItem> allTeachers) {
    final user = authState.session?.user;
    if (user != null && allTeachers.isNotEmpty) {
      // ۱. جستجو بر اساس تطابق نام
      final matchByName = allTeachers.where((t) {
        final uName = user.fullName.replaceAll('استاد', '').trim();
        final tName = t.fullName.replaceAll('استاد', '').trim();
        return uName.contains(tName) || tName.contains(uName);
      }).firstOrNull;

      if (matchByName != null) return matchByName;

      // ۲. جستجو بر اساس تطابق شناسه یا موبایل
      final matchByIdOrPhone = allTeachers.where((t) {
        return t.id == user.userId ||
            (user.phoneNumber.isNotEmpty && t.mobile == user.phoneNumber);
      }).firstOrNull;

      if (matchByIdOrPhone != null) return matchByIdOrPhone;
    }

    // پیش‌فرض: اولین استاد تعریف‌شده در سامانه یا اطلاعات کاربر جاری
    return allTeachers.isNotEmpty
        ? allTeachers.first
        : TeacherItem(
            id: user?.userId ?? '',
            fullName: user?.fullName ?? '',
            mobile: user?.phoneNumber ?? '',
            skills: '',
          );
  }

  // استخراج کلاس‌های اختصاص‌یافته به این استاد
  List<ClassGroupItem> _resolveTeacherClasses(
      TeacherItem teacher, List<ClassGroupItem> allClassGroups) {
    final list = allClassGroups.where((c) {
      return c.teacherId == teacher.id ||
          c.teacherName.contains(teacher.fullName) ||
          teacher.fullName.contains(c.teacherName);
    }).toList();

    return list.isNotEmpty ? list : allClassGroups;
  }

  // تحلیل وضعیت زمانی کلاس بر اساس روز و ساعت جاری
  ({
    bool isToday,
    bool isOngoingNow,
    bool isUpcomingToday,
    bool isFinishedToday,
    ClassSchedulePatternModel? activePattern,
    String statusText,
    Color statusColor,
    IconData statusIcon,
  }) _evaluateClassTiming(ClassGroupItem classGroup) {
    final now = DateTime.now();
    final jalali = Jalali.fromDateTime(now);
    // روزهای هفته در شمسى: 1 (شنبه) تا 7 (جمعه) -> تبدیل به 0..6
    final currentDayOfWeek = jalali.weekDay - 1;
    final currentMinutes = now.hour * 60 + now.minute;

    ClassSchedulePatternModel? todayPattern;
    for (final pattern in classGroup.schedulePatterns) {
      if (pattern.dayOfWeek == currentDayOfWeek) {
        todayPattern = pattern;
        break;
      }
    }

    if (todayPattern == null) {
      return (
        isToday: false,
        isOngoingNow: false,
        isUpcomingToday: false,
        isFinishedToday: false,
        activePattern: classGroup.schedulePatterns.isNotEmpty
            ? classGroup.schedulePatterns.first
            : null,
        statusText: classGroup.scheduleDaysFormatted,
        statusColor: const Color(0xFF64748B),
        statusIcon: Icons.calendar_today,
      );
    }

    final startMinutes = _parseTimeToMinutes(todayPattern.startTime);
    final endMinutes = _parseTimeToMinutes(todayPattern.endTime);

    // بررسی آیا کلاس هم‌اکنون در حال برگزاری است (با بازه مجاز ۱۵ دقیقه قبل و بعد)
    if (currentMinutes >= (startMinutes - 15) &&
        currentMinutes <= (endMinutes + 15)) {
      return (
        isToday: true,
        isOngoingNow: true,
        isUpcomingToday: false,
        isFinishedToday: false,
        activePattern: todayPattern,
        statusText: '🟢 کلاس جاری (در حال برگزاری)',
        statusColor: const Color(0xFF10B981),
        statusIcon: Icons.play_circle_fill,
      );
    } else if (currentMinutes < startMinutes - 15) {
      final diff = startMinutes - currentMinutes;
      final diffHours = diff ~/ 60;
      final diffMins = diff % 60;
      final timeToStart = diffHours > 0
          ? '$diffHours ساعت و $diffMins دقیقه'
          : '$diffMins دقیقه';

      return (
        isToday: true,
        isOngoingNow: false,
        isUpcomingToday: true,
        isFinishedToday: false,
        activePattern: todayPattern,
        statusText: '🕒 کلاس امروز (شروع تا $timeToStart دیگر)',
        statusColor: const Color(0xFFF59E0B),
        statusIcon: Icons.access_time_filled,
      );
    } else {
      return (
        isToday: true,
        isOngoingNow: false,
        isUpcomingToday: false,
        isFinishedToday: true,
        activePattern: todayPattern,
        statusText: '✅ برگزار شده امروز (${todayPattern.startTime} الی ${todayPattern.endTime})',
        statusColor: const Color(0xFF3B82F6),
        statusIcon: Icons.check_circle,
      );
    }
  }

  int _parseTimeToMinutes(String timeStr) {
    try {
      final clean = JalaliUtils.toEnglishDigits(timeStr).trim();
      final parts = clean.split(':');
      if (parts.length >= 2) {
        final h = int.parse(parts[0]);
        final m = int.parse(parts[1]);
        return h * 60 + m;
      }
    } catch (_) {}
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final authState = ref.watch(authControllerProvider);
    final academicRepo = ref.watch(academicRepositoryProvider);
    final attendanceState = ref.watch(attendanceControllerProvider);
    final studentSearchQuery = ref.watch(attendanceSearchQueryProvider);
    final selectedClassId = ref.watch(attendanceSelectedClassIdProvider);

    final teacher = _resolveTeacher(authState, academicRepo.teachers);
    final teacherClasses =
        _resolveTeacherClasses(teacher, academicRepo.classGroups);

    if (teacherClasses.isEmpty) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('حضور و غیاب کلاسی'),
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.class_outlined, size: 64, color: Colors.grey.shade400),
                const SizedBox(height: 16),
                const Text(
                  'هنوز کلاسی در سامانه تعریف نشده است',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                ),
                const SizedBox(height: 8),
                Text(
                  'مدیر یا منشی آموزشگاه ابتدا باید دوره‌ها، اساتید و کلاس‌های آموزشی را ثبت نمایند.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                ),
              ],
            ),
          ),
        ),
      );
    }

    // تعیین خودکار کلاس فعال جاری بر اساس تاریخ و ساعت
    ClassGroupItem? ongoingClass;
    ClassGroupItem? todayUpcomingClass;
    ClassGroupItem? selectedClass;

    for (final cls in teacherClasses) {
      final timing = _evaluateClassTiming(cls);
      if (timing.isOngoingNow && ongoingClass == null) {
        ongoingClass = cls;
      } else if (timing.isUpcomingToday && todayUpcomingClass == null) {
        todayUpcomingClass = cls;
      }
    }

    final effectiveTargetClass = selectedClassId.isNotEmpty
        ? teacherClasses.firstWhere(
            (c) => c.id == selectedClassId,
            orElse: () => teacherClasses.first,
          )
        : (ongoingClass ?? todayUpcomingClass ?? teacherClasses.first);

    selectedClass = effectiveTargetClass;

    // همگام‌سازی جلسه در کنترلر در صورت تغییر کلاس انتخابی
    final currentSession = attendanceState.activeSession;
    if (currentSession == null ||
        currentSession.classId != selectedClass.id ||
        (currentSession.sessionId == 'session-live-001' &&
            selectedClassId.isNotEmpty)) {
      final timing = _evaluateClassTiming(selectedClass);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref
            .read(attendanceControllerProvider.notifier)
            .loadSessionForClass(selectedClass!, timing.activePattern);
      });
    }

    final session = attendanceState.activeSession ??
        ClassSessionModel(
          sessionId: 'session-${selectedClass.id}',
          classId: selectedClass.id,
          courseTitle: selectedClass.courseTitle,
          roomName: selectedClass.roomName,
          timeString: selectedClass.scheduleTimeFormatted,
          sessionNumber: 4,
          totalSessions: (selectedClass.durationHours / 3).round().clamp(8, 24),
          students: AttendanceController.getStudentsForClass('${selectedClass.id}-${selectedClass.code}-${selectedClass.title}'),
        );

    final timing = _evaluateClassTiming(selectedClass);

    final presentCount = session.students
        .where((s) => s.status == StudentAttendanceStatus.present)
        .length;
    final absentCount = session.students
        .where((s) => s.status == StudentAttendanceStatus.absent)
        .length;
    final lateCount = session.students
        .where((s) => s.status == StudentAttendanceStatus.late)
        .length;
    final excusedCount = session.students
        .where((s) => s.status == StudentAttendanceStatus.excused)
        .length;

    // فیلتر جستجوی هنرجویان در کلاس
    final filteredStudents = session.students.where((s) {
      if (studentSearchQuery.isEmpty) return true;
      return s.studentName.contains(studentSearchQuery.trim());
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: Text(
          'حضور و غیاب کلاس — ${teacher.fullName}',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        elevation: 0,
      ),
      body: Column(
        children: [
          // ۱. سربرگ اطلاعات استاد، تاریخ و زمان زنده
          _buildTeacherContextBar(teacher, theme),

          // ۲. بنر هشدارهای ایمنی فعال (نمایش بلادرنگ بالای همه)
          const SafetyAlertBanner(),

          // ۳. بنر وضعیت جاری کلاس بر اساس ساعت و روز (در حال برگزاری / در انتظار)
          _buildTimingStatusBanner(selectedClass, timing, theme),

          // ۴. نوار انتخاب سریع کلاس‌های استاد (در صورت داشتن چندین کلاس)
          if (teacherClasses.length > 1)
            _buildClassSelectorChips(
                teacherClasses, selectedClass, timing, theme),

          // ۵. کارت خلاصه وضعیت جلسه کلاسی و دکمه سرعت‌بخش «حاضر برای همه»
          _buildSessionSummaryCard(
            session: session,
            selectedClass: selectedClass,
            presentCount: presentCount,
            absentCount: absentCount,
            lateCount: lateCount,
            excusedCount: excusedCount,
            theme: theme,
          ),

          // ۵. نوار جستجو در بین هنرجویان کلاس
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            child: TextField(
              controller: _searchController,
              onChanged: (val) => ref.read(attendanceSearchQueryProvider.notifier).state = val,
              decoration: InputDecoration(
                hintText: 'جستجوی نام هنرجو در لیست کلاس...',
                prefixIcon: const Icon(Icons.search, size: 20),
                suffixIcon: studentSearchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear, size: 18),
                        onPressed: () {
                          _searchController.clear();
                          ref.read(attendanceSearchQueryProvider.notifier).state = '';
                        },
                      )
                    : null,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
                isDense: true,
                filled: true,
                fillColor: Colors.grey.shade50,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey.shade200),
                ),
              ),
            ),
          ),

          const SizedBox(height: 6),

          // ۶. لیست هنرجویان و کنترل‌های سریع حضور و غیاب
          Expanded(
            child: filteredStudents.isEmpty
                ? Center(
                    child: Text(
                      studentSearchQuery.isNotEmpty
                          ? 'هنرجویی با این نام در کلاس یافت نشد'
                          : 'هنرجویی در این کلاس ثبت‌نام نشده است',
                      style: TextStyle(color: Colors.grey.shade600),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.only(bottom: 12),
                    itemCount: filteredStudents.length,
                    itemBuilder: (context, index) {
                      final student = filteredStudents[index];
                      return StudentAttendanceRow(
                        student: student,
                        index: index,
                        onStatusChanged: (newStatus) {
                          ref
                              .read(attendanceControllerProvider.notifier)
                              .updateStudentStatus(
                                  student.studentId, newStatus);
                        },
                      );
                    },
                  ),
          ),
        ],
      ),

      // نوار اقدام پایانی (افزودن مهمان جبرانی و تایید نهایی با ژورنال)
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 10,
              offset: const Offset(0, -4),
            ),
          ],
        ),
        child: Row(
          children: [
            // افزودن هنرجوی مهمان جبرانی
            OutlinedButton.icon(
              onPressed: () => _showAddGuestDialog(context, ref),
              icon: const Icon(Icons.person_add_alt),
              label: const Text('مهمان جبرانی'),
              style: OutlinedButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
              ),
            ),
            const SizedBox(width: 12),
            // ثبت ژورنال کلاسی و تایید نهایی
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () =>
                    _showJournalBottomSheet(context, ref, selectedClass!),
                icon: const Icon(Icons.assignment_turned_in),
                label: const Text('ثبت ژورنال و تایید نهایی'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.colorScheme.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // --- ویجت‌های کمکی رابط کاربری ---

  Widget _buildTeacherContextBar(TeacherItem teacher, ThemeData theme) {
    final now = DateTime.now();
    final timeStr =
        '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 16,
            backgroundColor: theme.colorScheme.primary.withOpacity(0.15),
            child: Icon(Icons.person,
                size: 18, color: theme.colorScheme.primary),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  teacher.fullName,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 13),
                ),
                Text(
                  teacher.skills ?? 'مدرس رسمی آموزشگاه',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.access_time, size: 14, color: Colors.teal),
                const SizedBox(width: 4),
                Text(
                  JalaliUtils.toPersianDigits(timeStr),
                  textDirection: TextDirection.ltr,
                  style: const TextStyle(
                      fontFamily: 'Vazirmatn',
                      fontFamilyFallback: ['Vazirmatn', 'Tahoma', 'sans-serif'],
                      fontWeight: FontWeight.bold,
                      fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTimingStatusBanner(
    ClassGroupItem selectedClass,
    ({
      bool isToday,
      bool isOngoingNow,
      bool isUpcomingToday,
      bool isFinishedToday,
      ClassSchedulePatternModel? activePattern,
      String statusText,
      Color statusColor,
      IconData statusIcon,
    }) timing,
    ThemeData theme,
  ) {
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 12, 16, 6),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: timing.statusColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: timing.statusColor.withOpacity(0.35)),
      ),
      child: Row(
        children: [
          Icon(timing.statusIcon, color: timing.statusColor, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  timing.statusText,
                  style: TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                    color: timing.statusColor,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  '${JalaliUtils.getTodayPersianString()} • ${timing.activePattern != null ? '${timing.activePattern!.startTime} الی ${timing.activePattern!.endTime} (${timing.activePattern!.roomName})' : selectedClass.scheduleTimeFormatted}',
                  style: TextStyle(
                    fontSize: 11,
                    color: Colors.grey.shade700,
                  ),
                ),
              ],
            ),
          ),
          if (timing.isOngoingNow)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xFF10B981),
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                'کلاس زنده',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.bold),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildClassSelectorChips(
    List<ClassGroupItem> classes,
    ClassGroupItem selectedClass,
    ({
      bool isToday,
      bool isOngoingNow,
      bool isUpcomingToday,
      bool isFinishedToday,
      ClassSchedulePatternModel? activePattern,
      String statusText,
      Color statusColor,
      IconData statusIcon,
    }) currentTiming,
    ThemeData theme,
  ) {
    return Container(
      height: 48,
      margin: const EdgeInsets.symmetric(vertical: 4),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 12),
        itemCount: classes.length,
        itemBuilder: (context, index) {
          final cls = classes[index];
          final isSelected = cls.id == selectedClass.id;
          final timing = _evaluateClassTiming(cls);

          return Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: ChoiceChip(
              selected: isSelected,
              onSelected: (selected) {
                if (selected) {
                  ref.read(attendanceSelectedClassIdProvider.notifier).state = cls.id;
                  ref
                      .read(attendanceControllerProvider.notifier)
                      .loadSessionForClass(cls, timing.activePattern);
                }
              },
              avatar: timing.isOngoingNow
                  ? const Icon(Icons.fiber_manual_record,
                      color: Colors.green, size: 14)
                  : (timing.isToday
                      ? const Icon(Icons.today, size: 14, color: Colors.orange)
                      : null),
              label: Text(
                cls.title,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
              selectedColor: theme.colorScheme.primary.withOpacity(0.18),
              backgroundColor: Colors.grey.shade100,
            ),
          );
        },
      ),
    );
  }

  Widget _buildSessionSummaryCard({
    required ClassSessionModel session,
    required ClassGroupItem selectedClass,
    required int presentCount,
    required int absentCount,
    required int lateCount,
    required int excusedCount,
    required ThemeData theme,
  }) {
    return Container(
      padding: const EdgeInsets.all(16),
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            theme.colorScheme.primary,
            theme.colorScheme.primary.withOpacity(0.85),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: theme.colorScheme.primary.withOpacity(0.25),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  session.courseTitle.isNotEmpty
                      ? session.courseTitle
                      : selectedClass.courseTitle,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 15,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  session.timeString,
                  style: const TextStyle(color: Colors.white, fontSize: 12),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '${session.roomName} • کد: ${selectedClass.code}',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
              Text(
                'جلسه ${session.sessionNumber} از ${session.totalSessions}',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
            ],
          ),
          const Divider(color: Colors.white24, height: 18),
          Row(
            children: [
              _buildMetricPill('حاضر', presentCount, const Color(0xFF34D399)),
              const SizedBox(width: 6),
              _buildMetricPill('غایب', absentCount, const Color(0xFFF87171)),
              const SizedBox(width: 6),
              _buildMetricPill('تأخیر', lateCount, const Color(0xFFFBBF24)),
              const SizedBox(width: 6),
              _buildMetricPill('کل', session.students.length, Colors.white70),
              const Spacer(),
              // دکمه سرعت‌بخش حاضر برای همه
              ElevatedButton.icon(
                onPressed: () {
                  ref
                      .read(attendanceControllerProvider.notifier)
                      .markAllPresent();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('همه هنرجویان حاضر علامت‌گذاری شدند'),
                      duration: Duration(seconds: 1),
                    ),
                  );
                },
                icon: const Icon(Icons.done_all, size: 16),
                label: const Text('حاضر برای همه',
                    style:
                        TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.white,
                  foregroundColor: theme.colorScheme.primary,
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildMetricPill(String label, int value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.black.withOpacity(0.15),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        '$label: ${JalaliUtils.toPersianDigits(value.toString())}',
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  void _showAddGuestDialog(BuildContext context, WidgetRef ref) {
    final nameController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('افزودن هنرجوی مهمان جبرانی'),
          content: TextField(
            controller: nameController,
            decoration: const InputDecoration(
              labelText: 'نام و نام خانوادگی هنرجو',
              hintText: 'مثلاً: آرمین رضایی',
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('انصراف'),
            ),
            ElevatedButton(
              onPressed: () {
                if (nameController.text.trim().isNotEmpty) {
                  ref
                      .read(attendanceControllerProvider.notifier)
                      .addMakeupGuest(nameController.text.trim());
                  Navigator.pop(context);
                }
              },
              child: const Text('افزودن'),
            ),
          ],
        );
      },
    );
  }

  void _showJournalBottomSheet(
      BuildContext context, WidgetRef ref, ClassGroupItem selectedClass) {
    final topicsController = TextEditingController(
        text: 'مباحث عملی و تمرینات کارگاهی ${selectedClass.title}');
    final homeworkController = TextEditingController(
        text: 'انجام تمرینات و تکمیل ژورنال برای جلسه آینده');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 24,
            bottom: MediaQuery.of(context).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'ژورنال کلاسی و تایید استاد',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 16),
              TextField(
                controller: topicsController,
                decoration: InputDecoration(
                  labelText: 'مباحث تدریس‌شده جلسه',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: homeworkController,
                decoration: InputDecoration(
                  labelText: 'تکالیف و تمرینات جلسه آینده',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: () async {
                  await ref
                      .read(attendanceControllerProvider.notifier)
                      .submitAttendanceAndConfirm(
                        topicsController.text.trim(),
                        homeworkController.text.trim(),
                      );
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                          'جلسه با موفقیت نهایی و تایید شد (آزادسازی فیش حقوقی)'),
                    ),
                  );
                },
                icon: const Icon(Icons.check_circle),
                label: const Text('تایید رسمی جلسه (Confirm Session)'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
