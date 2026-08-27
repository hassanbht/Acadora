import 'package:flutter/material.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class SkillScoreModel {
  final String name;
  final int score;
  final int maxScore;
  final IconData icon;

  SkillScoreModel({
    required this.name,
    required this.score,
    this.maxScore = 100,
    required this.icon,
  });
}

class StudentSkillMatrixWidget extends StatelessWidget {
  final String studentName;
  final double overallGrowthPercent;
  final String masteryLevelTitle;
  final String narrativeSummary;
  final List<SkillScoreModel>? skills;

  const StudentSkillMatrixWidget({
    super.key,
    this.studentName = 'آرتین بهتویی',
    this.overallGrowthPercent = 94.5,
    this.masteryLevelTitle = 'سطح پیشرفته ۴ (Mastery)',
    this.narrativeSummary = 'رشد مهارتی و خلاقیت فوق‌العاده در طول دوره؛ پروژه‌های نهایی با کیفیت عالی و ترکیب‌بندی استادانه ارائه شده‌اند.',
    this.skills,
  });

  @override
  Widget build(BuildContext context) {
    final skillList = skills ?? [
      SkillScoreModel(name: 'خلاقیت و ایده‌پردازی', score: 95, icon: Icons.lightbulb_outline),
      SkillScoreModel(name: 'تکنیک و تسلط بر ابزار نرم‌افزار', score: 100, icon: Icons.brush_outlined),
      SkillScoreModel(name: 'حل مسئله و استوری‌بورد', score: 90, icon: Icons.auto_stories_outlined),
      SkillScoreModel(name: 'نظم و حضور بدون غیبت', score: 100, icon: Icons.alarm_on_outlined),
      SkillScoreModel(name: 'تلاش، تمرین و پشتکار', score: 92, icon: Icons.trending_up),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('ماتریس رشد مهارتی هنرجو'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Student Mastery Header Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: const LinearGradient(
                  colors: [AcadoraTheme.primary, AcadoraTheme.primaryDark],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                boxShadow: [
                  BoxShadow(color: Colors.black.withAlpha(20), blurRadius: 10, offset: const Offset(0, 4)),
                ],
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(studentName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 18)),
                          const SizedBox(height: 4),
                          Text(masteryLevelTitle, style: const TextStyle(color: AcadoraTheme.accent, fontSize: 12, fontWeight: FontWeight.w600)),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                        decoration: BoxDecoration(
                          color: Colors.white.withAlpha(30),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: Colors.white38),
                        ),
                        child: Column(
                          children: [
                            Text(
                              '${JalaliUtils.toPersianDigits(overallGrowthPercent.toString())}٪',
                              style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                            ),
                            const Text('شاخص رشد کل', style: TextStyle(color: Colors.white70, fontSize: 9)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Narrative Box
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AcadoraTheme.surfaceLight,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.withAlpha(50)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.psychology, color: AcadoraTheme.primary, size: 24),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('تحلیل جامع مربی و پایش پیشرفت:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        const SizedBox(height: 6),
                        Text(narrativeSummary, style: TextStyle(fontSize: 12, color: Colors.grey[800], height: 1.4)),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            const Text('تحلیل تفکیکی معیارهای ۵ گانه مهارت:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 12),

            // Skill Progress Bars
            ...skillList.map((skill) {
              final ratio = skill.score / skill.maxScore;

              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Icon(skill.icon, color: AcadoraTheme.primary, size: 18),
                              const SizedBox(width: 8),
                              Text(skill.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                            ],
                          ),
                          Text(
                            '${JalaliUtils.toPersianDigits(skill.score.toString())} از ${JalaliUtils.toPersianDigits(skill.maxScore.toString())}',
                            style: const TextStyle(fontWeight: FontWeight.bold, color: AcadoraTheme.primaryDark, fontSize: 13),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(
                          value: ratio,
                          minHeight: 8,
                          backgroundColor: Colors.grey[200],
                          valueColor: AlwaysStoppedAnimation<Color>(
                            skill.score >= 90
                                ? AcadoraTheme.successColor
                                : (skill.score >= 70 ? AcadoraTheme.primary : AcadoraTheme.accent),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}
