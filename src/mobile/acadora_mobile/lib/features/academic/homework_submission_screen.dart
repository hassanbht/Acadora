import 'package:flutter/material.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class HomeworkItemModel {
  final String id;
  final String title;
  final String description;
  final DateTime dueDate;
  final int maxScore;
  final String? attachmentUrl;
  final bool isSubmitted;
  final int? score;
  final String? teacherFeedback;
  final String? stickerName;

  HomeworkItemModel({
    required this.id,
    required this.title,
    required this.description,
    required this.dueDate,
    this.maxScore = 100,
    this.attachmentUrl,
    this.isSubmitted = false,
    this.score,
    this.teacherFeedback,
    this.stickerName,
  });
}

class HomeworkSubmissionScreen extends StatefulWidget {
  final List<HomeworkItemModel>? sampleHomeworks;
  final Function(String homeworkId, String notes, String? filePath)? onSubmit;

  const HomeworkSubmissionScreen({
    super.key,
    this.sampleHomeworks,
    this.onSubmit,
  });

  @override
  State<HomeworkSubmissionScreen> createState() => _HomeworkSubmissionScreenState();
}

class _HomeworkSubmissionScreenState extends State<HomeworkSubmissionScreen> {
  late List<HomeworkItemModel> _homeworks;

  @override
  void initState() {
    super.initState();
    _homeworks = widget.sampleHomeworks ?? [
      HomeworkItemModel(
        id: 'hw-1',
        title: 'طراحی کاراکتر فانتزی با سایه‌زنی ملایم',
        description: 'یک کاراکتر حیوان دلخواه را با رعایت نسبت‌های آناتومی کارتونی در فتوشاپ طراحی کنید و لایه‌های رنگ و سایه را جدا بگذارید.',
        dueDate: DateTime.now().add(const Duration(days: 4)),
        isSubmitted: false,
      ),
      HomeworkItemModel(
        id: 'hw-2',
        title: 'استوری‌بورد انیمیشن ۳۰ ثانیه‌ای',
        description: 'طراحی ۶ فریم کلیدی از داستان نجات جوجه گمشده در جنگل.',
        dueDate: DateTime.now().subtract(const Duration(days: 3)),
        isSubmitted: true,
        score: 95,
        teacherFeedback: 'آفرین آرتین عزیز، زاویه دوربین در فریم ۳ و ۵ فوق‌العاده خلاقانه و جذاب بود.',
        stickerName: 'هنرمند برتر 🌟',
      ),
    ];
  }

  void _showSubmitDialog(HomeworkItemModel hw) {
    final notesCtrl = TextEditingController();
    String? selectedFileName;

    bool isSubmitting = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: Text('ارسال تمرین: ${hw.title}'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'مهلت تحویل: ${JalaliUtils.toPersianDigits(JalaliUtils.formatJalali(hw.dueDate))}',
                  style: const TextStyle(fontSize: 12, color: Colors.grey),
                ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: isSubmitting
                      ? null
                      : () {
                          setDialogState(() {
                            selectedFileName = 'artin_character_v2.psd (4.8 MB)';
                          });
                        },
                  icon: const Icon(Icons.attach_file),
                  label: Text(selectedFileName ?? 'انتخاب فایل تمرین (PSD, PNG, PDF)'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: notesCtrl,
                  enabled: !isSubmitting,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'توضیحات شما برای استاد (اختیاری)',
                    border: OutlineInputBorder(),
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: isSubmitting ? null : () => Navigator.pop(ctx),
              child: const Text('انصراف'),
            ),
            ElevatedButton(
              onPressed: isSubmitting
                  ? null
                  : () async {
                      setDialogState(() {
                        isSubmitting = true;
                      });

                      // Simulated network upload latency
                      await Future.delayed(const Duration(milliseconds: 600));

                      widget.onSubmit?.call(hw.id, notesCtrl.text, selectedFileName);
                      if (mounted) {
                        setState(() {
                          final idx = _homeworks.indexWhere((h) => h.id == hw.id);
                          if (idx >= 0) {
                            _homeworks[idx] = HomeworkItemModel(
                              id: hw.id,
                              title: hw.title,
                              description: hw.description,
                              dueDate: hw.dueDate,
                              maxScore: hw.maxScore,
                              isSubmitted: true,
                            );
                          }
                        });
                      }

                      if (ctx.mounted) {
                        Navigator.pop(ctx);
                      }
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text('تمرین «${hw.title}» با موفقیت برای استاد ارسال شد.'),
                            backgroundColor: AcadoraTheme.successColor,
                          ),
                        );
                      }
                    },
              child: isSubmitting
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                    )
                  : const Text('ارسال تمرین'),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('تکالیف و پروژه‌های کلاسی'),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _homeworks.length,
        itemBuilder: (context, index) {
          final hw = _homeworks[index];
          final isOverdue = DateTime.now().isAfter(hw.dueDate) && !hw.isSubmitted;

          return Card(
            margin: const EdgeInsets.only(bottom: 16),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: BorderSide(
                color: hw.isSubmitted
                    ? AcadoraTheme.successColor.withAlpha(80)
                    : (isOverdue ? AcadoraTheme.errorColor : AcadoraTheme.primary.withAlpha(80)),
                width: 1.5,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          hw.title,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: hw.isSubmitted
                              ? AcadoraTheme.successColor.withAlpha(25)
                              : (isOverdue ? AcadoraTheme.errorColor.withAlpha(25) : AcadoraTheme.accent.withAlpha(25)),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          hw.isSubmitted ? 'تحویل داده شده' : (isOverdue ? 'مهلت گذشته' : 'در حال انجام'),
                          style: TextStyle(
                            color: hw.isSubmitted ? AcadoraTheme.successColor : (isOverdue ? AcadoraTheme.errorColor : AcadoraTheme.accent),
                            fontWeight: FontWeight.bold,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(hw.description, style: TextStyle(color: Colors.grey[800], fontSize: 13, height: 1.4)),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Icon(Icons.schedule, size: 16, color: isOverdue ? AcadoraTheme.errorColor : Colors.grey),
                      const SizedBox(width: 4),
                      Text(
                        'مهلت ارسال: ${JalaliUtils.toPersianDigits(JalaliUtils.formatJalali(hw.dueDate))}',
                        style: TextStyle(fontSize: 12, color: isOverdue ? AcadoraTheme.errorColor : Colors.grey[700]),
                      ),
                    ],
                  ),
                  if (hw.isSubmitted && hw.score != null) ...[
                    const Divider(height: 24),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AcadoraTheme.successColor.withAlpha(15),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AcadoraTheme.successColor.withAlpha(60)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                'نمره استاد: ${JalaliUtils.toPersianDigits(hw.score.toString())} از ${JalaliUtils.toPersianDigits(hw.maxScore.toString())}',
                                style: const TextStyle(fontWeight: FontWeight.bold, color: AcadoraTheme.successColor, fontSize: 13),
                              ),
                              if (hw.stickerName != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: AcadoraTheme.accent.withAlpha(30),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Text(
                                    hw.stickerName!,
                                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AcadoraTheme.accent),
                                  ),
                                ),
                            ],
                          ),
                          if (hw.teacherFeedback != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              'بازخورد: ${hw.teacherFeedback}',
                              style: TextStyle(fontSize: 12, color: Colors.grey[800]),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                  if (!hw.isSubmitted) ...[
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: () => _showSubmitDialog(hw),
                      icon: const Icon(Icons.cloud_upload_outlined, size: 18),
                      label: const Text('آپلود و ارسال فایل تمرین'),
                      style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(40)),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
