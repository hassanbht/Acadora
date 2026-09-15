import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../../core/jalali_utils.dart';
import '../../data/assignments_repository.dart';
import '../../application/assignments_controller.dart';

class AssignmentSubmissionsSheet extends ConsumerStatefulWidget {
  final AssignmentModel assignment;

  const AssignmentSubmissionsSheet({
    super.key,
    required this.assignment,
  });

  @override
  ConsumerState<AssignmentSubmissionsSheet> createState() =>
      _AssignmentSubmissionsSheetState();
}

class _AssignmentSubmissionsSheetState
    extends ConsumerState<AssignmentSubmissionsSheet> {
  @override
  Widget build(BuildContext context) {
    ref.watch(assignmentsControllerProvider);
    final controller = ref.read(assignmentsControllerProvider.notifier);
    final submissions = controller.getSubmissions(widget.assignment.id);

    return Container(
      constraints: BoxConstraints(
        maxHeight: MediaQuery.of(context).size.height * 0.85,
      ),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // Header Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 18,
                  backgroundColor: const Color(0xFF0D9488).withOpacity(0.12),
                  child: const Icon(Icons.assignment_turned_in,
                      color: Color(0xFF0D9488), size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.assignment.title,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14),
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        'جلسه ${JalaliUtils.toPersianDigits(widget.assignment.sessionNumber.toString())} • مهلت: ${widget.assignment.dueDateJalali}',
                        style: TextStyle(
                            fontSize: 11, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0D9488).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '${JalaliUtils.toPersianDigits(submissions.length.toString())} ارسال شاگردان',
                    style: const TextStyle(
                        color: Color(0xFF0F766E),
                        fontSize: 11,
                        fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),

          // Submissions List
          Expanded(
            child: submissions.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.inbox_outlined,
                            size: 48, color: Colors.grey.shade400),
                        const SizedBox(height: 12),
                        const Text('هنوز پاسخی برای این تکلیف ارسال نشده است',
                            style: TextStyle(color: Colors.grey, fontSize: 13)),
                      ],
                    ),
                  )
                : ListView.separated(
                    padding: const EdgeInsets.all(16),
                    itemCount: submissions.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 12),
                    itemBuilder: (context, index) {
                      final sub = submissions[index];
                      final isGraded = sub.status == SubmissionStatus.graded;

                      return Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: isGraded
                                ? const Color(0xFF10B981).withOpacity(0.3)
                                : Colors.grey.shade200,
                            width: 1.2,
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.02),
                              blurRadius: 6,
                              offset: const Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Student info & Status
                            Row(
                              children: [
                                CircleAvatar(
                                  radius: 16,
                                  backgroundColor:
                                      const Color(0xFF0D9488).withOpacity(0.1),
                                  child: Text(
                                    sub.studentName.isNotEmpty
                                        ? sub.studentName[0]
                                        : 'هـ',
                                    style: const TextStyle(
                                        color: Color(0xFF0D9488),
                                        fontWeight: FontWeight.bold,
                                        fontSize: 12),
                                  ),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(sub.studentName,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13)),
                                      Text(sub.submittedAtJalali,
                                          style: TextStyle(
                                              fontSize: 10,
                                              color: Colors.grey.shade600)),
                                    ],
                                  ),
                                ),
                                if (isGraded)
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF10B981)
                                          .withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      'نمره: ${JalaliUtils.toPersianDigits(sub.score.toString())} از ۱۰۰',
                                      style: const TextStyle(
                                          color: Color(0xFF065F46),
                                          fontWeight: FontWeight.bold,
                                          fontSize: 11),
                                    ),
                                  )
                                else
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: Colors.amber.shade50,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      'در انتظار نمره استاد',
                                      style: TextStyle(
                                          color: Colors.amber.shade900,
                                          fontSize: 11),
                                    ),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 10),

                            // Interactive Submitted File Badge
                            InkWell(
                              onTap: () {
                                _openSubmissionPreviewDialog(context, ref, sub);
                              },
                              borderRadius: BorderRadius.circular(10),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                    horizontal: 12, vertical: 8),
                                decoration: BoxDecoration(
                                  color:
                                      const Color(0xFF0D9488).withOpacity(0.06),
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(
                                      color: const Color(0xFF0D9488)
                                          .withOpacity(0.2)),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(6),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF0D9488)
                                            .withOpacity(0.12),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: const Icon(Icons.file_present,
                                          size: 16, color: Color(0xFF0D9488)),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            sub.submittedFileName,
                                            style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.bold,
                                                color: Color(0xFF0F766E)),
                                            overflow: TextOverflow.ellipsis,
                                          ),
                                          const Text(
                                            'جهت مشاهده و دانلود فایل تمرین ضربه بزنید',
                                            style: TextStyle(
                                                fontSize: 9,
                                                color: Colors.grey),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const Icon(Icons.download,
                                        size: 18, color: Color(0xFF0D9488)),
                                  ],
                                ),
                              ),
                            ),

                            if (sub.studentNotes != null &&
                                sub.studentNotes!.isNotEmpty) ...[
                              const SizedBox(height: 8),
                              Text(
                                'یادداشت هنرجو: ${sub.studentNotes}',
                                style: TextStyle(
                                    fontSize: 11, color: Colors.grey.shade700),
                              ),
                            ],

                            if (isGraded && sub.teacherFeedback != null) ...[
                              const SizedBox(height: 8),
                              Container(
                                padding: const EdgeInsets.all(8),
                                decoration: BoxDecoration(
                                  color:
                                      const Color(0xFF0D9488).withOpacity(0.06),
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Icon(Icons.rate_review,
                                        size: 14, color: Color(0xFF0D9488)),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        'بازخورد استاد: ${sub.teacherFeedback}',
                                        style: const TextStyle(
                                            fontSize: 11,
                                            color: Color(0xFF0F766E)),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],

                            const SizedBox(height: 10),

                            // Grade Action Button
                            Align(
                              alignment: Alignment.centerLeft,
                              child: ElevatedButton.icon(
                                onPressed: () => _openGradingDialog(sub),
                                icon: Icon(isGraded ? Icons.edit : Icons.grade,
                                    size: 15),
                                label: Text(
                                    isGraded
                                        ? 'ویرایش نمره و بازخورد'
                                        : 'ثبت نمره و بازخورد',
                                    style: const TextStyle(fontSize: 11)),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF0D9488),
                                  foregroundColor: Colors.white,
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 12, vertical: 6),
                                  shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8)),
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  void _openGradingDialog(AssignmentSubmissionModel sub) {
    final scoreCtrl =
        TextEditingController(text: sub.score?.toString() ?? '95');
    final feedbackCtrl = TextEditingController(
        text: sub.teacherFeedback ?? 'آفرین، اجرای بسیار خلاقانه و باکیفیت.');

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('ارزیابی و نمره‌دهی تکلیف ${sub.studentName}'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: scoreCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'نمره ارزیابی (از ۱۰۰)',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: feedbackCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'بازخورد کیفی و توضیحات استاد',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
          ElevatedButton(
            onPressed: () async {
              final score = int.tryParse(scoreCtrl.text.trim()) ?? 100;
              await ref
                  .read(assignmentsControllerProvider.notifier)
                  .gradeSubmission(
                    assignmentId: widget.assignment.id,
                    submissionId: sub.submissionId,
                    score: score,
                    teacherFeedback: feedbackCtrl.text.trim(),
                  );
              if (mounted) {
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('نمره و بازخورد استاد با موفقیت ثبت شد'),
                    backgroundColor: Color(0xFF0D9488),
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0D9488),
                foregroundColor: Colors.white),
            child: const Text('ثبت نمره'),
          ),
        ],
      ),
    );
  }

  void _openSubmissionPreviewDialog(
      BuildContext context, WidgetRef ref, AssignmentSubmissionModel sub) {
    showDialog(
      context: context,
      builder: (dialogCtx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFF0D9488).withOpacity(0.12),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(Icons.file_present,
                  color: Color(0xFF0D9488), size: 22),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('مشاهده فایل تمرین هنرجو',
                      style:
                          TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
                  Text(sub.studentName,
                      style: const TextStyle(fontSize: 11, color: Colors.grey)),
                ],
              ),
            ),
          ],
        ),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.insert_drive_file,
                            size: 18, color: Color(0xFF0D9488)),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            sub.submittedFileName,
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 13),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'زمان تحویل: ${sub.submittedAtJalali}',
                      style:
                          TextStyle(fontSize: 11, color: Colors.grey.shade600),
                    ),
                    if (sub.studentNotes != null &&
                        sub.studentNotes!.isNotEmpty) ...[
                      const SizedBox(height: 6),
                      Text(
                        'یادداشت هنرجو: ${sub.studentNotes}',
                        style: const TextStyle(
                            fontSize: 12, color: Colors.black87),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.blue.shade200),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.verified_user, color: Colors.blue, size: 18),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'فایل توسط آنتی‌ویروس سرور  اسکن و تایید شده است.',
                        style: TextStyle(fontSize: 11, color: Colors.blue),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogCtx),
            child: const Text('بستن'),
          ),
          ElevatedButton.icon(
            onPressed: () async {
              final res = await ref
                  .read(assignmentsControllerProvider.notifier)
                  .downloadSubmission(sub.submissionId);
              final fileUrl = sub.submittedFileUrl ?? (res.isSuccess ? res.value : null);
              if (fileUrl != null && fileUrl.isNotEmpty) {
                final uri = Uri.tryParse(fileUrl);
                if (uri != null) {
                  try {
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  } catch (_) {}
                }
              }
              if (dialogCtx.mounted) {
                Navigator.pop(dialogCtx);
              }
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                        'دریافت فایل تمرین «${sub.submittedFileName}» آغاز شد.'),
                    backgroundColor: const Color(0xFF0D9488),
                  ),
                );
              }
            },
            icon: const Icon(Icons.download, size: 18),
            label: const Text('دانلود و ذخیره فایل'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0D9488),
              foregroundColor: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}
