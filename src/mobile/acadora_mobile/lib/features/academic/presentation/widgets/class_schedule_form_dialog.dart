import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/jalali_utils.dart';
import '../../../../core/widgets/rich_text_editor.dart';
import '../../../branches/application/branches_controller.dart';
import '../../../branches/presentation/widgets/room_management_dialog.dart';
import '../../../users/application/user_management_controller.dart';
import '../../data/academic_repository.dart';
import '../course_management_screen.dart';
import 'teacher_management_dialog.dart';

/// فرم یکپارچه و بهینه‌شده تعریف کلاس، مشخصات اجرایی دوره و زمان‌بندی هفتگی
/// این کامپوننت با ادغام فرم‌های پیشین، از ورود اطلاعات تکراری جلوگیری کرده
/// و امکان انتخاب استاد و دستیار/منتور را از میان تمامی اساتید سیستم فراهم می‌کند.
class ClassScheduleFormDialog extends ConsumerStatefulWidget {
  final ClassGroupItem? classToEdit;
  final CourseOfferingDetailItem? offeringToEdit;
  final String? preselectedCourseId;
  final VoidCallback? onSaved;

  const ClassScheduleFormDialog({
    super.key,
    this.classToEdit,
    this.offeringToEdit,
    this.preselectedCourseId,
    this.onSaved,
  });

  @override
  ConsumerState<ClassScheduleFormDialog> createState() =>
      _ClassScheduleFormDialogState();
}

