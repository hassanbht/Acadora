import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/jalali_utils.dart';
import '../../../core/theme.dart';
import '../../auth/application/auth_controller.dart';
import '../../academic/data/academic_repository.dart';
import '../data/evaluations_repository.dart';
import '../application/evaluations_controller.dart';
import 'widgets/create_edit_report_card_dialog.dart';
import 'student_report_card_screen.dart';

final teacherReportCardsSelectedClassIdProvider =
    StateProvider.autoDispose<String>((ref) => '');

final teacherReportCardsSearchQueryProvider =
    StateProvider.autoDispose<String>((ref) => '');

class TeacherReportCardsManagementScreen extends ConsumerStatefulWidget {
  const TeacherReportCardsManagementScreen({super.key});

  @override
  ConsumerState<TeacherReportCardsManagementScreen> createState() =>
      _TeacherReportCardsManagementScreenState();
}

class _TeacherReportCardsManagementScreenState
    extends ConsumerState<TeacherReportCardsManagementScreen> {
  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final user = authState.session?.user;
    final teacherName = user?.fullName ?? '';
    final currentUserPersonId = user?.personId ?? '';
    final userRole = user?.role.toLowerCase() ?? '';
    final userCapabilities = user?.capabilities ?? [];

    // Check if user is a teacher (not admin/manager)
    final isTeacherOnly = userRole == 'teacher' &&
        !userCapabilities.contains('academy.manage') &&
        !userCapabilities.contains('*');

    final selectedClassId =
        ref.watch(teacherReportCardsSelectedClassIdProvider);
    final searchQuery = ref.watch(teacherReportCardsSearchQueryProvider);
    final academicRepo = ref.watch(academicRepositoryProvider);
    final classes = academicRepo.classes;

    // Filter classes based on teacher access
    final availableClasses = isTeacherOnly
        ? classes.where((c) => c.teacherId == currentUserPersonId).toList()
        : classes;

    final effectiveClassId =
        (selectedClassId.isEmpty && availableClasses.isNotEmpty)
            ? availableClasses.first.id
            : (selectedClassId.isNotEmpty &&
                    !availableClasses.any((c) => c.id == selectedClassId) &&
                    availableClasses.isNotEmpty)
                ? availableClasses.first.id
                : selectedClassId;

    final evalState = ref.watch(evaluationsControllerProvider);
    final reportCards = evalState.reportCards;

    final currentStudents = <Map<String, String>>[];
    for (final rc in reportCards.where(
        (r) => effectiveClassId.isEmpty || r.classId == effectiveClassId)) {
      if (!currentStudents.any((s) => s['name'] == rc.studentName)) {
        currentStudents
            .add({'id': rc.studentId, 'name': rc.studentName, 'phone': ''});
      }
    }

    final filteredStudents = currentStudents.where((std) {
      if (searchQuery.isEmpty) return true;
      return std['name']!.toLowerCase().contains(searchQuery.toLowerCase());
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('ثبت و صدور کارنامه توصیفی شاگردان'),
        elevation: 0,
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline),
            tooltip: 'راهنمای کارنامه توصیفی',
            onPressed: () => _showHelpDialog(context),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openCreateDialog(teacherName: teacherName),
        icon: const Icon(Icons.add_chart),
        label: const Text('صدور کارنامه جدید'),
        backgroundColor: const Color(0xFF0D9488),
      ),
      body: Column(
        children: [
          // ۱. نوار مشخصات استاد و انتخاب کلاس
          _buildTeacherHeader(teacherName, currentStudents.length, reportCards,
              availableClasses, effectiveClassId),

          // ۲. نوار جستجو
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: TextField(
              onChanged: (val) => ref
                  .read(teacherReportCardsSearchQueryProvider.notifier)
                  .state = val.trim(),
              decoration: InputDecoration(
                hintText: 'جستجوی نام هنرجو جهت ثبت نمره یا مشاهده کارنامه...',
                prefixIcon: const Icon(Icons.search, size: 20),
                isDense: true,
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.grey.shade300),
                ),
                contentPadding:
                    const EdgeInsets.symmetric(vertical: 8, horizontal: 12),
              ),
            ),
          ),

          // ۳. لیست کارنامه‌های شاگردان کلاس
          Expanded(
            child: filteredStudents.isEmpty
                ? Center(
                    child: Padding(
                      padding: const EdgeInsets.all(32),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.assignment_outlined,
                              size: 64, color: Colors.grey.shade400),
                          const SizedBox(height: 16),
                          Text(
                            searchQuery.isNotEmpty
                                ? 'هنرجویی با این نام در این کلاس یافت نشد'
                                : 'هنوز کارنامه‌ای برای این کلاس صادر نشده است.\nبا کلیک بر روی دکمه «صدور کارنامه جدید» اولین کارنامه را ثبت نمایید.',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                                color: Colors.grey.shade600,
                                fontSize: 13,
                                height: 1.6),
                          ),
                        ],
                      ),
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                    itemCount: filteredStudents.length,
                    itemBuilder: (context, index) {
                      final student = filteredStudents[index];
                      final studentId = student['id']!;
                      final studentName = student['name']!;

                      // پیدا کردن کارنامه موجود برای این هنرجو
                      final existingCard = reportCards.firstWhere(
                        (rc) =>
                            rc.studentId == studentId ||
                            rc.studentName == studentName,
                        orElse: () => ReportCardModel(
                          reportCardId: '',
                          studentId: '',
                          studentName: '',
                          courseTitle: '',
                          instructorName: '',
                          termJalali: '',
                          overallGrade: '',
                          evalDateJalali: '',
                          skills: const [],
                          overallFeedback: '',
                          teacherSignatureSeal: '',
                          isPublishedToParents: false,
                        ),
                      );

                      final hasCard = existingCard.reportCardId.isNotEmpty;

                      return _buildStudentReportCardTile(
                        student: student,
                        existingCard: hasCard ? existingCard : null,
                        teacherName: teacherName,
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  // --- نوار سربرگ استاد و انتخاب کلاس ---
  Widget _buildTeacherHeader(
      String teacherName,
      int totalStudents,
      List<ReportCardModel> reportCards,
      List<ClassGroupItem> classes,
      String effectiveClassId) {
    final issuedCount = reportCards
        .where((r) => effectiveClassId.isEmpty || r.classId == effectiveClassId)
        .length;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: const Color(0xFF0D9488).withOpacity(0.12),
                child: const Icon(Icons.school,
                    color: Color(0xFF0D9488), size: 20),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      teacherName,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 14),
                    ),
                    const Text(
                      'سامانه ارزیابی توصیفی و صدور کارنامه مهارتی',
                      style: TextStyle(fontSize: 11, color: Colors.grey),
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
                  '${JalaliUtils.toPersianDigits(issuedCount.toString())} کارنامه صادرشده',
                  style: const TextStyle(
                      color: Color(0xFF0F766E),
                      fontSize: 11,
                      fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // انتخاب کلاس
          Row(
            children: [
              const Text('انتخاب کلاس:',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(width: 8),
              Expanded(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: classes.isEmpty
                        ? [
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 4),
                              child: Text(
                                'کلاسی در سامانه تعریف نشده است',
                                style:
                                    TextStyle(fontSize: 11, color: Colors.grey),
                              ),
                            ),
                          ]
                        : classes
                            .map((c) => Padding(
                                  padding: const EdgeInsets.only(left: 8),
                                  child: _buildClassChip(c, effectiveClassId),
                                ))
                            .toList(),
                  ),
                ),
              ),
            ],
          ),
          if (classes.any((c) => c.id == effectiveClassId)) ...[
            const SizedBox(height: 10),
            Builder(
              builder: (context) {
                final selectedClass = classes.firstWhere((c) => c.id == effectiveClassId);
                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0D9488).withOpacity(0.06),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFF0D9488).withOpacity(0.18)),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.info_outline, size: 14, color: Color(0xFF0D9488)),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'کلاس فعال: ${selectedClass.courseTitle} (${selectedClass.title}) • استاد: ${selectedClass.teacherName} • زمان: ${selectedClass.scheduleDaysFormatted} (${selectedClass.scheduleTimeFormatted}) • مکان: ${selectedClass.roomName}',
                          style: const TextStyle(
                              fontSize: 11,
                              color: Color(0xFF0F766E),
                              fontWeight: FontWeight.w600),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildClassChip(ClassGroupItem c, String currentClassId) {
    final isSelected = currentClassId == c.id;
    return ChoiceChip(
      label: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                c.courseTitle.isNotEmpty ? '${c.courseTitle} (${c.title})' : c.title,
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.w600,
                  color: isSelected ? const Color(0xFF0F766E) : Colors.black87,
                ),
              ),
              if (c.code.isNotEmpty) ...[
                const SizedBox(width: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                  decoration: BoxDecoration(
                    color: isSelected ? Colors.teal.shade50 : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(3),
                  ),
                  child: Text(
                    c.code,
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.bold,
                      color: isSelected ? const Color(0xFF0F766E) : Colors.grey.shade700,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 2),
          Text(
            'استاد: ${c.teacherName} • ${c.scheduleDaysFormatted} (${c.scheduleTimeFormatted})',
            style: TextStyle(
              fontSize: 10,
              color: isSelected
                  ? const Color(0xFF0F766E).withOpacity(0.9)
                  : Colors.grey.shade600,
            ),
          ),
        ],
      ),
      selected: isSelected,
      selectedColor: const Color(0xFF0D9488).withOpacity(0.15),
      labelStyle: TextStyle(
        color: isSelected ? const Color(0xFF0F766E) : Colors.black87,
      ),
      onSelected: (val) {
        if (val) {
          ref.read(teacherReportCardsSelectedClassIdProvider.notifier).state =
              c.id;
        }
      },
    );
  }

  // --- کارت وضعیت نمره‌دهی و کارنامه هر هنرجو ---
  Widget _buildStudentReportCardTile({
    required Map<String, String> student,
    required ReportCardModel? existingCard,
    required String teacherName,
  }) {
    final hasCard = existingCard != null;

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: hasCard
              ? const Color(0xFF0D9488).withOpacity(0.35)
              : Colors.grey.shade200,
          width: 1.2,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Row 1: Student Name & Card Status
            Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor: hasCard
                      ? const Color(0xFF0D9488).withOpacity(0.12)
                      : Colors.grey.shade200,
                  child: Icon(
                    Icons.person,
                    color: hasCard ? const Color(0xFF0D9488) : Colors.grey,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        student['name']!,
                        style: const TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 14),
                      ),
                      Text(
                        'شماره ولی: ${student['phone']}',
                        style: TextStyle(
                            fontSize: 11, color: Colors.grey.shade600),
                      ),
                    ],
                  ),
                ),
                if (hasCard)
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFF10B981).withOpacity(0.12),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.verified,
                            size: 14, color: Color(0xFF10B981)),
                        const SizedBox(width: 4),
                        Text(
                          'معدل: ${JalaliUtils.toPersianDigits(existingCard.gpaOutOf100.toString())}٪',
                          style: const TextStyle(
                            color: Color(0xFF065F46),
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: Colors.amber.shade50,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'در انتظار صدور کارنامه',
                      style:
                          TextStyle(color: Colors.amber.shade900, fontSize: 11),
                    ),
                  ),
              ],
            ),

            if (hasCard) ...[
              const Divider(height: 20),
              // رتبه توصیفی و سرفصل‌ها
              Row(
                children: [
                  const Icon(Icons.stars, size: 15, color: Color(0xFFD97706)),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'رتبه: ${existingCard.overallGrade}',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 12,
                          color: Color(0xFFB45309)),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  Text(
                    'تاریخ: ${existingCard.evalDateJalali}',
                    style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              // پیش‌نمایش نمرات مهارت‌ها
              Wrap(
                spacing: 6,
                runSpacing: 4,
                children: existingCard.skills.take(3).map((s) {
                  return Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade100,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(
                      '${s.skillName}: ${JalaliUtils.toPersianDigits(s.scoreOutOf10.toString())}',
                      style:
                          TextStyle(fontSize: 10, color: Colors.grey.shade800),
                    ),
                  );
                }).toList(),
              ),

              if (existingCard.overallFeedback.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(
                  existingCard.overallFeedback,
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ],

            const Divider(height: 20),

            // Action Buttons
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (hasCard) ...[
                  IconButton(
                    icon: const Icon(Icons.delete_outline,
                        color: Colors.red, size: 20),
                    tooltip: 'حذف کارنامه',
                    onPressed: () => _confirmDeleteReportCard(existingCard),
                  ),
                  const SizedBox(width: 4),
                  OutlinedButton.icon(
                    onPressed: () {
                      ref
                          .read(evaluationsControllerProvider.notifier)
                          .selectReportCard(existingCard.reportCardId);
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                            builder: (_) => const StudentReportCardScreen()),
                      );
                    },
                    icon: const Icon(Icons.visibility_outlined, size: 16),
                    label: const Text('مشاهده رسمی',
                        style: TextStyle(fontSize: 12)),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: () =>
                        _openEditDialog(existingCard, teacherName: teacherName),
                    icon: const Icon(Icons.edit_note, size: 16),
                    label: const Text('ویرایش نمرات',
                        style: TextStyle(fontSize: 12)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0D9488),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 6),
                    ),
                  ),
                ] else ...[
                  ElevatedButton.icon(
                    onPressed: () => _openCreateDialogForStudent(
                      studentId: student['id']!,
                      studentName: student['name']!,
                      teacherName: teacherName,
                    ),
                    icon: const Icon(Icons.post_add, size: 16),
                    label: const Text('صدور و نمره‌دهی کارنامه',
                        style: TextStyle(fontSize: 12)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0D9488),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                    ),
                  ),
                ],
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _openCreateDialog({required String teacherName}) {
    showDialog(
      context: context,
      builder: (ctx) => CreateEditReportCardDialog(
        defaultClassId: ref.read(teacherReportCardsSelectedClassIdProvider),
        instructorName: teacherName,
        teacherPersonId: ref.read(authControllerProvider).session?.user.personId,
      ),
    );
  }

  void _openCreateDialogForStudent({
    required String studentId,
    required String studentName,
    required String teacherName,
  }) {
    showDialog(
      context: context,
      builder: (ctx) => CreateEditReportCardDialog(
        defaultStudentId: studentId,
        defaultStudentName: studentName,
        defaultClassId: ref.read(teacherReportCardsSelectedClassIdProvider),
        instructorName: teacherName,
        teacherPersonId: ref.read(authControllerProvider).session?.user.personId,
      ),
    );
  }

  void _openEditDialog(ReportCardModel card, {required String teacherName}) {
    showDialog(
      context: context,
      builder: (ctx) => CreateEditReportCardDialog(
        existingCard: card,
        instructorName: teacherName,
        teacherPersonId: ref.read(authControllerProvider).session?.user.personId,
      ),
    );
  }

  void _confirmDeleteReportCard(ReportCardModel card) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف کارنامه توصیفی'),
        content: Text(
            'آیا از حذف کارنامه رسمی ${card.studentName} در ${card.termJalali} اطمینان دارید؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('انصراف'),
          ),
          ElevatedButton(
            onPressed: () async {
              await ref
                  .read(evaluationsControllerProvider.notifier)
                  .deleteEvaluation(card.reportCardId);
              Navigator.pop(ctx);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                      content: Text('کارنامه توصیفی با موفقیت حذف گردید')),
                );
              }
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red, foregroundColor: Colors.white),
            child: const Text('تایید حذف'),
          ),
        ],
      ),
    );
  }

  void _showHelpDialog(BuildContext context) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('راهنمای کارنامه توصیفی و شایستگی'),
        content: const Text(
          'اساتید محترم می‌توانند برای هر دوره و هر هنرجو، شایستگی‌های مهارتی را از ۱ تا ۱۰ نمره‌دهی کرده و توصیفات کیفی، نقاط قوت و زمینه‌های رشد را ثبت نمایند. با فعال بودن گزینه انتشار، اولیا در پرتال خود کارنامه را به صورت زنده مشاهده می‌نمایند.',
        ),
        actions: [
          ElevatedButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('متوجه شدم')),
        ],
      ),
    );
  }
}
