import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/jalali_utils.dart';
import '../../../../core/theme.dart';
import '../../../academic/data/academic_repository.dart';
import '../../../attendance/application/attendance_controller.dart';
import '../../../staff/data/staff_repository.dart';
import '../../data/evaluations_repository.dart';
import '../../application/evaluations_controller.dart';

final _reportCardCourseProvider = StateProvider.autoDispose<String>(
    (ref) => 'دوره جامع تصویرسازی دیجیتال و نقاشی');

final _reportCardGradeProvider = StateProvider.autoDispose<String>(
    (ref) => 'عالی (رتبه ممتاز - ارتقا به سطح پیشرفته)');

final _reportCardPublishProvider =
    StateProvider.autoDispose<bool>((ref) => true);

final _reportCardSkillsProvider =
    StateProvider.autoDispose<List<SkillMetricModel>>((ref) =>
        EvaluationsRepository.getDefaultSkillsForCourse(
            'دوره جامع تصویرسازی دیجیتال و نقاشی'));

class CreateEditReportCardDialog extends ConsumerStatefulWidget {
  final ReportCardModel? existingCard;
  final String? defaultStudentId;
  final String? defaultStudentName;
  final String? defaultClassId;
  final String? defaultCourseTitle;
  final String? instructorName;
  // اگر مقدار داشته باشد، فقط کلاس‌های این استاد نمایش داده می‌شوند
  final String? teacherPersonId;

  const CreateEditReportCardDialog({
    super.key,
    this.existingCard,
    this.defaultStudentId,
    this.defaultStudentName,
    this.defaultClassId,
    this.defaultCourseTitle,
    this.instructorName,
    this.teacherPersonId,
  });

  @override
  ConsumerState<CreateEditReportCardDialog> createState() =>
      _CreateEditReportCardDialogState();
}

