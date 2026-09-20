import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../application/branches_controller.dart';
import '../data/branches_repository.dart';
import '../../academic/data/academic_repository.dart';
import 'widgets/room_schedule_card.dart';
import 'widgets/room_management_dialog.dart';
import 'widgets/create_edit_branch_dialog.dart';
import 'widgets/branch_switcher_dropdown.dart';
import '../../../../core/jalali_utils.dart';

class BranchManagementScreen extends ConsumerStatefulWidget {
  const BranchManagementScreen({super.key});

  @override
  ConsumerState<BranchManagementScreen> createState() =>
      _BranchManagementScreenState();
}

class _BranchManagementScreenState extends ConsumerState<BranchManagementScreen>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(branchesControllerProvider);
    final theme = Theme.of(context);
    final current = state.currentBranch;

    return Scaffold(
      appBar: AppBar(
        title: const Text('مدیریت شعب، اتاق‌ها و استقرار اساتید'),
        actions: [
          if (current != null)
            IconButton(
              icon: const Icon(Icons.meeting_room_outlined),
              tooltip: 'مدیریت اتاق‌های این شعبه',
              onPressed: () => RoomManagementDialog.show(
                context,
                branchId: current.branchId,
                branchName: current.name,
              ),
            ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'به‌روزرسانی اطلاعات شعب و اتاق‌ها',
            onPressed: () async {
              await ref.read(branchesControllerProvider.notifier).refresh();
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('اطلاعات شعب و اتاق‌ها به‌روزرسانی شد'),
                    duration: Duration(seconds: 1),
                  ),
                );
              }
            },
          ),
          IconButton(
            icon: const Icon(Icons.add_business_outlined),
            tooltip: 'تعریف یا حذف شعب',
            onPressed: () => _showBranchCrudDialog(context),
          ),
          const BranchSwitcherDropdown(),
          const SizedBox(width: 8),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: const Color(0xFF0D9488),
          tabs: const [
            Tab(
                icon: Icon(Icons.meeting_room_outlined),
                text: 'وضعیت اتاق‌ها و سانس‌ها'),
            Tab(
                icon: Icon(Icons.badge_outlined),
                text: 'استقرار و اعزام اساتید'),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          if (_tabController.index == 0) {
            _showAddRoomDialog(context, current?.branchId ?? 'br-01');
          } else {
            _showAddDispatchDialog(context);
          }
        },
        icon: const Icon(Icons.add),
        label: Text(_tabController.index == 0
            ? 'افزودن اتاق جدید'
            : 'تخصیص استاد به شعبه'),
        backgroundColor: const Color(0xFF0D9488),
      ),
      body: current == null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.apartment_outlined,
                        size: 64, color: Colors.grey.shade400),
                    const SizedBox(height: 16),
                    const Text(
                      'هیچ شعبه‌ای در سامانه تعریف نشده است',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'جهت تخصیص اتاق‌ها، کارگاه‌ها و استقرار اساتید، ابتدا اولین شعبه آموزشگاه را تعریف کنید.',
                      textAlign: TextAlign.center,
                      style:
                          TextStyle(color: Colors.grey.shade600, fontSize: 13),
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton.icon(
                      onPressed: () {
                        showDialog(
                          context: context,
                          builder: (_) => const CreateEditBranchDialog(),
                        );
                      },
                      icon: const Icon(Icons.add_business),
                      label: const Text('تعریف اولین شعبه'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0D9488),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 20, vertical: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ],
                ),
              ),
            )
          : Column(
              children: [
                // Branch Info Header Banner
                Container(
                  margin: const EdgeInsets.all(16),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF0F766E), Color(0xFF0D9488)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Row(
                            children: [
                              Text(
                                current.name,
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 15),
                              ),
                              const SizedBox(width: 8),
                              InkWell(
                                onTap: () {
                                  showDialog(
                                    context: context,
                                    builder: (_) => CreateEditBranchDialog(
                                        branchToEdit: current),
                                  );
                                },
                                borderRadius: BorderRadius.circular(6),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 6, vertical: 2),
                                  decoration: BoxDecoration(
                                    color: Colors.white.withOpacity(0.2),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: const Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(Icons.edit,
                                          size: 12, color: Colors.white),
                                      SizedBox(width: 4),
                                      Text('ویرایش شعبه',
                                          style: TextStyle(
                                              color: Colors.white,
                                              fontSize: 10,
                                              fontWeight: FontWeight.w600)),
                                    ],
                                  ),
                                ),
                              ),
                            ],
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.white24,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${JalaliUtils.toPersianDigits(current.roomsCount.toString())} اتاق فعال',
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(Icons.location_on,
                              size: 14, color: Colors.white70),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              current.address,
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 11),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.phone,
                              size: 14, color: Colors.white70),
                          const SizedBox(width: 4),
                          Text(
                            current.phone,
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 11),
                          ),
                          const Spacer(),
                          Text(
                            '${JalaliUtils.toPersianDigits(current.activeClassesCount.toString())} کلاس فعال در ترم جاری',
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.bold),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                // Tabs content
                Expanded(
                  child: TabBarView(
                    controller: _tabController,
                    children: [
                      // Tab 1: Studio Rooms Timetable
                      RefreshIndicator(
                        onRefresh: () => ref
                            .read(branchesControllerProvider.notifier)
                            .refresh(),
                        color: const Color(0xFF0D9488),
                        child: state.roomSchedules.isEmpty
                            ? ListView(
                                children: const [
                                  SizedBox(height: 100),
                                  Center(child: Text('هیچ اتاق‌ای یافت نشد')),
                                ],
                              )
                            : ListView.builder(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 16),
                                itemCount: state.roomSchedules.length,
                                itemBuilder: (context, index) {
                                  final room = state.roomSchedules[index];
                                  return RoomScheduleCard(
                                    room: room,
                                    onDelete: () =>
                                        _confirmDeleteRoom(context, room),
                                  );
                                },
                              ),
                      ),

                      // Tab 2: Teacher Dispatches
                      RefreshIndicator(
                        onRefresh: () => ref
                            .read(branchesControllerProvider.notifier)
                            .refresh(),
                        color: const Color(0xFF0D9488),
                        child: state.teacherDispatches.isEmpty
                            ? ListView(
                                children: const [
                                  SizedBox(height: 100),
                                  Center(
                                      child:
                                          Text('لیست اعزام اساتید یافت نشد')),
                                ],
                              )
                            : ListView.builder(
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 16),
                                itemCount: state.teacherDispatches.length,
                                itemBuilder: (context, index) {
                                  final dispatch =
                                      state.teacherDispatches[index];
                                  return Card(
                                    margin: const EdgeInsets.only(bottom: 12),
                                    shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(14)),
                                    child: Padding(
                                      padding: const EdgeInsets.all(14),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              const CircleAvatar(
                                                backgroundColor:
                                                    Color(0xFFE0F2FE),
                                                child: Icon(Icons.person,
                                                    color: Color(0xFF0284C7)),
                                              ),
                                              const SizedBox(width: 12),
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    Text(
                                                      dispatch.teacherName,
                                                      style: const TextStyle(
                                                          fontWeight:
                                                              FontWeight.bold,
                                                          fontSize: 13),
                                                    ),
                                                    Text(
                                                      dispatch.specialty,
                                                      style: TextStyle(
                                                          fontSize: 11,
                                                          color: Colors
                                                              .grey.shade600),
                                                    ),
                                                  ],
                                                ),
                                              ),
                                              IconButton(
                                                icon: const Icon(
                                                    Icons.delete_outline,
                                                    color: Colors.red,
                                                    size: 20),
                                                tooltip: 'لغو استقرار استاد',
                                                onPressed: () =>
                                                    _confirmDeleteDispatch(
                                                        context, dispatch),
                                              ),
                                            ],
                                          ),
                                          const Divider(height: 16),
                                          Row(
                                            children: [
                                              const Icon(Icons.domain,
                                                  size: 16,
                                                  color: Color(0xFF0D9488)),
                                              const SizedBox(width: 6),
                                              Expanded(
                                                child: Text(
                                                  'شعب مستقر: ${dispatch.assignedBranches.join(' • ')}',
                                                  style: const TextStyle(
                                                      fontSize: 11,
                                                      fontWeight:
                                                          FontWeight.bold),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Row(
                                            children: [
                                              const Icon(Icons.calendar_today,
                                                  size: 14, color: Colors.grey),
                                              const SizedBox(width: 6),
                                              Expanded(
                                                child: Text(
                                                  dispatch
                                                      .weeklyScheduleSummary,
                                                  style: TextStyle(
                                                      fontSize: 11,
                                                      color:
                                                          Colors.grey.shade700),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                  );
                                },
                              ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    );
  }

  void _showBranchCrudDialog(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (sheetCtx) => Consumer(
        builder: (context, ref, _) {
          final state = ref.watch(branchesControllerProvider);
          return Container(
            padding: const EdgeInsets.all(20),
            height: MediaQuery.of(context).size.height * 0.75,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const Text('مدیریت شعب آموزشگاه',
                        style: TextStyle(
                            fontWeight: FontWeight.bold, fontSize: 15)),
                    ElevatedButton.icon(
                      onPressed: () {
                        showDialog(
                          context: context,
                          builder: (_) => const CreateEditBranchDialog(),
                        );
                      },
                      icon: const Icon(Icons.add, size: 16),
                      label: const Text('شعبه جدید',
                          style: TextStyle(fontSize: 12)),
                      style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0D9488),
                          foregroundColor: Colors.white),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                    'بر اساس قوانین پایداری سیستم، شعب دارای کلاس‌های فعال قابل حذف فیزیکی نیستند.',
                    style:
                        TextStyle(fontSize: 11, color: Colors.amber.shade900)),
                if (state.isLoading) ...[
                  const SizedBox(height: 8),
                  const LinearProgressIndicator(color: Color(0xFF0D9488)),
                ],
                const Divider(height: 20),
                Expanded(
                  child: state.branches.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.business_outlined,
                                  size: 48, color: Colors.grey.shade400),
                              const SizedBox(height: 12),
                              const Text('هیچ شعبه‌ای در سامانه وجود ندارد',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13)),
                              const SizedBox(height: 8),
                              const Text(
                                'برای تعریف شعبه جدید، روی دکمه «شعبه جدید» کلیک کنید.',
                                style:
                                    TextStyle(fontSize: 11, color: Colors.grey),
                              ),
                            ],
                          ),
                        )
                      : ListView.separated(
                          itemCount: state.branches.length,
                          separatorBuilder: (_, __) =>
                              const Divider(height: 12),
                          itemBuilder: (ctx, i) {
                            final b = state.branches[i];
                            final hasActiveClasses = b.activeClassesCount > 0;

                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: CircleAvatar(
                                backgroundColor: b.isOnline
                                    ? Colors.purple.shade50
                                    : const Color(0xFF0D9488).withOpacity(0.12),
                                child: Icon(
                                    b.isOnline
                                        ? Icons.laptop_chromebook
                                        : Icons.business,
                                    color: const Color(0xFF0D9488)),
                              ),
                              title: Text(b.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13)),
                              subtitle: Text(
                                  '${b.address}\nکلاس‌های فعال: ${b.activeClassesCount} • اتاق‌ها: ${b.roomsCount}',
                                  style: TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey.shade600)),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    icon: const Icon(Icons.edit_outlined,
                                        color: Color(0xFF0D9488), size: 20),
                                    tooltip: 'ویرایش مشخصات شعبه',
                                    onPressed: () {
                                      showDialog(
                                        context: context,
                                        builder: (_) => CreateEditBranchDialog(
                                            branchToEdit: b),
                                      );
                                    },
                                  ),
                                  IconButton(
                                    icon: Icon(Icons.delete_outline,
                                        color: hasActiveClasses
                                            ? Colors.grey
                                            : Colors.red,
                                        size: 20),
                                    tooltip: hasActiveClasses
                                        ? 'غیرقابل حذف (کلاس فعال دارد)'
                                        : 'حذف شعبه',
                                    onPressed: () {
                                      if (hasActiveClasses) {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                            content: Text(
                                                'خطای Invariant: شعبه «${b.name}» به علت داشتن ${b.activeClassesCount} کلاس فعال در جریان، قابل حذف نیست.'),
                                            backgroundColor:
                                                Colors.red.shade800,
                                          ),
                                        );
                                      } else {
                                        _confirmDeleteBranch(context, b);
                                      }
                                    },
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
        },
      ),
    );
  }

  void _confirmDeleteBranch(BuildContext context, BranchModel b) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف شعبه آموزشگاه'),
        content: Text('آیا از حذف شعبه «${b.name}» اطمینان دارید؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final res = await ref
                  .read(branchesControllerProvider.notifier)
                  .deleteBranch(b.branchId);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(res.isSuccess
                        ? 'شعبه با موفقیت حذف گردید'
                        : res.error.message),
                    backgroundColor: res.isSuccess ? Colors.green : Colors.red,
                  ),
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

  void _showAddRoomDialog(BuildContext context, String branchId) {
    final roomNameCtrl = TextEditingController();
    final capacityCtrl = TextEditingController(text: '12');
    const selectedType = 'general_class';

    showDialog(
      context: context,
      builder: (dCtx) => StatefulBuilder(
        builder: (context, setDState) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Text('تعریف اتاق / کارگاه جدید',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                    controller: roomNameCtrl,
                    decoration: const InputDecoration(
                        labelText: 'نام اتاق / کارگاه *',
                        prefixIcon: Icon(Icons.meeting_room))),
                const SizedBox(height: 10),
                TextField(
                    controller: capacityCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                        labelText: 'ظرفیت نفرات *',
                        prefixIcon: Icon(Icons.people_outline))),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dCtx),
                child: const Text('انصراف')),
            ElevatedButton(
              onPressed: () async {
                final name = roomNameCtrl.text.trim();
                final capacity = int.tryParse(capacityCtrl.text.trim()) ?? 10;
                if (name.isEmpty) return;
                Navigator.pop(dCtx);
                await ref.read(branchesControllerProvider.notifier).createRoom(
                      branchId: branchId,
                      roomName: name,
                      capacity: capacity,
                      roomType: selectedType,
                      timeSlotJalali: 'آماده تخصیص سانس',
                    );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text('اتاق جدید با موفقیت اضافه شد'),
                      backgroundColor: Color(0xFF0D9488)));
                }
              },
              style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0D9488),
                  foregroundColor: Colors.white),
              child: const Text('افزودن اتاق'),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDeleteRoom(BuildContext context, RoomScheduleModel room) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف اتاق / کارگاه'),
        content: Text('آیا از حذف «${room.roomName}» اطمینان دارید؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final res = await ref
                  .read(branchesControllerProvider.notifier)
                  .deleteRoom(room.branchId, room.roomId);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(res.isSuccess
                        ? 'اتاق با موفقیت حذف گردید'
                        : res.error.message),
                    backgroundColor: res.isSuccess ? Colors.green : Colors.red,
                  ),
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

  void _showAddDispatchDialog(BuildContext context) {
    final teachers = AcademicRepository.instance.teachers;
    String selectedTeacherId =
        teachers.isNotEmpty ? teachers.first.id : 'tch-01';
    final branches = ref.read(branchesControllerProvider).branches;
    final selectedBranchNames = <String>[
      branches.isNotEmpty ? branches.first.name : 'شعبه مرکزی'
    ];
    final scheduleCtrl = TextEditingController(text: 'شنبه و دوشنبه: عصر');

    showDialog(
      context: context,
      builder: (dCtx) => StatefulBuilder(
        builder: (context, setDState) => AlertDialog(
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
          title: const Text('تخصیص و اعزام استاد به شعب',
              style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: selectedTeacherId,
                  isExpanded: true,
                  decoration: const InputDecoration(
                      labelText: 'انتخاب استاد',
                      prefixIcon: Icon(Icons.person)),
                  items: teachers
                      .map((t) => DropdownMenuItem(
                          value: t.id,
                          child: Text('${t.fullName} (${t.skills ?? "مدرس"})',
                              style: const TextStyle(fontSize: 12))))
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setDState(() => selectedTeacherId = val);
                  },
                ),
                const SizedBox(height: 10),
                TextField(
                    controller: scheduleCtrl,
                    decoration: const InputDecoration(
                        labelText: 'برنامه روزها و سانس‌های هفتگی *',
                        prefixIcon: Icon(Icons.calendar_month))),
              ],
            ),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dCtx),
                child: const Text('انصراف')),
            ElevatedButton(
              onPressed: () async {
                final teacher =
                    teachers.firstWhere((t) => t.id == selectedTeacherId);
                Navigator.pop(dCtx);
                await ref
                    .read(branchesControllerProvider.notifier)
                    .addTeacherDispatch(
                      teacherId: teacher.id,
                      teacherName: teacher.fullName,
                      specialty: teacher.skills ?? 'مدرس تخصصی',
                      assignedBranches: selectedBranchNames,
                      weeklyScheduleSummary: scheduleCtrl.text.trim(),
                    );
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                      content: Text('استقرار استاد با موفقیت ثبت شد'),
                      backgroundColor: Color(0xFF0D9488)));
                }
              },
              style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0D9488),
                  foregroundColor: Colors.white),
              child: const Text('ثبت استقرار'),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDeleteDispatch(
      BuildContext context, TeacherDispatchModel dispatch) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('لغو اعزام و استقرار استاد'),
        content:
            Text('آیا از لغو استقرار «${dispatch.teacherName}» اطمینان دارید؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final res = await ref
                  .read(branchesControllerProvider.notifier)
                  .deleteTeacherDispatch(dispatch.teacherId);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(res.isSuccess
                        ? 'استقرار با موفقیت لغو شد'
                        : 'خطا در لغو استقرار'),
                    backgroundColor: res.isSuccess ? Colors.green : Colors.red,
                  ),
                );
              }
            },
            style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red, foregroundColor: Colors.white),
            child: const Text('تایید لغو'),
          ),
        ],
      ),
    );
  }
}
