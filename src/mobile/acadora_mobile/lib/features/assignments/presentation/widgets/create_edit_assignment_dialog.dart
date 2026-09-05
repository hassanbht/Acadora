import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/jalali_utils.dart';
import '../../data/assignments_repository.dart';
import '../../application/assignments_controller.dart';
import '../../../academic/data/academic_repository.dart';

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

  late String _selectedClassId;
  late String _selectedCourseTitle;
  String? _attachmentFileName;
  String? _attachmentUrl;
  int? _attachmentSizeBytes;
  bool _isClosed = false;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    final asg = widget.existingAssignment;

    _titleCtrl = TextEditingController(text: asg?.title ?? '');
    _descCtrl = TextEditingController(text: asg?.description ?? '');
    _dateCtrl = TextEditingController(text: asg?.dueDateJalali ?? '۱۴۰۵/۰۷/۰۵');
    _timeCtrl = TextEditingController(text: asg?.dueTime ?? '۲۳:۵۹');
    _maxScoreCtrl = TextEditingController(text: asg?.maxScore.toString() ?? '100');
    _sessionNumCtrl = TextEditingController(text: asg?.sessionNumber.toString() ?? '');

    _selectedClassId = asg?.classId ?? widget.defaultClassId ?? '';
    _selectedCourseTitle = asg?.courseTitle ?? widget.defaultCourseTitle ?? '';

    _attachmentFileName = asg?.attachmentFileName;
    _attachmentUrl = asg?.attachmentUrl;
    _attachmentSizeBytes = asg?.attachmentSizeBytes;
    _isClosed = asg?.isClosed ?? false;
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
    final academicRepo = ref.watch(academicRepositoryProvider);
    final Map<String, String> classesMap = <String, String>{
      for (final c in academicRepo.classes)
        c.id: '${c.courseTitle} (${c.title})'
    };

    if (_selectedClassId.isEmpty && classesMap.isNotEmpty) {
      _selectedClassId = classesMap.keys.first;
      _selectedCourseTitle = classesMap.values.first;
    }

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
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.white),
                  ),
                  const Spacer(),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white70),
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
                      value: classesMap.containsKey(_selectedClassId)
                          ? _selectedClassId
                          : (classesMap.keys.isNotEmpty ? classesMap.keys.first : null),
                      decoration: InputDecoration(
                        labelText: 'کلاس / دوره آموزشی',
                        hintText: classesMap.isEmpty ? 'کلاسی در سامانه تعریف نشده است' : null,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      items: classesMap.entries
                          .map((e) => DropdownMenuItem<String>(
                                value: e.key,
                                child: Text(e.value, style: const TextStyle(fontSize: 13)),
                              ))
                          .toList(),
                      onChanged: classesMap.isEmpty
                          ? null
                          : (val) {
                              if (val != null) {
                                setState(() {
                                  _selectedClassId = val;
                                  _selectedCourseTitle = classesMap[val] ?? '';
                                });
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
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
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
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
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
                        hintText: 'مثال: طراحی کاراکتر فانتزی با سایه‌زنی ملایم',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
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
                              prefixIcon: const Icon(Icons.calendar_today, size: 18),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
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
                              prefixIcon: const Icon(Icons.access_time, size: 18),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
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
                            _attachmentFileName != null ? Icons.attach_file : Icons.cloud_upload_outlined,
                            color: const Color(0xFF0D9488),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _attachmentFileName ?? 'فایل راهنما یا پیوست تمرین (اختیاری)',
                                  style: TextStyle(
                                    fontWeight: _attachmentFileName != null ? FontWeight.bold : FontWeight.normal,
                                    fontSize: 12,
                                    color: _attachmentFileName != null ? Colors.black87 : Colors.grey,
                                  ),
                                ),
                                Text(
                                  _attachmentFileName != null
                                      ? 'اندازه: ${_formatFileSize(_attachmentSizeBytes ?? 2450000)} • آماده بارگیری برای دانش‌آموزان'
                                      : 'فرمت‌های مجاز: PDF, PSD, PNG, ZIP, PY (حداکثر ۲۰ مگابایت)',
                                  style: TextStyle(
                                    fontSize: 10,
                                    color: _attachmentFileName != null ? const Color(0xFF0D9488) : Colors.grey,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (_attachmentFileName != null)
                            IconButton(
                              icon: const Icon(Icons.close, size: 18, color: Colors.red),
                              tooltip: 'حذف پیوست',
                              onPressed: () => setState(() {
                                _attachmentFileName = null;
                                _attachmentUrl = null;
                                _attachmentSizeBytes = null;
                              }),
                            )
                          else
                            ElevatedButton.icon(
                              onPressed: _openFileUploadDialog,
                              icon: const Icon(Icons.cloud_upload_outlined, size: 16),
                              label: const Text('آپلود فایل پیوست', style: TextStyle(fontSize: 12)),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFF0D9488),
                                foregroundColor: Colors.white,
                                elevation: 0,
                                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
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
                        hintText: 'توضیحات دقیق مراحل انجام پروژه، معیارهای ارزیابی و نکات فنی...',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 14),

                    if (isEditing) ...[
                      Material(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(12),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey.shade300),
                          ),
                          child: SwitchListTile(
                            value: _isClosed,
                            onChanged: (val) => setState(() => _isClosed = val),
                            title: const Text('بستن دریافت پاسخ‌های جدید', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                            subtitle: const Text('پس از فعال شدن، شاگردان دیگر امکان ارسال تمرین جدید نخواهند داشت', style: TextStyle(fontSize: 11, color: Colors.grey)),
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
                    onPressed: _isSaving ? null : _saveAssignment,
                    icon: _isSaving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                          )
                        : const Icon(Icons.save),
                    label: Text(_isSaving
                        ? 'در حال ذخیره...'
                        : (isEditing ? 'ذخیره تغییرات تکلیف' : 'تعریف و انتشار تکلیف')),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _isSaving ? Colors.grey.shade400 : const Color(0xFF0D9488),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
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
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Icon(Icons.cloud_upload, color: Color(0xFF0D9488)),
              SizedBox(width: 8),
              Text('بارگذاری فایل پیوست تکلیف', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('انتخاب نوع فایل یا قالب آماده:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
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
                            customNameCtrl.text = 'exercise_guide_session_${_sessionNumCtrl.text.trim()}.pdf';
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
                            customNameCtrl.text = 'starter_project_assets.zip';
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
                            customNameCtrl.text = 'anatomy_reference_chart.jpg';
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
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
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
                  setState(() {
                    _attachmentFileName = chosenName;
                    _attachmentSizeBytes = selectedSize;
                    _attachmentUrl = 'https://storage.acadora.ir/assignments/$chosenName';
                  });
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
    if (_isSaving) return;

    if (_titleCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لطفاً عنوان تکلیف را وارد کنید')),
      );
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      final controller = ref.read(assignmentsControllerProvider.notifier);
      final instructor = widget.instructorName ?? '';
      final sessionNum = int.tryParse(_sessionNumCtrl.text.trim()) ?? 1;
      final maxScore = int.tryParse(_maxScoreCtrl.text.trim()) ?? 100;

      if (widget.existingAssignment != null) {
        final updated = widget.existingAssignment!.copyWith(
          classId: _selectedClassId,
          courseTitle: _selectedCourseTitle,
          instructorName: instructor,
          sessionNumber: sessionNum,
          title: _titleCtrl.text.trim(),
          description: _descCtrl.text.trim(),
          dueDateJalali: _dateCtrl.text.trim(),
          dueTime: _timeCtrl.text.trim(),
          maxScore: maxScore,
          attachmentFileName: _attachmentFileName,
          attachmentUrl: _attachmentUrl,
          attachmentSizeBytes: _attachmentSizeBytes,
          isClosed: _isClosed,
        );
        await controller.updateAssignment(updated);
      } else {
        await controller.createAssignment(
          classId: _selectedClassId,
          courseTitle: _selectedCourseTitle,
          instructorName: instructor,
          sessionNumber: sessionNum,
          title: _titleCtrl.text.trim(),
          description: _descCtrl.text.trim(),
          dueDateJalali: _dateCtrl.text.trim(),
          dueTime: _timeCtrl.text.trim(),
          maxScore: maxScore,
          attachmentFileName: _attachmentFileName,
          attachmentUrl: _attachmentUrl,
          attachmentSizeBytes: _attachmentSizeBytes,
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
        setState(() {
          _isSaving = false;
        });
      }
    }
  }
}
