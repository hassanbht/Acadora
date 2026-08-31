import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/jalali_utils.dart';
import '../../data/assignments_repository.dart';
import '../../application/assignments_controller.dart';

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
  bool _isClosed = false;

  final Map<String, String> _classesMap = {
    'cls-101': 'دوره جامع تصویرسازی دیجیتال و نقاشی',
    'cls-102': 'کارگاه ساخت انیمیشن دوبعدی کودکان',
    'cls-103': 'دوره برنامه‌نویسی پایتون و بازی‌سازی',
  };

  @override
  void initState() {
    super.initState();
    final asg = widget.existingAssignment;

    _titleCtrl = TextEditingController(text: asg?.title ?? '');
    _descCtrl = TextEditingController(text: asg?.description ?? '');
    _dateCtrl = TextEditingController(text: asg?.dueDateJalali ?? '۱۴۰۵/۰۷/۰۵');
    _timeCtrl = TextEditingController(text: asg?.dueTime ?? '۲۳:۵۹');
    _maxScoreCtrl = TextEditingController(text: asg?.maxScore.toString() ?? '100');
    _sessionNumCtrl = TextEditingController(text: asg?.sessionNumber.toString() ?? '5');

    _selectedClassId = asg?.classId ?? widget.defaultClassId ?? 'cls-101';
    _selectedCourseTitle = asg?.courseTitle ??
        _classesMap[_selectedClassId] ??
        widget.defaultCourseTitle ??
        'دوره جامع تصویرسازی دیجیتال و نقاشی';

    _attachmentFileName = asg?.attachmentFileName;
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

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      child: Container(
        width: 620,
        constraints: BoxConstraints(
          maxHeight: MediaQuery.of(context).size.height * 0.9,
        ),
        child: Column(
          children: [
            // Header Bar
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
              decoration: const BoxDecoration(
                color: Color(0xFF0D9488),
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.assignment_add, color: Colors.white, size: 24),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isEditing ? 'ویرایش تکلیف کلاسی' : 'تعریف تکلیف کلاسی جدید',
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

            // Scrollable Body
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // انتخاب کلاس و دوره
                    DropdownButtonFormField<String>(
                      value: _selectedClassId,
                      decoration: InputDecoration(
                        labelText: 'کلاس / دوره آموزشی',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      items: _classesMap.entries
                          .map((e) => DropdownMenuItem(
                                value: e.key,
                                child: Text(e.value, style: const TextStyle(fontSize: 13)),
                              ))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          setState(() {
                            _selectedClassId = val;
                            _selectedCourseTitle = _classesMap[val] ?? '';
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
                                const Text('فرمت‌های مجاز: PDF, PSD, PNG, ZIP', style: TextStyle(fontSize: 10, color: Colors.grey)),
                              ],
                            ),
                          ),
                          if (_attachmentFileName != null)
                            IconButton(
                              icon: const Icon(Icons.close, size: 18, color: Colors.red),
                              onPressed: () => setState(() => _attachmentFileName = null),
                            )
                          else
                            TextButton.icon(
                              onPressed: () {
                                setState(() {
                                  _attachmentFileName = 'guide_exercise_session_${_sessionNumCtrl.text.trim()}.pdf';
                                });
                              },
                              icon: const Icon(Icons.add, size: 16),
                              label: const Text('انتخاب فایل', style: TextStyle(fontSize: 12)),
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
                    onPressed: _saveAssignment,
                    icon: const Icon(Icons.save),
                    label: Text(isEditing ? 'ذخیره تغییرات تکلیف' : 'تعریف و انتشار تکلیف'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0D9488),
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

  Future<void> _saveAssignment() async {
    if (_titleCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لطفاً عنوان تکلیف را وارد کنید')),
      );
      return;
    }

    final controller = ref.read(assignmentsControllerProvider.notifier);
    final instructor = widget.instructorName ?? 'استاد علیرضا کاظمی';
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
  }
}
