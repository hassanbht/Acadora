import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../application/branches_controller.dart';
import '../data/branches_repository.dart';
import 'widgets/room_schedule_card.dart';
import 'widgets/branch_switcher_dropdown.dart';
import '../../../../core/jalali_utils.dart';

class BranchManagementScreen extends ConsumerStatefulWidget {
  const BranchManagementScreen({super.key});

  @override
  ConsumerState<BranchManagementScreen> createState() => _BranchManagementScreenState();
}

class _BranchManagementScreenState extends ConsumerState<BranchManagementScreen> with SingleTickerProviderStateMixin {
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
        title: const Text('مدیریت شعب، آتلیه‌ها و استقرار اساتید'),
        actions: const [
          BranchSwitcherDropdown(),
          SizedBox(width: 12),
        ],
        bottom: TabBar(
          controller: _tabController,
          indicatorColor: const Color(0xFF0D9488),
          tabs: const [
            Tab(icon: Icon(Icons.meeting_room_outlined), text: 'وضعیت آتلیه‌ها و سانس‌ها'),
            Tab(icon: Icon(Icons.badge_outlined), text: 'استقرار و اعزام اساتید'),
          ],
        ),
      ),
      body: current == null
          ? const Center(child: CircularProgressIndicator())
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
                          Text(
                            current.name,
                            style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                            decoration: BoxDecoration(
                              color: Colors.white24,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              '${JalaliUtils.toPersianDigits(current.roomsCount.toString())} آتلیه فعال',
                              style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          const Icon(Icons.location_on, size: 14, color: Colors.white70),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              current.address,
                              style: const TextStyle(color: Colors.white70, fontSize: 11),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(Icons.phone, size: 14, color: Colors.white70),
                          const SizedBox(width: 4),
                          Text(
                            current.phone,
                            style: const TextStyle(color: Colors.white70, fontSize: 11),
                          ),
                          const Spacer(),
                          Text(
                            '${JalaliUtils.toPersianDigits(current.activeClassesCount.toString())} کلاس فعال در ترم جاری',
                            style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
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
                      state.roomSchedules.isEmpty
                          ? const Center(child: Text('هیچ آتلیه‌ای یافت نشد'))
                          : ListView.builder(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              itemCount: state.roomSchedules.length,
                              itemBuilder: (context, index) {
                                final room = state.roomSchedules[index];
                                return RoomScheduleCard(room: room);
                              },
                            ),

                      // Tab 2: Teacher Dispatches
                      state.teacherDispatches.isEmpty
                          ? const Center(child: Text('لیست اعزام اساتید یافت نشد'))
                          : ListView.builder(
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              itemCount: state.teacherDispatches.length,
                              itemBuilder: (context, index) {
                                final dispatch = state.teacherDispatches[index];
                                return Card(
                                  margin: const EdgeInsets.only(bottom: 12),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                                  child: Padding(
                                    padding: const EdgeInsets.all(14),
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            const CircleAvatar(
                                              backgroundColor: Color(0xFFE0F2FE),
                                              child: Icon(Icons.person, color: Color(0xFF0284C7)),
                                            ),
                                            const SizedBox(width: 12),
                                            Expanded(
                                              child: Column(
                                                crossAxisAlignment: CrossAxisAlignment.start,
                                                children: [
                                                  Text(
                                                    dispatch.teacherName,
                                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                                  ),
                                                  Text(
                                                    dispatch.specialty,
                                                    style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                                                  ),
                                                ],
                                              ),
                                            ),
                                          ],
                                        ),
                                        const Divider(height: 16),
                                        Row(
                                          children: [
                                            const Icon(Icons.domain, size: 16, color: Color(0xFF0D9488)),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                'شعب مستقر: ${dispatch.assignedBranches.join(' • ')}',
                                                style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            const Icon(Icons.calendar_today, size: 14, color: Colors.grey),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                dispatch.weeklyScheduleSummary,
                                                style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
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
                    ],
                  ),
                ),
              ],
            ),
    );
  }
}
