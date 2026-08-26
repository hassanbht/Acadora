import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../application/attendance_controller.dart';
import '../data/attendance_repository.dart';
import 'widgets/student_attendance_row.dart';

class TeacherAttendanceScreen extends ConsumerWidget {
  const TeacherAttendanceScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(attendanceControllerProvider);
    final session = state.activeSession;
    final theme = Theme.of(context);

    if (session == null) {
      return const Center(child: Text('جلسه‌ای برای امروز یافت نشد'));
    }

    final presentCount = session.students.where((s) => s.status == StudentAttendanceStatus.present).length;
    final absentCount = session.students.where((s) => s.status == StudentAttendanceStatus.absent).length;

    return Scaffold(
      appBar: AppBar(
        title: Text(session.courseTitle, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
        elevation: 1,
      ),
      body: Column(
        children: [
          // Class Summary Card & Speed Action
          Container(
            padding: const EdgeInsets.all(16),
            margin: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [theme.colorScheme.primary, theme.colorScheme.primary.withOpacity(0.85)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: theme.colorScheme.primary.withOpacity(0.25),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'جلسه ${session.sessionNumber} از ${session.totalSessions}',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        session.timeString,
                        style: const TextStyle(color: Colors.white, fontSize: 12),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  session.roomName,
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
                const Divider(color: Colors.white24, height: 20),
                Row(
                  children: [
                    Text(
                      'حاضر: $presentCount  |  غایب: $absentCount  |  کل: ${session.students.length}',
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13),
                    ),
                    const Spacer(),
                    // Mark All Present Speed Invariant Button
                    ElevatedButton.icon(
                      onPressed: () {
                        ref.read(attendanceControllerProvider.notifier).markAllPresent();
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('همه هنرجویان حاضر علامت‌گذاری شدند'), duration: Duration(seconds: 1)),
                        );
                      },
                      icon: const Icon(Icons.done_all, size: 18),
                      label: const Text('حاضر برای همه'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.white,
                        foregroundColor: theme.colorScheme.primary,
                        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Students Attendance List
          Expanded(
            child: ListView.builder(
              itemCount: session.students.length,
              itemBuilder: (context, index) {
                final student = session.students[index];
                return StudentAttendanceRow(
                  student: student,
                  index: index,
                  onStatusChanged: (newStatus) {
                    ref.read(attendanceControllerProvider.notifier).updateStudentStatus(student.studentId, newStatus);
                  },
                );
              },
            ),
          ),
        ],
      ),
      bottomNavigationBar: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(color: Colors.black.withOpacity(0.05), blurRadius: 10, offset: const Offset(0, -4)),
          ],
        ),
        child: Row(
          children: [
            // Add Makeup Guest
            OutlinedButton.icon(
              onPressed: () {
                _showAddGuestDialog(context, ref);
              },
              icon: const Icon(Icons.person_add_alt),
              label: const Text('مهمان جبرانی'),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
            const SizedBox(width: 12),
            // Finalize & Journal Button
            Expanded(
              child: ElevatedButton.icon(
                onPressed: () {
                  _showJournalBottomSheet(context, ref);
                },
                icon: const Icon(Icons.assignment_turned_in),
                label: const Text('ثبت ژورنال و تایید نهایی'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: theme.colorScheme.primary,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showAddGuestDialog(BuildContext context, WidgetRef ref) {
    final nameController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('افزودن هنرجوی مهمان جبرانی'),
          content: TextField(
            controller: nameController,
            decoration: const InputDecoration(
              labelText: 'نام و نام خانوادگی هنرجو',
              hintText: 'مثلاً: آرمین رضایی',
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: const Text('انصراف')),
            ElevatedButton(
              onPressed: () {
                if (nameController.text.trim().isNotEmpty) {
                  ref.read(attendanceControllerProvider.notifier).addMakeupGuest(nameController.text.trim());
                  Navigator.pop(context);
                }
              },
              child: const Text('افزودن'),
            ),
          ],
        );
      },
    );
  }

  void _showJournalBottomSheet(BuildContext context, WidgetRef ref) {
    final topicsController = TextEditingController(text: 'آموزش پرسپکتیو دو نقطه‌ای و طراحی محیطی');
    final homeworkController = TextEditingController(text: 'طراحی یک صحنه داخلی اتاق با رعایت پرسپکتیو');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (context) {
        return Padding(
          padding: EdgeInsets.only(
            left: 24,
            right: 24,
            top: 24,
            bottom: MediaQuery.of(context).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text('ژورنال کلاسی و تایید استاد', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              const SizedBox(height: 16),
              TextField(
                controller: topicsController,
                decoration: InputDecoration(
                  labelText: 'مباحث تدریس‌شده جلسه',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 12),
              TextField(
                controller: homeworkController,
                decoration: InputDecoration(
                  labelText: 'تکالیف و تمرینات جلسه آینده',
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                ),
                maxLines: 2,
              ),
              const SizedBox(height: 20),
              ElevatedButton.icon(
                onPressed: () async {
                  await ref.read(attendanceControllerProvider.notifier).submitAttendanceAndConfirm(
                        topicsController.text.trim(),
                        homeworkController.text.trim(),
                      );
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('جلسه با موفقیت نهایی و تایید شد (آزادسازی فیش حقوقی)')),
                  );
                },
                icon: const Icon(Icons.check_circle),
                label: const Text('تایید رسمی جلسه (Confirm Session)'),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
