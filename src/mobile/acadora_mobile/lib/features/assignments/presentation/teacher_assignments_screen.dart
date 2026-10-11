import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/jalali_utils.dart';
import '../../../core/widgets/rich_text_viewer.dart';
import '../../auth/application/auth_controller.dart';
import '../data/assignments_repository.dart';
import '../application/assignments_controller.dart';
import 'widgets/create_edit_assignment_dialog.dart';
import 'widgets/assignment_submissions_sheet.dart';
import '../../academic/data/academic_repository.dart';

class TeacherAssignmentsScreen extends ConsumerStatefulWidget {
  final String? initialClassId;

  const TeacherAssignmentsScreen({
    super.key,
    this.initialClassId,
  });

  @override
  ConsumerState<TeacherAssignmentsScreen> createState() =>
      _TeacherAssignmentsScreenState();
}

final teacherAssignmentsFilterProvider = StateProvider.autoDispose<String>((ref) => 'all');
final teacherAssignmentsSearchProvider = StateProvider.autoDispose<String>((ref) => '');
final teacherAssignmentsSelectedClassProvider = StateProvider.autoDispose<String>((ref) => '');

class _TeacherAssignmentsScreenState
    extends ConsumerState<TeacherAssignmentsScreen> {
  @override
  void initState() {
    super.initState();
    if (widget.initialClassId != null && widget.initialClassId!.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        ref.read(teacherAssignmentsSelectedClassProvider.notifier).state = widget.initialClassId!;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final authState = ref.watch(authControllerProvider);
    final user = authState.session?.user;
    final teacherName = user?.fullName ?? '';

    final academicRepo = ref.watch(academicRepositoryProvider);
    final Map<String, String> classesMap = <String, String>{
      for (final c in academicRepo.classes) c.id: '${c.courseTitle} (${c.title})',
    };

    var selectedClassId = ref.watch(teacherAssignmentsSelectedClassProvider);
    if (selectedClassId.isEmpty && classesMap.isNotEmpty) {
      selectedClassId = classesMap.keys.first;
    } else if (selectedClassId.isNotEmpty && !classesMap.containsKey(selectedClassId) && classesMap.isNotEmpty) {
      selectedClassId = classesMap.keys.first;
    }

    final selectedFilter = ref.watch(teacherAssignmentsFilterProvider);
    final searchQuery = ref.watch(teacherAssignmentsSearchProvider);

    final assignmentsState = ref.watch(assignmentsControllerProvider);
    final assignments = assignmentsState.assignments.where((a) {
      if (selectedClassId.isNotEmpty && a.classId != selectedClassId) return false;
      if (selectedFilter == 'active' && a.isClosed) return false;
      if (selectedFilter == 'closed' && !a.isClosed) return false;
      if (searchQuery.isNotEmpty &&
          !a.title.toLowerCase().contains(searchQuery.toLowerCase()) &&
          !a.description.toLowerCase().contains(searchQuery.toLowerCase())) {
        return false;
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('مدیریت و صدور تکالیف کلاسی'),
        actions: [
          IconButton(
            icon: const Icon(Icons.help_outline),
            tooltip: 'راهنمای تکالیف',
            onPressed: () => _showHelpDialog(context),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _openCreateDialog(teacherName),
        icon: const Icon(Icons.assignment_add),
        label: const Text('تعریف تکلیف جدید'),
        backgroundColor: const Color(0xFF0D9488),
      ),
      body: Column(
        children: [
          // ۱. نوار مشخصات استاد و انتخاب کلاس
          _buildHeader(teacherName, assignments.length, academicRepo.classes, selectedClassId),

          // ۲. نوار جستجو و فیلتر وضعیت
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    onChanged: (val) =>
                        ref.read(teacherAssignmentsSearchProvider.notifier).state = val.trim(),
                    decoration: InputDecoration(
                      hintText: 'جستجوی عنوان تکلیف یا جلسه...',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      isDense: true,
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: Colors.grey.shade300),
                      ),
                      contentPadding: const EdgeInsets.symmetric(
                          vertical: 8, horizontal: 12),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                PopupMenuButton<String>(
                  initialValue: selectedFilter,
                  onSelected: (val) => ref.read(teacherAssignmentsFilterProvider.notifier).state = val,
                  itemBuilder: (ctx) => [
                    const PopupMenuItem(
                        value: 'all', child: Text('همه تکالیف')),
                    const PopupMenuItem(
                        value: 'active', child: Text('در جریان (فعال)')),
                    const PopupMenuItem(
                        value: 'closed', child: Text('بسته شده')),
                  ],
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade300),
                    ),
                    child: Row(
                      children: [
                        const Icon(Icons.filter_list,
                            size: 18, color: Color(0xFF0D9488)),
                        const SizedBox(width: 4),
                        Text(
                          selectedFilter == 'active'
                              ? 'در جریان'
                              : (selectedFilter == 'closed'
                                  ? 'بسته شده'
                                  : 'همه'),
                          style: const TextStyle(
                              fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),

          // ۳. لیست تکالیف کلاسی
          Expanded(
            child: assignments.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.assignment_outlined,
                            size: 54, color: Colors.grey.shade400),
                        const SizedBox(height: 12),
                        const Text('تکلیفی برای این کلاس ثبت نشده است',
                            style: TextStyle(color: Colors.grey, fontSize: 13)),
                        const SizedBox(height: 12),
                        ElevatedButton.icon(
                          onPressed: () => _openCreateDialog(teacherName),
                          icon: const Icon(Icons.add),
                          label: const Text('تعریف اولین تکلیف'),
                          style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF0D9488),
                              foregroundColor: Colors.white),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 80),
                    itemCount: assignments.length,
                    itemBuilder: (context, index) {
                      final asg = assignments[index];
                      return _buildAssignmentCard(asg, teacherName);
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeader(String teacherName, int totalAssignments, List<ClassGroupItem> classes, String selectedClassId) {
    final selectedClass = classes.where((c) => c.id == selectedClassId).firstOrNull;

    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // مشخصات استاد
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
                          fontWeight: FontWeight.bold, fontSize: 13),
                    ),
                    const Text(
                      'ثبت تکالیف، مهلت تحویل و تصحیح آنلاین',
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
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${JalaliUtils.toPersianDigits(totalAssignments.toString())} تکلیف فعال',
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
              const Text('کلاس:',
                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
              const SizedBox(width: 8),
              Expanded(
                child: classes.isEmpty
                    ? const Padding(
                        padding: EdgeInsets.symmetric(vertical: 4),
                        child: Text(
                          'کلاسی در سامانه تعریف نشده است',
                          style: TextStyle(fontSize: 11, color: Colors.grey),
                        ),
                      )
                    : SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: classes.map((c) {
                            final isSelected = selectedClassId == c.id;
                            return Padding(
                              padding: const EdgeInsets.only(left: 8),
                              child: ChoiceChip(
                                label: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(
                                          c.courseTitle.isNotEmpty
                                              ? '${c.courseTitle} (${c.title})'
                                              : c.title,
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: isSelected
                                                ? FontWeight.bold
                                                : FontWeight.w600,
                                            color: isSelected
                                                ? const Color(0xFF0F766E)
                                                : Colors.black87,
                                          ),
                                        ),
                                        if (c.code.isNotEmpty) ...[
                                          const SizedBox(width: 4),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                                horizontal: 4, vertical: 1),
                                            decoration: BoxDecoration(
                                              color: isSelected
                                                  ? Colors.teal.shade50
                                                  : Colors.grey.shade100,
                                              borderRadius:
                                                  BorderRadius.circular(3),
                                            ),
                                            child: Text(
                                              c.code,
                                              style: TextStyle(
                                                fontSize: 9,
                                                fontWeight: FontWeight.bold,
                                                color: isSelected
                                                    ? const Color(0xFF0F766E)
                                                    : Colors.grey.shade700,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ],
                                    ),
                                    const SizedBox(height: 2),
                                    Builder(builder: (context) {
                                      final tName = (c.teacherName.isNotEmpty && c.teacherName != 'استاد دوره')
                                          ? c.teacherName
                                          : (ref.read(academicRepositoryProvider).teachers.where((t) => t.id == c.teacherId).firstOrNull?.fullName ?? (teacherName.isNotEmpty ? teacherName : 'تعیین نشده'));
                                      return Text(
                                        'استاد: $tName • ${c.scheduleDaysFormatted} (${c.scheduleTimeFormatted})',
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: isSelected
                                              ? const Color(0xFF0F766E)
                                                  .withOpacity(0.9)
                                              : Colors.grey.shade600,
                                        ),
                                      );
                                    }),
                                  ],
                                ),
                                selected: isSelected,
                                selectedColor:
                                    const Color(0xFF0D9488).withOpacity(0.15),
                                labelStyle: TextStyle(
                                  color: isSelected
                                      ? const Color(0xFF0F766E)
                                      : Colors.black87,
                                ),
                                onSelected: (val) {
                                  if (val) {
                                    ref.read(teacherAssignmentsSelectedClassProvider.notifier).state = c.id;
                                  }
                                },
                              ),
                            );
                          }).toList(),
                        ),
                      ),
              ),
            ],
          ),
          if (selectedClass != null) ...[
            const SizedBox(height: 10),
            Container(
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
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildAssignmentCard(AssignmentModel asg, String teacherName) {
    final progress = asg.totalStudentsCount > 0
        ? (asg.submissionsCount / asg.totalStudentsCount).clamp(0.0, 1.0)
        : 0.0;

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: asg.isClosed
              ? Colors.grey.shade300
              : const Color(0xFF0D9488).withOpacity(0.3),
          width: 1.2,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Row 1: Session Badge, Due Date & Status
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0D9488).withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    'جلسه ${JalaliUtils.toPersianDigits(asg.sessionNumber.toString())}',
                    style: const TextStyle(
                      color: Color(0xFF0F766E),
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'مهلت: ${asg.dueDateJalali} ساعت ${asg.dueTime}',
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                  ),
                ),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: asg.isClosed
                        ? Colors.grey.shade100
                        : const Color(0xFF10B981).withOpacity(0.12),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    asg.isClosed ? 'بسته شده' : 'در جریان',
                    style: TextStyle(
                      color: asg.isClosed
                          ? Colors.grey.shade700
                          : const Color(0xFF065F46),
                      fontSize: 10,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Title
            Text(
              asg.title,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            const SizedBox(height: 6),

            // Description
            AppRichTextViewer(
              content: asg.description,
            ),
            const SizedBox(height: 10),

            // Attachment badge with direct download
            if (asg.attachmentFileName != null)
              InkWell(
                onTap: () async {
                  if (asg.attachmentUrl != null && asg.attachmentUrl!.isNotEmpty) {
                    final uri = Uri.tryParse(asg.attachmentUrl!);
                    if (uri != null) {
                      try {
                        await launchUrl(uri, mode: LaunchMode.externalApplication);
                      } catch (_) {}
                    }
                  }
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('دریافت فایل پیوست «${asg.attachmentFileName}» آغاز شد.'),
                        backgroundColor: const Color(0xFF0D9488),
                      ),
                    );
                  }
                },
                borderRadius: BorderRadius.circular(6),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 10),
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0D9488).withOpacity(0.08),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: const Color(0xFF0D9488).withOpacity(0.2)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.attach_file,
                          size: 14, color: Color(0xFF0D9488)),
                      const SizedBox(width: 4),
                      Text(
                        asg.attachmentFileName!,
                        style:
                            const TextStyle(fontSize: 10, color: Color(0xFF0F766E), fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(width: 6),
                      const Icon(Icons.download, size: 12, color: Color(0xFF0D9488)),
                    ],
                  ),
                ),
              ),

            // Submissions Progress Bar
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'میزان تحویل تمرین:',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                ),
                Text(
                  '${JalaliUtils.toPersianDigits(asg.submissionsCount.toString())} از ${JalaliUtils.toPersianDigits(asg.totalStudentsCount.toString())} هنرجو',
                  style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF0D9488)),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress,
                backgroundColor: Colors.grey.shade200,
                color: const Color(0xFF0D9488),
                minHeight: 6,
              ),
            ),

            const Divider(height: 24),

            // Actions
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                IconButton(
                  icon: const Icon(Icons.delete_outline,
                      color: Colors.red, size: 20),
                  tooltip: 'حذف تکلیف',
                  onPressed: () => _confirmDeleteAssignment(asg),
                ),
                const SizedBox(width: 4),
                OutlinedButton.icon(
                  onPressed: () => _openEditDialog(asg, teacherName),
                  icon: const Icon(Icons.edit, size: 15),
                  label: const Text('ویرایش', style: TextStyle(fontSize: 12)),
                  style: OutlinedButton.styleFrom(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  ),
                ),
                const SizedBox(width: 8),
                ElevatedButton.icon(
                  onPressed: () => _openSubmissionsSheet(asg),
                  icon: const Icon(Icons.inbox, size: 15),
                  label: Text(
                      'ارسال‌ها (${JalaliUtils.toPersianDigits(asg.submissionsCount.toString())})',
                      style: const TextStyle(fontSize: 12)),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0D9488),
                    foregroundColor: Colors.white,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  void _openCreateDialog(String teacherName) {
    final selClassId = ref.read(teacherAssignmentsSelectedClassProvider);
    final academicRepo = ref.read(academicRepositoryProvider);
    final selClass = academicRepo.classes.where((c) => c.id == selClassId).firstOrNull;
    final effTeacher = (teacherName.isNotEmpty && teacherName != 'استاد دوره')
        ? teacherName
        : (selClass != null && selClass.teacherName.isNotEmpty && selClass.teacherName != 'استاد دوره'
            ? selClass.teacherName
            : (academicRepo.teachers.where((t) => t.id == selClass?.teacherId).firstOrNull?.fullName ?? ''));
    showDialog(
      context: context,
      builder: (ctx) => CreateEditAssignmentDialog(
        defaultClassId: selClassId,
        instructorName: effTeacher,
      ),
    );
  }

  void _openEditDialog(AssignmentModel asg, String teacherName) {
    showDialog(
      context: context,
      builder: (ctx) => CreateEditAssignmentDialog(
        existingAssignment: asg,
        instructorName: teacherName,
      ),
    );
  }

  void _openSubmissionsSheet(AssignmentModel asg) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => AssignmentSubmissionsSheet(assignment: asg),
    );
  }

  void _confirmDeleteAssignment(AssignmentModel asg) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف تکلیف کلاسی'),
        content: Text(
            'آیا از حذف تکلیف «${asg.title}» در جلسه ${asg.sessionNumber} اطمینان دارید؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('انصراف'),
          ),
          ElevatedButton(
            onPressed: () async {
              await ref
                  .read(assignmentsControllerProvider.notifier)
                  .deleteAssignment(asg.id);
              Navigator.pop(ctx);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                      content: Text('تکلیف کلاسی با موفقیت حذف گردید')),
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
        title: const Text('راهنمای مدیریت تکالیف کلاسی'),
        content: const Text(
          'اساتید محترم می‌توانند برای هر جلسه از دوره‌های آموزشی، تکالیف عملی، صورت پروژه‌ها و فایل‌های راهنما را تعریف نمایند. شاگردان در پرتال خود تمرین را تحویل داده و استاد می‌تواند نمره و بازخورد اختصاصی را ثبت کند.',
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