class _CreateEditReportCardDialogState
    extends ConsumerState<CreateEditReportCardDialog> {
  late TextEditingController _studentNameCtrl;
  late TextEditingController _termCtrl;
  late TextEditingController _strengthsCtrl;
  late TextEditingController _improvementsCtrl;
  late TextEditingController _feedbackCtrl;

  String? _selectedClassId;
  String? _selectedStudentId;
  List<Map<String, String>> _classStudents = [];

  final List<String> _gradeOptions = [
    'عالی (رتبه ممتاز - ارتقا به سطح پیشرفته)',
    'خیلی خوب (ارتقا به سطح بعد)',
    'خوب و شایسته تقدیر',
    'قابل قبول (مشروط به تمرینات تکمیلی)',
  ];

  @override
  void initState() {
    super.initState();
    final card = widget.existingCard;

    _selectedClassId = card?.classId ?? widget.defaultClassId;
    _selectedStudentId = card?.studentId ?? widget.defaultStudentId;

    _studentNameCtrl = TextEditingController(
      text: card?.studentName ?? widget.defaultStudentName ?? '',
    );
    _termCtrl = TextEditingController(
      text: card?.termJalali ?? '',
    );
    _strengthsCtrl = TextEditingController(
      text: card?.strengths.join(' • ') ?? '',
    );
    _improvementsCtrl = TextEditingController(
      text: card?.areasToImprove.join(' • ') ?? '',
    );
    _feedbackCtrl = TextEditingController(
      text: card?.overallFeedback ?? '',
    );

    final initCourse = (card?.courseTitle != null && card!.courseTitle.isNotEmpty)
        ? card.courseTitle
        : ((widget.defaultCourseTitle != null && widget.defaultCourseTitle!.isNotEmpty)
            ? widget.defaultCourseTitle!
            : 'دوره جامع تصویرسازی دیجیتال و نقاشی');
    var initGrade = card?.overallGrade ?? _gradeOptions.first;
    if (!_gradeOptions.contains(initGrade)) {
      _gradeOptions.insert(0, initGrade);
    }
    final initPublish = card?.isPublishedToParents ?? true;
    final initSkills = card != null
        ? List<SkillMetricModel>.from(card.skills)
        : EvaluationsRepository.getDefaultSkillsForCourse(initCourse);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        final academicRepo = ref.read(academicRepositoryProvider);
        // اگر teacherPersonId داده شده، فقط کلاس‌های آن استاد را نشان بده
        final allClasses = academicRepo.classes;
        final classes = (widget.teacherPersonId != null && widget.teacherPersonId!.isNotEmpty)
            ? allClasses.where((c) => c.teacherId == widget.teacherPersonId).toList()
            : allClasses;
        if ((_selectedClassId == null || _selectedClassId!.isEmpty) && classes.isNotEmpty) {
          _selectedClassId = classes.first.id;
        }

        final selectedC = classes.firstWhere(
          (c) => c.id == _selectedClassId,
          orElse: () => classes.isNotEmpty
              ? classes.first
              : ClassGroupItem(
                  id: _selectedClassId ?? 'cls-101',
                  courseId: 'crs-1',
                  courseTitle: initCourse,
                  courseCode: 'CRS-1',
                  teacherId: '',
                  teacherName: '',
                  title: 'کلاس اصلی',
                  code: 'CLS-1',
                  capacity: 12,
                  startDateJalali: '',
                  durationHours: 20,
                  roomName: '',
                  syllabus: '',
                  schedulePatterns: [],
                ),
        );

        final effectiveCourse = selectedC.courseTitle.isNotEmpty ? selectedC.courseTitle : initCourse;
        ref.read(_reportCardCourseProvider.notifier).state = effectiveCourse;
        ref.read(_reportCardGradeProvider.notifier).state = initGrade;
        ref.read(_reportCardPublishProvider.notifier).state = initPublish;
        ref.read(_reportCardSkillsProvider.notifier).state = initSkills;

        _loadStudentsForClass(_selectedClassId ?? '');
      }
    });
  }

  void _loadStudentsForClass(String classId) {
    final students = <Map<String, String>>[];

    // ۱. استخراج از ثبت‌نام‌های واقعی سامانه برای این کلاس (StaffRepository)
    try {
      final staffRepo = StaffRepository.instance;
      for (final f in staffRepo.registeredForms) {
        if (classId.isNotEmpty && (f.classId == classId || classId.contains(f.classId))) {
          if (f.studentFullName.trim().isNotEmpty &&
              !students.any((s) => s['id'] == f.id || s['name'] == f.studentFullName.trim())) {
            students.add({'id': f.id, 'name': f.studentFullName.trim()});
          }
        }
      }
    } catch (_) {}

    // ۲. استخراج از کارنامه‌های ثبت شده قبلی برای این کلاس
    final evalRepo = ref.read(evaluationsRepositoryProvider);
    for (final rc in evalRepo.getAllReportCards(classId: classId.isNotEmpty ? classId : null)) {
      if (rc.studentName.trim().isNotEmpty &&
          !students.any((s) => s['id'] == rc.studentId || s['name'] == rc.studentName.trim())) {
        students.add({'id': rc.studentId, 'name': rc.studentName.trim()});
      }
    }

    // ۳. استخراج از جلسات ثبت‌شده حضور و غیاب کلاسی (نه داده‌های تستی ماک)
    final attState = ref.read(attendanceControllerProvider);
    for (final session in attState.sessions) {
      if (session.classId == classId) {
        for (final std in session.students) {
          if (std.studentName.trim().isNotEmpty &&
              !students.any((s) => s['id'] == std.studentId || s['name'] == std.studentName.trim())) {
            students.add({'id': std.studentId, 'name': std.studentName.trim()});
          }
        }
      }
    }
    if (attState.activeSession != null && attState.activeSession!.classId == classId) {
      for (final std in attState.activeSession!.students) {
        if (std.studentName.trim().isNotEmpty &&
            !students.any((s) => s['id'] == std.studentId || s['name'] == std.studentName.trim())) {
          students.add({'id': std.studentId, 'name': std.studentName.trim()});
        }
      }
    }

    // ۴. استخراج از کارنامه موجود یا نام پیش‌فرض ارسال‌شده به دیالوگ
    if (widget.existingCard != null && widget.existingCard!.studentName.trim().isNotEmpty) {
      if (!students.any((s) => s['id'] == widget.existingCard!.studentId || s['name'] == widget.existingCard!.studentName.trim())) {
        students.add({'id': widget.existingCard!.studentId, 'name': widget.existingCard!.studentName.trim()});
      }
    } else if (widget.defaultStudentName != null && widget.defaultStudentName!.trim().isNotEmpty) {
      final dId = widget.defaultStudentId ?? 'std-default';
      if (!students.any((s) => s['id'] == dId || s['name'] == widget.defaultStudentName!.trim())) {
        students.add({'id': dId, 'name': widget.defaultStudentName!.trim()});
      }
    }

    setState(() {
      _classStudents = students;
      if (students.isEmpty) {
        _selectedStudentId = '__custom__';
        if (widget.defaultStudentName == null && widget.existingCard == null) {
          _studentNameCtrl.clear();
        }
      } else {
        if (_selectedStudentId == null ||
            (_selectedStudentId != '__custom__' && !students.any((s) => s['id'] == _selectedStudentId))) {
          if (_studentNameCtrl.text.trim().isNotEmpty) {
            final matched = students.firstWhere(
              (s) => s['name'] == _studentNameCtrl.text.trim(),
              orElse: () => <String, String>{},
            );
            if (matched.isNotEmpty) {
              _selectedStudentId = matched['id'];
            } else {
              _selectedStudentId = '__custom__';
            }
          } else {
            _selectedStudentId = students.first['id'];
            _studentNameCtrl.text = students.first['name']!;
          }
        }
      }
    });
  }

  @override
  void dispose() {
    _studentNameCtrl.dispose();
    _termCtrl.dispose();
    _strengthsCtrl.dispose();
    _improvementsCtrl.dispose();
    _feedbackCtrl.dispose();
    super.dispose();
  }

  double _calculateCurrentGpa(List<SkillMetricModel> skills) {
    if (skills.isEmpty) return 0.0;
    final sum = skills.map((s) => s.scoreOutOf10).fold(0, (a, b) => a + b);
    return double.parse(
        ((sum / (skills.length * 10)) * 100).toStringAsFixed(1));
  }

  void _addNewSkillMetric() {
    final skillNameCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('افزودن معیار مهارتی جدید'),
        content: TextField(
          controller: skillNameCtrl,
          decoration: const InputDecoration(
            labelText: 'عنوان مهارت یا شایستگی',
            hintText: 'مثال: طراحی کاراکتر در زاویه ۳ رخ',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
          ElevatedButton(
            onPressed: () {
              if (skillNameCtrl.text.trim().isNotEmpty) {
                final currentSkills = ref.read(_reportCardSkillsProvider);
                ref.read(_reportCardSkillsProvider.notifier).state = [
                  ...currentSkills,
                  SkillMetricModel(
                    skillId: 's-${DateTime.now().millisecondsSinceEpoch}',
                    skillName: skillNameCtrl.text.trim(),
                    scoreOutOf10: 9,
                  ),
                ];
                Navigator.pop(ctx);
              }
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0D9488),
                foregroundColor: Colors.white),
            child: const Text('افزودن'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existingCard != null;
    final skills = ref.watch(_reportCardSkillsProvider);
    final selectedCourse = ref.watch(_reportCardCourseProvider);
    final selectedGrade = ref.watch(_reportCardGradeProvider);
    final publishDirectly = ref.watch(_reportCardPublishProvider);
    final gpa = _calculateCurrentGpa(skills);

    final academicRepo = ref.watch(academicRepositoryProvider);
    // اگر teacherPersonId داده شده، فقط کلاس‌های آن استاد را نشان بده
    final allClasses = academicRepo.classes;
    final classes = (widget.teacherPersonId != null && widget.teacherPersonId!.isNotEmpty)
        ? allClasses.where((c) => c.teacherId == widget.teacherPersonId).toList()
        : allClasses;
    if ((_selectedClassId == null || _selectedClassId!.isEmpty || !classes.any((c) => c.id == _selectedClassId)) && classes.isNotEmpty) {
      _selectedClassId = classes.first.id;
    }

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Container(
        width: 650,
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.9,
        ),
        child: Column(
          children: [
            // Header Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: BoxDecoration(
                color: const Color(0xFF0D9488),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.workspace_premium,
                      color: Colors.white, size: 24),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isEditing
                          ? 'ویرایش کارنامه توصیفی و نمرات'
                          : 'ثبت و صدور کارنامه توصیفی جدید',
                      style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                          fontSize: 16),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // Scrollable Form Content
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Section 1: اطلاعات پایه هنرجو و دوره
                    _buildSectionHeader(
                        '۱. مشخصات هنرجو و دوره تحصیلی', Icons.person_outline),
                    const SizedBox(height: 12),

                    // انتخاب کلاس / دوره آموزشی از لیست کلاس‌های موجود
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      value: (_selectedClassId != null && classes.any((c) => c.id == _selectedClassId))
                          ? _selectedClassId
                          : (classes.isNotEmpty ? classes.first.id : null),
                      decoration: InputDecoration(
                        labelText: 'نام کلاس و دوره آموزشی *',
                        prefixIcon: const Icon(Icons.school_outlined),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      items: classes.isEmpty
                          ? [
                              DropdownMenuItem<String>(
                                value: _selectedClassId ?? 'cls-101',
                                child: Text(selectedCourse.isNotEmpty ? selectedCourse : 'دوره آموزشی فعال',
                                    style: const TextStyle(fontSize: 13),
                                    overflow: TextOverflow.ellipsis),
                              ),
                            ]
                          : classes
                              .map((c) => DropdownMenuItem<String>(
                                    value: c.id,
                                    child: Padding(
                                      padding: const EdgeInsets.symmetric(vertical: 4),
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  '${c.courseTitle} (${c.title})',
                                                  style: const TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.bold,
                                                  ),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                              if (c.code.isNotEmpty) ...[
                                                const SizedBox(width: 6),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(
                                                      horizontal: 5, vertical: 1),
                                                  decoration: BoxDecoration(
                                                    color: Colors.blue.shade50,
                                                    borderRadius:
                                                        BorderRadius.circular(4),
                                                  ),
                                                  child: Text(
                                                    c.code,
                                                    style: TextStyle(
                                                      fontSize: 10,
                                                      fontWeight: FontWeight.bold,
                                                      color: Colors.blue.shade900,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                          const SizedBox(height: 2),
                                          Row(
                                            children: [
                                              const Icon(Icons.person,
                                                  size: 13,
                                                  color: Color(0xFF0D9488)),
                                              const SizedBox(width: 4),
                                              Text(
                                                'استاد: ${c.teacherName}',
                                                style: const TextStyle(
                                                    fontSize: 11,
                                                    color: Colors.black87),
                                              ),
                                              const SizedBox(width: 10),
                                              const Icon(Icons.access_time,
                                                  size: 13,
                                                  color: Color(0xFF0D9488)),
                                              const SizedBox(width: 4),
                                              Expanded(
                                                child: Text(
                                                  '${c.scheduleDaysFormatted} (${c.scheduleTimeFormatted})',
                                                  style: TextStyle(
                                                      fontSize: 11,
                                                      color: Colors.grey.shade700),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  ))
                              .toList(),
                      selectedItemBuilder: classes.isEmpty
                          ? null
                          : (context) {
                              return classes.map((c) {
                                return Align(
                                  alignment: Alignment.centerRight,
                                  child: Text(
                                    '${c.courseTitle} (${c.title}) • استاد: ${c.teacherName} • ${c.scheduleTimeFormatted}',
                                    style: const TextStyle(fontSize: 12),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                );
                              }).toList();
                            },
                      onChanged: (val) {
                        if (val != null) {
                          setState(() {
                            _selectedClassId = val;
                            final selectedC = classes.firstWhere((c) => c.id == val);
                            ref.read(_reportCardCourseProvider.notifier).state = selectedC.courseTitle;
                            _loadStudentsForClass(val);
                          });
                        }
                      },
                    ),

                    // کارت خلاصه مشخصات کلاس انتخاب‌شده
                    Builder(
                      builder: (context) {
                        final selectedClassObj = classes.where((c) => c.id == _selectedClassId).firstOrNull ??
                            (classes.isNotEmpty ? classes.first : null);
                        if (selectedClassObj == null) return const SizedBox.shrink();

                        return Padding(
                          padding: const EdgeInsets.only(top: 8),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0D9488).withOpacity(0.06),
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: const Color(0xFF0D9488).withOpacity(0.2)),
                            ),
                            child: Wrap(
                              spacing: 14,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.person, size: 14, color: Color(0xFF0D9488)),
                                    const SizedBox(width: 4),
                                    Text(
                                      'استاد: ${selectedClassObj.teacherName}',
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                                    ),
                                  ],
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.calendar_month, size: 14, color: Color(0xFF0D9488)),
                                    const SizedBox(width: 4),
                                    Text(
                                      selectedClassObj.scheduleDaysFormatted,
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                  ],
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.access_time, size: 14, color: Color(0xFF0D9488)),
                                    const SizedBox(width: 4),
                                    Text(
                                      selectedClassObj.scheduleTimeFormatted,
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                  ],
                                ),
                                if (selectedClassObj.roomName.isNotEmpty)
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.meeting_room_outlined, size: 14, color: Color(0xFF0D9488)),
                                      const SizedBox(width: 4),
                                      Text(
                                        'اتاق: ${selectedClassObj.roomName}',
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                    ],
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),

                    const SizedBox(height: 12),

                    // انتخاب هنرجو از میان شاگردان کلاس انتخاب‌شده
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: DropdownButtonFormField<String>(
                            isExpanded: true,
                            value: (_selectedStudentId != null &&
                                    (_selectedStudentId == '__custom__' ||
                                     _classStudents.any((s) => s['id'] == _selectedStudentId)))
                                ? _selectedStudentId
                                : (_classStudents.isNotEmpty
                                    ? _classStudents.first['id']
                                    : '__custom__'),
                            decoration: InputDecoration(
                              labelText: 'انتخاب هنرجو از شاگردان این کلاس *',
                              prefixIcon: const Icon(Icons.person_outline),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                            items: [
                              ..._classStudents.map((s) => DropdownMenuItem<String>(
                                    value: s['id'],
                                    child: Text(s['name']!,
                                        style: const TextStyle(fontSize: 13),
                                        overflow: TextOverflow.ellipsis),
                                  )),
                              DropdownMenuItem<String>(
                                value: '__custom__',
                                child: Text(
                                  _classStudents.isEmpty
                                      ? 'هنرجویی برای این کلاس ثبت نشده است (ورود دستی نام)...'
                                      : 'سایر / نام دستی هنرجو...',
                                  style: const TextStyle(
                                      fontSize: 13,
                                      fontStyle: FontStyle.italic,
                                      color: Color(0xFF0D9488)),
                                  overflow: TextOverflow.ellipsis),
                              ),
                            ],
                            onChanged: (val) {
                              if (val != null) {
                                setState(() {
                                  _selectedStudentId = val;
                                  if (val != '__custom__') {
                                    final found = _classStudents.firstWhere((s) => s['id'] == val);
                                    _studentNameCtrl.text = found['name']!;
                                  } else {
                                    _studentNameCtrl.clear();
                                  }
                                });
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: _termCtrl,
                            decoration: InputDecoration(
                              labelText: 'ترم تحصیلی',
                              hintText: 'مثال: تابستان ۱۴۰۴',
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                      ],
                    ),

                    if (_selectedStudentId == '__custom__' || _classStudents.isEmpty) ...[
                      const SizedBox(height: 12),
                      TextField(
                        controller: _studentNameCtrl,
                        decoration: InputDecoration(
                          labelText: 'نام و نام خانوادگی دستی هنرجو *',
                          hintText: 'نام و نام خانوادگی هنرجو را وارد نمایید',
                          prefixIcon: const Icon(Icons.edit_outlined),
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                        ),
                      ),
                    ],

                    const SizedBox(height: 24),

                    // Section 2: نمره‌دهی مهارت‌ها و شایستگی‌ها
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Expanded(
                          child: _buildSectionHeader(
                              '۲. نمره‌دهی شایستگی‌ها و مهارت‌های سرفصل',
                              Icons.stars_rounded),
                        ),
                        TextButton.icon(
                          onPressed: _addNewSkillMetric,
                          icon: const Icon(Icons.add, size: 16),
                          label: const Text('افزودن مهارت',
                              style: TextStyle(fontSize: 12)),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),

                    // Live GPA Badge
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0D9488).withOpacity(0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: const Color(0xFF0D9488).withOpacity(0.3)),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text(
                            'معدل مهارتی محاسبه‌شده:',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                          Text(
                            '${JalaliUtils.toPersianDigits(gpa.toString())} از ۱۰۰',
                            style: const TextStyle(
                              color: Color(0xFF0F766E),
                              fontWeight: FontWeight.bold,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),

                    // List of Skills to Score
                    ...skills.asMap().entries.map((entry) {
                      final idx = entry.key;
                      final skill = entry.value;
                      return _buildSkillScorerItem(idx, skill);
                    }),

                    const SizedBox(height: 24),

                    // Section 3: ارزیابی کیفی، رتبه و توصیفات استاد
                    _buildSectionHeader('۳. رتبه کلی و توصیفات کیفی مربی',
                        Icons.rate_review_outlined),
                    const SizedBox(height: 12),

                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      value: _gradeOptions.contains(selectedGrade) ? selectedGrade : _gradeOptions.first,
                      decoration: InputDecoration(
                        labelText: 'نتیجه و رتبه ارزیابی نهایی',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      items: _gradeOptions
                          .map((g) => DropdownMenuItem(
                              value: g,
                              child: Text(g,
                                  style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.bold),
                                  overflow: TextOverflow.ellipsis)))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) ref.read(_reportCardGradeProvider.notifier).state = val;
                      },
                    ),
                    const SizedBox(height: 12),

                    TextField(
                      controller: _strengthsCtrl,
                      decoration: InputDecoration(
                        labelText: 'نقاط قوت کلیدی هنرجو',
                        hintText: 'مثال: خلاقیت بالا، سرعت عمل، درک تناسبات',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 12),

                    TextField(
                      controller: _improvementsCtrl,
                      decoration: InputDecoration(
                        labelText: 'زمینه‌های تمرین و رشد',
                        hintText: 'مثال: کنترل خطوط، تمرین بیشتر روی جزئیات',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 12),

                    TextField(
                      controller: _feedbackCtrl,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText:
                            'توضیحات و پیام تفصیلی استاد برای اولیا و هنرجو',
                        hintText:
                            'شرح عملکرد کلاسی، انگیزه و توصیه‌های ترم آینده...',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 16),

                    // Publish to Parents Switch
                    Material(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: SwitchListTile(
                          value: publishDirectly,
                          onChanged: (val) =>
                              ref.read(_reportCardPublishProvider.notifier).state = val,
                          title: const Text('انتشار در پرتال اولیا',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 13)),
                          subtitle: const Text(
                              'اولیا بلافاصله این کارنامه رسمی را در اپلیکیشن مشاهده می‌کنند',
                              style:
                                  TextStyle(fontSize: 11, color: Colors.grey)),
                          contentPadding: EdgeInsets.zero,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // Bottom Action Buttons
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                border: Border(top: BorderSide(color: Colors.grey.shade200)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('انصراف'),
                  ),
                  const SizedBox(width: 12),
                  ElevatedButton.icon(
                    onPressed: _saveReportCard,
                    icon: const Icon(Icons.save),
                    label: Text(isEditing
                        ? 'ذخیره تغییرات کارنامه'
                        : 'صدور و ثبت کارنامه رسمی'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0D9488),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 12),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 18, color: const Color(0xFF0D9488)),
        const SizedBox(width: 6),
        Flexible(
          child: Text(
            title,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Widget _buildSkillScorerItem(int index, SkillMetricModel skill) {
    final currentSkills = ref.watch(_reportCardSkillsProvider);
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
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(
                  skill.skillName,
                  style: const TextStyle(
                      fontWeight: FontWeight.bold, fontSize: 13),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: skill.scoreColor.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  '${JalaliUtils.toPersianDigits(skill.scoreOutOf10.toString())} از ۱۰ (${skill.descriptiveLabel})',
                  style: TextStyle(
                    color: skill.scoreColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 11,
                  ),
                ),
              ),
              if (currentSkills.length > 1)
                IconButton(
                  icon: const Icon(Icons.delete_outline,
                      size: 18, color: Colors.grey),
                  tooltip: 'حذف این مهارت',
                  onPressed: () {
                    final updated = List<SkillMetricModel>.from(currentSkills)..removeAt(index);
                    ref.read(_reportCardSkillsProvider.notifier).state = updated;
                  },
                ),
            ],
          ),
          Slider(
            value: (skill.scoreOutOf10 < 1 ? 5 : skill.scoreOutOf10).toDouble().clamp(1.0, 10.0),
            min: 1,
            max: 10,
            divisions: 9,
            activeColor: skill.scoreColor,
            onChanged: (val) {
              final updated = List<SkillMetricModel>.from(currentSkills);
              updated[index] = skill.copyWith(scoreOutOf10: val.round());
              ref.read(_reportCardSkillsProvider.notifier).state = updated;
            },
          ),
        ],
      ),
    );
  }

  Future<void> _saveReportCard() async {
    final selectedCourse = ref.read(_reportCardCourseProvider);
    final publishDirectly = ref.read(_reportCardPublishProvider);
    final studentName = _studentNameCtrl.text.trim().isNotEmpty
        ? _studentNameCtrl.text.trim()
        : (widget.defaultStudentName?.trim() ?? '');

    if (studentName.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('لطفاً نام هنرجو را وارد نمایید'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    final controller = ref.read(evaluationsControllerProvider.notifier);
    final instructor = widget.instructorName ?? '';

    final strengthsList = _strengthsCtrl.text
        .split('•')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    final areasList = _improvementsCtrl.text
        .split('•')
        .map((s) => s.trim())
        .where((s) => s.isNotEmpty)
        .toList();

    final studentId = (_selectedStudentId != null && _selectedStudentId != '__custom__')
        ? _selectedStudentId!
        : (widget.defaultStudentId ?? 'std-${DateTime.now().millisecondsSinceEpoch}');
    final effectiveClassId = _selectedClassId ?? widget.defaultClassId ?? 'cls-101';

    if (widget.existingCard != null) {
      final updated = widget.existingCard!.copyWith(
        studentId: studentId,
        studentName: studentName,
        classId: effectiveClassId,
        courseTitle: selectedCourse,
        instructorName: instructor,
        termJalali: _termCtrl.text.trim(),
        overallGrade: ref.read(_reportCardGradeProvider),
        skills: ref.read(_reportCardSkillsProvider),
        strengths: strengthsList,
        areasToImprove: areasList,
        overallFeedback: _feedbackCtrl.text.trim(),
        isPublishedToParents: publishDirectly,
      );
      await controller.updateEvaluation(updated);
    } else {
      await controller.submitEvaluation(
        studentId: studentId,
        studentName: studentName,
        classId: effectiveClassId,
        courseTitle: selectedCourse,
        instructorName: instructor,
        termJalali: _termCtrl.text.trim(),
        overallGrade: ref.read(_reportCardGradeProvider),
        skills: ref.read(_reportCardSkillsProvider),
        strengths: strengthsList,
        areasToImprove: areasList,
        overallFeedback: _feedbackCtrl.text.trim(),
        publishDirectly: ref.read(_reportCardPublishProvider),
      );
    }

    if (mounted) {
      Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(widget.existingCard != null
              ? 'کارنامه توصیفی با موفقیت ویرایش گردید'
              : 'کارنامه توصیفی با موفقیت صادر و ثبت شد'),
          backgroundColor: const Color(0xFF0D9488),
        ),
      );
    }
  }
}