class _ClassScheduleFormDialogState
    extends ConsumerState<ClassScheduleFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _syllabusRichTextKey = GlobalKey<AppRichTextEditorState>();

  AcademicRepository get _repo => ref.read(academicRepositoryProvider);

  late bool _isEditing;
  late String _selectedCourseId;
  late String _selectedTeacherId;
  String? _selectedAssistantTeacherName;
  String? _selectedRoomName;

  late TextEditingController _titleController;
  late TextEditingController _codeController;
  late TextEditingController _durationController;
  late TextEditingController _capacityController;
  late TextEditingController _startDateController;
  late TextEditingController _endDateController;

  late String _currentSyllabus;
  late List<ClassSchedulePatternModel> _currentPatterns;

  final List<String> _weekDays = [
    'شنبه',
    'یکشنبه',
    'دوشنبه',
    'سه‌شنبه',
    'چهارشنبه',
    'پنج‌شنبه',
    'جمعه',
  ];

  @override
  void initState() {
    super.initState();
    _isEditing = widget.classToEdit != null || widget.offeringToEdit != null;

    final courses = _repo.courses;
    final initialCourseId = widget.classToEdit?.courseId ??
        widget.offeringToEdit?.courseId ??
        widget.preselectedCourseId ??
        (courses.isNotEmpty ? courses.first.id : '');
    _selectedCourseId = initialCourseId;

    _selectedTeacherId = widget.classToEdit?.teacherId ??
        widget.offeringToEdit?.teacherId ??
        '';

    _selectedAssistantTeacherName = widget.classToEdit?.assistantTeacherName ??
        widget.offeringToEdit?.assistantTeacherName;

    _selectedRoomName = widget.classToEdit?.roomName ??
        widget.offeringToEdit?.roomName;

    final defaultCourse = courses.where((c) => c.id == _selectedCourseId).firstOrNull;
    final defaultTitle = defaultCourse != null
        ? 'کلاس ${defaultCourse.title}'
        : 'کلاس جدید';

    _titleController = TextEditingController(
      text: widget.classToEdit?.title ??
          (widget.offeringToEdit != null
              ? 'کلاس ${widget.offeringToEdit!.courseTitle}'
              : defaultTitle),
    );

    _codeController = TextEditingController(
      text: widget.classToEdit?.code ??
          (widget.offeringToEdit != null
              ? 'CLS-${widget.offeringToEdit!.courseCode.replaceAll('CRS-', '')}'
              : 'CLS-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}'),
    );

    final defaultCap = defaultCourse?.capacity ?? 12;
    _capacityController = TextEditingController(
      text: (widget.classToEdit?.capacity ??
              widget.offeringToEdit?.capacity ??
              defaultCap)
          .toString(),
    );

    final defaultDur = widget.classToEdit?.durationHours ??
        widget.offeringToEdit?.durationHours ??
        36;
    _durationController = TextEditingController(text: defaultDur.toString());

    _startDateController = TextEditingController(
      text: widget.classToEdit?.startDateJalali ??
          widget.offeringToEdit?.startDateJalali ??
          '۱۴۰۵/۰۱/۱۵',
    );

    _endDateController = TextEditingController(
      text: widget.classToEdit?.endDateJalali ?? '۱۴۰۵/۰۴/۱۵',
    );

    _currentSyllabus = widget.classToEdit?.syllabus ??
        widget.offeringToEdit?.syllabus ??
        (_repo.getSyllabusByCourseId(_selectedCourseId) ?? '');

    if (widget.classToEdit != null &&
        widget.classToEdit!.schedulePatterns.isNotEmpty) {
      _currentPatterns = widget.classToEdit!.schedulePatterns
          .map((p) => ClassSchedulePatternModel(
                id: p.id,
                dayOfWeek: p.dayOfWeek,
                dayName: p.dayName,
                startTime: p.startTime,
                endTime: p.endTime,
                roomName: p.roomName,
              ))
          .toList();
    } else if (widget.offeringToEdit?.schedulePatterns != null &&
        widget.offeringToEdit!.schedulePatterns!.isNotEmpty) {
      _currentPatterns = widget.offeringToEdit!.schedulePatterns!
          .map((p) => ClassSchedulePatternModel(
                id: p.id,
                dayOfWeek: p.dayOfWeek,
                dayName: p.dayName,
                startTime: p.startTime,
                endTime: p.endTime,
                roomName: p.roomName,
              ))
          .toList();
    } else {
      _currentPatterns = [
        ClassSchedulePatternModel(
          id: 'pat-${DateTime.now().millisecondsSinceEpoch}',
          dayOfWeek: 0,
          dayName: 'شنبه',
          startTime: '16:00',
          endTime: '18:00',
          roomName: _selectedRoomName ?? '',
        ),
      ];
    }

    // بارگذاری اساتید از بخش مدیریت کاربران و تنظیم شعبه فعال
    Future.microtask(() {
      if (mounted) {
        ref.read(userManagementControllerProvider.notifier).loadUsers();
        final currentBranch = ref.read(branchesControllerProvider).currentBranch;
        if (currentBranch != null) {
          _repo.setActiveBranchId(currentBranch.branchId);
        }
      }
    });
  }

  @override
  void dispose() {
    _titleController.dispose();
    _codeController.dispose();
    _durationController.dispose();
    _capacityController.dispose();
    _startDateController.dispose();
    _endDateController.dispose();
    super.dispose();
  }

  List<TeacherItem> _getCombinedTeachers() {
    final repoTeachers = _repo.teachers;
    final users = ref.watch(userManagementControllerProvider).users;
    final userTeachers = users
        .where((u) => u.role.toLowerCase() == 'teacher')
        .map((u) => TeacherItem(
              id: u.userId,
              fullName: u.fullName,
              mobile: u.phoneNumber,
              skills: 'مدرس/منتور',
            ));

    final combined = <TeacherItem>[];
    final seenIds = <String>{};
    final seenNames = <String>{};

    for (final t in [...repoTeachers, ...userTeachers]) {
      final cleanName = t.fullName.trim().toLowerCase();
      if (t.id.isNotEmpty &&
          !seenIds.contains(t.id) &&
          !seenNames.contains(cleanName)) {
        seenIds.add(t.id);
        seenNames.add(cleanName);
        combined.add(t);
      }
    }
    return combined;
  }

  void _onCourseChanged(String newCourseId) {
    setState(() {
      _selectedCourseId = newCourseId;
      final course = _repo.courses.where((c) => c.id == newCourseId).firstOrNull;
      if (course != null) {
        if (!_isEditing || _titleController.text.startsWith('کلاس')) {
          _titleController.text = 'کلاس ${course.title}';
        }
        _capacityController.text = course.capacity.toString();
        final syllabus = _repo.getSyllabusByCourseId(newCourseId);
        if (syllabus != null && syllabus.isNotEmpty) {
          _currentSyllabus = syllabus;
          _syllabusRichTextKey.currentState?.setContent(syllabus);
        }
      }
    });
  }

  void _handleSave() {
    if (!_formKey.currentState!.validate()) return;

    if (_currentPatterns.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('حداقل یک روز جلسه برای کلاس باید تعریف شود'),
          backgroundColor: Colors.orange,
        ),
      );
      return;
    }

    final teachers = _getCombinedTeachers();
    final teacherObj = teachers.firstWhere(
      (t) => t.id == _selectedTeacherId,
      orElse: () => teachers.isNotEmpty
          ? teachers.first
          : TeacherItem(id: 'tch-unknown', fullName: 'مدرس دوره', mobile: ''),
    );

    final syllabusToSave =
        _syllabusRichTextKey.currentState?.deltaJson ?? _currentSyllabus;

    final currentBranch = ref.read(branchesControllerProvider).currentBranch;
    final branchRooms = ref.read(branchesControllerProvider).roomSchedules;
    final selectedRoomObj = branchRooms
        .where((r) => r.roomName == _selectedRoomName)
        .firstOrNull;

    final parsedCapacity = int.tryParse(_capacityController.text) ?? 12;
    final parsedDuration = int.tryParse(_durationController.text) ?? 36;

    final assistantName = (_selectedAssistantTeacherName != null &&
            _selectedAssistantTeacherName!.trim().isNotEmpty)
        ? _selectedAssistantTeacherName!.trim()
        : null;

    if (widget.classToEdit != null) {
      _repo.updateClassGroup(
        classId: widget.classToEdit!.id,
        teacherId: teacherObj.id,
        teacherName: teacherObj.fullName,
        assistantTeacherName: assistantName,
        title: _titleController.text,
        code: _codeController.text,
        capacity: parsedCapacity,
        startDateJalali: _startDateController.text,
        endDateJalali: _endDateController.text,
        durationHours: parsedDuration,
        roomName: _selectedRoomName ?? '',
        branchId: currentBranch?.branchId,
        roomId: selectedRoomObj?.roomId,
        syllabus: syllabusToSave,
        schedulePatterns: _currentPatterns,
      );
    } else if (widget.offeringToEdit != null) {
      // اگر کلاسی با همان شناسه وجود دارد ویرایش، در غیر این صورت افزودن با هماهنگ‌سازی
      final existingClass = _repo.classGroups
          .where((c) =>
              c.id == widget.offeringToEdit!.id ||
              c.courseId == widget.offeringToEdit!.courseId)
          .firstOrNull;

      if (existingClass != null) {
        _repo.updateClassGroup(
          classId: existingClass.id,
          teacherId: teacherObj.id,
          teacherName: teacherObj.fullName,
          assistantTeacherName: assistantName,
          title: _titleController.text,
          code: _codeController.text,
          capacity: parsedCapacity,
          startDateJalali: _startDateController.text,
          endDateJalali: _endDateController.text,
          durationHours: parsedDuration,
          roomName: _selectedRoomName ?? '',
          branchId: currentBranch?.branchId,
          roomId: selectedRoomObj?.roomId,
          syllabus: syllabusToSave,
          schedulePatterns: _currentPatterns,
        );
      } else {
        _repo.addClassGroup(
          courseId: _selectedCourseId,
          teacherId: teacherObj.id,
          teacherName: teacherObj.fullName,
          assistantTeacherName: assistantName,
          title: _titleController.text,
          code: _codeController.text,
          capacity: parsedCapacity,
          startDateJalali: _startDateController.text,
          endDateJalali: _endDateController.text,
          durationHours: parsedDuration,
          roomName: _selectedRoomName ?? '',
          branchId: currentBranch?.branchId,
          roomId: selectedRoomObj?.roomId,
          syllabus: syllabusToSave,
          schedulePatterns: _currentPatterns,
        );
      }
    } else {
      _repo.addClassGroup(
        courseId: _selectedCourseId,
        teacherId: teacherObj.id,
        teacherName: teacherObj.fullName,
        assistantTeacherName: assistantName,
        title: _titleController.text,
        code: _codeController.text,
        capacity: parsedCapacity,
        startDateJalali: _startDateController.text,
        endDateJalali: _endDateController.text,
        durationHours: parsedDuration,
        roomName: _selectedRoomName ?? '',
        branchId: currentBranch?.branchId,
        roomId: selectedRoomObj?.roomId,
        syllabus: syllabusToSave,
        schedulePatterns: _currentPatterns,
      );
    }

    Navigator.pop(context);
    widget.onSaved?.call();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(_isEditing
            ? 'اطلاعات کلاس، مشخصات دوره و برنامه هفتگی با موفقیت به‌روزرسانی شد'
            : 'کلاس جدید و برنامه هفتگی با موفقیت ثبت شد'),
        backgroundColor: const Color(0xFF0D9488),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final courses = _repo.courses;
    final teachers = _getCombinedTeachers();

    if (courses.isEmpty) {
      return Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.info_outline, size: 48, color: Colors.orange),
              const SizedBox(height: 16),
              const Text(
                'هیچ دوره‌ای در سیستم تعریف نشده است',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
              ),
              const SizedBox(height: 8),
              const Text(
                'برای تعریف کلاس و زمان‌بندی هفتگی، ابتدا باید حداقل یک دوره آموزشی تعریف فرمایید.',
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey, fontSize: 13),
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.pop(context);
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                        builder: (_) => const CourseManagementScreen()),
                  );
                },
                icon: const Icon(Icons.add),
                label: const Text('تعریف دوره جدید'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0D9488),
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final uniqueCourses = {for (final c in courses) c.id: c}.values.toList();
    final effectiveCourseId = uniqueCourses.any((c) => c.id == _selectedCourseId)
        ? _selectedCourseId
        : uniqueCourses.first.id;

    final uniqueTeachers = {for (final t in teachers) t.id: t}.values.toList();
    if (_selectedTeacherId.isEmpty && uniqueTeachers.isNotEmpty) {
      _selectedTeacherId = uniqueTeachers.first.id;
    }
    final effectiveTeacherId =
        uniqueTeachers.any((t) => t.id == _selectedTeacherId)
            ? _selectedTeacherId
            : (uniqueTeachers.isNotEmpty ? uniqueTeachers.first.id : null);

    final courseCap = _repo.getCapacityByCourseId(effectiveCourseId);
    final courseFee = _repo.getTuitionFeeByCourseId(effectiveCourseId);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: Container(
        width: 650,
        padding: const EdgeInsets.all(22),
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
                      child: Icon(
                        _isEditing ? Icons.edit_calendar : Icons.add_alarm_rounded,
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
                            _isEditing
                                ? 'ویرایش کلاس و زمان‌بندی هفتگی'
                                : 'تعریف کلاس جدید و برنامه هفتگی',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          const SizedBox(height: 2),
                          const Text(
                            'فرم یکپارچه جزئیات اجرایی دوره، کادر مدرسان، اتاق و برنامه جلسات',
                            style: TextStyle(color: Colors.grey, fontSize: 12),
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
                const Divider(height: 22),

                // بخش ۱: دوره و مشخصات اصلی کلاس
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: effectiveCourseId,
                        decoration: InputDecoration(
                          labelText: 'انتخاب دوره آموزشی *',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                        ),
                        items: uniqueCourses.map((c) {
                          return DropdownMenuItem<String>(
                            value: c.id,
                            child: Text('${c.title} (${c.code})'),
                          );
                        }).toList(),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'انتخاب دوره الزامی است'
                            : null,
                        onChanged: _isEditing
                            ? null
                            : (val) {
                                if (val != null) _onCourseChanged(val);
                              },
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      icon: const Icon(Icons.menu_book, color: Color(0xFF0D9488)),
                      tooltip: 'مدیریت دوره‌ها',
                      onPressed: () {
                        Navigator.of(context)
                            .push(
                              MaterialPageRoute(
                                  builder: (_) =>
                                      const CourseManagementScreen()),
                            )
                            .then((_) => setState(() {}));
                      },
                    ),
                  ],
                ),
                const SizedBox(height: 8),

                // نوار خلاصه ظرفیت و شهریه مصوب دوره
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0D9488).withOpacity(0.08),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                        color: const Color(0xFF0D9488).withOpacity(0.2)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.people_alt_outlined,
                          size: 18, color: Color(0xFF0D9488)),
                      const SizedBox(width: 8),
                      Text(
                        'ظرفیت پایه: ${JalaliUtils.toPersianDigits(courseCap.toString())} نفر',
                        style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                            color: Color(0xFF0D9488)),
                      ),
                      const Spacer(),
                      Text(
                        courseFee > 0
                            ? 'شهریه مصوب: ${JalaliUtils.formatPrice(courseFee)} تومان'
                            : 'شهریه: تعیین‌نشده',
                        style: TextStyle(
                            fontSize: 12, color: Colors.teal.shade900),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),

                // ردیف عنوان کلاس و کد شناسه
                Row(
                  children: [
                    Expanded(
                      flex: 2,
                      child: TextFormField(
                        controller: _titleController,
                        decoration: InputDecoration(
                          labelText: 'عنوان کلاس / گروه *',
                          hintText: 'مثال: کلاس تصویرسازی دیجیتال - گروه ۱',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'عنوان کلاس الزامی است'
                            : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      flex: 1,
                      child: TextFormField(
                        controller: _codeController,
                        decoration: InputDecoration(
                          labelText: 'کد شناسه کلاس *',
                          hintText: 'CLS-101',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'کد کلاس الزامی است'
                            : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // بخش ۲: کادر مدرسان و راهبری (استاد و منتور) — درخواست کاربر
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.blueGrey.shade50.withOpacity(0.5),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.blueGrey.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.badge_outlined,
                              size: 18, color: Color(0xFF0D9488)),
                          SizedBox(width: 6),
                          Text(
                            'تیم آموزشی و راهبری کلاس:',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // انتخاب استاد اصلی
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: effectiveTeacherId,
                              isExpanded: true,
                              decoration: InputDecoration(
                                labelText: 'مدرس / استاد اصلی کلاس *',
                                hintText: uniqueTeachers.isEmpty
                                    ? 'ابتدا استاد تعریف کنید'
                                    : 'انتخاب استاد',
                                border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12)),
                                contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 12),
                              ),
                              items: uniqueTeachers.map((t) {
                                return DropdownMenuItem<String>(
                                  value: t.id,
                                  child: Text(
                                    '${t.fullName} (${t.skills ?? "مدرس"})',
                                    style: const TextStyle(fontSize: 12),
                                    overflow: TextOverflow.ellipsis,
                                  ),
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
                                  setState(() => _selectedTeacherId = val);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 6),
                          IconButton(
                            icon: const Icon(Icons.person_add_alt_1,
                                color: Color(0xFF0D9488)),
                            tooltip: 'تعریف استاد جدید',
                            onPressed: () {
                              showDialog(
                                context: context,
                                builder: (ctx) => TeacherManagementDialog(
                                  onTeacherCreated: (newTeacher) {
                                    setState(() {
                                      _selectedTeacherId = newTeacher.id;
                                    });
                                  },
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // انتخاب دستیار آموزشی یا منتور از میان اساتید تعریف‌شده
                      Row(
                        children: [
                          Expanded(
                            child: Builder(
                              builder: (context) {
                                // ساخت آیتم‌های دراپ‌داون دستیار / منتور
                                final currentAssistantName =
                                    _selectedAssistantTeacherName?.trim();

                                final hasMatchingTeacher = uniqueTeachers.any(
                                    (t) => t.fullName == currentAssistantName);

                                final dropdownVal = (currentAssistantName != null &&
                                        currentAssistantName.isNotEmpty)
                                    ? currentAssistantName
                                    : null;

                                return DropdownButtonFormField<String?>(
                                  value: dropdownVal,
                                  isExpanded: true,
                                  decoration: InputDecoration(
                                    labelText: 'دستیار آموزشی / منتور (اختیاری)',
                                    hintText: 'انتخاب از اساتید تعریف‌شده',
                                    border: OutlineInputBorder(
                                        borderRadius: BorderRadius.circular(12)),
                                    contentPadding: const EdgeInsets.symmetric(
                                        horizontal: 12, vertical: 12),
                                  ),
                                  items: [
                                    const DropdownMenuItem<String?>(
                                      value: null,
                                      child: Text(
                                        '— بدون دستیار آموزشی / منتور —',
                                        style: TextStyle(
                                            fontSize: 12, color: Colors.grey),
                                      ),
                                    ),
                                    ...uniqueTeachers.map((t) {
                                      return DropdownMenuItem<String?>(
                                        value: t.fullName,
                                        child: Text(
                                          '${t.fullName} (${t.skills ?? "منتور"})',
                                          style: const TextStyle(fontSize: 12),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      );
                                    }),
                                    // اگر قبلاً دستیاری دستی وارد شده بود و در لیست اساتید نیست
                                    if (currentAssistantName != null &&
                                        currentAssistantName.isNotEmpty &&
                                        !hasMatchingTeacher)
                                      DropdownMenuItem<String?>(
                                        value: currentAssistantName,
                                        child: Text(
                                          '$currentAssistantName (دستیار قبلی)',
                                          style: const TextStyle(fontSize: 12),
                                        ),
                                      ),
                                  ],
                                  onChanged: (val) {
                                    setState(() {
                                      _selectedAssistantTeacherName = val;
                                    });
                                  },
                                );
                              },
                            ),
                          ),
                          const SizedBox(width: 6),
                          IconButton(
                            icon: const Icon(Icons.group_add_outlined,
                                color: Color(0xFF0D9488)),
                            tooltip: 'تعریف منتور / استاد جدید',
                            onPressed: () {
                              showDialog(
                                context: context,
                                builder: (ctx) => TeacherManagementDialog(
                                  onTeacherCreated: (newTeacher) {
                                    setState(() {
                                      _selectedAssistantTeacherName =
                                          newTeacher.fullName;
                                    });
                                  },
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // بخش ۳: تاریخ‌ها، ظرفیت و مکان برگزاری
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _startDateController,
                        decoration: InputDecoration(
                          labelText: 'تاریخ شروع کلاس *',
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.calendar_month,
                                color: Color(0xFF0D9488)),
                            onPressed: () async {
                              final picked =
                                  await JalaliUtils.showJalaliDatePicker(
                                context,
                                initialDate: _startDateController.text,
                              );
                              if (picked != null) {
                                _startDateController.text = picked;
                              }
                            },
                          ),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'تاریخ شروع الزامی است'
                            : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: TextFormField(
                        controller: _endDateController,
                        decoration: InputDecoration(
                          labelText: 'تاریخ پایان دوره *',
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.event_available,
                                color: Color(0xFF0D9488)),
                            onPressed: () async {
                              final picked =
                                  await JalaliUtils.showJalaliDatePicker(
                                context,
                                initialDate: _endDateController.text,
                              );
                              if (picked != null) {
                                _endDateController.text = picked;
                              }
                            },
                          ),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'تاریخ پایان الزامی است'
                            : null,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),

                Row(
                  children: [
                    // ظرفیت کلاس
                    Expanded(
                      flex: 1,
                      child: TextFormField(
                        controller: _capacityController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: 'ظرفیت کلاس *',
                          suffixText: 'نفر',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                        ),
                        validator: (v) => (v == null || int.tryParse(v) == null)
                            ? 'عدد معتبر'
                            : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    // مدت کل ساعت
                    Expanded(
                      flex: 1,
                      child: TextFormField(
                        controller: _durationController,
                        keyboardType: TextInputType.number,
                        decoration: InputDecoration(
                          labelText: 'مدت دوره *',
                          suffixText: 'ساعت',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                        ),
                        validator: (v) => (v == null || int.tryParse(v) == null)
                            ? 'عدد معتبر'
                            : null,
                      ),
                    ),
                    const SizedBox(width: 12),
                    // اتاق برگزاری
                    Expanded(
                      flex: 2,
                      child: Builder(builder: (ctx) {
                        final currentBranch =
                            ref.watch(branchesControllerProvider).currentBranch;
                        final branchRooms = ref
                            .watch(branchesControllerProvider)
                            .roomSchedules
                            .where((r) =>
                                r.branchId == (currentBranch?.branchId ?? ''))
                            .toList();

                        final uniqueRooms = {
                          for (final r in branchRooms) r.roomName: r
                        }.values.toList();

                        final dropdownVal = uniqueRooms.any(
                                (r) => r.roomName == _selectedRoomName)
                            ? _selectedRoomName
                            : (uniqueRooms.isNotEmpty
                                ? uniqueRooms.first.roomName
                                : null);

                        if (_selectedRoomName == null && dropdownVal != null) {
                          _selectedRoomName = dropdownVal;
                        }

                        return Row(
                          children: [
                            Expanded(
                              child: DropdownButtonFormField<String>(
                                value: dropdownVal,
                                isExpanded: true,
                                decoration: InputDecoration(
                                  labelText: 'اتاق برگزاری *',
                                  hintText: uniqueRooms.isEmpty
                                      ? 'تعریف اتاق'
                                      : 'انتخاب اتاق',
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12)),
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 12),
                                ),
                                items: uniqueRooms.map((r) {
                                  return DropdownMenuItem<String>(
                                    value: r.roomName,
                                    child: Text(
                                      r.roomName,
                                      style: const TextStyle(fontSize: 12),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  );
                                }).toList(),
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
                                    setState(() {
                                      _selectedRoomName = val;
                                      for (final p in _currentPatterns) {
                                        if (p.roomName.isEmpty) {
                                          p.roomName = val;
                                        }
                                      }
                                    });
                                  }
                                },
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.meeting_room_outlined,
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
                                ).then((_) => setState(() {}));
                              },
                            ),
                          ],
                        );
                      }),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                // بخش ۴: برنامه و الگوی جلسات هفتگی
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
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Row(
                            children: [
                              Icon(Icons.schedule_rounded,
                                  size: 18, color: Color(0xFF0D9488)),
                              SizedBox(width: 6),
                              Text(
                                'الگو و زمان‌بندی هفتگی کلاس:',
                                style: TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 13),
                              ),
                            ],
                          ),
                          TextButton.icon(
                            onPressed: () {
                              setState(() {
                                final lastPat = _currentPatterns.isNotEmpty
                                    ? _currentPatterns.last
                                    : null;
                                _currentPatterns.add(
                                  ClassSchedulePatternModel(
                                    id: 'pat-${DateTime.now().millisecondsSinceEpoch}',
                                    dayOfWeek: lastPat?.dayOfWeek ?? 0,
                                    dayName: lastPat?.dayName ?? 'شنبه',
                                    startTime: lastPat?.startTime ?? '16:00',
                                    endTime: lastPat?.endTime ?? '18:00',
                                    roomName: lastPat?.roomName ??
                                        (_selectedRoomName ?? ''),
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
                      if (_currentPatterns.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 8),
                          child: Text('هیچ روز جلسه‌ای تعریف نشده است',
                              style: TextStyle(color: Colors.red, fontSize: 12)),
                        ),
                      ..._currentPatterns.asMap().entries.map((entry) {
                        final idx = entry.key;
                        final item = entry.value;

                        final branchRooms = ref
                            .watch(branchesControllerProvider)
                            .roomSchedules
                            .where((r) =>
                                r.branchId ==
                                (ref
                                        .watch(branchesControllerProvider)
                                        .currentBranch
                                        ?.branchId ??
                                    ''))
                            .toList();

                        final patRoomVal = branchRooms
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
                                // روز هفته
                                Expanded(
                                  flex: 2,
                                  child: DropdownButton<int>(
                                    value: item.dayOfWeek,
                                    isExpanded: true,
                                    underline: const SizedBox(),
                                    items: _weekDays.asMap().entries.map((e) {
                                      return DropdownMenuItem<int>(
                                        value: e.key,
                                        child: Text(e.value,
                                            style:
                                                const TextStyle(fontSize: 12)),
                                      );
                                    }).toList(),
                                    onChanged: (val) {
                                      if (val != null) {
                                        setState(() {
                                          item.dayOfWeek = val;
                                          item.dayName = _weekDays[val];
                                        });
                                      }
                                    },
                                  ),
                                ),
                                const SizedBox(width: 8),

                                // ساعت شروع
                                Expanded(
                                  flex: 2,
                                  child: InkWell(
                                    onTap: () async {
                                      final picked =
                                          await JalaliUtils.showPersianTimePicker(
                                        context,
                                        initialValue: item.startTime,
                                      );
                                      if (picked != null) {
                                        setState(() => item.startTime = picked);
                                      }
                                    },
                                    child: InputDecorator(
                                      decoration: const InputDecoration(
                                        labelText: 'از ساعت',
                                        isDense: true,
                                        contentPadding: EdgeInsets.all(8),
                                        border: OutlineInputBorder(),
                                        suffixIcon: Icon(Icons.access_time,
                                            size: 16),
                                      ),
                                      child: Text(
                                        item.startTime.isEmpty
                                            ? 'انتخاب'
                                            : item.startTime,
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),

                                // ساعت پایان
                                Expanded(
                                  flex: 2,
                                  child: InkWell(
                                    onTap: () async {
                                      final picked =
                                          await JalaliUtils.showPersianTimePicker(
                                        context,
                                        initialValue: item.endTime,
                                      );
                                      if (picked != null) {
                                        setState(() => item.endTime = picked);
                                      }
                                    },
                                    child: InputDecorator(
                                      decoration: const InputDecoration(
                                        labelText: 'تا ساعت',
                                        isDense: true,
                                        contentPadding: EdgeInsets.all(8),
                                        border: OutlineInputBorder(),
                                        suffixIcon: Icon(Icons.access_time,
                                            size: 16),
                                      ),
                                      child: Text(
                                        item.endTime.isEmpty
                                            ? 'انتخاب'
                                            : item.endTime,
                                        style: const TextStyle(fontSize: 12),
                                      ),
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 6),

                                // اتاق هر جلسه
                                if (branchRooms.isNotEmpty)
                                  Expanded(
                                    flex: 2,
                                    child: DropdownButton<String>(
                                      value: patRoomVal,
                                      isExpanded: true,
                                      underline: const SizedBox(),
                                      hint: const Text('اتاق',
                                          style: TextStyle(fontSize: 11)),
                                      items: branchRooms
                                          .map((r) => DropdownMenuItem(
                                                value: r.roomName,
                                                child: Text(
                                                  r.roomName,
                                                  style: const TextStyle(
                                                      fontSize: 11),
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                ),
                                              ))
                                          .toList(),
                                      onChanged: (val) {
                                        if (val != null) {
                                          setState(() => item.roomName = val);
                                        }
                                      },
                                    ),
                                  ),
                                const SizedBox(width: 4),

                                IconButton(
                                  icon: const Icon(Icons.delete_outline,
                                      color: Colors.red, size: 18),
                                  onPressed: () {
                                    setState(() {
                                      _currentPatterns.removeAt(idx);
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
                const SizedBox(height: 16),

                // بخش ۵: سرفصل‌های آموزشی و توضیحات کلاس
                AppRichTextEditor(
                  key: _syllabusRichTextKey,
                  initialContent: _currentSyllabus,
                  labelText: 'سرفصل‌های آموزشی دوره و کلاس *',
                  hintText:
                      'سرفصل‌های آموزشی این کلاس (به صورت خودکار از دوره بارگذاری شده است)...',
                  onChanged: (val) => _currentSyllabus = val,
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'سرفصل‌های آموزشی الزامی است'
                      : null,
                ),
                const SizedBox(height: 22),

                // دکمه‌های اقدام
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      child: const Text('انصراف'),
                    ),
                    const SizedBox(width: 10),
                    ElevatedButton.icon(
                      onPressed: _handleSave,
                      icon: const Icon(Icons.check, size: 18),
                      label: Text(_isEditing
                          ? 'ذخیره تغییرات کلاس و زمان‌بندی'
                          : 'ثبت نهایی کلاس و برنامه هفتگی'),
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
  }
}
