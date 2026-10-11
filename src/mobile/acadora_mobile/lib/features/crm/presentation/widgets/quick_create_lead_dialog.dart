import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/jalali_utils.dart';
import '../../../../core/network/api_client.dart';
import '../../../academic/data/academic_repository.dart';
import '../../../academic/presentation/course_management_screen.dart';
import '../../../academic/presentation/widgets/teacher_management_dialog.dart';
import '../../../auth/application/auth_controller.dart';
import '../../../users/application/user_management_controller.dart';
import '../../../users/data/users_repository.dart';
import '../../data/crm_repository.dart';

final leadSourceProvider =
    StateProvider.autoDispose<LeadSource>((ref) => LeadSource.instagram);
final leadAssignedStaffProvider =
    StateProvider.autoDispose<String?>((ref) => null);
final leadCourseTitleProvider =
    StateProvider.autoDispose<String?>((ref) => null);
final leadTeacherNameProvider =
    StateProvider.autoDispose<String?>((ref) => null);

class QuickCreateLeadDialog extends ConsumerStatefulWidget {
  final LeadModel? leadToEdit;
  final Function({
    required String fullName,
    required String phoneNumber,
    required LeadSource source,
    required String interestedCourseTitle,
    required String assignedStaffName,
    required String nextFollowupJalali,
    String? teacherName,
    String? notes,
  }) onSubmit;

  const QuickCreateLeadDialog({
    super.key,
    required this.onSubmit,
    this.leadToEdit,
  });

  @override
  ConsumerState<QuickCreateLeadDialog> createState() =>
      _QuickCreateLeadDialogState();
}

