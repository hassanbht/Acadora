import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/services/document_export_service.dart';
import '../application/evaluations_controller.dart';
import '../data/evaluations_repository.dart';
import 'widgets/skill_radar_bar_widget.dart';

class StudentReportCardScreen extends ConsumerStatefulWidget {
  final String? studentId;
  final String? classId;

  const StudentReportCardScreen({super.key, this.studentId, this.classId});

  @override
  ConsumerState<StudentReportCardScreen> createState() =>
      _StudentReportCardScreenState();
}

class _StudentReportCardScreenState
    extends ConsumerState<StudentReportCardScreen> {
  final GlobalKey _reportCardKey = GlobalKey();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(evaluationsControllerProvider.notifier).loadAllReportCards(
            studentId: widget.studentId,
            classId: widget.classId,
          );
    });
  }

  @override
  void didUpdateWidget(covariant StudentReportCardScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.studentId != widget.studentId ||
        oldWidget.classId != widget.classId) {
      ref.read(evaluationsControllerProvider.notifier).loadAllReportCards(
            studentId: widget.studentId,
            classId: widget.classId,
          );
    }
  }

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
    final card = state.selectedReportCard;

    return Scaffold(
      appBar: AppBar(
        title: const Text('کارنامه توصیفی و رشد مهارتی هنرجو'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'بروزرسانی',
            onPressed: () {
              ref.read(evaluationsControllerProvider.notifier).loadAllReportCards(
                    studentId: widget.studentId,
                    classId: widget.classId,
                  );
            },
          ),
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
      body: _buildBody(state, card),
    );
  }

  Widget _buildBody(EvaluationsState state, ReportCardModel? card) {
    if (card == null) {
      if (state.isLoading) {
        return const Center(child: CircularProgressIndicator());
      }

      if (state.errorMessage != null && state.reportCards.isEmpty) {
        return Center(
          child: Padding(
            padding: const EdgeInsets.all(24.0),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.error_outline, size: 54, color: Colors.amber),
                const SizedBox(height: 16),
                Text(
                  state.errorMessage!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, height: 1.5),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () {
                    ref
                        .read(evaluationsControllerProvider.notifier)
                        .loadAllReportCards(
                          studentId: widget.studentId,
                          classId: widget.classId,
                        );
                  },
                  icon: const Icon(Icons.refresh),
                  label: const Text('تلاش مجدد'),
                ),
              ],
            ),
          ),
        );
      }

      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: const Color(0xFFD97706).withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.workspace_premium_outlined,
                    size: 64, color: Color(0xFFD97706)),
              ),
              const SizedBox(height: 20),
              const Text(
                'هنوز کارنامه‌ای برای این دوره صادر نشده است',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              Text(
                'به محض پایان دوره و ثبت و انتشار ارزیابی مهارتی و شایستگی توسط استاد، کارنامه رسمی در این بخش قابل مشاهده و چاپ خواهد بود.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: Colors.grey.shade600, fontSize: 13, height: 1.5),
              ),
              const SizedBox(height: 24),
              OutlinedButton.icon(
                onPressed: () {
                  ref
                      .read(evaluationsControllerProvider.notifier)
                      .loadAllReportCards(
                        studentId: widget.studentId,
                        classId: widget.classId,
                      );
                },
                icon: const Icon(Icons.refresh),
                label: const Text('بروزرسانی'),
              ),
            ],
          ),
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          // If multiple report cards exist, allow selecting among them
          if (state.reportCards.length > 1)
            Container(
              margin: const EdgeInsets.only(bottom: 16),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(bottom: 8, right: 4),
                    child: Text(
                      'انتخاب کارنامه دوره:',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.blueGrey),
                    ),
                  ),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: state.reportCards.map((rc) {
                        final isSelected = rc.reportCardId == card.reportCardId;
                        return Padding(
                          padding: const EdgeInsets.only(left: 8.0),
                          child: ChoiceChip(
                            label: Text('${rc.studentName} - ${rc.courseTitle} (${rc.termJalali})'),
                            selected: isSelected,
                            selectedColor:
                                const Color(0xFFD97706).withOpacity(0.2),
                            onSelected: (selected) {
                              if (selected) {
                                ref
                                    .read(evaluationsControllerProvider.notifier)
                                    .selectReportCard(rc.reportCardId);
                              }
                            },
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                ],
              ),
            ),

          // Certificate / Report Card Frame with RepaintBoundary for high-res export
          RepaintBoundary(
            key: _reportCardKey,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                    color: const Color(0xFFD97706).withOpacity(0.4), width: 2),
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
                      borderRadius:
                          BorderRadius.vertical(top: Radius.circular(22)),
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
                                color:
                                    const Color(0xFFF59E0B).withOpacity(0.4)),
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
                                    const Text('ارزیابی و رتبه کلی ترم:',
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
                                fontWeight: FontWeight.bold, fontSize: 13)),
                        const SizedBox(height: 4),
                        Text('استاد ارزیاب: ${card.instructorName}',
                            style: TextStyle(
                                fontSize: 12, color: Colors.grey.shade700)),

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

                        ...card.skills
                            .map((skill) => SkillRadarBarWidget(skill: skill)),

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
                            border: Border.all(color: Colors.grey.shade200),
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
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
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
    );
  }
}
