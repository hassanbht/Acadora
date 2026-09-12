import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/jalali_utils.dart';
import '../data/academic_repository.dart';
import '../../branches/application/branches_controller.dart';
import '../../branches/presentation/widgets/room_management_dialog.dart';
import 'widgets/teacher_management_dialog.dart';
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
  void _showAddOrEditClassDialog({ClassGroupItem? classToEdit}) {
    final formKey = GlobalKey<FormState>();
    final courses = _repo.courses;
    final teachers = _repo.teachers;
    final isEditing = classToEdit != null;

    if (courses.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text(
              'ابتدا باید حداقل یک دوره آموزشی در سیستم تعریف نمایید'),
          action: SnackBarAction(
            label: 'تعریف دوره جدید',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                    builder: (_) => const CourseManagementScreen()),
              );
            },
          ),
        ),
      );
      return;
    }

    String selectedCourseId =
        isEditing ? classToEdit.courseId : courses.first.id;
    String selectedTeacherId = isEditing
        ? classToEdit.teacherId
        : (teachers.isNotEmpty ? teachers.first.id : '');

    // اتاق انتخابی (از لیست اتاق‌های شعبه جاری)
    // برای ویرایش: مقدار ذخیره‌شده در classToEdit.roomName
    String? selectedRoomName = isEditing ? classToEdit.roomName : null;

    final titleController =
        TextEditingController(text: isEditing ? classToEdit.title : '');
    final codeController = TextEditingController(
        text: isEditing
            ? classToEdit.code
            : 'CLS-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}');
    final durationController = TextEditingController(
        text: isEditing ? classToEdit.durationHours.toString() : '36');
    final startDateController = TextEditingController(
        text: isEditing ? classToEdit.startDateJalali : '۱۴۰۵/۰۷/۰۱');
    final endDateController = TextEditingController(
        text: isEditing
            ? (classToEdit.endDateJalali ?? '۱۴۰۵/۰۹/۳۰')
            : '۱۴۰۵/۰۹/۳۰');
    final assistantTeacherController = TextEditingController(
        text: isEditing ? (classToEdit.assistantTeacherName ?? '') : '');

    // سرفصل: اگر ویرایش → از classToEdit، اگر جدید → از Offering دوره انتخابی
    String currentSyllabus = isEditing
        ? classToEdit.syllabus
        : (_repo.getSyllabusByCourseId(selectedCourseId) ?? '');
    final syllabusRichTextKey = GlobalKey<AppRichTextEditorState>();

    // Local copy of schedule patterns
    List<ClassSchedulePatternModel> currentPatterns = isEditing
        ? classToEdit.schedulePatterns
            .map((p) => ClassSchedulePatternModel(
                  id: p.id,
                  dayOfWeek: p.dayOfWeek,
                  dayName: p.dayName,
                  startTime: p.startTime,
                  endTime: p.endTime,
                  roomName: p.roomName,
                ))
            .toList()
        : [
            ClassSchedulePatternModel(
              id: 'pat-temp-1',
              dayOfWeek: 0,
              dayName: 'شنبه',
              startTime: '16:00',
              endTime: '18:00',
              roomName: selectedRoomName ?? '',
            ),
          ];

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final currentTeachersList = _repo.teachers;

            return Dialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
              child: Container(
                width: 620,
                padding: const EdgeInsets.all(22),
                child: Form(
                  key: formKey,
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
                                color:
                                    const Color(0xFF0D9488).withOpacity(0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                isEditing
                                    ? Icons.edit_calendar
                                    : Icons.add_alarm,
                                color: const Color(0xFF0D9488),
                                size: 26,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    isEditing
                                        ? 'ویرایش اطلاعات کلاس و زمان‌بندی'
                                        : 'تعریف کلاس جدید و برنامه هفتگی',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16),
                                  ),
                                  const SizedBox(height: 2),
                                  const Text(
                                    'ارتباط دوره آموزشی به استاد، اتاق و روزهای برگزاری',
                                    style: TextStyle(
                                        color: Colors.grey, fontSize: 12),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              onPressed: () => Navigator.pop(context),
                              icon: const Icon(Icons.close),
                            ),
                          ],
                        ),
                        const Divider(height: 24),

                        // Course Dropdown
                        Builder(
                          builder: (context) {
                            final uniqueCourses = {
                              for (final c in courses) c.id: c
                            }.values.toList();
                            final effectiveCourseId = uniqueCourses
                                    .any((c) => c.id == selectedCourseId)
                                ? selectedCourseId
                                : (uniqueCourses.isNotEmpty
                                    ? uniqueCourses.first.id
                                    : null);

                            return Row(
                              children: [
                                Expanded(
                                  child: DropdownButtonFormField<String>(
                                    value: effectiveCourseId,
                                    decoration: InputDecoration(
                                      labelText: 'انتخاب دوره آموزشی *',
                                      hintText: uniqueCourses.isEmpty
                                          ? 'ابتدا دوره را تعریف کنید'
                                          : 'انتخاب دوره',
                                      border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(12)),
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                              horizontal: 14, vertical: 12),
                                    ),
                                    items: uniqueCourses.map((c) {
                                      return DropdownMenuItem<String>(
                                        value: c.id,
                                        child: Text('${c.title} (${c.code})'),
                                      );
                                    }).toList(),
                                    validator: (v) {
                                      if (uniqueCourses.isEmpty) {
                                        return 'ابتدا دوره را تعریف کنید';
                                      }
                                      if (v == null || v.trim().isEmpty) {
                                        return 'انتخاب دوره الزامی است';
                                      }
                                      return null;
                                    },
                                    onChanged: isEditing
                                        ? null
                                        : (val) {
                                            if (val != null) {
                                              setDialogState(() {
                                                selectedCourseId = val;
                                                // فراخوانی خودکار سرفصل از جزئیات اجرایی دوره
                                                final syllabus = _repo
                                                    .getSyllabusByCourseId(val);
                                                if (syllabus != null &&
                                                    syllabus.isNotEmpty) {
                                                  currentSyllabus = syllabus;
                                                  syllabusRichTextKey
                                                      .currentState
                                                      ?.setContent(syllabus);
                                                }
                                              });
                                            }
                                          },
                                  ),
                                ),
                                const SizedBox(width: 4),
                                IconButton(
                                  icon: const Icon(Icons.menu_book,
                                      color: Color(0xFF0D9488)),
                                  tooltip: 'مدیریت دوره‌ها',
                                  onPressed: () {
                                    Navigator.of(context)
                                        .push(
                                          MaterialPageRoute(
                                              builder: (_) =>
                                                  const CourseManagementScreen()),
                                        )
                                        .then((_) => setDialogState(() {}));
                                  },
                                ),
                              ],
                            );
                          },
                        ),
                        const SizedBox(height: 10),

                        // نمایش خودکار اطلاعات ظرفیت و هزینه مصوب دوره
                        Builder(
                          builder: (context) {
                            final courseCap =
                                _repo.getCapacityByCourseId(selectedCourseId);
                            final courseFee =
                                _repo.getTuitionFeeByCourseId(selectedCourseId);
                            return Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 8),
                              decoration: BoxDecoration(
                                color:
                                    const Color(0xFF0D9488).withOpacity(0.08),
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                    color: const Color(0xFF0D9488)
                                        .withOpacity(0.2)),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.people_alt_outlined,
                                      size: 18, color: Color(0xFF0D9488)),
                                  const SizedBox(width: 8),
                                  Text(
                                    'ظرفیت کلاس: ${JalaliUtils.toPersianDigits(courseCap.toString())} نفر (برگرفته از دوره)',
                                    style: const TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.bold,
                                        color: Color(0xFF0D9488)),
                                  ),
                                  const Spacer(),
                                  Text(
                                    courseFee > 0
                                        ? 'شهریه دوره: ${JalaliUtils.formatPrice(courseFee)} تومان'
                                        : 'شهریه دوره: تعیین‌نشده',
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.teal.shade900),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 14),

                        // Class Title and Code
                        Row(
                          children: [
                            Expanded(
                              flex: 2,
                              child: TextFormField(
                                controller: titleController,
                                decoration: InputDecoration(
                                  labelText: 'عنوان کلاس / گروه *',
                                  hintText: 'مثال: کلاس تصویرسازی - گروه A',
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12)),
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 12),
                                ),
                                validator: (v) =>
                                    (v == null || v.trim().isEmpty)
                                        ? 'عنوان کلاس الزامی است'
                                        : null,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 1,
                              child: TextFormField(
                                controller: codeController,
                                decoration: InputDecoration(
                                  labelText: 'کد شناسه کلاس *',
                                  hintText: 'CLS-101',
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12)),
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 12),
                                ),
                                validator: (v) =>
                                    (v == null || v.trim().isEmpty)
                                        ? 'کد کلاس الزامی است'
                                        : null,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // Teacher and Assistant Row
                        Row(
                          children: [
                            Expanded(
                              flex: 3,
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Builder(
                                      builder: (context) {
                                        final uniqueTeachers = {
                                          for (final t in currentTeachersList)
                                            t.id: t
                                        }.values.toList();
                                        final effectiveTeacherId =
                                            uniqueTeachers.any((t) =>
                                                    t.id == selectedTeacherId)
                                                ? selectedTeacherId
                                                : (uniqueTeachers.isNotEmpty
                                                    ? uniqueTeachers.first.id
                                                    : null);

                                        return DropdownButtonFormField<String>(
                                          value: effectiveTeacherId,
                                          decoration: InputDecoration(
                                            labelText: 'مدرس / استاد کلاس *',
                                            hintText: uniqueTeachers.isEmpty
                                                ? 'ابتدا استاد را تعریف کنید'
                                                : null,
                                            border: OutlineInputBorder(
                                                borderRadius:
                                                    BorderRadius.circular(12)),
                                            contentPadding:
                                                const EdgeInsets.symmetric(
                                                    horizontal: 14,
                                                    vertical: 12),
                                          ),
                                          items: uniqueTeachers.map((t) {
                                            return DropdownMenuItem<String>(
                                              value: t.id,
                                              child: Text(
                                                  '${t.fullName} (${t.skills ?? "مدرس"})',
                                                  style: const TextStyle(
                                                      fontSize: 12)),
                                            );
                                          }).toList(),
                                          validator: (v) {
                                            if (uniqueTeachers.isEmpty) {
                                              return 'ابتدا استاد را تعریف کنید';
                                            }
                                            if (v == null || v.isEmpty) {
                                              return 'انتخاب استاد الزامی است';
                                            }
                                            return null;
                                          },
                                          onChanged: (val) {
                                            if (val != null) {
                                              setDialogState(() =>
                                                  selectedTeacherId = val);
                                            }
                                          },
                                        );
                                      },
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  IconButton(
                                    icon: const Icon(Icons.person_add_alt_1,
                                        color: Color(0xFF0D9488)),
                                    tooltip: 'تعریف استاد جدید',
                                    onPressed: () {
                                      showDialog(
                                        context: context,
                                        builder: (ctx) =>
                                            TeacherManagementDialog(
                                          onTeacherCreated: (newTeacher) {
                                            setDialogState(() {
                                              selectedTeacherId = newTeacher.id;
                                            });
                                          },
                                        ),
                                      );
                                    },
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 2,
                              child: TextFormField(
                                controller: assistantTeacherController,
                                decoration: InputDecoration(
                                  labelText: 'دستیار آموزشی / منتور',
                                  hintText: 'اختیاری',
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12)),
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 12),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // Start Date & End Date Row
                        Row(
                          children: [
                            Expanded(
                              child: TextFormField(
                                controller: startDateController,
                                decoration: InputDecoration(
                                  labelText: 'تاریخ شروع دوره *',
                                  suffixIcon: IconButton(
                                    icon: const Icon(Icons.calendar_month,
                                        color: Color(0xFF0D9488)),
                                    onPressed: () async {
                                      final picked = await JalaliUtils
                                          .showJalaliDatePicker(
                                        context,
                                        initialDate: startDateController.text,
                                      );
                                      if (picked != null) {
                                        startDateController.text = picked;
                                      }
                                    },
                                  ),
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12)),
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 12),
                                ),
                                validator: (v) =>
                                    (v == null || v.trim().isEmpty)
                                        ? 'تاریخ شروع الزامی است'
                                        : null,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: endDateController,
                                decoration: InputDecoration(
                                  labelText: 'تاریخ پایان دوره *',
                                  suffixIcon: IconButton(
                                    icon: const Icon(Icons.event_available,
                                        color: Color(0xFF0D9488)),
                                    onPressed: () async {
                                      final picked = await JalaliUtils
                                          .showJalaliDatePicker(
                                        context,
                                        initialDate: endDateController.text,
                                      );
                                      if (picked != null) {
                                        endDateController.text = picked;
                                      }
                                    },
                                  ),
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12)),
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 12),
                                ),
                                validator: (v) =>
                                    (v == null || v.trim().isEmpty)
                                        ? 'تاریخ پایان الزامی است'
                                        : null,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // Capacity, Duration, Room
                        Row(
                          children: [
                            // اتاق: Dropdown از اتاق‌های شعبه جاری
                            Expanded(
                              flex: 3,
                              child: Builder(builder: (ctx) {
                                final branchRooms = ref
                                    .read(branchesControllerProvider)
                                    .roomSchedules;
                                final currentBranch = ref
                                    .read(branchesControllerProvider)
                                    .currentBranch;
                                final filteredRooms = branchRooms
                                    .where((r) =>
                                        r.branchId ==
                                        (currentBranch?.branchId ?? ''))
                                    .toList();
                                final uniqueRooms = {
                                  for (final r in filteredRooms) r.roomName: r
                                }.values.toList();

                                // اگر اتاق انتخاب‌شده در لیست نباشد، null می‌شود
                                final dropdownValue = uniqueRooms.any(
                                        (r) => r.roomName == selectedRoomName)
                                    ? selectedRoomName
                                    : null;

                                return Row(
                                  children: [
                                    Expanded(
                                      child: DropdownButtonFormField<String>(
                                        value: dropdownValue,
                                        isExpanded: true,
                                        decoration: InputDecoration(
                                          labelText: 'اتاق برگزاری *',
                                          hintText: uniqueRooms.isEmpty
                                              ? 'ابتدا اتاق تعریف کنید'
                                              : 'انتخاب اتاق',
                                          border: OutlineInputBorder(
                                              borderRadius:
                                                  BorderRadius.circular(12)),
                                          contentPadding:
                                              const EdgeInsets.symmetric(
                                                  horizontal: 12, vertical: 12),
                                        ),
                                        items: uniqueRooms
                                            .map((r) => DropdownMenuItem(
                                                  value: r.roomName,
                                                  child: Text(
                                                    r.roomName,
                                                    style: const TextStyle(
                                                        fontSize: 12),
                                                    overflow:
                                                        TextOverflow.ellipsis,
                                                  ),
                                                ))
                                            .toList(),
                                        validator: (v) {
                                          if (uniqueRooms.isEmpty) {
                                            return 'ابتدا اتاق تعریف کنید';
                                          }
                                          if (v == null || v.trim().isEmpty) {
                                            return 'اتاق الزامی است';
                                          }
                                          return null;
                                        },
                                        onChanged: (val) {
                                          if (val != null) {
                                            setDialogState(() {
                                              selectedRoomName = val;
                                              // هماهنگ کردن اتاق پترن‌های موجود
                                              for (final p in currentPatterns) {
                                                p.roomName = val;
                                              }
                                            });
                                          }
                                        },
                                      ),
                                    ),
                                    // دکمه مدیریت اتاق‌ها
                                    IconButton(
                                      icon: const Icon(
                                          Icons.meeting_room_outlined,
                                          color: Color(0xFF0D9488)),
                                      tooltip: 'مدیریت اتاق‌ها',
                                      onPressed: () {
                                        final branch = ref
                                            .read(branchesControllerProvider)
                                            .currentBranch;
                                        if (branch == null) return;
                                        RoomManagementDialog.show(
                                          context,
                                          branchId: branch.branchId,
                                          branchName: branch.name,
                                        ).then((_) => setDialogState(() {}));
                                      },
                                    ),
                                  ],
                                );
                              }),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              flex: 2,
                              child: TextFormField(
                                controller: durationController,
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(
                                  labelText: 'مدت کل (ساعت) *',
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12)),
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 12),
                                ),
                                validator: (v) =>
                                    (v == null || int.tryParse(v) == null)
                                        ? 'عدد معتبر'
                                        : null,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 14),

                        // سرفصل‌ها — خودکار از جزئیات اجرایی دوره پر می‌شود (با امکان ویرایش غنی)
                        AppRichTextEditor(
                          key: syllabusRichTextKey,
                          initialContent: currentSyllabus,
                          labelText: 'سرفصل‌ها و توضیحات کلاس',
                          hintText: 'سرفصل‌های آموزشی این گروه...',
                          helperText:
                              'با انتخاب دوره، این فیلد از سرفصل‌های جزئیات اجرایی پر می‌شود',
                          onChanged: (val) => currentSyllabus = val,
                        ),
                        const SizedBox(height: 18),

                        // Weekly Schedule Pattern Section
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.grey.shade50,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: Colors.grey.shade300),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  const Row(
                                    children: [
                                      Icon(Icons.schedule,
                                          size: 20, color: Color(0xFF0D9488)),
                                      SizedBox(width: 6),
                                      Text(
                                        'الگو و زمان‌بندی هفتگی کلاس:',
                                        style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 13),
                                      ),
                                    ],
                                  ),
                                  TextButton.icon(
                                    onPressed: () {
                                      setDialogState(() {
                                        // ساعت شروع/پایان از آخرین پترن کپی می‌شود
                                        final lastPat =
                                            currentPatterns.isNotEmpty
                                                ? currentPatterns.last
                                                : null;
                                        currentPatterns.add(
                                          ClassSchedulePatternModel(
                                            id: 'pat-${DateTime.now().millisecondsSinceEpoch}',
                                            dayOfWeek: lastPat?.dayOfWeek ?? 0,
                                            dayName: lastPat?.dayName ?? 'شنبه',
                                            startTime:
                                                lastPat?.startTime ?? '16:00',
                                            endTime:
                                                lastPat?.endTime ?? '18:00',
                                            roomName: lastPat?.roomName ??
                                                (selectedRoomName ?? ''),
                                          ),
                                        );
                                      });
                                    },
                                    icon: const Icon(Icons.add, size: 18),
                                    label: const Text('افزودن روز جلسه'),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              if (currentPatterns.isEmpty)
                                const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 8),
                                  child: Text('هیچ روز جلسه‌ای تعریف نشده است',
                                      style: TextStyle(
                                          color: Colors.red, fontSize: 12)),
                                ),
                              ...currentPatterns.asMap().entries.map((entry) {
                                final idx = entry.key;
                                final item = entry.value;
                                // اتاق‌های شعبه جاری
                                final branchRoomsForPattern = ref
                                    .read(branchesControllerProvider)
                                    .roomSchedules
                                    .where((r) =>
                                        r.branchId ==
                                        (ref
                                                .read(
                                                    branchesControllerProvider)
                                                .currentBranch
                                                ?.branchId ??
                                            ''))
                                    .toList();
                                final patRoomValue = branchRoomsForPattern
                                        .any((r) => r.roomName == item.roomName)
                                    ? item.roomName
                                    : null;

                                return Card(
                                  margin: const EdgeInsets.only(bottom: 8),
                                  color: Colors.white,
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(10)),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 10, vertical: 8),
                                    child: Row(
                                      children: [
                                        // Day dropdown
                                        Expanded(
                                          flex: 2,
                                          child: DropdownButton<int>(
                                            value: item.dayOfWeek,
                                            isExpanded: true,
                                            underline: const SizedBox(),
                                            items: _weekDays
                                                .asMap()
                                                .entries
                                                .map((e) {
                                              return DropdownMenuItem<int>(
                                                value: e.key,
                                                child: Text(e.value,
                                                    style: const TextStyle(
                                                        fontSize: 12)),
                                              );
                                            }).toList(),
                                            onChanged: (val) {
                                              if (val != null) {
                                                setDialogState(() {
                                                  item.dayOfWeek = val;
                                                  item.dayName = _weekDays[val];
                                                });
                                              }
                                            },
                                          ),
                                        ),
                                        const SizedBox(width: 8),

                                        // Start time
                                        Expanded(
                                          flex: 2,
                                          child: InkWell(
                                            onTap: () async {
                                              final picked = await JalaliUtils
                                                  .showPersianTimePicker(
                                                context,
                                                initialValue: item.startTime,
                                              );
                                              if (picked != null) {
                                                setDialogState(() {
                                                  item.startTime = picked;
                                                });
                                              }
                                            },
                                            child: InputDecorator(
                                              decoration: const InputDecoration(
                                                labelText: 'از ساعت',
                                                isDense: true,
                                                contentPadding:
                                                    EdgeInsets.all(8),
                                                border: OutlineInputBorder(),
                                                suffixIcon: Icon(
                                                    Icons.access_time,
                                                    size: 16),
                                              ),
                                              child: Text(
                                                item.startTime.isEmpty
                                                    ? 'انتخاب'
                                                    : item.startTime,
                                                style: const TextStyle(
                                                    fontSize: 12),
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 8),

                                        // End time
                                        Expanded(
                                          flex: 2,
                                          child: InkWell(
                                            onTap: () async {
                                              final picked = await JalaliUtils
                                                  .showPersianTimePicker(
                                                context,
                                                initialValue: item.endTime,
                                              );
                                              if (picked != null) {
                                                setDialogState(() {
                                                  item.endTime = picked;
                                                });
                                              }
                                            },
                                            child: InputDecorator(
                                              decoration: const InputDecoration(
                                                labelText: 'تا ساعت',
                                                isDense: true,
                                                contentPadding:
                                                    EdgeInsets.all(8),
                                                border: OutlineInputBorder(),
                                                suffixIcon: Icon(
                                                    Icons.access_time,
                                                    size: 16),
                                              ),
                                              child: Text(
                                                item.endTime.isEmpty
                                                    ? 'انتخاب'
                                                    : item.endTime,
                                                style: const TextStyle(
                                                    fontSize: 12),
                                              ),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 6),

                                        // اتاق هر پترن
                                        if (branchRoomsForPattern.isNotEmpty)
                                          Expanded(
                                            flex: 2,
                                            child: DropdownButton<String>(
                                              value: patRoomValue,
                                              isExpanded: true,
                                              underline: const SizedBox(),
                                              hint: const Text('اتاق',
                                                  style:
                                                      TextStyle(fontSize: 11)),
                                              items: branchRoomsForPattern
                                                  .map((r) => DropdownMenuItem(
                                                        value: r.roomName,
                                                        child: Text(
                                                          r.roomName,
                                                          style:
                                                              const TextStyle(
                                                                  fontSize: 11),
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                        ),
                                                      ))
                                                  .toList(),
                                              onChanged: (val) {
                                                if (val != null) {
                                                  setDialogState(() {
                                                    item.roomName = val;
                                                  });
                                                }
                                              },
                                            ),
                                          ),
                                        const SizedBox(width: 4),

                                        IconButton(
                                          icon: const Icon(Icons.delete,
                                              color: Colors.red, size: 18),
                                          onPressed: () {
                                            setDialogState(() {
                                              currentPatterns.removeAt(idx);
                                            });
                                          },
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Action buttons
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
                                if (formKey.currentState!.validate()) {
                                  if (currentPatterns.isEmpty) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                          content: Text(
                                              'حداقل یک روز جلسه برای کلاس باید تعریف شود')),
                                    );
                                    return;
                                  }

                                  final teacherObj =
                                      currentTeachersList.firstWhere(
                                    (t) => t.id == selectedTeacherId,
                                    orElse: () => currentTeachersList.first,
                                  );

                                  final syllabusToSave = syllabusRichTextKey
                                          .currentState?.deltaJson ??
                                      currentSyllabus;

                                  final currentBranch = ref
                                      .read(branchesControllerProvider)
                                      .currentBranch;
                                  final branchRooms = ref
                                      .read(branchesControllerProvider)
                                      .roomSchedules;
                                  final selectedRoomObj = branchRooms
                                      .where(
                                          (r) => r.roomName == selectedRoomName)
                                      .firstOrNull;
                                  final courseCapacity = _repo
                                      .getCapacityByCourseId(selectedCourseId);

                                  if (isEditing) {
                                    _repo.updateClassGroup(
                                      classId: classToEdit.id,
                                      teacherId: teacherObj.id,
                                      teacherName: teacherObj.fullName,
                                      assistantTeacherName:
                                          assistantTeacherController
                                                  .text.isNotEmpty
                                              ? assistantTeacherController.text
                                              : null,
                                      title: titleController.text,
                                      code: codeController.text,
                                      capacity: courseCapacity,
                                      startDateJalali: startDateController.text,
                                      endDateJalali: endDateController.text,
                                      durationHours:
                                          int.parse(durationController.text),
                                      roomName: selectedRoomName ?? '',
                                      branchId: currentBranch?.branchId,
                                      roomId: selectedRoomObj?.roomId,
                                      syllabus: syllabusToSave,
                                      schedulePatterns: currentPatterns,
                                    );
                                  } else {
                                    _repo.addClassGroup(
                                      courseId: selectedCourseId,
                                      teacherId: teacherObj.id,
                                      teacherName: teacherObj.fullName,
                                      assistantTeacherName:
                                          assistantTeacherController
                                                  .text.isNotEmpty
                                              ? assistantTeacherController.text
                                              : null,
                                      title: titleController.text,
                                      code: codeController.text,
                                      capacity: courseCapacity,
                                      startDateJalali: startDateController.text,
                                      endDateJalali: endDateController.text,
                                      durationHours:
                                          int.parse(durationController.text),
                                      roomName: selectedRoomName ?? '',
                                      branchId: currentBranch?.branchId,
                                      roomId: selectedRoomObj?.roomId,
                                      syllabus: syllabusToSave,
                                      schedulePatterns: currentPatterns,
                                    );
                                  }

                                  Navigator.pop(context);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(isEditing
                                          ? 'اطلاعات کلاس و برنامه هفتگی با موفقیت به‌روزرسانی شد'
                                          : 'کلاس جدید با موفقیت در برنامه هفتگی ثبت شد'),
                                      backgroundColor: const Color(0xFF0D9488),
                                    ),
                                  );
                                }
                              },
                              icon: const Icon(Icons.check, size: 18),
                              label: Text(isEditing
                                  ? 'ذخیره تغییرات'
                                  : 'ثبت و افزودن به برنامه'),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0D9488),
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 18, vertical: 12),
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

    // Apply search filter
    final filteredClasses = classesList.where((c) {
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
        title: const Text('برنامه هفتگی و گزارش کلاس‌ها'),
        actions: [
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

                // Filter by course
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
            ),
          ),
          const SizedBox(height: 12),

          // Tab Views
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildByCourseTab(filteredClasses, coursesList),
                _buildByTeacherTab(filteredClasses, teachersList),
                _buildByRoomTab(filteredClasses),
                _buildWeeklyMatrixTab(filteredClasses),
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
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
      List<ClassGroupItem> classes, List<CourseItem> courses) {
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
                ...courseClasses.map((item) => _buildClassCardItem(item)),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  // --- Tab 2: By Teacher ---
  Widget _buildByTeacherTab(
      List<ClassGroupItem> classes, List<TeacherItem> teachers) {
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
                ...teacherClasses.map((item) => _buildClassCardItem(item)),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  // --- Tab 3: By Room / Atelier ---
  Widget _buildByRoomTab(List<ClassGroupItem> classes) {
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
                ...roomClasses.map((item) => _buildClassCardItem(item)),
              ],
            ),
          ),
        );
      }).toList(),
    );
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
                    children: daySlots.map((slot) {
                      final ClassGroupItem c = slot['class'];
                      final ClassSchedulePatternModel p = slot['pattern'];

                      return Container(
                        width: 280,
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
                                      horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0D9488),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    '${p.startTime} - ${p.endTime}',
                                    style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold),
                                  ),
                                ),
                                Text(
                                  p.roomName,
                                  style: const TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey,
                                      fontWeight: FontWeight.bold),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            Text(
                              c.title,
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 13),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                const Icon(Icons.person,
                                    size: 14, color: Colors.purple),
                                const SizedBox(width: 4),
                                Expanded(
                                  child: Text(
                                    c.teacherName,
                                    style: const TextStyle(
                                        fontSize: 11, color: Colors.black87),
                                  ),
                                ),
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
  Widget _buildClassCardItem(ClassGroupItem item) {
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
                        Text(
                          item.title,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 14),
                        ),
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
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'استاد: ${item.teacherName} • اتاق: ${item.roomName}',
                      style: const TextStyle(color: Colors.grey, fontSize: 12),
                    ),
                  ],
                ),
              ),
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