class _QuickCreateLeadDialogState extends ConsumerState<QuickCreateLeadDialog> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _followupController = TextEditingController(text: 'فردا ساعت ۱۱:۰۰');
  final _notesController = TextEditingController();
  bool _isFetchingApi = false;

  @override
  void initState() {
    super.initState();
    if (widget.leadToEdit != null) {
      final lead = widget.leadToEdit!;
      _nameController.text = lead.fullName;
      _phoneController.text = lead.phoneNumber;
      _followupController.text = lead.nextFollowupJalali;
      _notesController.text = lead.notes ?? '';
    }
    final availableCourses = AcademicRepository.instance.courses;
    final initialCourse = widget.leadToEdit?.interestedCourseTitle ??
        (availableCourses.isNotEmpty ? availableCourses.first.title : null);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        if (widget.leadToEdit != null) {
          final lead = widget.leadToEdit!;
          ref.read(leadSourceProvider.notifier).state = lead.source;
          ref.read(leadCourseTitleProvider.notifier).state =
              lead.interestedCourseTitle;
          ref.read(leadAssignedStaffProvider.notifier).state =
              lead.assignedStaffName;
          ref.read(leadTeacherNameProvider.notifier).state = lead.teacherName;
        } else {
          if (initialCourse != null) {
            ref.read(leadCourseTitleProvider.notifier).state = initialCourse;
          }
          final currentUser = ref.read(authControllerProvider).session?.user;
          if (currentUser != null && currentUser.fullName.trim().isNotEmpty) {
            ref.read(leadAssignedStaffProvider.notifier).state =
                currentUser.fullName.trim();
          }
        }
        _fetchApiData();
      }
    });
  }

  Future<void> _fetchApiData() async {
    // در محیط تست‌های ویجت، از فراخوانی شبکه واقعی پرهیز می‌شود
    if (WidgetsBinding.instance.runtimeType
        .toString()
        .contains('TestWidgetsFlutterBinding')) {
      final availableCourses = AcademicRepository.instance.courses;
      if (availableCourses.isNotEmpty &&
          ref.read(leadCourseTitleProvider) == null) {
        ref.read(leadCourseTitleProvider.notifier).state =
            availableCourses.first.title;
      }
      return;
    }

    if (_isFetchingApi) return;
    setState(() => _isFetchingApi = true);
    try {
      final client = ref.read(apiClientProvider);
      await Future.wait([
        AcademicRepository.instance.loadCoursesFromApi(client: client),
        AcademicRepository.instance.loadTeachersFromApi(client: client),
        ref.read(userManagementControllerProvider.notifier).loadUsers(),
      ]).timeout(const Duration(seconds: 4));

      if (mounted) {
        final availableCourses = AcademicRepository.instance.courses;
        if (availableCourses.isNotEmpty &&
            ref.read(leadCourseTitleProvider) == null) {
          ref.read(leadCourseTitleProvider.notifier).state =
              availableCourses.first.title;
        }
      }
    } catch (_) {
      // استفاده از داده‌های موجود در صورت در دسترس نبودن سرور
    } finally {
      if (mounted) {
        setState(() => _isFetchingApi = false);
      }
    }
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
    ref.watch(
        academicRepositoryProvider); // listen to changes in courses/teachers
    ref.watch(userManagementControllerProvider); // listen to users (teachers)

    final availableCourses = AcademicRepository.instance.courses;

    // تجمیع کلیه اساتید تعریف‌شده در ریپازیتوری آموزشی و کاربران دارای نقش استاد
    final repoTeachers = AcademicRepository.instance.teachers;
    final userTeachers = ref
        .watch(userManagementControllerProvider)
        .users
        .where((u) => u.role.toLowerCase() == 'teacher')
        .map((u) => TeacherItem(
              id: u.userId,
              fullName: u.fullName,
              mobile: u.phoneNumber,
              skills: 'مدرس/منتور',
            ));

    final availableTeachers = <TeacherItem>[];
    final seenTeacherIds = <String>{};
    final seenTeacherNames = <String>{};

    for (final t in [...repoTeachers, ...userTeachers]) {
      final cleanName = t.fullName.trim().toLowerCase();
      if (t.id.isNotEmpty &&
          !seenTeacherIds.contains(t.id) &&
          !seenTeacherNames.contains(cleanName)) {
        seenTeacherIds.add(t.id);
        seenTeacherNames.add(cleanName);
        availableTeachers.add(t);
      }
    }

    final selectedSource = ref.watch(leadSourceProvider);
    final assignedStaff = ref.watch(leadAssignedStaffProvider);
    final selectedCourseTitle = ref.watch(leadCourseTitleProvider);
    final selectedTeacherName = ref.watch(leadTeacherNameProvider);

    final effectiveCourseValue = availableCourses
            .any((c) => c.title == selectedCourseTitle)
        ? selectedCourseTitle
        : (availableCourses.isNotEmpty ? availableCourses.first.title : null);

    final effectiveTeacherValue =
        availableTeachers.any((t) => t.fullName == selectedTeacherName)
            ? selectedTeacherName
            : null;

    final currentUser = ref.watch(authControllerProvider).session?.user;
    final usersState = ref.watch(userManagementControllerProvider);

    // استخراج لیست کارمندان و پرسنل از سیستم کاربران
    final staffUsers = usersState.users.where((u) {
      final r = u.role.toLowerCase();
      return r == 'staff' ||
          r == 'admin' ||
          r == 'manager' ||
          r == 'academyowner' ||
          r == 'owner' ||
          r == 'teacher';
    }).toList();

    String getStaffRoleLabel(String role) {
      switch (role.toLowerCase()) {
        case 'admin':
        case 'academyowner':
        case 'owner':
          return 'مدیر آموزشگاه';
        case 'manager':
          return 'مدیر اجرایی';
        case 'staff':
          return 'کارشناس/پرسنل';
        case 'teacher':
          return 'استاد';
        default:
          return role;
      }
    }

    final staffOptions = <String>{};
    if (currentUser != null && currentUser.fullName.trim().isNotEmpty) {
      staffOptions.add(currentUser.fullName.trim());
    }
    for (final s in staffUsers) {
      if (s.fullName.trim().isNotEmpty) {
        staffOptions.add(s.fullName.trim());
      }
    }
    staffOptions.add('مسئول ثبت‌نام');
    staffOptions.add('کارشناس مشاوره و جذب');
    staffOptions.add('مدیریت آموزشگاه');

    if (assignedStaff != null && assignedStaff.trim().isNotEmpty) {
      staffOptions.add(assignedStaff.trim());
    }
    if (widget.leadToEdit?.assignedStaffName != null &&
        widget.leadToEdit!.assignedStaffName.trim().isNotEmpty) {
      staffOptions.add(widget.leadToEdit!.assignedStaffName.trim());
    }

    final effectiveStaffValue =
        (assignedStaff != null && staffOptions.contains(assignedStaff))
            ? assignedStaff
            : (currentUser != null &&
                    staffOptions.contains(currentUser.fullName.trim()))
                ? currentUser.fullName.trim()
                : 'مسئول ثبت‌نام';

    final isEditing = widget.leadToEdit != null;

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
                      child: Icon(
                        isEditing ? Icons.edit_note : Icons.person_add_alt_1,
                        color: const Color(0xFF0D9488),
                        size: 24,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isEditing
                                ? 'ویرایش مشتری بالقوه (سرنخ)'
                                : 'ثبت سریع مشتری بالقوه (Lead Capture)',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                          if (_isFetchingApi)
                            const Row(
                              children: [
                                SizedBox(
                                  width: 10,
                                  height: 10,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 1.5,
                                      color: Color(0xFF0D9488)),
                                ),
                                SizedBox(width: 6),
                                Text(
                                  'همگام‌سازی زنده با سرور...',
                                  style: TextStyle(
                                      fontSize: 10, color: Color(0xFF0D9488)),
                                ),
                              ],
                            ),
                        ],
                      ),
                    ),
                    IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close)),
                  ],
                ),

                const Divider(height: 20),

                TextFormField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    labelText: 'نام و نام‌خانوادگی *',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                  ),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'نام الزامی است' : null,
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
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                  ),
                  validator: (v) => JalaliUtils.validateIranianMobile(v),
                ),

                const SizedBox(height: 10),

                DropdownButtonFormField<LeadSource>(
                  value: selectedSource,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'منبع ورودی لید',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                  ),
                  items: const [
                    DropdownMenuItem(
                        value: LeadSource.instagram, child: Text('اینستاگرام')),
                    DropdownMenuItem(
                        value: LeadSource.website, child: Text('وب‌سایت')),
                    DropdownMenuItem(
                        value: LeadSource.referral, child: Text('معرفی هنرجو')),
                    DropdownMenuItem(
                        value: LeadSource.walkin, child: Text('مراجعه حضوری')),
                    DropdownMenuItem(
                        value: LeadSource.phoneCall, child: Text('تماس تلفنی')),
                  ],
                  onChanged: (val) {
                    if (val != null) {
                      ref.read(leadSourceProvider.notifier).state = val;
                    }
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
                              ? (_isFetchingApi
                                  ? 'در حال دریافت دوره‌ها از سرور...'
                                  : 'هیچ دوره‌ای تعریف نشده است')
                              : 'انتخاب دوره',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                        ),
                        items: availableCourses.map((c) {
                          final tInfo = AcademicRepository.instance.getTeachersFormattedForCourse(c.id);
                          final sInfo = AcademicRepository.instance.getScheduleFormattedForCourse(c.id);
                          final extra = [
                            c.code,
                            if (tInfo.isNotEmpty) tInfo,
                            if (sInfo.isNotEmpty) sInfo,
                          ].join(' • ');
                          return DropdownMenuItem<String>(
                            value: c.title,
                            child: Text(
                              '${c.title} ($extra)',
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
                                if (val != null) {
                                  ref
                                      .read(leadCourseTitleProvider.notifier)
                                      .state = val;
                                }
                              },
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      icon: const Icon(Icons.add_circle_outline,
                          color: Color(0xFF0D9488)),
                      tooltip: 'تعریف دوره جدید',
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                              builder: (_) => const CourseManagementScreen()),
                        ).then((_) => setState(() {}));
                      },
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                // انتخاب استاد از اساتید تعریف‌شده و API
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String?>(
                        value: effectiveTeacherValue,
                        isExpanded: true,
                        decoration: InputDecoration(
                          labelText: 'استاد مدنظر',
                          hintText: availableTeachers.isEmpty
                              ? (_isFetchingApi
                                  ? 'در حال بارگذاری اساتید از سرور...'
                                  : 'هیچ استادی یافت نشد')
                              : 'انتخاب استاد (اختیاری)',
                          border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12)),
                          contentPadding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 12),
                          prefixIcon: const Icon(Icons.school_outlined,
                              color: Color(0xFF0D9488), size: 20),
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text(
                              'بدون ترجیح / مدرس پیشنهادی آموزشگاه',
                              style:
                                  TextStyle(color: Colors.grey, fontSize: 13),
                            ),
                          ),
                          ...availableTeachers.map((t) {
                            final label =
                                (t.skills != null && t.skills!.isNotEmpty)
                                    ? '${t.fullName} (${t.skills})'
                                    : t.fullName;
                            return DropdownMenuItem<String?>(
                              value: t.fullName,
                              child: Text(
                                label,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 13),
                              ),
                            );
                          }),
                        ],
                        onChanged: (val) {
                          ref.read(leadTeacherNameProvider.notifier).state =
                              val;
                        },
                      ),
                    ),
                    const SizedBox(width: 6),
                    IconButton(
                      icon: _isFetchingApi
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Color(0xFF0D9488)),
                            )
                          : const Icon(Icons.refresh, color: Color(0xFF0D9488)),
                      tooltip: 'واکشی مجدد اساتید از سرور',
                      onPressed: _isFetchingApi ? null : () => _fetchApiData(),
                    ),
                    const SizedBox(width: 4),
                    IconButton(
                      icon: const Icon(Icons.person_add_alt_1,
                          color: Color(0xFF0D9488)),
                      tooltip: 'تعریف پرونده استاد جدید',
                      onPressed: () {
                        showDialog(
                          context: context,
                          builder: (_) => TeacherManagementDialog(
                            onTeacherCreated: (newTeacher) {
                              ref.read(leadTeacherNameProvider.notifier).state =
                                  newTeacher.fullName;
                              setState(() {});
                            },
                          ),
                        );
                      },
                    ),
                  ],
                ),

                const SizedBox(height: 10),

                // کارشناس پیگیری لید
                Row(
                  children: [
                    const Text(
                      'کارشناس پیگیری لید',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    const Spacer(),
                    if (currentUser != null &&
                        currentUser.fullName.trim().isNotEmpty)
                      InkWell(
                        onTap: () {
                          ref.read(leadAssignedStaffProvider.notifier).state =
                              currentUser.fullName.trim();
                        },
                        borderRadius: BorderRadius.circular(16),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 3),
                          decoration: BoxDecoration(
                            color: effectiveStaffValue ==
                                    currentUser.fullName.trim()
                                ? const Color(0xFF0D9488).withOpacity(0.15)
                                : Colors.grey.shade100,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: effectiveStaffValue ==
                                      currentUser.fullName.trim()
                                  ? const Color(0xFF0D9488)
                                  : Colors.grey.shade300,
                              width: 0.8,
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.person,
                                size: 13,
                                color: effectiveStaffValue ==
                                        currentUser.fullName.trim()
                                    ? const Color(0xFF0D9488)
                                    : Colors.grey.shade700,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                'من (${currentUser.fullName})',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: effectiveStaffValue ==
                                          currentUser.fullName.trim()
                                      ? FontWeight.bold
                                      : FontWeight.normal,
                                  color: effectiveStaffValue ==
                                          currentUser.fullName.trim()
                                      ? const Color(0xFF0D9488)
                                      : Colors.grey.shade800,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  value: effectiveStaffValue,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: 'انتخاب کارشناس / پرسنل مسئول',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    prefixIcon: const Icon(Icons.support_agent,
                        color: Color(0xFF0D9488), size: 20),
                  ),
                  items: staffOptions.map((opt) {
                    Widget icon = const Icon(Icons.badge_outlined,
                        size: 16, color: Colors.grey);
                    String label = opt;

                    if (currentUser != null &&
                        opt == currentUser.fullName.trim()) {
                      icon = const Icon(Icons.account_circle,
                          size: 16, color: Color(0xFF0D9488));
                      label = opt;
                    } else {
                      final staffMatch = staffUsers.firstWhere(
                        (u) => u.fullName.trim() == opt,
                        orElse: () => UserModel(
                          userId: '',
                          username: '',
                          fullName: '',
                          phoneNumber: '',
                          role: '',
                          capabilities: [],
                          createdAtUtc: DateTime.now(),
                          updatedAtUtc: DateTime.now(),
                        ),
                      );
                      if (staffMatch.userId.isNotEmpty) {
                        icon = const Icon(Icons.badge,
                            size: 16, color: Color(0xFF0D9488));
                        label = '$opt (${getStaffRoleLabel(staffMatch.role)})';
                      } else if (opt == 'مسئول ثبت‌نام') {
                        label = 'مسئول ثبت‌نام (پیش‌فرض)';
                      }
                    }

                    return DropdownMenuItem<String>(
                      value: opt,
                      child: Row(
                        children: [
                          icon,
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              label,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: (currentUser != null &&
                                        opt == currentUser.fullName.trim())
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val != null) {
                      ref.read(leadAssignedStaffProvider.notifier).state = val;
                    }
                  },
                ),

                const SizedBox(height: 10),

                TextFormField(
                  controller: _followupController,
                  decoration: InputDecoration(
                    labelText: 'زمان پیگیری بعدی',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12)),
                    contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 12),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.access_time,
                          color: Color(0xFF0D9488)),
                      tooltip: 'انتخاب ساعت با ویجت ساعت',
                      onPressed: () async {
                        final time =
                            await JalaliUtils.showPersianTimePicker(context);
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
                      onPressed: () => Navigator.pop(context),
                      child: const Text('انصراف'),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton.icon(
                      onPressed: () {
                        if (availableCourses.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                  'ثبت لید امکان‌پذیر نیست؛ لطفاً ابتدا حداقل یک دوره آموزشی تعریف نمایید.'),
                              backgroundColor: Colors.red,
                            ),
                          );
                          return;
                        }
                        if (_formKey.currentState!.validate()) {
                          final courseToSave = effectiveCourseValue ??
                              ref.read(leadCourseTitleProvider) ??
                              (availableCourses.isNotEmpty
                                  ? availableCourses.first.title
                                  : '');
                          final teacherToSave = effectiveTeacherValue ??
                              ref.read(leadTeacherNameProvider);
                          final staffToSave = effectiveStaffValue;

                          widget.onSubmit(
                            fullName: _nameController.text.trim(),
                            phoneNumber: _phoneController.text.trim(),
                            source: ref.read(leadSourceProvider),
                            interestedCourseTitle: courseToSave,
                            assignedStaffName: staffToSave,
                            nextFollowupJalali: _followupController.text.trim(),
                            teacherName: teacherToSave,
                            notes: _notesController.text.trim().isNotEmpty
                                ? _notesController.text.trim()
                                : null,
                          );
                          Navigator.pop(context);
                        }
                      },
                      icon:
                          Icon(isEditing ? Icons.save : Icons.check, size: 18),
                      label: Text(
                        isEditing
                            ? 'ذخیره تغییرات'
                            : 'ذخیره و ورود به پایپ‌لاین',
                        style: const TextStyle(fontSize: 12),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0D9488),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 10),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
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
