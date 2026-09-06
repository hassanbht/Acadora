import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/jalali_utils.dart';
import '../../../../core/theme.dart';
import '../../data/evaluations_repository.dart';
import '../../application/evaluations_controller.dart';

class CreateEditReportCardDialog extends ConsumerStatefulWidget {
  final ReportCardModel? existingCard;
  final String? defaultStudentId;
  final String? defaultStudentName;
  final String? defaultClassId;
  final String? defaultCourseTitle;
  final String? instructorName;

  const CreateEditReportCardDialog({
    super.key,
    this.existingCard,
    this.defaultStudentId,
    this.defaultStudentName,
    this.defaultClassId,
    this.defaultCourseTitle,
    this.instructorName,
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

  late String _selectedCourse;
  late String _selectedGrade;
  late bool _publishDirectly;
  late List<SkillMetricModel> _skills;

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

    _selectedCourse = card?.courseTitle ?? widget.defaultCourseTitle ?? '';

    _selectedGrade = card?.overallGrade ?? _gradeOptions.first;
    if (!_gradeOptions.contains(_selectedGrade)) {
      _gradeOptions.insert(0, _selectedGrade);
    }

    _publishDirectly = card?.isPublishedToParents ?? true;

    _skills = card != null
        ? List.from(card.skills)
        : EvaluationsRepository.getDefaultSkillsForCourse(_selectedCourse);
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

  double _calculateCurrentGpa() {
    if (_skills.isEmpty) return 0.0;
    final sum = _skills.map((s) => s.scoreOutOf10).fold(0, (a, b) => a + b);
    return double.parse(
        ((sum / (_skills.length * 10)) * 100).toStringAsFixed(1));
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
                setState(() {
                  _skills.add(
                    SkillMetricModel(
                      skillId: 's-${DateTime.now().millisecondsSinceEpoch}',
                      skillName: skillNameCtrl.text.trim(),
                      scoreOutOf10: 9,
                    ),
                  );
                });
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
    final gpa = _calculateCurrentGpa();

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

                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _studentNameCtrl,
                            decoration: InputDecoration(
                              labelText: 'نام و نام خانوادگی هنرجو',
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: TextField(
                            controller: _termCtrl,
                            decoration: InputDecoration(
                              labelText: 'ترم تحصیلی',
                              border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    DropdownButtonFormField<String>(
                      value: _selectedCourse,
                      decoration: InputDecoration(
                        labelText: 'نام کلاس / دوره آموزشی',
                        border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                      items: [
                        'دوره جامع تصویرسازی دیجیتال و نقاشی',
                        'کارگاه ساخت انیمیشن دوبعدی کودکان',
                        'دوره برنامه‌نویسی پایتون و بازی‌سازی',
                        'دوره مجسمه‌سازی و سفال‌گری',
                        if (![
                          'دوره جامع تصویرسازی دیجیتال و نقاشی',
                          'کارگاه ساخت انیمیشن دوبعدی کودکان',
                          'دوره برنامه‌نویسی پایتون و بازی‌سازی',
                          'دوره مجسمه‌سازی و سفال‌گری',
                        ].contains(_selectedCourse))
                          _selectedCourse,
                      ]
                          .map((c) => DropdownMenuItem(
                              value: c,
                              child: Text(c,
                                  style: const TextStyle(fontSize: 13))))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedCourse = val);
                      },
                    ),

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
                    ..._skills.asMap().entries.map((entry) {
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
                      value: _selectedGrade,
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
                                      fontWeight: FontWeight.bold))))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedGrade = val);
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
                          value: _publishDirectly,
                          onChanged: (val) =>
                              setState(() => _publishDirectly = val),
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
              if (_skills.length > 1)
                IconButton(
                  icon: const Icon(Icons.delete_outline,
                      size: 18, color: Colors.grey),
                  tooltip: 'حذف این مهارت',
                  onPressed: () {
                    setState(() => _skills.removeAt(index));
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
              setState(() {
                _skills[index] = skill.copyWith(scoreOutOf10: val.round());
              });
            },
          ),
        ],
      ),
    );
  }

  Future<void> _saveReportCard() async {
    final studentName = _studentNameCtrl.text.trim().isNotEmpty
        ? _studentNameCtrl.text.trim()
        : (widget.defaultStudentName ?? 'هنرجو');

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

    if (widget.existingCard != null) {
      final updated = widget.existingCard!.copyWith(
        studentName: studentName,
        courseTitle: _selectedCourse,
        instructorName: instructor,
        termJalali: _termCtrl.text.trim(),
        overallGrade: _selectedGrade,
        skills: _skills,
        strengths: strengthsList,
        areasToImprove: areasList,
        overallFeedback: _feedbackCtrl.text.trim(),
        isPublishedToParents: _publishDirectly,
      );
      await controller.updateEvaluation(updated);
    } else {
      await controller.submitEvaluation(
        studentId: widget.defaultStudentId ?? 'child-1',
        studentName: studentName,
        classId: widget.defaultClassId ?? 'cls-101',
        courseTitle: _selectedCourse,
        instructorName: instructor,
        termJalali: _termCtrl.text.trim(),
        overallGrade: _selectedGrade,
        skills: _skills,
        strengths: strengthsList,
        areasToImprove: areasList,
        overallFeedback: _feedbackCtrl.text.trim(),
        publishDirectly: _publishDirectly,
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
