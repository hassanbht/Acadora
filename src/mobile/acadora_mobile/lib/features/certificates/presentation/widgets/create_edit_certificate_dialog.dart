import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/jalali_utils.dart';
import '../../../../core/widgets/rich_text_editor.dart';
import '../../../academic/data/academic_repository.dart';
import '../../../attendance/application/attendance_controller.dart';
import '../../../evaluations/data/evaluations_repository.dart';
import '../../../staff/data/staff_repository.dart';
import '../../data/certificates_repository.dart';
import '../../application/certificates_controller.dart';

// ─── Local Providers ────────────────────────────────────────────────────────
final certCourseIdProvider =
    StateProvider.autoDispose<String>((ref) => 'crs-general');
final certCourseTitleProvider =
    StateProvider.autoDispose<String>((ref) => 'دوره آموزشی آزاد');
final certGradeProvider =
    StateProvider.autoDispose<String>((ref) => 'ممتاز (A+)');
final certPublishedProvider = StateProvider.autoDispose<bool>((ref) => true);

// ─── Option Model for Course/Class Selection ─────────────────────────────────
class CertificateCourseOption {
  final String courseId;
  final String courseTitle;
  final String? classId;
  final String? classTitle;
  final int durationHours;
  final String primaryTeacherName;
  final String? assistantTeacherName;
  final String? startDateJalali;
  final String? endDateJalali;
  final bool isCompleted;

  CertificateCourseOption({
    required this.courseId,
    required this.courseTitle,
    this.classId,
    this.classTitle,
    required this.durationHours,
    required this.primaryTeacherName,
    this.assistantTeacherName,
    this.startDateJalali,
    this.endDateJalali,
    required this.isCompleted,
  });

  String get uniqueKey =>
      classId != null && classId!.isNotEmpty ? '$courseId--$classId' : courseId;

  String get displayLabel {
    final statusBadge = isCompleted ? '🎓 [پایان‌یافته]' : '⏳ [در حال برگزاری]';
    final classPart =
        classTitle != null && classTitle!.isNotEmpty ? ' ($classTitle)' : '';
    final hoursPart = durationHours > 0 ? ' • $durationHours ساعت' : '';
    final tName = (primaryTeacherName.isNotEmpty && primaryTeacherName != 'استاد دوره')
        ? primaryTeacherName
        : '';
    final teacherPart =
        tName.isNotEmpty ? ' • مدرس: $tName' : '';
    return '$statusBadge $courseTitle$classPart$hoursPart$teacherPart';
  }
}

// ─── Dialog Widget ──────────────────────────────────────────────────────────
class CreateEditCertificateDialog extends ConsumerStatefulWidget {
  final CourseCertificateModel? existingCertificate;
  final String? defaultCourseId;
  final String? defaultCourseTitle;
  final String? defaultStudentId;
  final String? defaultStudentName;
  final String? defaultInstructorName;

  const CreateEditCertificateDialog({
    super.key,
    this.existingCertificate,
    this.defaultCourseId,
    this.defaultCourseTitle,
    this.defaultStudentId,
    this.defaultStudentName,
    this.defaultInstructorName,
  });

  @override
  ConsumerState<CreateEditCertificateDialog> createState() =>
      _CreateEditCertificateDialogState();
}

