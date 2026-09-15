import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:file_picker/file_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import '../application/online_classroom_controller.dart';
import '../data/online_classroom_repository.dart';
import '../../../../core/jalali_utils.dart';
import '../../../../core/widgets/rich_text_viewer.dart';

class AssignmentSubmissionScreen extends ConsumerWidget {
  const AssignmentSubmissionScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(onlineClassroomControllerProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('کارتابل تکالیف و پروژه‌ها'),
        elevation: 1,
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: state.assignments.length,
        itemBuilder: (context, index) {
          final asg = state.assignments[index];
          final hasGrade = asg.score != null;

          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
                          asg.title,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: asg.isSubmitted ? Colors.green.shade50 : Colors.amber.shade50,
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: asg.isSubmitted ? Colors.green.shade300 : Colors.amber.shade300,
                          ),
                        ),
                        child: Text(
                          asg.isSubmitted ? 'تحویل داده شده' : 'در انتظار ارسال',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: asg.isSubmitted ? Colors.green.shade900 : Colors.amber.shade900,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'مهلت تحویل: ${asg.dueDate}',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),

                  if (asg.description != null && asg.description!.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Container(
                      width: double.infinity,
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
                            children: const [
                              Icon(Icons.format_list_bulleted,
                                  size: 16, color: Color(0xFF0D9488)),
                              SizedBox(width: 6),
                              Text('شرح و انتظارات استاد:',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 12,
                                      color: Color(0xFF0F766E))),
                            ],
                          ),
                          const SizedBox(height: 8),
                          AppRichTextViewer(
                            content: asg.description,
                          ),
                        ],
                      ),
                    ),
                  ],

                  // Teacher's Attachment File Section
                  if (asg.attachmentFileName != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0D9488).withOpacity(0.06),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFF0D9488).withOpacity(0.2)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0xFF0D9488).withOpacity(0.12),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Icon(Icons.description, color: Color(0xFF0D9488), size: 20),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'فایل راهنما و پیوست تمرین:',
                                  style: TextStyle(fontSize: 10, color: Colors.grey),
                                ),
                                Text(
                                  asg.attachmentFileName!,
                                  style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF0F766E)),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ],
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: () async {
                              final res = await ref
                                  .read(onlineClassroomControllerProvider.notifier)
                                  .downloadAttachment(asg.assignmentId);
                              final fileUrl = asg.attachmentUrl ?? (res.isSuccess ? res.value : null);
                              if (fileUrl != null && fileUrl.isNotEmpty) {
                                final uri = Uri.tryParse(fileUrl);
                                if (uri != null) {
                                  try {
                                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                                  } catch (_) {}
                                }
                              }
                              if (context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('دریافت فایل «${asg.attachmentFileName}» آغاز شد.'),
                                    backgroundColor: const Color(0xFF0D9488),
                                  ),
                                );
                              }
                            },
                            icon: const Icon(Icons.download, size: 16),
                            label: const Text('دانلود پیوست', style: TextStyle(fontSize: 11)),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF0D9488),
                              side: const BorderSide(color: Color(0xFF0D9488)),
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  if (hasGrade) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.primary.withOpacity(0.08),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: theme.colorScheme.primary.withOpacity(0.2)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.stars, color: Colors.amber, size: 20),
                              const SizedBox(width: 6),
                              Text(
                                'نمره کسب‌شده: ${JalaliUtils.toPersianDigits(asg.score.toString())} از ۱۰۰',
                                style: TextStyle(fontWeight: FontWeight.bold, color: theme.colorScheme.primary, fontSize: 13),
                              ),
                            ],
                          ),
                          if (asg.teacherFeedback != null) ...[
                            const SizedBox(height: 6),
                            Text(
                              'بازخورد استاد: ${asg.teacherFeedback}',
                              style: const TextStyle(fontSize: 12, color: Colors.black87),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],

                  const Divider(height: 20),

                  if (!asg.isSubmitted)
                    ElevatedButton.icon(
                      onPressed: () {
                        _showSubmitFileDialog(context, ref, asg.assignmentId);
                      },
                      icon: const Icon(Icons.upload_file, size: 18),
                      label: const Text('ارسال فایل تکلیف و پروژه'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: theme.colorScheme.primary,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    )
                  else ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.green.shade200),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.check_circle, color: Colors.green, size: 18),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'فایل ارسالی: ${asg.submittedFileName ?? "تمرین_پروژه_v1.png"}',
                                  style: const TextStyle(fontSize: 12, color: Colors.green, fontWeight: FontWeight.bold),
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              IconButton(
                                icon: const Icon(Icons.file_download, color: Colors.green, size: 20),
                                tooltip: 'دانلود فایل ارسالی شما',
                                onPressed: () {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('دریافت نسخه ارسالی «${asg.submittedFileName}» انجام شد.'),
                                      backgroundColor: Colors.green.shade700,
                                    ),
                                  );
                                },
                              ),
                            ],
                          ),
                          if (asg.submittedNotes != null && asg.submittedNotes!.isNotEmpty) ...[
                            const SizedBox(height: 6),
                            Text(
                              'پیام شما: ${asg.submittedNotes}',
                              style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                            ),
                          ],
                        ],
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

  void _showSubmitFileDialog(BuildContext context, WidgetRef ref, String assignmentId) {
    final fileNameCtrl = TextEditingController(text: 'my_assignment_solution_v1.png');
    final notesCtrl = TextEditingController();
    bool isSubmitting = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
              title: const Row(
                children: [
                  Icon(Icons.upload_file, color: Color(0xFF0D9488)),
                  SizedBox(width: 8),
                  Text('بارگذاری و ارسال فایل تمرین', style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('انتخاب فایل پاسخ یا پروژه:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    OutlinedButton.icon(
                      onPressed: isSubmitting
                          ? null
                          : () async {
                              try {
                                final result = await FilePicker.pickFiles(withData: true);
                                if (result != null && result.files.isNotEmpty) {
                                  final picked = result.files.first;
                                  setDialogState(() {
                                    fileNameCtrl.text = picked.name;
                                  });
                                }
                              } catch (_) {}
                            },
                      icon: const Icon(Icons.attach_file, size: 18),
                      label: const Text('انتخاب فایل از دستگاه'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: const Color(0xFF0D9488),
                        side: const BorderSide(color: Color(0xFF0D9488)),
                        minimumSize: const Size.fromHeight(40),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                    const SizedBox(height: 10),
                    const Text('نام فایل:', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: fileNameCtrl,
                      enabled: !isSubmitting,
                      decoration: InputDecoration(
                        hintText: 'نام فایل همراه با پسوند (png, psd, zip, pdf)...',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    const Text('یادداشت یا توضیحات برای استاد (اختیاری):', style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 6),
                    TextField(
                      controller: notesCtrl,
                      enabled: !isSubmitting,
                      maxLines: 2,
                      decoration: InputDecoration(
                        hintText: 'توضیحات در مورد لایه‌ها، ابزارها یا روند کار...',
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: isSubmitting ? null : () => Navigator.pop(dialogCtx),
                  child: const Text('انصراف'),
                ),
                ElevatedButton.icon(
                  onPressed: isSubmitting
                      ? null
                      : () async {
                          setDialogState(() {
                            isSubmitting = true;
                          });

                          try {
                            final fileName = fileNameCtrl.text.trim().isEmpty ? 'solution.png' : fileNameCtrl.text.trim();
                            final notes = notesCtrl.text.trim().isNotEmpty ? notesCtrl.text.trim() : null;

                            await ref
                                .read(onlineClassroomControllerProvider.notifier)
                                .submitAssignment(assignmentId, fileName, notes: notes);

                            if (dialogCtx.mounted) {
                              Navigator.pop(dialogCtx);
                            }
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('تمرین «$fileName» با موفقیت برای استاد ارسال گردید.'),
                                  backgroundColor: const Color(0xFF0D9488),
                                ),
                              );
                            }
                          } finally {
                            if (dialogCtx.mounted) {
                              setDialogState(() {
                                isSubmitting = false;
                              });
                            }
                          }
                        },
                  icon: isSubmitting
                      ? const SizedBox(
                          width: 14,
                          height: 14,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : const Icon(Icons.send, size: 16),
                  label: Text(isSubmitting ? 'در حال آپلود و ارسال...' : 'تایید و ارسال نهایی'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: isSubmitting ? Colors.grey.shade400 : const Color(0xFF0D9488),
                    foregroundColor: Colors.white,
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}
