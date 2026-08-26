import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../application/online_classroom_controller.dart';
import '../data/online_classroom_repository.dart';
import '../../../../core/jalali_utils.dart';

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
                  else
                    Row(
                      children: [
                        const Icon(Icons.check, color: Colors.green, size: 18),
                        const SizedBox(width: 6),
                        Text(
                          'فایل ارسالی: ${asg.submittedFileName ?? "تمرین_پروژه_v1.png"}',
                          style: const TextStyle(fontSize: 12, color: Colors.green, fontWeight: FontWeight.w600),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  void _showSubmitFileDialog(BuildContext context, WidgetRef ref, String assignmentId) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('بارگذاری فایل تمرین'),
          content: const Text('فایل تمرین طراحی دیجیتال (character_project_final.png) جهت ارسال به استاد انتخاب شد.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('انصراف')),
            ElevatedButton(
              onPressed: () async {
                await ref
                    .read(onlineClassroomControllerProvider.notifier)
                    .submitAssignment(assignmentId, 'character_project_final.png');
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('تمرین با موفقیت برای استاد ارسال گردید')),
                );
              },
              child: const Text('تایید و ارسال'),
            ),
          ],
        );
      },
    );
  }
}
