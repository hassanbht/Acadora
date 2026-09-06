import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

final teacherEvalMasteryProvider = StateProvider.autoDispose<int>((ref) => 5);
final teacherEvalDeliveryProvider = StateProvider.autoDispose<int>((ref) => 5);
final teacherEvalEthicsProvider = StateProvider.autoDispose<int>((ref) => 5);
final teacherEvalPunctualityProvider = StateProvider.autoDispose<int>((ref) => 5);
final teacherEvalHomeworkProvider = StateProvider.autoDispose<int>((ref) => 5);

class TeacherEvaluationDialog extends ConsumerStatefulWidget {
  final String teacherName;
  final String courseTitle;
  final Function(int mastery, int delivery, int ethics, int punctuality, int homework, String? notes)? onSubmit;

  const TeacherEvaluationDialog({
    super.key,
    required this.teacherName,
    required this.courseTitle,
    this.onSubmit,
  });

  @override
  ConsumerState<TeacherEvaluationDialog> createState() => _TeacherEvaluationDialogState();
}

class _TeacherEvaluationDialogState extends ConsumerState<TeacherEvaluationDialog> {
  final TextEditingController _notesController = TextEditingController();

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final mastery = ref.watch(teacherEvalMasteryProvider);
    final delivery = ref.watch(teacherEvalDeliveryProvider);
    final ethics = ref.watch(teacherEvalEthicsProvider);
    final punctuality = ref.watch(teacherEvalPunctualityProvider);
    final homework = ref.watch(teacherEvalHomeworkProvider);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.rate_review, color: AcadoraTheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'ارزیابی استاد: ${widget.teacherName}',
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(widget.courseTitle, style: TextStyle(color: Colors.grey[700], fontSize: 12)),
            const Divider(height: 24),

            _buildRatingRow('تسلط علمی بر مباحث:', mastery, (val) => ref.read(teacherEvalMasteryProvider.notifier).state = val),
            _buildRatingRow('نحوه بیان و انتقال مفاهیم:', delivery, (val) => ref.read(teacherEvalDeliveryProvider.notifier).state = val),
            _buildRatingRow('اخلاق و ارتباط با هنرجو:', ethics, (val) => ref.read(teacherEvalEthicsProvider.notifier).state = val),
            _buildRatingRow('نظم و حضور به‌موقع:', punctuality, (val) => ref.read(teacherEvalPunctualityProvider.notifier).state = val),
            _buildRatingRow('بررسی تکالیف و بازخورد:', homework, (val) => ref.read(teacherEvalHomeworkProvider.notifier).state = val),

            const SizedBox(height: 12),
            TextField(
              controller: _notesController,
              maxLines: 3,
              decoration: const InputDecoration(
                labelText: 'یادداشت محرمانه (فقط قابل مشاهده برای مدیریت)',
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.all(10),
              ),
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 16),

            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('انصراف'),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () {
                    widget.onSubmit?.call(mastery, delivery, ethics, punctuality, homework, _notesController.text);
                    Navigator.of(context).pop();
                  },
                  child: const Text('ثبت نهایی ارزیابی'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRatingRow(String label, int value, ValueChanged<int> onChanged) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(child: Text(label, style: const TextStyle(fontSize: 12))),
          Row(
            children: List.generate(5, (index) {
              final star = index + 1;
              return GestureDetector(
                onTap: () => onChanged(star),
                child: Icon(
                  star <= value ? Icons.star : Icons.star_border,
                  color: star <= value ? AcadoraTheme.accent : Colors.grey[400],
                  size: 22,
                ),
              );
            }),
          ),
        ],
      ),
    );
  }
}

final npsScoreProvider = StateProvider.autoDispose<double>((ref) => 9.0);

class NpsSurveyDialog extends ConsumerStatefulWidget {
  final String courseTitle;
  final Function(int score, String? reason)? onSubmit;

  const NpsSurveyDialog({
    super.key,
    required this.courseTitle,
    this.onSubmit,
  });

  @override
  ConsumerState<NpsSurveyDialog> createState() => _NpsSurveyDialogState();
}

class _NpsSurveyDialogState extends ConsumerState<NpsSurveyDialog> {
  final TextEditingController _reasonController = TextEditingController();

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  String _getNpsCategoryLabel(int score) {
    if (score >= 9) return 'ترویج‌کننده و بسیار راضی (Promoter)';
    if (score >= 7) return 'راضی معمولی (Passive)';
    return 'نیازمند بهبود (Detractor)';
  }

  Color _getNpsColor(int score) {
    if (score >= 9) return AcadoraTheme.successColor;
    if (score >= 7) return AcadoraTheme.accent;
    return AcadoraTheme.errorColor;
  }

  @override
  Widget build(BuildContext context) {
    final score = ref.watch(npsScoreProvider);
    final intScore = score.round();
    final categoryColor = _getNpsColor(intScore);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Row(
              children: [
                Icon(Icons.favorite, color: AcadoraTheme.errorColor),
                SizedBox(width: 8),
                Text('شاخص رضایت و وفاداری (NPS)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              'چقدر احتمال دارد دوره «${widget.courseTitle}» را به دوستان یا سایر خانواده‌ها پیشنهاد دهید؟',
              style: TextStyle(color: Colors.grey[800], fontSize: 13, height: 1.4),
            ),
            const SizedBox(height: 16),

            // Score indicator
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: categoryColor.withAlpha(25),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: categoryColor),
                ),
                child: Column(
                  children: [
                    Text(
                      JalaliUtils.toPersianDigits(intScore.toString()),
                      style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: categoryColor),
                    ),
                    Text(
                      _getNpsCategoryLabel(intScore),
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: categoryColor),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),

            // Slider from 0 to 10
            Slider(
              value: score,
              min: 0,
              max: 10,
              divisions: 10,
              activeColor: categoryColor,
              onChanged: (val) => ref.read(npsScoreProvider.notifier).state = val,
            ),

            const SizedBox(height: 8),
            TextField(
              controller: _reasonController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'علت این امتیاز یا پیشنهاد شما برای بهبود (اختیاری)',
                border: OutlineInputBorder(),
                contentPadding: EdgeInsets.all(10),
              ),
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 16),

            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(),
                  child: const Text('انصراف'),
                ),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: () {
                    widget.onSubmit?.call(intScore, _reasonController.text);
                    Navigator.of(context).pop();
                  },
                  child: const Text('ارسال امتیاز'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