class _CreateEditCertificateDialogState
    extends ConsumerState<CreateEditCertificateDialog> {
  late TextEditingController _studentNameCtrl;
  late TextEditingController _instructorNameCtrl;
  late TextEditingController _hoursCtrl;
  late TextEditingController _dateCtrl;
  late TextEditingController _scoreCtrl;
  late TextEditingController _certNumberCtrl;
  late TextEditingController _descEnCtrl;
  late String _currentDescEn;

  String? _selectedOptionKey;
  String? _selectedClassId;
  String? _selectedStudentId;
  String? _selectedTeacher;
  List<CertificateCourseOption> _allCourseOptions = [];
  List<Map<String, String>> _availableStudents = [];
  List<String> _availableTeachers = [];
  bool _onlyCompletedFilter = false;

  final List<String> _gradeOptions = [
    'ممتاز (A+)',
    'عالی (A)',
    'خیلی خوب (B+)',
    'خوب و شایسته تقدیر (B)',
  ];

  @override
  void initState() {
    super.initState();
    final cert = widget.existingCertificate;

    _studentNameCtrl = TextEditingController(
      text: cert?.studentName ?? widget.defaultStudentName ?? '',
    );
    _instructorNameCtrl = TextEditingController(
      text: cert?.instructorName ?? widget.defaultInstructorName ?? '',
    );
    _hoursCtrl = TextEditingController(
      text: cert != null ? cert.courseHours.toString() : '36',
    );
    _dateCtrl = TextEditingController(
      text: cert?.issueDateJalali ?? JalaliUtils.formatJalali(DateTime.now()),
    );
    _scoreCtrl = TextEditingController(
      text: cert != null && cert.scorePercent > 0
          ? (cert.scorePercent % 1 == 0
              ? cert.scorePercent.toInt().toString()
              : cert.scorePercent.toString())
          : '',
    );
    _certNumberCtrl = TextEditingController(
      text: cert?.certificateNumber ??
          'ACD-1405-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
    );

    _currentDescEn = (cert?.descriptionEn != null &&
            cert!.descriptionEn.isNotEmpty)
        ? cert.descriptionEn
        : 'Has successfully completed the accredited professional curriculum in Digital Art & Creative Media.';
    _descEnCtrl = TextEditingController(text: _currentDescEn);

    final initCourseId = (cert?.courseId != null && cert!.courseId.isNotEmpty)
        ? cert.courseId
        : ((widget.defaultCourseId != null &&
                widget.defaultCourseId!.isNotEmpty)
            ? widget.defaultCourseId!
            : 'crs-general');
    final initCourseTitle =
        (cert?.courseTitle != null && cert!.courseTitle.isNotEmpty)
            ? cert.courseTitle
            : ((widget.defaultCourseTitle != null &&
                    widget.defaultCourseTitle!.isNotEmpty)
                ? widget.defaultCourseTitle!
                : 'دوره آموزشی آزاد');
    var initGrade = cert?.grade ?? _gradeOptions.first;
    if (!_gradeOptions.contains(initGrade)) {
      _gradeOptions.insert(0, initGrade);
    }
    final initPublished = cert?.isPublished ?? true;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(certCourseIdProvider.notifier).state = initCourseId;
        ref.read(certCourseTitleProvider.notifier).state = initCourseTitle;
        ref.read(certGradeProvider.notifier).state = initGrade;
        ref.read(certPublishedProvider.notifier).state = initPublished;

        final academicRepo = ref.read(academicRepositoryProvider);
        if (academicRepo.teachers.isEmpty) {
          academicRepo.reload().then((_) {
            if (mounted) {
              _initCourseOptionsAndSelection(initCourseId, initCourseTitle);
            }
          }).catchError((_) {
            if (mounted) {
              _initCourseOptionsAndSelection(initCourseId, initCourseTitle);
            }
          });
        } else {
          _initCourseOptionsAndSelection(initCourseId, initCourseTitle);
        }
      }
    });
  }

  void _initCourseOptionsAndSelection(
      String initCourseId, String initCourseTitle) {
    final academicRepo = ref.read(academicRepositoryProvider);
    final options = <CertificateCourseOption>[];

    // ۱. استخراج از کلاس‌های تعریف‌شده در سامانه
    for (final cg in academicRepo.classes) {
      final isComp =
          (cg.endDateJalali != null && cg.endDateJalali!.isNotEmpty) ||
              cg.title.contains('پایان') ||
              cg.title.contains('تکمیل') ||
              cg.title.contains('تابستان') ||
              cg.title.contains('بهار');

      options.add(CertificateCourseOption(
        courseId: cg.courseId.isNotEmpty ? cg.courseId : cg.id,
        courseTitle: cg.courseTitle.isNotEmpty ? cg.courseTitle : cg.title,
        classId: cg.id,
        classTitle: cg.title,
        durationHours: cg.durationHours > 0 ? cg.durationHours : 36,
        primaryTeacherName: (cg.teacherName.isNotEmpty && cg.teacherName != 'استاد دوره')
            ? cg.teacherName
            : (academicRepo.teachers.where((t) => t.id == cg.teacherId).firstOrNull?.fullName ?? ''),
        assistantTeacherName: cg.assistantTeacherName,
        startDateJalali: cg.startDateJalali,
        endDateJalali: cg.endDateJalali,
        isCompleted: isComp,
      ));
    }

    // ۲. استخراج از دوره‌های عمومی در صورتی که کلاسی نداشتند
    for (final c in academicRepo.courses) {
      if (!options.any((o) => o.courseId == c.id || o.courseTitle == c.title)) {
        String teacherName = academicRepo.getTeachersFormattedForCourse(c.id);
        if (teacherName.isEmpty || teacherName == 'استاد دوره') {
          final offering = academicRepo.getOfferingByCourseId(c.id);
          if (offering != null && offering.teacherName.trim().isNotEmpty && offering.teacherName != 'استاد دوره') {
            teacherName = offering.teacherName.trim();
          } else {
            final matchedCls = academicRepo.classes
                .where((cg) => cg.courseId == c.id || cg.courseTitle == c.title)
                .firstOrNull;
            if (matchedCls != null && matchedCls.teacherName.trim().isNotEmpty && matchedCls.teacherName != 'استاد دوره') {
              teacherName = matchedCls.teacherName.trim();
            }
          }
        }

        options.add(CertificateCourseOption(
          courseId: c.id,
          courseTitle: c.title,
          durationHours: 36,
          primaryTeacherName: teacherName == 'استاد دوره' ? '' : teacherName,
          isCompleted: false,
        ));
      }
    }

    if (options.isEmpty) {
      options.add(CertificateCourseOption(
        courseId: initCourseId,
        courseTitle: initCourseTitle,
        durationHours: 36,
        primaryTeacherName: '',
        isCompleted: false,
      ));
    }

    // اولویت‌بندی: دوره‌های پایان‌یافته ابتدا نشان داده شوند
    options.sort((a, b) {
      if (a.isCompleted && !b.isCompleted) return -1;
      if (!a.isCompleted && b.isCompleted) return 1;
      return a.courseTitle.compareTo(b.courseTitle);
    });

    _allCourseOptions = options;

    // پیدا کردن گزینه اولیه متناسب
    final initialOption = options.firstWhere(
      (o) => o.courseId == initCourseId || o.courseTitle == initCourseTitle,
      orElse: () => options.first,
    );

    _applyCourseOption(initialOption, isInitial: true);
  }

  void _applyCourseOption(CertificateCourseOption option,
      {bool isInitial = false}) {
    setState(() {
      _selectedOptionKey = option.uniqueKey;
      _selectedClassId = option.classId;

      ref.read(certCourseIdProvider.notifier).state = option.courseId;
      ref.read(certCourseTitleProvider.notifier).state = option.courseTitle;

      // پر کردن طول دوره
      if (option.durationHours > 0 &&
          (!isInitial || _hoursCtrl.text.isEmpty || _hoursCtrl.text == '0')) {
        _hoursCtrl.text = option.durationHours.toString();
      }

      final academicRepo = ref.read(academicRepositoryProvider);

      // استخراج استاد اصلی دوره انتخاب‌شده
      String effectiveTeacher = option.primaryTeacherName.trim();
      if (effectiveTeacher.isEmpty) {
        final offering = academicRepo.getOfferingByCourseId(option.courseId);
        if (offering != null && offering.teacherName.trim().isNotEmpty) {
          effectiveTeacher = offering.teacherName.trim();
        } else {
          final matchedCls = academicRepo.classes
              .where((cg) =>
                  cg.courseId == option.courseId ||
                  cg.courseTitle == option.courseTitle)
              .firstOrNull;
          if (matchedCls != null && matchedCls.teacherName.trim().isNotEmpty) {
            effectiveTeacher = matchedCls.teacherName.trim();
          }
        }
      }

      // تنظیم لیست اساتید از اساتید تعریف‌شده در دیتابیس سرور
      final teachers = <String>[];
      if (effectiveTeacher.isNotEmpty) {
        teachers.add(effectiveTeacher);
      }
      if (option.assistantTeacherName != null &&
          option.assistantTeacherName!.trim().isNotEmpty &&
          !teachers.contains(option.assistantTeacherName!.trim())) {
        teachers.add(option.assistantTeacherName!.trim());
      }
      for (final t in academicRepo.teachers) {
        final cleanName = t.fullName.trim();
        if (cleanName.isNotEmpty && !teachers.contains(cleanName)) {
          teachers.add(cleanName);
        }
      }
      _availableTeachers = teachers;

      // استاد دوره انتخابی در فیلد انتخاب مربی قرار می‌گیرد
      if (effectiveTeacher.isNotEmpty) {
        _selectedTeacher = effectiveTeacher;
        _instructorNameCtrl.text = effectiveTeacher;
      } else if (teachers.isNotEmpty) {
        _selectedTeacher = teachers.first;
        _instructorNameCtrl.text = teachers.first;
      }

      // لود کردن دانش‌آموزان ثبت‌نامی و حاضر در این دوره
      _loadStudentsForClass(
          option.classId ?? '', option.courseId, option.courseTitle);
    });
  }

  void _loadStudentsForClass(
      String classId, String courseId, String courseTitle) {
    final students = <Map<String, String>>[];

    // ۱. استخراج از حضور و غیاب کلاسی
    if (classId.isNotEmpty) {
      final attStudents = AttendanceController.getStudentsForClass(classId);
      for (final s in attStudents) {
        if (!students
            .any((e) => e['id'] == s.studentId || e['name'] == s.studentName)) {
          students.add({'id': s.studentId, 'name': s.studentName});
        }
      }
    }

    // ۲. استخراج از کارنامه‌های تحصیلی صادرشده برای این کلاس/دوره
    final evalRepo = ref.read(evaluationsRepositoryProvider);
    for (final rc in evalRepo.getAllReportCards(
        classId: classId.isNotEmpty ? classId : null)) {
      if (rc.studentName.isNotEmpty &&
          !students.any(
              (e) => e['id'] == rc.studentId || e['name'] == rc.studentName)) {
        students.add({'id': rc.studentId, 'name': rc.studentName});
      }
    }

    // ۳. استخراج از فرم‌های ثبت‌نامی آموزشگاه (StaffRepository)
    try {
      final staffRepo = StaffRepository.instance;
      for (final f in staffRepo.registeredForms) {
        if (f.courseTitle.contains(courseTitle) ||
            courseTitle.contains(f.courseTitle)) {
          if (f.studentFullName.isNotEmpty &&
              !students.any(
                  (e) => e['id'] == f.id || e['name'] == f.studentFullName)) {
            students.add({'id': f.id, 'name': f.studentFullName});
          }
        }
      }
    } catch (_) {}

    _availableStudents = students;

    // بررسی انطباق نام وارد شده فعلی با لیست دانش‌آموزان
    if (_studentNameCtrl.text.trim().isNotEmpty) {
      final match = students.firstWhere(
        (s) => s['name'] == _studentNameCtrl.text.trim(),
        orElse: () => <String, String>{},
      );
      if (match.isNotEmpty) {
        _selectedStudentId = match['id'];
      }
    } else if (students.isNotEmpty) {
      _selectedStudentId = students.first['id'];
      _studentNameCtrl.text = students.first['name']!;
    }
  }

  @override
  void dispose() {
    _studentNameCtrl.dispose();
    _instructorNameCtrl.dispose();
    _hoursCtrl.dispose();
    _dateCtrl.dispose();
    _scoreCtrl.dispose();
    _certNumberCtrl.dispose();
    _descEnCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existingCertificate != null;
    final selectedGrade = ref.watch(certGradeProvider);
    final isPublished = ref.watch(certPublishedProvider);

    // گزینه‌های نمایش براساس فیلتر دوره‌های پایان‌یافته
    final displayedOptions = _onlyCompletedFilter
        ? _allCourseOptions.where((o) => o.isCompleted).toList()
        : _allCourseOptions;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Container(
        width: 680,
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.92,
        ),
        child: Column(
          children: [
            // Header Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    Color(0xFF92400E),
                    Color(0xFFD97706),
                    Color(0xFFF59E0B)
                  ],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.workspace_premium,
                      color: Colors.white, size: 26),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isEditing
                          ? 'ویرایش گواهی‌نامه رسمی پایان دوره'
                          : 'صدور و ثبت گواهی‌نامه رسمی پایان دوره',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // Form Body
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ─── ۱. مشخصات دوره و کلاس آموزشی ─────────────────────
                    Row(
                      children: [
                        const Icon(Icons.school_outlined,
                            size: 18, color: Color(0xFFD97706)),
                        const SizedBox(width: 6),
                        const Expanded(
                          child: Text(
                            '۱. مشخصات دوره و کلاس آموزشی',
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                                color: Color(0xFF92400E)),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        // دکمه فیلتر دوره‌های پایان‌یافته
                        FilterChip(
                          avatar: Icon(
                            _onlyCompletedFilter
                                ? Icons.check_circle
                                : Icons.filter_alt_outlined,
                            size: 15,
                            color: _onlyCompletedFilter
                                ? const Color(0xFF92400E)
                                : Colors.grey,
                          ),
                          label: Text(
                            'دوره‌های پایان‌یافته 🎓',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: _onlyCompletedFilter
                                  ? FontWeight.bold
                                  : FontWeight.normal,
                              color: _onlyCompletedFilter
                                  ? const Color(0xFF92400E)
                                  : Colors.black87,
                            ),
                          ),
                          selected: _onlyCompletedFilter,
                          selectedColor: const Color(0xFFFEF3C7),
                          backgroundColor: Colors.grey.shade100,
                          padding: const EdgeInsets.symmetric(horizontal: 4),
                          onSelected: (val) {
                            setState(() {
                              _onlyCompletedFilter = val;
                              if (val &&
                                  !displayedOptions.any((o) =>
                                      o.uniqueKey == _selectedOptionKey)) {
                                if (displayedOptions.isNotEmpty) {
                                  _applyCourseOption(displayedOptions.first);
                                }
                              }
                            });
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),

                    // انتخاب دوره / کلاس از لیست
                    DropdownButtonFormField<String>(
                      value: (displayedOptions
                              .any((o) => o.uniqueKey == _selectedOptionKey))
                          ? _selectedOptionKey
                          : (displayedOptions.isNotEmpty
                              ? displayedOptions.first.uniqueKey
                              : null),
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'نام دوره و کلاس آموزشی *',
                        hintText: displayedOptions.isEmpty
                            ? 'کلاس پایان‌یافته‌ای یافت نشد'
                            : 'انتخاب دوره یا کلاس',
                        prefixIcon: const Icon(Icons.menu_book,
                            color: Color(0xFFD97706)),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      items: displayedOptions
                          .map((opt) => DropdownMenuItem<String>(
                                value: opt.uniqueKey,
                                child: Text(
                                  opt.displayLabel,
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: opt.isCompleted
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                    color: opt.isCompleted
                                        ? const Color(0xFF92400E)
                                        : Colors.black87,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          final match = _allCourseOptions.firstWhere(
                            (o) => o.uniqueKey == val,
                            orElse: () => _allCourseOptions.first,
                          );
                          _applyCourseOption(match);
                        }
                      },
                    ),

                    const SizedBox(height: 14),

                    // ─── ۲. مشخصات هنرجو و استاد دوره ────────────────────
                    _buildSectionHeader('۲. مشخصات هنرجو و استاد ارزیاب دوره',
                        Icons.person_outline),
                    const SizedBox(height: 10),

                    // انتخاب هنرجو از شاگردان دوره + انتخاب استاد از اساتید دوره
                    Row(
                      children: [
                        // دراپ‌داون انتخاب شاگردان این دوره
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: (_selectedStudentId != null &&
                                    (_selectedStudentId == '__custom__' ||
                                        _availableStudents.any((s) =>
                                            s['id'] == _selectedStudentId)))
                                ? _selectedStudentId
                                : (_availableStudents.isNotEmpty
                                    ? _availableStudents.first['id']
                                    : '__custom__'),
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText:
                                  'انتخاب هنرجو از شرکت‌کنندگان این دوره *',
                              prefixIcon: const Icon(Icons.people_alt_outlined,
                                  color: Color(0xFFD97706)),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                            items: [
                              ..._availableStudents
                                  .map((s) => DropdownMenuItem<String>(
                                        value: s['id'],
                                        child: Text(s['name']!,
                                            style:
                                                const TextStyle(fontSize: 13),
                                            overflow: TextOverflow.ellipsis),
                                      )),
                              DropdownMenuItem<String>(
                                value: '__custom__',
                                child: Text(
                                  _availableStudents.isEmpty
                                      ? 'هنرجویی برای این دوره ثبت نشده است (ورود دستی)...'
                                      : 'سایر / نام دستی هنرجو...',
                                  style: const TextStyle(
                                      fontSize: 13,
                                      fontStyle: FontStyle.italic,
                                      color: Color(0xFFD97706)),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                            onChanged: (val) {
                              if (val != null) {
                                setState(() {
                                  _selectedStudentId = val;
                                  if (val != '__custom__') {
                                    final match = _availableStudents
                                        .firstWhere((s) => s['id'] == val);
                                    _studentNameCtrl.text = match['name']!;
                                  } else {
                                    _studentNameCtrl.clear();
                                  }
                                });
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 12),

                        // دراپ‌داون انتخاب استاد از اساتید این دوره / دیتابیس سرور
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: (_selectedTeacher != null &&
                                    (_selectedTeacher == '__custom_teacher__' ||
                                        _availableTeachers
                                            .contains(_selectedTeacher)))
                                ? _selectedTeacher
                                : (_availableTeachers.isNotEmpty
                                    ? _availableTeachers.first
                                    : '__custom_teacher__'),
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: 'انتخاب مربی / استاد ارزیاب *',
                              prefixIcon: const Icon(Icons.badge_outlined,
                                  color: Color(0xFFD97706)),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                            items: [
                              ..._availableTeachers
                                  .map((t) => DropdownMenuItem<String>(
                                        value: t,
                                        child: Text(t,
                                            style:
                                                const TextStyle(fontSize: 13),
                                            overflow: TextOverflow.ellipsis),
                                      )),
                              const DropdownMenuItem<String>(
                                value: '__custom_teacher__',
                                child: Text(
                                  'سایر / نام دستی استاد...',
                                  style: TextStyle(
                                      fontSize: 13,
                                      fontStyle: FontStyle.italic,
                                      color: Color(0xFFD97706)),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                            onChanged: (val) {
                              if (val != null) {
                                setState(() {
                                  _selectedTeacher = val;
                                  if (val != '__custom_teacher__') {
                                    _instructorNameCtrl.text = val;
                                  } else {
                                    _instructorNameCtrl.clear();
                                  }
                                });
                              }
                            },
                          ),
                        ),
                      ],
                    ),

                    // فیلدهای دستی فقط در صورت نیاز (انتخاب ورود دستی یا خالی بودن لیست)
                    if (_selectedStudentId == '__custom__' ||
                        _availableStudents.isEmpty ||
                        _selectedTeacher == '__custom_teacher__' ||
                        _availableTeachers.isEmpty) ...[
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          if (_selectedStudentId == '__custom__' ||
                              _availableStudents.isEmpty)
                            Expanded(
                              child: TextField(
                                controller: _studentNameCtrl,
                                decoration: InputDecoration(
                                  labelText: 'نام و نام خانوادگی هنرجو',
                                  hintText:
                                      'نام و نام خانوادگی هنرجو را وارد نمایید',
                                  prefixIcon: const Icon(Icons.person),
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12)),
                                ),
                              ),
                            ),
                          if ((_selectedStudentId == '__custom__' ||
                                  _availableStudents.isEmpty) &&
                              (_selectedTeacher == '__custom_teacher__' ||
                                  _availableTeachers.isEmpty))
                            const SizedBox(width: 12),
                          if (_selectedTeacher == '__custom_teacher__' ||
                              _availableTeachers.isEmpty)
                            Expanded(
                              child: TextField(
                                controller: _instructorNameCtrl,
                                decoration: InputDecoration(
                                  labelText: 'نام استاد / مربی دوره',
                                  hintText: 'نام استاد ارزیاب را وارد نمایید',
                                  prefixIcon: const Icon(Icons.school),
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12)),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],

                    const SizedBox(height: 18),

                    // ─── ۳. ساعات دوره، تاریخ و بارم ─────────────────────
                    _buildSectionHeader(
                        '۳. ساعات آموزشی، تاریخ صدور و رتبه ارزیابی',
                        Icons.access_time_outlined),
                    const SizedBox(height: 10),

                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _hoursCtrl,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: 'طول دوره (ساعت آموزشی)',
                              hintText: 'مثال: ۴۸',
                              prefixIcon: const Icon(Icons.timer_outlined),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _dateCtrl,
                            decoration: InputDecoration(
                              labelText: 'تاریخ صدور (جلالی)',
                              hintText: '۱۴۰۵/۰۶/۳۰',
                              prefixIcon:
                                  const Icon(Icons.calendar_today, size: 18),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: selectedGrade,
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: 'رتبه و درجه افتخاری',
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                            items: _gradeOptions
                                .map((g) => DropdownMenuItem(
                                      value: g,
                                      child: Text(g,
                                          style: const TextStyle(
                                              fontSize: 12,
                                              fontWeight: FontWeight.bold),
                                          overflow: TextOverflow.ellipsis),
                                    ))
                                .toList(),
                            onChanged: (val) {
                              if (val != null) {
                                ref.read(certGradeProvider.notifier).state =
                                    val;
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _scoreCtrl,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            decoration: InputDecoration(
                              labelText: 'درصد نمره کسب‌شده (از ۱۰۰)',
                              hintText: 'مثال: ۹۸.۵',
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                      ],
                    ),

                    const SizedBox(height: 12),

                    // شماره یکتای مدرک
                    TextField(
                      controller: _certNumberCtrl,
                      decoration: InputDecoration(
                        labelText: 'شماره سریال / شناسه رهگیری گواهینامه',
                        hintText: 'ACD-1405-9812',
                        prefixIcon: const Icon(Icons.qr_code, size: 18),
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),

                    const SizedBox(height: 18),

                    // ─── ۴. شرح رسمی دوره به زبان انگلیسی (Rich Text) ─────
                    _buildSectionHeader(
                        '۴. شرح دوره به زبان انگلیسی (متن رسمی مدرک دوزبانه)',
                        Icons.language_outlined),
                    const SizedBox(height: 8),

                    // ویرایشگر متن غنی (Quill Rich Text Editor)
                    AppRichTextEditor(
                      initialContent: _currentDescEn,
                      labelText:
                          'شرح سرفصل‌ها و شایستگی‌ها به زبان انگلیسی (Rich Text)',
                      hintText:
                          'Official Certificate of Completion: accredited curriculum in...',
                      minHeight: 120,
                      onChanged: (val) {
                        _currentDescEn = val;
                        _descEnCtrl.text = val;
                      },
                    ),

                    const SizedBox(height: 16),

                    // ─── ۵. انتشار در پرتال ────────────────────────────────
                    Material(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 6),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: SwitchListTile(
                          value: isPublished,
                          onChanged: (val) => ref
                              .read(certPublishedProvider.notifier)
                              .state = val,
                          activeColor: const Color(0xFFD97706),
                          title: const Text(
                              'انتشار زنده در پرتال اولیا و هنرجو',
                              style: TextStyle(
                                  fontSize: 13, fontWeight: FontWeight.bold)),
                          subtitle: const Text(
                              'هنرجو بلافاصله گواهینامه معتبر با QR کد را در اپلیکیشن مشاهده می‌کند',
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

            // Bottom Actions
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
                    onPressed: _saveCertificate,
                    icon: const Icon(Icons.verified),
                    label: Text(isEditing
                        ? 'ذخیره تغییرات گواهی‌نامه'
                        : 'صدور و تایید مدرک رسمی'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFD97706),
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
      children: [
        Icon(icon, size: 18, color: const Color(0xFFD97706)),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: Color(0xFF92400E)),
            overflow: TextOverflow.ellipsis,
          ),
        ),
      ],
    );
  }

  Future<void> _saveCertificate() async {
    if (_studentNameCtrl.text.trim().isEmpty &&
        _selectedStudentId != null &&
        _selectedStudentId != '__custom__') {
      final match = _availableStudents.firstWhere(
        (s) => s['id'] == _selectedStudentId,
        orElse: () => {},
      );
      if (match.isNotEmpty && match['name'] != null) {
        _studentNameCtrl.text = match['name']!;
      }
    }
    if (_instructorNameCtrl.text.trim().isEmpty &&
        _selectedTeacher != null &&
        _selectedTeacher != '__custom_teacher__') {
      _instructorNameCtrl.text = _selectedTeacher!;
    }

    if (_studentNameCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لطفاً نام هنرجو را وارد یا انتخاب کنید')),
      );
      return;
    }

    final selectedCourseId = ref.read(certCourseIdProvider);
    final selectedCourseTitle = ref.read(certCourseTitleProvider);
    if (selectedCourseId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('لطفاً ابتدا دوره‌ای انتخاب یا تعریف کنید')),
      );
      return;
    }

    final controller = ref.read(certificatesControllerProvider.notifier);
    final hours = int.tryParse(_hoursCtrl.text.trim()) ?? 36;
    final scoreText = _scoreCtrl.text.trim();
    final score =
        scoreText.isNotEmpty ? (double.tryParse(scoreText) ?? 0.0) : 0.0;
    final studentId =
        (_selectedStudentId != null && _selectedStudentId != '__custom__')
            ? _selectedStudentId!
            : (widget.defaultStudentId ??
                'std-${DateTime.now().millisecondsSinceEpoch}');

    final descEnToSave = isQuillContentEmpty(_currentDescEn)
        ? 'Has successfully completed the accredited professional curriculum in Digital Art & Creative Media.'
        : _currentDescEn.trim();

    if (widget.existingCertificate != null) {
      final updated = widget.existingCertificate!.copyWith(
        studentId: studentId,
        studentName: _studentNameCtrl.text.trim(),
        courseId: selectedCourseId,
        courseTitle: selectedCourseTitle,
        courseHours: hours,
        instructorName: _instructorNameCtrl.text.trim(),
        grade: ref.read(certGradeProvider),
        scorePercent: score,
        issueDateJalali: _dateCtrl.text.trim(),
        certificateNumber: _certNumberCtrl.text.trim(),
        descriptionEn: descEnToSave,
        isPublished: ref.read(certPublishedProvider),
      );
      await controller.updateCertificate(updated);
    } else {
      await controller.createCertificate(
        studentId: studentId,
        studentName: _studentNameCtrl.text.trim(),
        courseId: selectedCourseId,
        courseTitle: selectedCourseTitle,
        courseHours: hours,
        instructorName: _instructorNameCtrl.text.trim(),
        grade: ref.read(certGradeProvider),
        scorePercent: score,
        issueDateJalali: _dateCtrl.text.trim(),
        customCertNumber: _certNumberCtrl.text.trim(),
        descriptionEn: descEnToSave,
        isPublished: ref.read(certPublishedProvider),
      );
    }

    if (mounted) {
      final messenger = ScaffoldMessenger.of(context);
      Navigator.pop(context);
      messenger.showSnackBar(
        SnackBar(
          content: Text(widget.existingCertificate != null
              ? 'گواهی‌نامه با موفقیت به‌روزرسانی شد'
              : 'گواهی‌نامه رسمی با موفقیت صادر و ثبت گردید'),
          backgroundColor: const Color(0xFFD97706),
        ),
      );
    }
  }
}
