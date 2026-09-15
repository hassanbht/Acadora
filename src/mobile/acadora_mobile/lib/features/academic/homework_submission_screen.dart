import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';
import '../../core/widgets/rich_text_viewer.dart';

List<HomeworkItemModel> get _defaultHomeworks => [
  HomeworkItemModel(
    id: 'hw-1',
    title: 'طراحی کاراکتر فانتزی با سایه‌زنی ملایم',
    description: 'یک کاراکتر حیوان دلخواه را با رعایت نسبت‌های آناتومی کارتونی در فتوشاپ طراحی کنید و لایه‌های رنگ و سایه را جدا بگذارید.',
    dueDate: DateTime.now().add(const Duration(days: 4)),
    attachmentUrl: 'https://storage.acadora.ir/assignments/character_model_sheet_guide.pdf',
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

final homeworkListProvider = StateProvider.autoDispose<List<HomeworkItemModel>>((ref) => _defaultHomeworks);
final homeworkDialogSubmittingProvider = StateProvider.autoDispose<bool>((ref) => false);
final homeworkDialogFileProvider = StateProvider.autoDispose<String?>((ref) => null);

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

class HomeworkSubmissionScreen extends ConsumerStatefulWidget {
  final List<HomeworkItemModel>? sampleHomeworks;
  final Function(String homeworkId, String notes, String? filePath)? onSubmit;

  const HomeworkSubmissionScreen({
    super.key,
    this.sampleHomeworks,
    this.onSubmit,
  });

  @override
  ConsumerState<HomeworkSubmissionScreen> createState() => _HomeworkSubmissionScreenState();
}

class _HomeworkSubmissionScreenState extends ConsumerState<HomeworkSubmissionScreen> {
  @override
  void initState() {
    super.initState();
    if (widget.sampleHomeworks != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ref.read(homeworkListProvider.notifier).state = widget.sampleHomeworks!;
      });
    }
  }

  void _showSubmitDialog(HomeworkItemModel hw) {
    final notesCtrl = TextEditingController();
    ref.read(homeworkDialogSubmittingProvider.notifier).state = false;
    ref.read(homeworkDialogFileProvider.notifier).state = null;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Consumer(
        builder: (ctx, ref, _) {
          final isSubmitting = ref.watch(homeworkDialogSubmittingProvider);
          final selectedFileName = ref.watch(homeworkDialogFileProvider);

          return AlertDialog(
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
                        : () async {
                            try {
                              final result = await FilePicker.pickFiles(withData: true);
                              if (result != null && result.files.isNotEmpty) {
                                final file = result.files.first;
                                final sizeMb = (file.size / (1024 * 1024)).toStringAsFixed(1);
                                ref.read(homeworkDialogFileProvider.notifier).state =
                                    '${file.name} ($sizeMb MB)';
                              }
                            } catch (_) {}
                          },
                    icon: const Icon(Icons.attach_file),
                    label: Text(selectedFileName ?? 'انتخاب فایل تمرین از دستگاه (PSD, PNG, PDF)'),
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
                        ref.read(homeworkDialogSubmittingProvider.notifier).state = true;

                        // Simulated network upload latency
                        await Future.delayed(const Duration(milliseconds: 600));

                        widget.onSubmit?.call(hw.id, notesCtrl.text, selectedFileName);
                        final list = List<HomeworkItemModel>.from(ref.read(homeworkListProvider));
                        final idx = list.indexWhere((h) => h.id == hw.id);
                        if (idx >= 0) {
                          list[idx] = HomeworkItemModel(
                            id: hw.id,
                            title: hw.title,
                            description: hw.description,
                            dueDate: hw.dueDate,
                            maxScore: hw.maxScore,
                            isSubmitted: true,
                          );
                          ref.read(homeworkListProvider.notifier).state = list;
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
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final homeworks = ref.watch(homeworkListProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('تکالیف و پروژه‌های کلاسی'),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: homeworks.length,
        itemBuilder: (context, index) {
          final hw = homeworks[index];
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
                          hw.isSubmitted
                              ? 'ارسال شده ✅'
                              : (isOverdue ? 'مهلت منقضی شده ⚠️' : 'در حال انجام ⏳'),
                          style: TextStyle(
                            color: hw.isSubmitted
                                ? AcadoraTheme.successColor
                                : (isOverdue ? AcadoraTheme.errorColor : AcadoraTheme.accent),
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  AppRichTextViewer(
                    content: hw.description,
                  ),
                  if (hw.attachmentUrl != null && hw.attachmentUrl!.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: AcadoraTheme.primary.withAlpha(15),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.attachment, size: 16, color: AcadoraTheme.primary),
                          const SizedBox(width: 6),
                          const Expanded(
                            child: Text(
                              'فایل پیوست و راهنمای تمرین',
                              style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AcadoraTheme.primary),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: () async {
                              final uri = Uri.tryParse(hw.attachmentUrl!);
                              if (uri != null) {
                                try {
                                  await launchUrl(uri, mode: LaunchMode.externalApplication);
                                } catch (_) {}
                              }
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(
                                    content: Text('دریافت فایل پیوست آغاز شد.'),
                                    backgroundColor: AcadoraTheme.primary,
                                  ),
                                );
                              }
                            },
                            icon: const Icon(Icons.download, size: 14),
                            label: const Text('دانلود', style: TextStyle(fontSize: 11)),
                            style: TextButton.styleFrom(
                              foregroundColor: AcadoraTheme.primary,
                              visualDensity: VisualDensity.compact,
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Icon(Icons.calendar_month, size: 14, color: Colors.grey[600]),
                      const SizedBox(width: 4),
                      Text(
                        'مهلت تحویل: ${JalaliUtils.toPersianDigits(JalaliUtils.formatJalali(hw.dueDate))}',
                        style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                      ),
                      const Spacer(),
                      Text(
                        'بارم: ${JalaliUtils.toPersianDigits(hw.maxScore.toString())} نمره',
                        style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  if (hw.isSubmitted) ...[
                    const Divider(height: 24),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: AcadoraTheme.primary.withAlpha(15),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.rate_review, size: 16, color: AcadoraTheme.primary),
                              const SizedBox(width: 6),
                              const Text('ارزیابی و بازخورد استاد:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                              const Spacer(),
                              if (hw.score != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: AcadoraTheme.primary,
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    '${JalaliUtils.toPersianDigits(hw.score.toString())} / ۱۰۰',
                                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
                                  ),
                                ),
                            ],
                          ),
                          if (hw.teacherFeedback != null) ...[
                            const SizedBox(height: 6),
                            Text(hw.teacherFeedback!, style: const TextStyle(fontSize: 12, color: Colors.black87)),
                          ],
                          if (hw.stickerName != null) ...[
                            const SizedBox(height: 6),
                            Text('نشان تشویقی: ${hw.stickerName!}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AcadoraTheme.secondary)),
                          ],
                        ],
                      ),
                    ),
                  ],
                  if (!hw.isSubmitted) ...[
                    const SizedBox(height: 12),
                    ElevatedButton.icon(
                      onPressed: () => _showSubmitDialog(hw),
                      icon: const Icon(Icons.upload_file),
                      label: const Text('آپلود و ارسال فایل تمرین'),
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size.fromHeight(40),
                      ),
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
