import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/jalali_utils.dart';
import '../data/academic_repository.dart';
import 'widgets/teacher_management_dialog.dart';
import 'weekly_schedule_report_screen.dart';
import '../../../core/widgets/rich_text_editor.dart';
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
    // همگام‌سازی از سرور هنگام باز شدن صفحه تا جزئیات اجرایی (offerings)
    // که به صورت کلاس روی سرور ذخیره شده‌اند دوباره بارگذاری شوند.
    _repo.reload();
  }

  void _showAddOrEditOfferingDialog(
      {CourseOfferingDetailItem? offeringToEdit}) {
    final formKey = GlobalKey<FormState>();
    final courses = _repo.courses;
    final teachers = _repo.teachers;
    final isEditing = offeringToEdit != null;

    if (courses.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('ابتدا باید یک دوره اولیه تعریف کنید')),
      );
      return;
    }

    String selectedCourseId = isEditing
        ? offeringToEdit.courseId
        : (widget.preselectedCourseId ?? courses.first.id);
    String selectedTeacherId = isEditing
        ? offeringToEdit.teacherId
        : (teachers.isNotEmpty ? teachers.first.id : '');

    final durationController = TextEditingController(
        text: isEditing ? offeringToEdit.durationHours.toString() : '36');
    String currentSyllabus = isEditing ? offeringToEdit.syllabus : '';
    final richTextKey = GlobalKey<AppRichTextEditorState>();
    final startDateController = TextEditingController(
        text: isEditing ? offeringToEdit.startDateJalali : '۱۴۰۳/۰۶/۱۵');
    final capacityController = TextEditingController(
        text: isEditing ? offeringToEdit.capacity.toString() : '12');

    showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final currentTeachers = _repo.teachers;

            return Dialog(
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20)),
              child: Container(
                width: 540,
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
                                color:
                                    const Color(0xFF0D9488).withOpacity(0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Icon(
                                isEditing
                                    ? Icons.edit_note
                                    : Icons.assignment_turned_in,
                                color: const Color(0xFF0D9488),
                                size: 24,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                isEditing
                                    ? 'ویرایش جزئیات اجرایی دوره'
                                    : 'مشخص کردن جزئیات اجرایی دوره',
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
                        const Divider(height: 24),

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

                            return DropdownButtonFormField<String>(
                              value: effectiveCourseId,
                              decoration: InputDecoration(
                                labelText: 'انتخاب دوره *',
                                hintText: uniqueCourses.isEmpty
                                    ? 'ابتدا دوره را تعریف کنید'
                                    : 'انتخاب دوره',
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
                                        setDialogState(
                                            () => selectedCourseId = val);
                                      }
                                    },
                            );
                          },
                        ),
                        const SizedBox(height: 12),

                        // Teacher Selection Dropdown with Quick Create Teacher Button
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Builder(
                                builder: (context) {
                                  final uniqueTeachers = {
                                    for (final t in currentTeachers) t.id: t
                                  }.values.toList();
                                  final effectiveTeacherId = uniqueTeachers
                                          .any((t) => t.id == selectedTeacherId)
                                      ? selectedTeacherId
                                      : (uniqueTeachers.isNotEmpty
                                          ? uniqueTeachers.first.id
                                          : null);

                                  return DropdownButtonFormField<String>(
                                    value: effectiveTeacherId,
                                    decoration: InputDecoration(
                                      labelText:
                                          'انتخاب استاد (توسط چه استادی؟) *',
                                      hintText: uniqueTeachers.isEmpty
                                          ? 'ابتدا استاد را تعریف کنید'
                                          : 'انتخاب استاد',
                                      border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(12)),
                                      contentPadding:
                                          const EdgeInsets.symmetric(
                                              horizontal: 14, vertical: 12),
                                    ),
                                    items: uniqueTeachers.map((t) {
                                      return DropdownMenuItem<String>(
                                        value: t.id,
                                        child: Text(t.fullName),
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
                                        setDialogState(
                                            () => selectedTeacherId = val);
                                      }
                                    },
                                  );
                                },
                              ),
                            ),
                            const SizedBox(width: 8),
                            Tooltip(
                              message: 'تعریف استاد جدید',
                              child: OutlinedButton.icon(
                                onPressed: () {
                                  showDialog(
                                    context: context,
                                    builder: (context) =>
                                        TeacherManagementDialog(
                                      onTeacherCreated: (newTeacher) {
                                        setDialogState(() {
                                          selectedTeacherId = newTeacher.id;
                                        });
                                      },
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.person_add, size: 18),
                                label: const Text('استاد جدید',
                                    style: TextStyle(fontSize: 12)),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: const Color(0xFF0D9488),
                                  side: const BorderSide(
                                      color: Color(0xFF0D9488)),
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 16),
                                  shape: RoundedRectangleBorder(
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
                              child: TextFormField(
                                controller: durationController,
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(
                                  labelText: 'چند ساعت؟ (مدت دوره) *',
                                  suffixText: 'ساعت',
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12)),
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 12),
                                ),
                                validator: (v) =>
                                    (v == null || int.tryParse(v) == null)
                                        ? 'تعداد ساعت معتبر وارد کنید'
                                        : null,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: TextFormField(
                                controller: capacityController,
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(
                                  labelText: 'ظرفیت دوره *',
                                  suffixText: 'نفر',
                                  border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12)),
                                  contentPadding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 12),
                                ),
                                validator: (v) =>
                                    (v == null || int.tryParse(v) == null)
                                        ? 'ظرفیت معتبر وارد کنید'
                                        : null,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),

                        TextFormField(
                          controller: startDateController,
                          decoration: InputDecoration(
                            labelText: 'تاریخ شروع *',
                            hintText: 'مثال: ۱۴۰۳/۰۶/۱۵',
                            prefixIcon:
                                const Icon(Icons.calendar_today, size: 20),
                            suffixIcon: IconButton(
                              icon: const Icon(Icons.calendar_month,
                                  color: Color(0xFF0D9488)),
                              tooltip: 'انتخاب از تقویم شمسی',
                              onPressed: () async {
                                final picked =
                                    await JalaliUtils.showJalaliDatePicker(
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
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'تاریخ شروع الزامی است'
                              : null,
                        ),
                        const SizedBox(height: 12),

                        AppRichTextEditor(
                          key: richTextKey,
                          initialContent: currentSyllabus,
                          labelText: 'چه سرفصل‌هایی دارد؟ (سرفصل‌های آموزشی) *',
                          hintText:
                              'مثال: لایه‌ها، ترکیب‌بندی، رنگ‌شناسی، طراحی کاراکتر و ساخت پورتفولیو...',
                          onChanged: (val) => currentSyllabus = val,
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'سرفصل‌ها الزامی است'
                              : null,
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
                                final isRichTextValid =
                                    richTextKey.currentState?.validate() ??
                                        true;
                                if (formKey.currentState!.validate() &&
                                    isRichTextValid) {
                                  final syllabusToSave =
                                      richTextKey.currentState?.deltaJson ??
                                          currentSyllabus;
                                  final teacherObj = currentTeachers.firstWhere(
                                    (t) => t.id == selectedTeacherId,
                                    orElse: () => currentTeachers.first,
                                  );

                                  if (isEditing) {
                                    _repo.updateOfferingDetail(
                                      offeringId: offeringToEdit.id,
                                      teacherId: teacherObj.id,
                                      teacherName: teacherObj.fullName,
                                      durationHours:
                                          int.parse(durationController.text),
                                      syllabus: syllabusToSave,
                                      startDateJalali: startDateController.text,
                                      capacity:
                                          int.parse(capacityController.text),
                                    );
                                  } else {
                                    _repo.addOfferingDetail(
                                      courseId: selectedCourseId,
                                      teacherId: teacherObj.id,
                                      teacherName: teacherObj.fullName,
                                      durationHours:
                                          int.parse(durationController.text),
                                      syllabus: syllabusToSave,
                                      startDateJalali: startDateController.text,
                                      capacity:
                                          int.parse(capacityController.text),
                                    );
                                  }
                                  Navigator.pop(context);
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(isEditing
                                          ? 'جزئیات دوره به روزرسانی شد'
                                          : 'جزئیات دوره با موفقیت ثبت شد'),
                                      backgroundColor: const Color(0xFF0D9488),
                                    ),
                                  );
                                }
                              },
                              icon: const Icon(Icons.check, size: 18),
                              label: Text(isEditing
                                  ? 'ذخیره تغییرات'
                                  : 'ذخیره جزئیات دوره'),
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
            tooltip: 'تعریف جدید جزئیات',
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
                        'جزئیات اجرایی دوره‌ها',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold),
                      ),
                      SizedBox(height: 4),
                      Text(
                        'تعریف مدرس، تعداد ساعات کل، سرفصل‌های آموزشی، تاریخ شروع و ظرفیت کلاس',
                        style: TextStyle(color: Colors.white70, fontSize: 13),
                      ),
                    ],
                  ),
                ),
                ElevatedButton.icon(
                  onPressed: () => _showAddOrEditOfferingDialog(),
                  icon: const Icon(Icons.add, size: 20),
                  label: const Text('ثبت جزئیات جدید',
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
                                    tooltip: 'ویرایش جزئیات',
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
                                  _buildInfoChip(
                                      Icons.person,
                                      'استاد: ${item.teacherName}',
                                      Colors.purple),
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
                                ],
                              ),
                              const SizedBox(height: 12),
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
