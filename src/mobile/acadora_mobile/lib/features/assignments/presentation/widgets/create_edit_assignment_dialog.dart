import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';
import '../../../../core/jalali_utils.dart';
import '../../../../core/network/file_storage_repository.dart';
import '../../../../core/widgets/rich_text_editor.dart';
import '../../data/assignments_repository.dart';
import '../../application/assignments_controller.dart';
import '../../../academic/data/academic_repository.dart';
import '../../../auth/application/auth_controller.dart';


class CreateAssignmentFormState {
  final String selectedClassId;
  final String selectedCourseTitle;
  final String? attachmentFileName;
  final String? attachmentUrl;
  final int? attachmentSizeBytes;
  final bool isClosed;
  final bool isSaving;

  const CreateAssignmentFormState({
    this.selectedClassId = '',
    this.selectedCourseTitle = '',
    this.attachmentFileName,
    this.attachmentUrl,
    this.attachmentSizeBytes,
    this.isClosed = false,
    this.isSaving = false,
  });

  CreateAssignmentFormState copyWith({
    String? selectedClassId,
    String? selectedCourseTitle,
    Object? attachmentFileName = _sentinel,
    Object? attachmentUrl = _sentinel,
    Object? attachmentSizeBytes = _sentinel,
    bool? isClosed,
    bool? isSaving,
  }) {
    return CreateAssignmentFormState(
      selectedClassId: selectedClassId ?? this.selectedClassId,
      selectedCourseTitle: selectedCourseTitle ?? this.selectedCourseTitle,
      attachmentFileName: attachmentFileName == _sentinel ? this.attachmentFileName : attachmentFileName as String?,
      attachmentUrl: attachmentUrl == _sentinel ? this.attachmentUrl : attachmentUrl as String?,
      attachmentSizeBytes: attachmentSizeBytes == _sentinel ? this.attachmentSizeBytes : attachmentSizeBytes as int?,
      isClosed: isClosed ?? this.isClosed,
      isSaving: isSaving ?? this.isSaving,
    );
  }
}
const _sentinel = Object();

class CreateAssignmentFormNotifier extends StateNotifier<CreateAssignmentFormState> {
  CreateAssignmentFormNotifier() : super(const CreateAssignmentFormState());

  void init({
    required String selectedClassId,
    required String selectedCourseTitle,
    String? attachmentFileName,
    String? attachmentUrl,
    int? attachmentSizeBytes,
    bool isClosed = false,
  }) {
    state = CreateAssignmentFormState(
      selectedClassId: selectedClassId,
      selectedCourseTitle: selectedCourseTitle,
      attachmentFileName: attachmentFileName,
      attachmentUrl: attachmentUrl,
      attachmentSizeBytes: attachmentSizeBytes,
      isClosed: isClosed,
      isSaving: false,
    );
  }

  void setClass(String classId, String courseTitle) {
    state = state.copyWith(selectedClassId: classId, selectedCourseTitle: courseTitle);
  }

  void removeAttachment() {
    state = state.copyWith(
      attachmentFileName: null,
      attachmentUrl: null,
      attachmentSizeBytes: null,
    );
  }

  void setAttachment({required String name, required String url, required int size}) {
    state = state.copyWith(
      attachmentFileName: name,
      attachmentUrl: url,
      attachmentSizeBytes: size,
    );
  }

  void setIsClosed(bool closed) {
    state = state.copyWith(isClosed: closed);
  }

  void setIsSaving(bool saving) {
    state = state.copyWith(isSaving: saving);
  }
}

final createAssignmentFormProvider =
    StateNotifierProvider.autoDispose<CreateAssignmentFormNotifier, CreateAssignmentFormState>(
  (ref) => CreateAssignmentFormNotifier(),
);

class CreateEditAssignmentDialog extends ConsumerStatefulWidget {
  final AssignmentModel? existingAssignment;
  final String? defaultClassId;
  final String? defaultCourseTitle;
  final String? instructorName;

