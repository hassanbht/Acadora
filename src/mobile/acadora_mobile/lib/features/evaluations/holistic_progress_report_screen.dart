import 'package:flutter/material.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class SubjectGradeModel {
  final String subject;
  final int score;

  SubjectGradeModel({required this.subject, required this.score});
}

class HolisticReportCardModel {
  final String studentName;
  final String termTitle;
  final String courseTitle;
  final String instructorName;
  final int attendedHours;
  final int absenceCount;
  final int completedProjects;
  final String overallGrade;
  final double gpa;
  final List<SubjectGradeModel> subjects;
  final String teacherNarrative;

  HolisticReportCardModel({
    required this.studentName,
    required this.termTitle,
    required this.courseTitle,
    required this.instructorName,
    required this.attendedHours,
    required this.absenceCount,
    required this.completedProjects,
    required this.overallGrade,
    required this.gpa,
    required this.subjects,
    required this.teacherNarrative,
  });
}

class HolisticProgressReportScreen extends StatelessWidget {
  final HolisticReportCardModel sampleReport;
  final VoidCallback? onDownloadPdf;

  const HolisticProgressReportScreen({
    super.key,
    required this.sampleReport,
    this.onDownloadPdf,
  });

  @override
  Widget build(BuildContext context) {
    final report = sampleReport;

    return Scaffold(
      appBar: AppBar(
        title: const Text('کارنامه جامع ارزیابی پایان‌ترم'),
        actions: [
          IconButton(
            icon: const Icon(Icons.picture_as_pdf),
            tooltip: 'دریافت نسخه PDF',
            onPressed: () {
              onDownloadPdf?.call();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('فایل PDF کارنامه رسمی آماده بارگیری شد.'),
                  backgroundColor: AcadoraTheme.successColor,
                ),
              );
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Report Card Outer Frame
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                    color: AcadoraTheme.primary.withAlpha(80), width: 1.5),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withAlpha(15),
                      blurRadius: 10,
                      offset: const Offset(0, 4)),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Academy Header
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('آکادمی هنر و فناوری ',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  color: AcadoraTheme.primaryDark)),
                          SizedBox(height: 2),
                          Text('گزارش رسمی سنجش و ارزیابی آموزشی',
                              style:
                                  TextStyle(fontSize: 10, color: Colors.grey)),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: AcadoraTheme.successColor.withAlpha(25),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Text(
                          report.termTitle,
                          style: const TextStyle(
                              color: AcadoraTheme.successColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 11),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 24),

                  // Student Meta
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('هنرجو: ${report.studentName}',
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 15)),
                          const SizedBox(height: 4),
                          Text('مدرس: ${report.instructorName}',
                              style: const TextStyle(
                                  fontSize: 12, color: Colors.grey)),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'معدل: ${JalaliUtils.toPersianDigits(report.gpa.toString())}',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 16,
                                color: AcadoraTheme.primaryDark),
                          ),
                          Text(report.overallGrade,
                              style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  color: AcadoraTheme.successColor)),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Stats Row
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _buildStatItem('ساعات حضور:',
                          '${JalaliUtils.toPersianDigits(report.attendedHours.toString())} ساعت'),
                      _buildStatItem('تعداد غیبت:',
                          '${JalaliUtils.toPersianDigits(report.absenceCount.toString())} جلسه'),
                      _buildStatItem('پروژه‌های تحویلی:',
                          '${JalaliUtils.toPersianDigits(report.completedProjects.toString())} پروژه'),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Subject Breakdown Table
                  const Text('نمرات تفکیکی معیارهای آموزشی:',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 8),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.grey[50],
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.grey[200]!),
                    ),
                    child: Column(
                      children: report.subjects.map((sub) {
                        return Padding(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 12, vertical: 8),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(sub.subject,
                                  style: const TextStyle(fontSize: 12)),
                              Text(
                                '${JalaliUtils.toPersianDigits(sub.score.toString())} از ۱۰۰',
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                    color: AcadoraTheme.primaryDark),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Teacher narrative
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: AcadoraTheme.surfaceLight,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('توصیف روایی مربی دوره:',
                            style: TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 11,
                                color: AcadoraTheme.primary)),
                        const SizedBox(height: 4),
                        Text(report.teacherNarrative,
                            style: TextStyle(
                                fontSize: 12,
                                height: 1.5,
                                color: Colors.grey[850])),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatItem(String title, String val) {
    return Column(
      children: [
        Text(title, style: const TextStyle(fontSize: 10, color: Colors.grey)),
        const SizedBox(height: 2),
        Text(val,
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
      ],
    );
  }
}
