import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/document_export_service.dart';
import '../application/evaluations_controller.dart';
import '../data/evaluations_repository.dart';
import 'widgets/skill_radar_bar_widget.dart';

class StudentReportCardScreen extends ConsumerStatefulWidget {
  const StudentReportCardScreen({super.key});

  @override
  ConsumerState<StudentReportCardScreen> createState() =>
      _StudentReportCardScreenState();
}

class _StudentReportCardScreenState
    extends ConsumerState<StudentReportCardScreen> {
  final GlobalKey _reportCardKey = GlobalKey();

  void _openShareAndExportSheet(ReportCardModel card) {
    final verificationUrl = 'https://acadora.ir/verify/rc/${card.reportCardId}';
    final shareMessage = '''
کارنامه رسمی ارزیابی مهارتی و شایستگی هنرجو
آکادمی هنر، خلاقیت و فناوری 
هنرجو: ${card.studentName}
دوره: ${card.courseTitle} (${card.termJalali})
مدرس: ${card.instructorName}
رتبه و ارزیابی کل: ${card.overallGrade} (معدل مهارتی: ${card.gpaOutOf100} از ۱۰۰)
تاریخ ثبت: ${card.evalDateJalali}
'''
        .trim();

    DocumentExportService.showDocumentShareSheet(
      context: context,
      boundaryKey: _reportCardKey,
      title: 'کارنامه رسمی ارزیابی مهارتی',
      documentFileName:
          'ReportCard_${card.studentName.replaceAll(' ', '_')}_${card.reportCardId}',
      verificationUrl: verificationUrl,
      shareMessage: shareMessage,
      subject: 'کارنامه رسمی هنرجو ${card.studentName} - آکادمی ',
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(evaluationsControllerProvider);
    final theme = Theme.of(context);
    final card = state.selectedReportCard;

    return Scaffold(
      appBar: AppBar(
        title: const Text('کارنامه توصیفی و رشد مهارتی هنرجو'),
        actions: [
          IconButton(
            icon: const Icon(Icons.share_outlined),
            tooltip: 'اشتراک‌گذاری کارنامه',
            onPressed: () {
              if (card != null) {
                _openShareAndExportSheet(card);
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                      content:
                          Text('کارنامه‌ای جهت اشتراک‌گذاری انتخاب نشده است.')),
                );
              }
            },
          ),
        ],
      ),
      body: card == null
          ? const Center(child: CircularProgressIndicator())
          : SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  // Certificate / Report Card Frame with RepaintBoundary for high-res export
                  RepaintBoundary(
                    key: _reportCardKey,
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                            color: const Color(0xFFD97706).withOpacity(0.4),
                            width: 2),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.08),
                            blurRadius: 18,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          // Golden Header Banner
                          Container(
                            padding: const EdgeInsets.symmetric(
                                vertical: 20, horizontal: 16),
                            decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                colors: [
                                  Color(0xFF92400E),
                                  Color(0xFFD97706),
                                  Color(0xFFF59E0B)
                                ],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.vertical(
                                  top: Radius.circular(22)),
                            ),
                            child: Column(
                              children: [
                                const Icon(Icons.workspace_premium,
                                    size: 48, color: Colors.white),
                                const SizedBox(height: 8),
                                const Text(
                                  'کارنامه رسمی ارزیابی مهارتی و شایستگی',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${card.studentName} • ${card.termJalali}',
                                  style: const TextStyle(
                                      color: Colors.white70, fontSize: 13),
                                ),
                              ],
                            ),
                          ),

                          Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // Overall Grade Highlight
                                Container(
                                  padding: const EdgeInsets.all(14),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFEF3C7),
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                        color: const Color(0xFFF59E0B)
                                            .withOpacity(0.4)),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.stars_rounded,
                                          color: Color(0xFFD97706), size: 28),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            const Text(
                                                'ارزیابی و رتبه کلی ترم:',
                                                style: TextStyle(
                                                    fontSize: 11,
                                                    color: Colors.black87)),
                                            Text(
                                              card.overallGrade,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14,
                                                color: Color(0xFF92400E),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Text(
                                        'تاریخ: ${card.evalDateJalali}',
                                        style: TextStyle(
                                            fontSize: 10,
                                            color: Colors.grey.shade700),
                                      ),
                                    ],
                                  ),
                                ),

                                const SizedBox(height: 16),

                                Text('دوره: ${card.courseTitle}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13)),
                                const SizedBox(height: 4),
                                Text('استاد ارزیاب: ${card.instructorName}',
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey.shade700)),

                                const Divider(height: 24),

                                // Skills Breakdown
                                const Text(
                                  'تفکیک ارزیابی مهارت‌های ۵ گانه:',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: Color(0xFF0D9488)),
                                ),
                                const SizedBox(height: 14),

                                ...card.skills.map((skill) =>
                                    SkillRadarBarWidget(skill: skill)),

                                const Divider(height: 20),

                                // Teacher Qualitative Feedback
                                const Text(
                                  'توضیحات و راهکارهای ارتقای استاد:',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13,
                                      color: Color(0xFF0D9488)),
                                ),
                                const SizedBox(height: 8),
                                Container(
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade50,
                                    borderRadius: BorderRadius.circular(12),
                                    border:
                                        Border.all(color: Colors.grey.shade200),
                                  ),
                                  child: Text(
                                    card.overallFeedback,
                                    style: TextStyle(
                                        fontSize: 12,
                                        height: 1.5,
                                        color: Colors.grey.shade800),
                                  ),
                                ),

                                const SizedBox(height: 16),

                                // Digital Verification Seal
                                Row(
                                  mainAxisAlignment:
                                      MainAxisAlignment.spaceBetween,
                                  children: [
                                    Row(
                                      children: [
                                        const Icon(Icons.verified,
                                            size: 16, color: Color(0xFF10B981)),
                                        const SizedBox(width: 6),
                                        const Text(
                                          'مهر اصالت دیجیتال آکادمی',
                                          style: TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFF10B981)),
                                        ),
                                      ],
                                    ),
                                    Text(
                                      card.teacherSignatureSeal,
                                      style: TextStyle(
                                          fontSize: 8,
                                          fontFamily: 'monospace',
                                          color: Colors.grey.shade500),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),

                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => _openShareAndExportSheet(card),
                      icon: const Icon(Icons.picture_as_pdf_outlined, size: 18),
                      label: const Text('چاپ و دریافت گواهی سطح (PDF)'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0D9488),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