  const CreateEditAssignmentDialog({
    super.key,
    this.existingAssignment,
    this.defaultClassId,
    this.defaultCourseTitle,
    this.instructorName,
  });

  @override
  ConsumerState<CreateEditAssignmentDialog> createState() =>
      _CreateEditAssignmentDialogState();
}

class _CreateEditAssignmentDialogState
    extends ConsumerState<CreateEditAssignmentDialog> {
  late TextEditingController _titleCtrl;
  late String _currentDescription;
  late TextEditingController _dateCtrl;
  late TextEditingController _timeCtrl;
  late TextEditingController _maxScoreCtrl;
  late TextEditingController _sessionNumCtrl;

  @override
  void initState() {
    super.initState();
    final asg = widget.existingAssignment;

    _titleCtrl = TextEditingController(text: asg?.title ?? '');
    _currentDescription = asg?.description ?? '';
    final defaultDueDate = JalaliUtils.toPersianDigits(
        JalaliUtils.formatJalali(DateTime.now().add(const Duration(days: 7))));
    _dateCtrl =
        TextEditingController(text: asg?.dueDateJalali ?? defaultDueDate);
    _timeCtrl = TextEditingController(text: asg?.dueTime ?? '۲۳:۵۹');
    _maxScoreCtrl =
        TextEditingController(text: asg?.maxScore.toString() ?? '100');
    _sessionNumCtrl =
        TextEditingController(text: asg?.sessionNumber.toString() ?? '');

    WidgetsBinding.instance.addPostFrameCallback((_) {
      final academicRepo = ref.read(academicRepositoryProvider);
      final initialClassId = asg?.classId ??
          widget.defaultClassId ??
          (academicRepo.classes.isNotEmpty ? academicRepo.classes.first.id : 'cls-101');
      final initialCourseTitle = asg?.courseTitle ??
          widget.defaultCourseTitle ??
          (academicRepo.classes.isNotEmpty
              ? '${academicRepo.classes.first.courseTitle} (${academicRepo.classes.first.title})'
              : 'دوره جامع تصویرسازی دیجیتال (کلاس اصلی)');

      ref.read(createAssignmentFormProvider.notifier).init(
            selectedClassId: initialClassId,
            selectedCourseTitle: initialCourseTitle,
            attachmentFileName: asg?.attachmentFileName,
            attachmentUrl: asg?.attachmentUrl,
            attachmentSizeBytes: asg?.attachmentSizeBytes,
            isClosed: asg?.isClosed ?? false,
          );
    });
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _dateCtrl.dispose();
    _timeCtrl.dispose();
    _maxScoreCtrl.dispose();
    _sessionNumCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDueDate() async {
    final picked = await JalaliUtils.showJalaliDatePicker(
      context,
      initialDate:
          _dateCtrl.text.trim().isNotEmpty ? _dateCtrl.text.trim() : null,
    );
    if (picked != null) {
      setState(() {
        _dateCtrl.text = picked;
      });
    }
  }

  Future<void> _pickDueTime() async {
    final picked = await JalaliUtils.showPersianTimePicker(
      context,
      initialValue:
          _timeCtrl.text.trim().isNotEmpty ? _timeCtrl.text.trim() : null,
    );
    if (picked != null) {
      setState(() {
        _timeCtrl.text = picked;
      });
    }
  }

  String _resolveTeacherName(ClassGroupItem? c) {
    if (c == null) {
      if (widget.instructorName != null &&
          widget.instructorName!.trim().isNotEmpty &&
          widget.instructorName!.trim() != 'استاد دوره') {
        return widget.instructorName!.trim();
      }
      return 'تعیین نشده';
    }
    final raw = c.teacherName.trim();
    if (raw.isNotEmpty &&
        raw != 'استاد دوره' &&
        raw != 'مدرس نامشخص' &&
        raw != 'تعیین نشده' &&
        raw != 'تعیین‌نشده') {
      return raw;
    }
    final academicRepo = ref.read(academicRepositoryProvider);
    final matched = academicRepo.teachers.where((t) => t.id == c.teacherId).firstOrNull;
    if (matched != null && matched.fullName.trim().isNotEmpty) {
      return matched.fullName.trim();
    }
    if (c.assistantTeacherName != null && c.assistantTeacherName!.trim().isNotEmpty) {
      return c.assistantTeacherName!.trim();
    }
    if (widget.instructorName != null &&
        widget.instructorName!.trim().isNotEmpty &&
        widget.instructorName!.trim() != 'استاد دوره') {
      return widget.instructorName!.trim();
    }
    final user = ref.read(authControllerProvider).session?.user;
    if (user != null && user.fullName.trim().isNotEmpty && user.role.toLowerCase() == 'teacher') {
      return user.fullName.trim();
    }
    return 'تعیین نشده';
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.existingAssignment != null;
    final formState = ref.watch(createAssignmentFormProvider);
    final formNotifier = ref.read(createAssignmentFormProvider.notifier);
    final academicRepo = ref.watch(academicRepositoryProvider);
    final Map<String, String> classesMap = <String, String>{
      for (final c in academicRepo.classes)
        c.id: '${c.courseTitle} (${c.title})'
    };

    final selectedClassId = formState.selectedClassId.isNotEmpty
        ? formState.selectedClassId
        : (classesMap.isNotEmpty ? classesMap.keys.first : '');
    final selectedCourseTitle = formState.selectedCourseTitle.isNotEmpty
        ? formState.selectedCourseTitle
        : (classesMap.isNotEmpty ? classesMap.values.first : '');
    final selectedClassObj = academicRepo.classes
        .where((c) => c.id == selectedClassId)
        .firstOrNull;

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: 600,
        constraints: const BoxConstraints(maxHeight: 700),
        child: Column(
          children: [
            // Header
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: const BoxDecoration(
                color: Color(0xFF0D9488),
                borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.assignment, color: Colors.white, size: 22),
                  const SizedBox(width: 10),
                  Text(
                    isEditing ? 'ویرایش تکلیف کلاسی' : 'تعریف تکلیف کلاسی جدید',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white, size: 20),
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
                    // انتخاب کلاس و دوره
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      value: classesMap.containsKey(selectedClassId)
                          ? selectedClassId
                          : (classesMap.keys.isNotEmpty
                              ? classesMap.keys.first
                              : (selectedClassId.isNotEmpty ? selectedClassId : 'cls-101')),
                      decoration: InputDecoration(
                        labelText: 'کلاس / دوره آموزشی',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      items: academicRepo.classes.isEmpty
                          ? [
                              DropdownMenuItem<String>(
                                value: selectedClassId.isNotEmpty ? selectedClassId : 'cls-101',
                                child: Text(
                                  selectedCourseTitle.isNotEmpty
                                      ? selectedCourseTitle
                                      : 'دوره جامع تصویرسازی دیجیتال (کلاس اصلی)',
                                  style: const TextStyle(fontSize: 13),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ]
                          : academicRepo.classes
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
                                                      fontWeight: FontWeight.bold,
                                                      fontSize: 13),
                                                  overflow: TextOverflow.ellipsis,
                                                ),
                                              ),
                                              if (c.code.isNotEmpty) ...[
                                                const SizedBox(width: 6),
                                                Container(
                                                  padding: const EdgeInsets.symmetric(
                                                      horizontal: 5, vertical: 1),
                                                  decoration: BoxDecoration(
                                                    color: const Color(0xFF0D9488)
                                                        .withOpacity(0.12),
                                                    borderRadius: BorderRadius.circular(4),
                                                  ),
                                                  child: Text(
                                                    c.code,
                                                    style: const TextStyle(
                                                      fontSize: 10,
                                                      fontWeight: FontWeight.bold,
                                                      color: Color(0xFF0D9488),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                          const SizedBox(height: 3),
                                          Row(
                                            children: [
                                              const Icon(Icons.person,
                                                  size: 13, color: Colors.purple),
                                              const SizedBox(width: 4),
                                              Text(
                                                'استاد: ${_resolveTeacherName(c)}',
                                                style: TextStyle(
                                                    fontSize: 11,
                                                    color: Colors.grey.shade700),
                                              ),
                                              const SizedBox(width: 8),
                                              const Icon(Icons.access_time,
                                                  size: 13, color: Color(0xFF0D9488)),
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
                      selectedItemBuilder: academicRepo.classes.isEmpty
                          ? null
                          : (context) {
                              return academicRepo.classes.map((c) {
                                return Text(
                                  '${c.courseTitle} (${c.title}) • استاد: ${_resolveTeacherName(c)} • ${c.scheduleDaysFormatted} (${c.scheduleTimeFormatted})',
                                  style: const TextStyle(
                                      fontSize: 12, fontWeight: FontWeight.w600),
                                  overflow: TextOverflow.ellipsis,
                                );
                              }).toList();
                            },
                      onChanged: academicRepo.classes.isEmpty
                          ? null
                          : (val) {
                              if (val != null) {
                                final matched = academicRepo.classes
                                    .where((c) => c.id == val)
                                    .firstOrNull;
                                formNotifier.setClass(
                                    val, matched?.fullTitle ?? classesMap[val] ?? '');
                              }
                            },
                    ),

                    if (selectedClassObj != null) ...[
                      const SizedBox(height: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0D9488).withOpacity(0.06),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: const Color(0xFF0D9488).withOpacity(0.2),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.info_outline,
                                size: 16, color: Color(0xFF0D9488)),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Wrap(
                                spacing: 12,
                                runSpacing: 4,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.person,
                                          size: 13, color: Colors.purple),
                                      const SizedBox(width: 4),
                                      Text(
                                        'استاد مدرس: ${_resolveTeacherName(selectedClassObj)}',
                                        style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: Colors.black87),
                                      ),
                                    ],
                                  ),
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      const Icon(Icons.access_time,
                                          size: 13, color: Color(0xFF0D9488)),
                                      const SizedBox(width: 4),
                                      Text(
                                        'زمان‌بندی: ${selectedClassObj.scheduleDaysFormatted} • ${selectedClassObj.scheduleTimeFormatted}',
                                        style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.bold,
                                            color: Color(0xFF0F766E)),
                                      ),
                                    ],
                                  ),
                                  if (selectedClassObj.roomName.isNotEmpty)
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(Icons.meeting_room,
                                            size: 13, color: Colors.indigo),
                                        const SizedBox(width: 4),
                                        Text(
                                          'محل تشکیل: ${selectedClassObj.roomName}',
                                          style: TextStyle(
                                              fontSize: 11,
                                              color: Colors.grey.shade700),
                                        ),
                                      ],
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 14),

                    // شماره جلسه و حداکثر نمره
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _sessionNumCtrl,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: 'شماره جلسه کلاسی',
                              hintText: 'مثال: ۵',
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _maxScoreCtrl,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: 'حداکثر نمره بارم',
                              hintText: 'مثال: ۱۰۰',
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // عنوان تکلیف
                    TextField(
                      controller: _titleCtrl,
                      decoration: InputDecoration(
                        labelText: 'عنوان تکلیف یا تمرین کلاسی',
                        hintText:
                            'مثال: طراحی کاراکتر فانتزی با سایه‌زنی ملایم',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // مهلت تحویل شمسی و ساعت
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: TextField(
                            controller: _dateCtrl,
                            readOnly: true,
                            onTap: _pickDueDate,
                            decoration: InputDecoration(
                              labelText: 'مهلت تحویل (تاریخ شمسی) *',
                              hintText: '۱۴۰۵/۰۷/۰۵',
                              prefixIcon:
                                  const Icon(Icons.calendar_today, size: 18),
                              suffixIcon: IconButton(
                                icon: const Icon(Icons.calendar_month,
                                    color: Color(0xFF0D9488)),
                                tooltip: 'انتخاب تاریخ از تقویم شمسی',
                                onPressed: _pickDueDate,
                              ),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          flex: 2,
                          child: TextField(
                            controller: _timeCtrl,
                            readOnly: true,
                            onTap: _pickDueTime,
                            decoration: InputDecoration(
                              labelText: 'ساعت پایان مهلت *',
                              hintText: '۲۳:۵۹',
                              prefixIcon:
                                  const Icon(Icons.access_time, size: 18),
                              suffixIcon: IconButton(
                                icon: const Icon(Icons.schedule,
                                    color: Color(0xFF0D9488)),
                                tooltip: 'انتخاب ساعت پایان مهلت',
                                onPressed: _pickDueTime,
                              ),
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // پیوست فایل راهنما
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            formState.attachmentFileName != null
                                ? Icons.attach_file
                                : Icons.cloud_upload_outlined,
                            color: const Color(0xFF0D9488),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  formState.attachmentFileName ??
                                      'فایل راهنما یا پیوست تمرین (اختیاری)',
                                  style: TextStyle(
                                    fontWeight: formState.attachmentFileName != null
                                        ? FontWeight.bold
                                        : FontWeight.normal,
                                    fontSize: 12,
                                    color: formState.attachmentFileName != null
                                        ? Colors.black87
                                        : Colors.grey,
                                  ),
                                ),
                                Text(
                                  formState.attachmentFileName != null
                                      ? 'اندازه: ${_formatFileSize(formState.attachmentSizeBytes ?? 2450000)} • آماده بارگیری برای دانش‌آموزان'
                                      : 'فرمت‌های مجاز: PDF, PSD, PNG, ZIP, PY (حداکثر ۲۰ مگابایت)',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: formState.attachmentFileName != null
                                        ? const Color(0xFF0D9488)
                                        : Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (formState.attachmentFileName != null)
                            IconButton(
                              icon: const Icon(Icons.close,
                                  size: 18, color: Colors.red),
                              tooltip: 'حذف پیوست',
                              onPressed: () => formNotifier.removeAttachment(),
                            )
                          else
                            ElevatedButton.icon(
                              onPressed: _openFileUploadDialog,
                              icon: const Icon(Icons.cloud_upload_outlined,
                                  size: 16),
                              label: const Text('آپلود فایل پیوست',
                                  style: TextStyle(fontSize: 12)),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0D9488),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 8),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8)),
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // شرح و صورت تمرین با ویرایشگر پیشرفته Rich Text
                    AppRichTextEditor(
                      initialContent: _currentDescription,
                      labelText: 'شرح کامل تمرین و انتظارات استاد *',
                      hintText:
                          'توضیحات دقیق مراحل انجام پروژه، معیارهای ارزیابی و نکات فنی...',
                      minHeight: 150,
                      onChanged: (val) {
                        _currentDescription = val;
                      },
                      validator: (v) => (v == null || isQuillContentEmpty(v))
                          ? 'شرح کامل تمرین الزامی است'
                          : null,
                    ),
                    const SizedBox(height: 14),

                    if (isEditing) ...[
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
                            value: formState.isClosed,
                            onChanged: (val) => formNotifier.setIsClosed(val),
                            title: const Text('بستن دریافت پاسخ‌های جدید',
                                style: TextStyle(
                                    fontSize: 13, fontWeight: FontWeight.bold)),
                            subtitle: const Text(
                                'پس از فعال شدن، شاگردان دیگر امکان ارسال تمرین جدید نخواهند داشت',
                                style: TextStyle(
                                    fontSize: 11, color: Colors.grey)),
                            contentPadding: EdgeInsets.zero,
                          ),
                        ),
                      ),
                    ],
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
                    onPressed: formState.isSaving ? null : _saveAssignment,
                    icon: formState.isSaving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                                strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.save),
                    label: Text(formState.isSaving
                        ? 'در حال ذخیره...'
                        : (isEditing
                            ? 'ذخیره تغییرات تکلیف'
                            : 'تعریف و انتشار تکلیف')),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: formState.isSaving
                          ? Colors.grey.shade400
                          : const Color(0xFF0D9488),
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

  String _formatFileSize(int bytes) {
    if (bytes >= 1048576) {
      return '${JalaliUtils.toPersianDigits((bytes / 1048576).toStringAsFixed(1))} مگابایت';
    }
    return '${JalaliUtils.toPersianDigits((bytes / 1024).toStringAsFixed(0))} کیلوبایت';
  }

  void _openFileUploadDialog() {
    final customNameCtrl = TextEditingController(
      text: 'exercise_guide_session_${_sessionNumCtrl.text.trim()}.pdf',
    );
    String selectedType = 'pdf';
    int selectedSize = 3145728; // 3 MB
    PlatformFile? pickedPlatformFile;
    bool isUploading = false;
    double uploadProgress = 0.0;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Icon(Icons.cloud_upload, color: Color(0xFF0D9488)),
              SizedBox(width: 8),
              Text('بارگذاری و پیوست فایل تکلیف',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // دکمه انتخاب فایل واقعی از حافظه دستگاه
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0D9488).withOpacity(0.06),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                        color: const Color(0xFF0D9488).withOpacity(0.25)),
                  ),
                  child: Column(
                    children: [
                      ElevatedButton.icon(
                        onPressed: isUploading
                            ? null
                            : () async {
                                try {
                                  final result =
                                      await FilePicker.pickFiles(
                                    type: FileType.custom,
                                    allowedExtensions: [
                                      'pdf',
                                      'png',
                                      'jpg',
                                      'jpeg',
                                      'zip',
                                      'rar',
                                      'psd',
                                      'py',
                                      'doc',
                                      'docx'
                                    ],
                                    withData: true,
                                  );
                                  if (result != null &&
                                      result.files.isNotEmpty) {
                                    final f = result.files.first;
                                    setModalState(() {
                                      pickedPlatformFile = f;
                                      customNameCtrl.text = f.name;
                                      selectedSize = f.size;
                                    });
                                  }
                                } catch (e) {
                                  if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                          content:
                                              Text('خطا در انتخاب فایل: $e')),
                                    );
                                  }
                                }
                              },
                        icon: const Icon(Icons.folder_open, size: 18),
                        label: Text(
                          pickedPlatformFile != null
                              ? 'تغییر فایل انتخاب‌شده'
                              : 'انتخاب فایل از حافظه دستگاه',
                          style: const TextStyle(
                              fontSize: 13, fontWeight: FontWeight.bold),
                        ),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0D9488),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 16, vertical: 10),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                      ),
                      if (pickedPlatformFile != null) ...[
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            const Icon(Icons.check_circle,
                                color: Color(0xFF10B981), size: 18),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                pickedPlatformFile!.name,
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold, fontSize: 12),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            Text(
                              _formatFileSize(pickedPlatformFile!.size),
                              style: const TextStyle(
                                  fontSize: 11, color: Colors.grey),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),

                if (isUploading) ...[
                  const SizedBox(height: 16),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('در حال ارسال فایل به سرور...',
                              style: TextStyle(
                                  fontSize: 11, color: Color(0xFF0D9488))),
                          Text('${(uploadProgress * 100).toInt()}٪',
                              style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: Color(0xFF0D9488))),
                        ],
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: uploadProgress > 0 ? uploadProgress : null,
                          backgroundColor: Colors.grey.shade200,
                          color: const Color(0xFF0D9488),
                          minHeight: 6,
                        ),
                      ),
                    ],
                  ),
                ],

                const SizedBox(height: 16),
                const Divider(),
                const SizedBox(height: 8),

                const Text('یا انتخاب قالب آماده و سریع:',
                    style:
                        TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('PDF راهنما'),
                      selected:
                          selectedType == 'pdf' && pickedPlatformFile == null,
                      onSelected: isUploading
                          ? null
                          : (val) {
                              if (val) {
                                setModalState(() {
                                  selectedType = 'pdf';
                                  pickedPlatformFile = null;
                                  customNameCtrl.text =
                                      'exercise_guide_session_${_sessionNumCtrl.text.trim()}.pdf';
                                  selectedSize = 3145728;
                                });
                              }
                            },
                    ),
                    ChoiceChip(
                      label: const Text('پروژه ZIP'),
                      selected:
                          selectedType == 'zip' && pickedPlatformFile == null,
                      onSelected: isUploading
                          ? null
                          : (val) {
                              if (val) {
                                setModalState(() {
                                  selectedType = 'zip';
                                  pickedPlatformFile = null;
                                  customNameCtrl.text = 'project_template.zip';
                                  selectedSize = 8388608;
                                });
                              }
                            },
                    ),
                    ChoiceChip(
                      label: const Text('تصویر رفرنس'),
                      selected:
                          selectedType == 'image' && pickedPlatformFile == null,
                      onSelected: isUploading
                          ? null
                          : (val) {
                              if (val) {
                                setModalState(() {
                                  selectedType = 'image';
                                  pickedPlatformFile = null;
                                  customNameCtrl.text = 'reference_sample.png';
                                  selectedSize = 2097152;
                                });
                              }
                            },
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: customNameCtrl,
                  enabled: !isUploading,
                  decoration: InputDecoration(
                    labelText: 'نام فایل پیوست',
                    hintText: 'مثال: guide_v1.pdf',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'حجم فایل: ${_formatFileSize(selectedSize)}',
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isUploading ? null : () => Navigator.pop(dialogCtx),
              child: const Text('انصراف'),
            ),
            ElevatedButton.icon(
              onPressed: isUploading
                  ? null
                  : () async {
                      final chosenName = customNameCtrl.text.trim();
                      if (chosenName.isEmpty) return;

                      setModalState(() {
                        isUploading = true;
                        uploadProgress = 0.05;
                      });

                      try {
                        final fileBytes = pickedPlatformFile?.bytes;
                        final uploadRes = await ref
                            .read(assignmentsControllerProvider.notifier)
                            .uploadAttachment(
                              fileName: chosenName,
                              sizeBytes: selectedSize,
                              bytes: fileBytes,
                              onProgress: (sent, total) {
                                if (total > 0) {
                                  setModalState(() {
                                    uploadProgress = sent / total;
                                  });
                                }
                              },
                            );

                        if (uploadRes.isSuccess) {
                          final data = uploadRes.value;
                          final finalUrl = data['fileUrl']?.toString() ??
                              'https://storage.acadora.ir/assignments/$chosenName';
                          final finalSize =
                              (data['fileSizeBytes'] as num?)?.toInt() ??
                                  selectedSize;

                          ref
                              .read(createAssignmentFormProvider.notifier)
                              .setAttachment(
                                name: chosenName,
                                url: finalUrl,
                                size: finalSize,
                              );

                          if (dialogCtx.mounted) {
                            Navigator.pop(dialogCtx);
                          }
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                    'فایل «$chosenName» با موفقیت در سرور ذخیره و ضمیمه شد'),
                                backgroundColor: const Color(0xFF0D9488),
                              ),
                            );
                          }
                        } else {
                          setModalState(() {
                            isUploading = false;
                          });
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                    'خطا در آپلود: ${uploadRes.error.message}'),
                                backgroundColor: Colors.red,
                              ),
                            );
                          }
                        }
                      } catch (e) {
                        setModalState(() {
                          isUploading = false;
                        });
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text('خطا در بارگذاری فایل: $e')),
                          );
                        }
                      }
                    },
              icon: isUploading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    )
                  : const Icon(Icons.cloud_upload, size: 18),
              label: Text(
                  isUploading ? 'در حال آپلود...' : 'آپلود و ضمیمه فایل'),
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

  Future<void> _saveAssignment() async {
    final formState = ref.read(createAssignmentFormProvider);
    final formNotifier = ref.read(createAssignmentFormProvider.notifier);
    if (formState.isSaving) return;

    if (_titleCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لطفاً عنوان تکلیف را وارد کنید')),
      );
      return;
    }

    final descriptionToSave = isQuillContentEmpty(_currentDescription)
        ? 'توضیحات و انتظارات تمرین: ${_titleCtrl.text.trim()}'
        : _currentDescription.trim();

    formNotifier.setIsSaving(true);

    try {
      final controller = ref.read(assignmentsControllerProvider.notifier);
      final academicRepo = ref.read(academicRepositoryProvider);
      final effectiveClassId = formState.selectedClassId.trim().isNotEmpty
          ? formState.selectedClassId.trim()
          : (widget.defaultClassId != null && widget.defaultClassId!.isNotEmpty
              ? widget.defaultClassId!
              : (academicRepo.classes.isNotEmpty ? academicRepo.classes.first.id : 'cls-101'));
      final targetClass = academicRepo.classes.where((c) => c.id == effectiveClassId).firstOrNull;
      final resolvedInstructor = _resolveTeacherName(targetClass);
      final instructor = (resolvedInstructor != 'تعیین نشده')
          ? resolvedInstructor
          : ((widget.instructorName != null &&
                  widget.instructorName!.trim().isNotEmpty &&
                  widget.instructorName!.trim() != 'استاد دوره')
              ? widget.instructorName!.trim()
              : '');
      final sessionNum = int.tryParse(_sessionNumCtrl.text.trim()) ?? 1;
      final maxScore = int.tryParse(_maxScoreCtrl.text.trim()) ?? 100;

      final effectiveCourseTitle = formState.selectedCourseTitle.trim().isNotEmpty
          ? formState.selectedCourseTitle.trim()
          : (widget.defaultCourseTitle != null && widget.defaultCourseTitle!.isNotEmpty
              ? widget.defaultCourseTitle!
              : (academicRepo.classes.isNotEmpty
                  ? '${academicRepo.classes.first.courseTitle} (${academicRepo.classes.first.title})'
                  : 'دوره جامع تصویرسازی دیجیتال (کلاس اصلی)'));

      if (widget.existingAssignment != null) {
        final updated = widget.existingAssignment!.copyWith(
          classId: effectiveClassId,
          courseTitle: effectiveCourseTitle,
          instructorName: instructor,
          sessionNumber: sessionNum,
          title: _titleCtrl.text.trim(),
          description: descriptionToSave,
          dueDateJalali: _dateCtrl.text.trim(),
          dueTime: _timeCtrl.text.trim(),
          maxScore: maxScore,
          attachmentFileName: formState.attachmentFileName,
          attachmentUrl: formState.attachmentUrl,
          attachmentSizeBytes: formState.attachmentSizeBytes,
          isClosed: formState.isClosed,
        );
        await controller.updateAssignment(updated);
      } else {
        await controller.createAssignment(
          classId: effectiveClassId,
          courseTitle: effectiveCourseTitle,
          instructorName: instructor,
          sessionNumber: sessionNum,
          title: _titleCtrl.text.trim(),
          description: descriptionToSave,
          dueDateJalali: _dateCtrl.text.trim(),
          dueTime: _timeCtrl.text.trim(),
          maxScore: maxScore,
          attachmentFileName: formState.attachmentFileName,
          attachmentUrl: formState.attachmentUrl,
          attachmentSizeBytes: formState.attachmentSizeBytes,
        );
      }

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(widget.existingAssignment != null
                ? 'تکلیف کلاسی با موفقیت ویرایش گردید'
                : 'تکلیف کلاسی جدید با موفقیت تعریف و منتشر شد'),
            backgroundColor: const Color(0xFF0D9488),
          ),
        );
      }
    } finally {
      if (mounted) {
        formNotifier.setIsSaving(false);
      }
    }
  }
}
