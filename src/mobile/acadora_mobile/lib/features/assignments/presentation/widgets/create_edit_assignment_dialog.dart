import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/jalali_utils.dart';
import '../../data/assignments_repository.dart';
import '../../application/assignments_controller.dart';
import '../../../academic/data/academic_repository.dart';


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
  late TextEditingController _descCtrl;
  late TextEditingController _dateCtrl;
  late TextEditingController _timeCtrl;
  late TextEditingController _maxScoreCtrl;
  late TextEditingController _sessionNumCtrl;



  @override
  void initState() {
    super.initState();
    final asg = widget.existingAssignment;

    _titleCtrl = TextEditingController(text: asg?.title ?? '');
    _descCtrl = TextEditingController(text: asg?.description ?? '');
    _dateCtrl = TextEditingController(text: asg?.dueDateJalali ?? '۱۴۰۵/۰۷/۰۵');
    _timeCtrl = TextEditingController(text: asg?.dueTime ?? '۲۳:۵۹');
    _maxScoreCtrl =
        TextEditingController(text: asg?.maxScore.toString() ?? '100');
    _sessionNumCtrl =
        TextEditingController(text: asg?.sessionNumber.toString() ?? '');

    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(createAssignmentFormProvider.notifier).init(
            selectedClassId: asg?.classId ?? widget.defaultClassId ?? '',
            selectedCourseTitle: asg?.courseTitle ?? widget.defaultCourseTitle ?? '',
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
    _descCtrl.dispose();
    _dateCtrl.dispose();
    _timeCtrl.dispose();
    _maxScoreCtrl.dispose();
    _sessionNumCtrl.dispose();
    super.dispose();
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
                              : null),
                      decoration: InputDecoration(
                        labelText: 'کلاس / دوره آموزشی',
                        hintText: classesMap.isEmpty
                            ? 'کلاسی در سامانه تعریف نشده است'
                            : null,
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      items: classesMap.entries
                          .map((e) => DropdownMenuItem<String>(
                                value: e.key,
                                child: Text(e.value,
                                    style: const TextStyle(fontSize: 13)),
                              ))
                          .toList(),
                      onChanged: classesMap.isEmpty
                          ? null
                          : (val) {
                              if (val != null) {
                                formNotifier.setClass(val, classesMap[val] ?? '');
                              }
                            },
                    ),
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
                            decoration: InputDecoration(
                              labelText: 'مهلت تحویل (تاریخ شمسی)',
                              hintText: '۱۴۰۵/۰۷/۰۵',
                              prefixIcon:
                                  const Icon(Icons.calendar_today, size: 18),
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
                            decoration: InputDecoration(
                              labelText: 'ساعت پایان مهلت',
                              hintText: '۲۳:۵۹',
                              prefixIcon:
                                  const Icon(Icons.access_time, size: 18),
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

                    // شرح و صورت تمرین
                    TextField(
                      controller: _descCtrl,
                      maxLines: 4,
                      decoration: InputDecoration(
                        labelText: 'شرح کامل تمرین و انتظارات استاد',
                        hintText:
                            'توضیحات دقیق مراحل انجام پروژه، معیارهای ارزیابی و نکات فنی...',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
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

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setModalState) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Icon(Icons.cloud_upload, color: Color(0xFF0D9488)),
              SizedBox(width: 8),
              Text('بارگذاری فایل پیوست تکلیف',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('انتخاب نوع فایل یا قالب آماده:',
                    style:
                        TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('PDF راهنما'),
                      selected: selectedType == 'pdf',
                      onSelected: (val) {
                        if (val) {
                          setModalState(() {
                            selectedType = 'pdf';
                            customNameCtrl.text =
                                'exercise_guide_session_${_sessionNumCtrl.text.trim()}.pdf';
                            selectedSize = 3145728;
                          });
                        }
                      },
                    ),
                    ChoiceChip(
                      label: const Text('پروژه ZIP'),
                      selected: selectedType == 'zip',
                      onSelected: (val) {
                        if (val) {
                          setModalState(() {
                            selectedType = 'zip';
                            customNameCtrl.text = '';
                            selectedSize = 8388608;
                          });
                        }
                      },
                    ),
                    ChoiceChip(
                      label: const Text('تصویر رفرنس'),
                      selected: selectedType == 'image',
                      onSelected: (val) {
                        if (val) {
                          setModalState(() {
                            selectedType = 'image';
                            customNameCtrl.text = '';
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
                  decoration: InputDecoration(
                    labelText: 'نام فایل پیوست',
                    hintText: 'مثال: guide_v1.pdf',
                    border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(10)),
                  ),
                ),
                const SizedBox(height: 10),
                Text(
                  'حجم تخمینی: ${_formatFileSize(selectedSize)}',
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogCtx),
              child: const Text('انصراف'),
            ),
            ElevatedButton.icon(
              onPressed: () {
                final chosenName = customNameCtrl.text.trim();
                if (chosenName.isNotEmpty) {
                  ref.read(createAssignmentFormProvider.notifier).setAttachment(
                        name: chosenName,
                        url: 'https://storage.acadora.ir/assignments/$chosenName',
                        size: selectedSize,
                      );
                  Navigator.pop(dialogCtx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text('فایل «$chosenName» با موفقیت ضمیمه شد'),
                      backgroundColor: const Color(0xFF0D9488),
                    ),
                  );
                }
              },
              icon: const Icon(Icons.check, size: 18),
              label: const Text('تایید و ضمیمه'),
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

    formNotifier.setIsSaving(true);

    try {
      final controller = ref.read(assignmentsControllerProvider.notifier);
      final instructor = widget.instructorName ?? '';
      final sessionNum = int.tryParse(_sessionNumCtrl.text.trim()) ?? 1;
      final maxScore = int.tryParse(_maxScoreCtrl.text.trim()) ?? 100;

      if (widget.existingAssignment != null) {
        final updated = widget.existingAssignment!.copyWith(
          classId: formState.selectedClassId,
          courseTitle: formState.selectedCourseTitle,
          instructorName: instructor,
          sessionNumber: sessionNum,
          title: _titleCtrl.text.trim(),
          description: _descCtrl.text.trim(),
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
          classId: formState.selectedClassId,
          courseTitle: formState.selectedCourseTitle,
          instructorName: instructor,
          sessionNumber: sessionNum,
          title: _titleCtrl.text.trim(),
          description: _descCtrl.text.trim(),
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
