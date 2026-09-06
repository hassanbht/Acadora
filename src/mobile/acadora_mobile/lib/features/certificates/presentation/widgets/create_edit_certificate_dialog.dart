import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/jalali_utils.dart';
import '../../../academic/data/academic_repository.dart';
import '../../data/certificates_repository.dart';
import '../../application/certificates_controller.dart';

final certCourseIdProvider =
    StateProvider.autoDispose<String>((ref) => 'crs-general');
final certCourseTitleProvider =
    StateProvider.autoDispose<String>((ref) => 'دوره آموزشی آزاد آکادورا');
final certGradeProvider =
    StateProvider.autoDispose<String>((ref) => 'ممتاز (A+)');
final certPublishedProvider =
    StateProvider.autoDispose<bool>((ref) => true);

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
      text: cert != null ? cert.courseHours.toString() : '',
    );
    _dateCtrl = TextEditingController(
      text: cert?.issueDateJalali ?? JalaliUtils.formatJalali(DateTime.now()),
    );
    _scoreCtrl = TextEditingController(
      text: cert != null ? cert.scorePercent.toString() : '',
    );
    _certNumberCtrl = TextEditingController(
      text: cert?.certificateNumber ??
          'ACD-1405-${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}',
    );
    _descEnCtrl = TextEditingController(
      text: cert?.descriptionEn ?? '',
    );

    final initCourseId = (cert?.courseId != null && cert!.courseId.isNotEmpty)
        ? cert.courseId
        : ((widget.defaultCourseId != null && widget.defaultCourseId!.isNotEmpty)
            ? widget.defaultCourseId!
            : 'crs-general');
    final initCourseTitle = (cert?.courseTitle != null && cert!.courseTitle.isNotEmpty)
        ? cert.courseTitle
        : ((widget.defaultCourseTitle != null && widget.defaultCourseTitle!.isNotEmpty)
            ? widget.defaultCourseTitle!
            : 'دوره آموزشی آزاد آکادورا');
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
      }
    });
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
    final academicRepo = ref.watch(academicRepositoryProvider);
    final coursesMap = <String, String>{
      for (final c in academicRepo.courses) c.id: c.title,
    };
    final selectedCourseId = ref.watch(certCourseIdProvider);
    final selectedCourseTitle = ref.watch(certCourseTitleProvider);
    final selectedGrade = ref.watch(certGradeProvider);
    final isPublished = ref.watch(certPublishedProvider);

    if (selectedCourseId.isEmpty && coursesMap.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          ref.read(certCourseIdProvider.notifier).state = coursesMap.keys.first;
          ref.read(certCourseTitleProvider.notifier).state = coursesMap.values.first;
        }
      });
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
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  colors: [Color(0xFF92400E), Color(0xFFD97706), Color(0xFFF59E0B)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Row(
                children: [
                  const Icon(Icons.workspace_premium, color: Colors.white, size: 26),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      isEditing ? 'ویرایش گواهی‌نامه رسمی پایان دوره' : 'صدور و ثبت گواهی‌نامه رسمی پایان دوره',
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
                    // انتخاب دوره
                    DropdownButtonFormField<String>(
                      value: coursesMap.containsKey(selectedCourseId) ? selectedCourseId : null,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'نام دوره آموزشی تخصصی',
                        hintText: coursesMap.isEmpty ? 'ابتدا دوره‌ای در بخش آموزش تعریف کنید' : 'انتخاب دوره',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      items: coursesMap.entries
                          .map((e) => DropdownMenuItem(
                                value: e.key,
                                child: Text(e.value, style: const TextStyle(fontSize: 12), overflow: TextOverflow.ellipsis),
                              ))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          ref.read(certCourseIdProvider.notifier).state = val;
                          ref.read(certCourseTitleProvider.notifier).state = coursesMap[val] ?? '';
                        }
                      },
                    ),
                    const SizedBox(height: 14),

                    // نام هنرجو و استاد ارزیاب
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _studentNameCtrl,
                            decoration: InputDecoration(
                              labelText: 'نام و نام خانوادگی هنرجو',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _instructorNameCtrl,
                            decoration: InputDecoration(
                              labelText: 'نام استاد / مربی دوره',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // طول دوره و تاریخ صدور
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _hoursCtrl,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                              labelText: 'طول دوره (ساعت آموزشی)',
                              hintText: 'مثال: ۴۸',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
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
                              prefixIcon: const Icon(Icons.calendar_today, size: 18),
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // رتبه نهایی و درصد نمره
                    Row(
                      children: [
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            value: selectedGrade,
                            isExpanded: true,
                            decoration: InputDecoration(
                              labelText: 'رتبه و درجه افتخاری',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            items: _gradeOptions
                                .map((g) => DropdownMenuItem(
                                      value: g,
                                      child: Text(g, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold), overflow: TextOverflow.ellipsis),
                                    ))
                                .toList(),
                            onChanged: (val) {
                              if (val != null) ref.read(certGradeProvider.notifier).state = val;
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _scoreCtrl,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            decoration: InputDecoration(
                              labelText: 'درصد نمره کسب‌شده (از ۱۰۰)',
                              hintText: 'مثال: ۹۸.۵',
                              border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // شماره یکتای گواهینامه
                    TextField(
                      controller: _certNumberCtrl,
                      decoration: InputDecoration(
                        labelText: 'شماره سریال / شناسه رهگیری گواهینامه',
                        hintText: 'ACD-1405-9812',
                        prefixIcon: const Icon(Icons.qr_code, size: 18),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // شرح انگلیسی دو زبانه
                    TextField(
                      controller: _descEnCtrl,
                      maxLines: 2,
                      decoration: InputDecoration(
                        labelText: 'شرح دوره به زبان انگلیسی (جهت گواهی دوزبانه)',
                        hintText: 'Official Certificate of Completion in...',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // سوییچ انتشار در پرتال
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
                          value: isPublished,
                          onChanged: (val) => ref.read(certPublishedProvider.notifier).state = val,
                          title: const Text('انتشار زنده در پرتال اولیا و هنرجو', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                          subtitle: const Text('هنرجو بلافاصله گواهینامه معتبر با QR کد را در اپلیکیشن مشاهده می‌کند', style: TextStyle(fontSize: 11, color: Colors.grey)),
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
                    label: Text(isEditing ? 'ذخیره تغییرات گواهی‌نامه' : 'صدور و تایید مدرک رسمی'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFD97706),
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

  Future<void> _saveCertificate() async {
    if (_studentNameCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لطفاً نام هنرجو را وارد کنید')),
      );
      return;
    }

    final selectedCourseId = ref.read(certCourseIdProvider);
    final selectedCourseTitle = ref.read(certCourseTitleProvider);
    if (selectedCourseId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('لطفاً ابتدا دوره‌ای انتخاب یا تعریف کنید')),
      );
      return;
    }

    final controller = ref.read(certificatesControllerProvider.notifier);
    final hours = int.tryParse(_hoursCtrl.text.trim()) ?? 0;
    final score = double.tryParse(_scoreCtrl.text.trim()) ?? 100.0;

    if (widget.existingCertificate != null) {
      final updated = widget.existingCertificate!.copyWith(
        studentName: _studentNameCtrl.text.trim(),
        courseId: selectedCourseId,
        courseTitle: selectedCourseTitle,
        courseHours: hours,
        instructorName: _instructorNameCtrl.text.trim(),
        grade: ref.read(certGradeProvider),
        scorePercent: score,
        issueDateJalali: _dateCtrl.text.trim(),
        certificateNumber: _certNumberCtrl.text.trim(),
        descriptionEn: _descEnCtrl.text.trim(),
        isPublished: ref.read(certPublishedProvider),
      );
      await controller.updateCertificate(updated);
    } else {
      await controller.createCertificate(
        studentId: widget.defaultStudentId ?? 'child-1',
        studentName: _studentNameCtrl.text.trim(),
        courseId: selectedCourseId,
        courseTitle: selectedCourseTitle,
        courseHours: hours,
        instructorName: _instructorNameCtrl.text.trim(),
        grade: ref.read(certGradeProvider),
        scorePercent: score,
        issueDateJalali: _dateCtrl.text.trim(),
        customCertNumber: _certNumberCtrl.text.trim(),
        descriptionEn: _descEnCtrl.text.trim(),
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
