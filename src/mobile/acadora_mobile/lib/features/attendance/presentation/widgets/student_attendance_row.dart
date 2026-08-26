import 'package:flutter/material.dart';
import '../../data/attendance_repository.dart';

class StudentAttendanceRow extends StatelessWidget {
  final StudentAttendanceItem student;
  final int index;
  final ValueChanged<StudentAttendanceStatus> onStatusChanged;

  const StudentAttendanceRow({
    super.key,
    required this.student,
    required this.index,
    required this.onStatusChanged,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          // Index / Avatar
          CircleAvatar(
            radius: 18,
            backgroundColor: theme.colorScheme.primary.withOpacity(0.12),
            child: Text(
              '${index + 1}',
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.bold,
                color: theme.colorScheme.primary,
              ),
            ),
          ),
          const SizedBox(width: 12),

          // Student Name & Badge
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  student.studentName,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                ),
                if (student.isMakeupGuest)
                  Container(
                    margin: const EdgeInsets.only(top: 2),
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                    decoration: BoxDecoration(
                      color: Colors.purple.shade50,
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: Colors.purple.shade200),
                    ),
                    child: Text(
                      'مهمان جبرانی',
                      style: TextStyle(fontSize: 10, color: Colors.purple.shade800, fontWeight: FontWeight.bold),
                    ),
                  ),
              ],
            ),
          ),

          // Quick Attendance Toggle Buttons
          _buildStatusButton(
            title: 'حاضر',
            status: StudentAttendanceStatus.present,
            color: const Color(0xFF10B981),
            isSelected: student.status == StudentAttendanceStatus.present,
          ),
          const SizedBox(width: 6),
          _buildStatusButton(
            title: 'غایب',
            status: StudentAttendanceStatus.absent,
            color: Colors.red.shade500,
            isSelected: student.status == StudentAttendanceStatus.absent,
          ),
          const SizedBox(width: 6),
          _buildStatusButton(
            title: 'تأخیر',
            status: StudentAttendanceStatus.late,
            color: Colors.amber.shade700,
            isSelected: student.status == StudentAttendanceStatus.late,
          ),
          const SizedBox(width: 6),
          _buildStatusButton(
            title: 'موجه',
            status: StudentAttendanceStatus.excused,
            color: Colors.blue.shade600,
            isSelected: student.status == StudentAttendanceStatus.excused,
          ),
        ],
      ),
    );
  }

  Widget _buildStatusButton({
    required String title,
    required StudentAttendanceStatus status,
    required Color color,
    required bool isSelected,
  }) {
    return InkWell(
      onTap: () => onStatusChanged(status),
      borderRadius: BorderRadius.circular(10),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? color : color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isSelected ? color : color.withOpacity(0.3),
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Text(
          title,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.bold,
            color: isSelected ? Colors.white : color,
          ),
        ),
      ),
    );
  }
}
