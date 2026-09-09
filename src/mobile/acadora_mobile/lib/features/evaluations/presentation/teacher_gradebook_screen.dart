import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../application/evaluations_controller.dart';
import '../data/evaluations_repository.dart';

final teacherGradebookTechScoreProvider =
    StateProvider.autoDispose<double>((ref) => 9.0);
final teacherGradebookCreativityScoreProvider =
    StateProvider.autoDispose<double>((ref) => 8.0);
final teacherGradebookCompositionScoreProvider =
    StateProvider.autoDispose<double>((ref) => 8.0);
final teacherGradebookColorScoreProvider =
    StateProvider.autoDispose<double>((ref) => 9.0);
final teacherGradebookDisciplineScoreProvider =
    StateProvider.autoDispose<double>((ref) => 10.0);
final teacherGradebookPublishDirectlyProvider =
    StateProvider.autoDispose<bool>((ref) => true);

class TeacherGradebookScreen extends ConsumerStatefulWidget {
  final String studentId;
  final String studentName;
  final String courseTitle;
  final String instructorName;

  const TeacherGradebookScreen({
    super.key,
    required this.studentId,
    required this.studentName,
    required this.courseTitle,
    required this.instructorName,
  });

  @override
  ConsumerState<TeacherGradebookScreen> createState() => _TeacherGradebookScreenState();
}

class _TeacherGradebookScreenState extends ConsumerState<TeacherGradebookScreen> {
  final _feedbackController = TextEditingController();


  @override
  void dispose() {
    _feedbackController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final techScore = ref.watch(teacherGradebookTechScoreProvider);
    final creativityScore = ref.watch(teacherGradebookCreativityScoreProvider);
    final compositionScore = ref.watch(teacherGradebookCompositionScoreProvider);
    final colorScore = ref.watch(teacherGradebookColorScoreProvider);
    final disciplineScore = ref.watch(teacherGradebookDisciplineScoreProvider);
    final publishDirectly = ref.watch(teacherGradebookPublishDirectlyProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('میز ارزیابی مهارتی و ثبت کارنامه'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Student Header
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: const Color(0xFF0D9488).withOpacity(0.1),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFF0D9488).withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  const CircleAvatar(
                    backgroundColor: Color(0xFF0D9488),
                    child: Icon(Icons.person, color: Colors.white),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(widget.studentName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                        const SizedBox(height: 2),
                        Text(widget.courseTitle, style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 20),
            const Text('ارزیابی مهارت‌های ۵ گانه (نمره از ۱۰)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 12),

            _buildSkillSlider('تکنیک و تسلط بر ابزار', techScore, (v) => ref.read(teacherGradebookTechScoreProvider.notifier).state = v),
            _buildSkillSlider('خلاقیت و ایده‌پردازی', creativityScore, (v) => ref.read(teacherGradebookCreativityScoreProvider.notifier).state = v),
            _buildSkillSlider('ترکیب‌بندی و پرسپکتیو', compositionScore, (v) => ref.read(teacherGradebookCompositionScoreProvider.notifier).state = v),
            _buildSkillSlider('رنگ‌شناسی و سایه‌پردازی', colorScore, (v) => ref.read(teacherGradebookColorScoreProvider.notifier).state = v),
            _buildSkillSlider('انضباط و تمرین در منزل', disciplineScore, (v) => ref.read(teacherGradebookDisciplineScoreProvider.notifier).state = v),

            const SizedBox(height: 16),

            TextFormField(
              controller: _feedbackController,
              maxLines: 3,
              decoration: InputDecoration(
                labelText: 'توضیحات و توصیه‌های آموزشی استاد برای اولیا',
                hintText: 'نقاط قوت، پیشرفت‌های کلاسی و تمرین‌های پیشنهادی برای ترم بعد...',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                contentPadding: const EdgeInsets.all(12),
              ),
            ),

            const SizedBox(height: 12),

            Material(
              color: Colors.grey.shade50,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
                side: BorderSide(color: Colors.grey.shade300),
              ),
              child: CheckboxListTile(
                value: publishDirectly,
                onChanged: (v) => ref.read(teacherGradebookPublishDirectlyProvider.notifier).state = v ?? true,
                title: const Text('انتشار مستقیم کارنامه در پرتال والدین', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                subtitle: const Text('بلافاصله پس از ثبت برای اولیا قابل مشاهده خواهد بود', style: TextStyle(fontSize: 11)),
                activeColor: const Color(0xFF0D9488),
              ),
            ),

            const SizedBox(height: 20),

            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () async {
                  final skills = [
                    SkillMetricModel(skillId: 's1', skillName: 'تکنیک و تسلط بر ابزار', scoreOutOf10: techScore.round()),
                    SkillMetricModel(skillId: 's2', skillName: 'خلاقیت و ایده‌پردازی', scoreOutOf10: creativityScore.round()),
                    SkillMetricModel(skillId: 's3', skillName: 'ترکیب‌بندی و پرسپکتیو', scoreOutOf10: compositionScore.round()),
                    SkillMetricModel(skillId: 's4', skillName: 'رنگ‌شناسی و سایه‌پردازی', scoreOutOf10: colorScore.round()),
                    SkillMetricModel(skillId: 's5', skillName: 'انضباط و تمرین در منزل', scoreOutOf10: disciplineScore.round()),
                  ];

                  final res = await ref.read(evaluationsControllerProvider.notifier).submitEvaluation(
                        studentId: widget.studentId,
                        studentName: widget.studentName,
                        courseTitle: widget.courseTitle,
                        instructorName: widget.instructorName,
                        termJalali: 'ترم تابستان ۱۴۰۳',
                        overallGrade: 'عالی (رتبه ممتاز)',
                        skills: skills,
                        overallFeedback: _feedbackController.text.trim().isNotEmpty
                            ? _feedbackController.text.trim()
                            : 'پیشرفت عالی در تکنیک‌های سایه‌پردازی و رعایت تناسبات.',
                        publishDirectly: publishDirectly,
                      );

                  if (res.isSuccess && mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        backgroundColor: Color(0xFF10B981),
                        content: Text('کارنامه مهارتی با موفقیت ثبت و در سیستم منتشر گردید.'),
                      ),
                    );
                    Navigator.pop(context);
                  }
                },
                icon: const Icon(Icons.check, size: 18),
                label: const Text('ثبت و تایید نهایی کارنامه مهارتی'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0D9488),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSkillSlider(String title, double value, ValueChanged<double> onChanged) {
    return Card(
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        child: Row(
          children: [
            Expanded(
              flex: 2,
              child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            ),
            Expanded(
              flex: 3,
              child: Slider(
                value: value,
                min: 1,
                max: 10,
                divisions: 9,
                activeColor: const Color(0xFF0D9488),
                label: value.round().toString(),
                onChanged: onChanged,
              ),
            ),
            Container(
              width: 32,
              alignment: Alignment.center,
              child: Text(
                '${value.round()}',
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF0D9488)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
