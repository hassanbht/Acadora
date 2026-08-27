import 'package:flutter/material.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class TeacherEvaluationDialog extends StatefulWidget {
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
  State<TeacherEvaluationDialog> createState() => _TeacherEvaluationDialogState();
}

class _TeacherEvaluationDialogState extends State<TeacherEvaluationDialog> {
  int _mastery = 5;
  int _delivery = 5;
  int _ethics = 5;
  int _punctuality = 5;
  int _homework = 5;
  final TextEditingController _notesController = TextEditingController();

  @override
  void dispose() {
    _notesController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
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

            _buildRatingRow('تسلط علمی بر مباحث:', _mastery, (val) => setState(() => _mastery = val)),
            _buildRatingRow('نحوه بیان و انتقال مفاهیم:', _delivery, (val) => setState(() => _delivery = val)),
            _buildRatingRow('اخلاق و ارتباط با هنرجو:', _ethics, (val) => setState(() => _ethics = val)),
            _buildRatingRow('نظم و حضور به‌موقع:', _punctuality, (val) => setState(() => _punctuality = val)),
            _buildRatingRow('بررسی تکالیف و بازخورد:', _homework, (val) => setState(() => _homework = val)),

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
                    widget.onSubmit?.call(_mastery, _delivery, _ethics, _punctuality, _homework, _notesController.text);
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

class NpsSurveyDialog extends StatefulWidget {
  final String courseTitle;
  final Function(int score, String? reason)? onSubmit;

  const NpsSurveyDialog({
    super.key,
    required this.courseTitle,
    this.onSubmit,
  });

  @override
  State<NpsSurveyDialog> createState() => _NpsSurveyDialogState();
}

class _NpsSurveyDialogState extends State<NpsSurveyDialog> {
  double _score = 9;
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
    final intScore = _score.round();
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
              value: _score,
              min: 0,
              max: 10,
              divisions: 10,
              activeColor: categoryColor,
              onChanged: (val) => setState(() => _score = val),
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
