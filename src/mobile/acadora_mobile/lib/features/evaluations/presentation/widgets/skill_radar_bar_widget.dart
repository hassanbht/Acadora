import 'package:flutter/material.dart';
import '../../data/evaluations_repository.dart';
import '../../../../core/jalali_utils.dart';

class SkillRadarBarWidget extends StatelessWidget {
  final SkillMetricModel skill;

  const SkillRadarBarWidget({
    super.key,
    required this.skill,
  });

  @override
  Widget build(BuildContext context) {
    final progress = (skill.scoreOutOf10 / skill.maxScore).clamp(0.0, 1.0);
    final color = _getScoreColor(skill.scoreOutOf10);

    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                skill.skillName,
                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      skill.descriptiveLabel,
                      style: TextStyle(color: color, fontSize: 11, fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    '${JalaliUtils.toPersianDigits(skill.scoreOutOf10.toString())} / ${JalaliUtils.toPersianDigits(skill.maxScore.toString())}',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Colors.grey.shade700),
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: Colors.grey.shade200,
              valueColor: AlwaysStoppedAnimation<Color>(color),
            ),
          ),
        ],
      ),
    );
  }

  Color _getScoreColor(int score) {
    if (score >= 9) return const Color(0xFF10B981);
    if (score >= 7) return const Color(0xFF0284C7);
    if (score >= 5) return const Color(0xFFF59E0B);
    return const Color(0xFFEF4444);
  }
}
