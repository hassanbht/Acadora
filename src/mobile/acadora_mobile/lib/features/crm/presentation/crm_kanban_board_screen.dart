import 'dart:ui';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../application/crm_controller.dart';
import '../data/crm_repository.dart';
import 'widgets/lead_card_widget.dart';
import 'widgets/quick_create_lead_dialog.dart';

final crmKanbanSearchQueryProvider =
    StateProvider.autoDispose<String>((ref) => '');

class CrmKanbanBoardScreen extends ConsumerStatefulWidget {
  const CrmKanbanBoardScreen({super.key});

  @override
  ConsumerState<CrmKanbanBoardScreen> createState() => _CrmKanbanBoardScreenState();
}

class _CrmKanbanBoardScreenState extends ConsumerState<CrmKanbanBoardScreen> {
  final _searchController = TextEditingController();
  final _horizontalScrollController = ScrollController();


  @override
  void dispose() {
    _searchController.dispose();
    _horizontalScrollController.dispose();
    super.dispose();
  }

  void _scrollHorizontal(double offsetDelta) {
    if (!_horizontalScrollController.hasClients) return;
    final target = (_horizontalScrollController.offset + offsetDelta).clamp(
      0.0,
      _horizontalScrollController.position.maxScrollExtent,
    );
    _horizontalScrollController.animateTo(
      target,
      duration: const Duration(milliseconds: 250),
      curve: Curves.easeInOut,
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(crmControllerProvider);
    final searchQuery = ref.watch(crmKanbanSearchQueryProvider);
    final theme = Theme.of(context);

    final filteredLeads = state.leads.where((l) {
      if (searchQuery.isEmpty) return true;
      final q = searchQuery.toLowerCase();
      return l.fullName.toLowerCase().contains(q) ||
          l.phoneNumber.contains(q) ||
          l.interestedCourseTitle.toLowerCase().contains(q);
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('پایپ‌لاین فروش و CRM سرنخ‌ها'),
        actions: [
          // Horizontal quick navigation buttons for Windows desktop
          IconButton(
            icon: const Icon(Icons.arrow_forward_ios, size: 18),
            tooltip: 'ستون بعدی (اسکرول به چپ/جلو)',
            onPressed: () => _scrollHorizontal(310),
          ),
          IconButton(
            icon: const Icon(Icons.arrow_back_ios, size: 18),
            tooltip: 'ستون قبلی (اسکرول به راست/عقب)',
            onPressed: () => _scrollHorizontal(-310),
          ),
          const SizedBox(width: 8),
          ElevatedButton.icon(
            onPressed: () {
              showDialog(
                context: context,
                builder: (context) => QuickCreateLeadDialog(
                  onSubmit: ({
                    required fullName,
                    required phoneNumber,
                    required source,
                    required interestedCourseTitle,
                    required assignedStaffName,
                    required nextFollowupJalali,
                    teacherName,
                    notes,
                  }) {
                    ref.read(crmControllerProvider.notifier).createLead(
                          fullName: fullName,
                          phoneNumber: phoneNumber,
                          source: source,
                          interestedCourseTitle: interestedCourseTitle,
                          assignedStaffName: assignedStaffName,
                          nextFollowupJalali: nextFollowupJalali,
                          teacherName: teacherName,
                          notes: notes,
                        );
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        backgroundColor: Color(0xFF10B981),
                        content: Text('سرنخ جدید با موفقیت در پایپ‌لاین ثبت شد.'),
                      ),
                    );
                  },
                ),
              );
            },
            icon: const Icon(Icons.add, size: 18),
            label: const Text('ثبت لید جدید', style: TextStyle(fontSize: 12)),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0D9488),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
            ),
          ),
          const SizedBox(width: 12),
        ],
      ),
      body: Column(
        children: [
          // Filter Search Bar
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _searchController,
                    decoration: InputDecoration(
                      hintText: 'جستجوی نام متقاضی، شماره تماس یا دوره...',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onChanged: (val) => ref.read(crmKanbanSearchQueryProvider.notifier).state = val.trim(),
                  ),
                ),
                if (searchQuery.isNotEmpty) ...[
                  const SizedBox(width: 8),
                  IconButton(
                    icon: const Icon(Icons.clear),
                    onPressed: () {
                      _searchController.clear();
                      ref.read(crmKanbanSearchQueryProvider.notifier).state = '';
                    },
                  ),
                ],
              ],
            ),
          ),

          // Kanban Horizontal Lanes with rich desktop scrolling support
          Expanded(
            child: state.stages.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : ScrollConfiguration(
                    behavior: ScrollConfiguration.of(context).copyWith(
                      dragDevices: {
                        PointerDeviceKind.touch,
                        PointerDeviceKind.mouse,
                        PointerDeviceKind.trackpad,
                        PointerDeviceKind.stylus,
                      },
                    ),
                    child: Scrollbar(
                      controller: _horizontalScrollController,
                      thumbVisibility: true,
                      trackVisibility: true,
                      thickness: 10,
                      radius: const Radius.circular(8),
                      child: Listener(
                        onPointerSignal: (pointerSignal) {
                          if (pointerSignal is PointerScrollEvent) {
                            if (pointerSignal.scrollDelta.dx != 0) {
                              _scrollHorizontal(pointerSignal.scrollDelta.dx);
                            } else if (pointerSignal.scrollDelta.dy != 0) {
                              // If mouse wheel without horizontal tilt, allow horizontal scroll over kanban
                              _scrollHorizontal(pointerSignal.scrollDelta.dy);
                            }
                          }
                        },
                        child: ListView.builder(
                          controller: _horizontalScrollController,
                          scrollDirection: Axis.horizontal,
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.only(left: 12, right: 12, top: 4, bottom: 16),
                          itemCount: state.stages.length,
                          itemBuilder: (context, index) {
                            final stage = state.stages[index];
                            final stageLeads = filteredLeads.where((l) => l.stage == stage.stageKey).toList();

                            return Container(
                              width: 290,
                              margin: const EdgeInsets.only(left: 12),
                              decoration: BoxDecoration(
                                color: Colors.grey.shade100,
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(color: Colors.grey.shade300),
                              ),
                              child: Column(
                                children: [
                                  // Column Header
                                  Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: Color(stage.badgeColorValue).withOpacity(0.12),
                                      borderRadius: const BorderRadius.vertical(top: Radius.circular(15)),
                                    ),
                                    child: Row(
                                      children: [
                                        CircleAvatar(
                                          radius: 5,
                                          backgroundColor: Color(stage.badgeColorValue),
                                        ),
                                        const SizedBox(width: 8),
                                        Expanded(
                                          child: Text(
                                            stage.title,
                                            style: TextStyle(
                                              fontWeight: FontWeight.bold,
                                              fontSize: 13,
                                              color: Color(stage.badgeColorValue),
                                            ),
                                          ),
                                        ),
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                          decoration: BoxDecoration(
                                            color: Colors.white,
                                            borderRadius: BorderRadius.circular(10),
                                          ),
                                          child: Text(
                                            stageLeads.length.toString(),
                                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),

                                  // Cards List in Column
                                  Expanded(
                                    child: stageLeads.isEmpty
                                        ? Center(
                                            child: Text(
                                              'هیچ موردی نیست',
                                              style: TextStyle(fontSize: 11, color: Colors.grey.shade500),
                                            ),
                                          )
                                        : ListView.builder(
                                            padding: const EdgeInsets.all(10),
                                            itemCount: stageLeads.length,
                                            itemBuilder: (context, cardIndex) {
                                              final lead = stageLeads[cardIndex];
                                                return LeadCardWidget(
                                                  lead: lead,
                                                  stages: state.stages,
                                                  onStageChanged: (newStage) {
                                                    ref.read(crmControllerProvider.notifier).moveLead(
                                                          leadId: lead.leadId,
                                                          newStage: newStage,
                                                        );
                                                  },
                                                  onAddNote: () {},
                                                  onEdit: () {
                                                    showDialog(
                                                      context: context,
                                                      builder: (context) => QuickCreateLeadDialog(
                                                        leadToEdit: lead,
                                                        onSubmit: ({
                                                          required fullName,
                                                          required phoneNumber,
                                                          required source,
                                                          required interestedCourseTitle,
                                                          required assignedStaffName,
                                                          required nextFollowupJalali,
                                                          teacherName,
                                                          notes,
                                                        }) {
                                                          ref.read(crmControllerProvider.notifier).updateLead(
                                                                leadId: lead.leadId,
                                                                fullName: fullName,
                                                                phoneNumber: phoneNumber,
                                                                source: source,
                                                                interestedCourseTitle: interestedCourseTitle,
                                                                assignedStaffName: assignedStaffName,
                                                                nextFollowupJalali: nextFollowupJalali,
                                                                teacherName: teacherName,
                                                                notes: notes,
                                                              );
                                                          ScaffoldMessenger.of(context).showSnackBar(
                                                            const SnackBar(
                                                              backgroundColor: Color(0xFF0D9488),
                                                              content: Text('اطلاعات سرنخ با موفقیت ویرایش شد.'),
                                                            ),
                                                          );
                                                        },
                                                      ),
                                                    );
                                                  },
                                                  onDelete: () {
                                                    showDialog(
                                                      context: context,
                                                      builder: (ctx) => AlertDialog(
                                                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                                                        title: const Row(
                                                          children: [
                                                            Icon(Icons.delete_forever, color: Colors.red, size: 24),
                                                            SizedBox(width: 8),
                                                            Text('حذف سرنخ', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                                                          ],
                                                        ),
                                                        content: Text(
                                                          'آیا از حذف سرنخ «${lead.fullName}» اطمینان دارید؟ این عملیات قابل بازگشت نیست.',
                                                          style: const TextStyle(fontSize: 13),
                                                        ),
                                                        actions: [
                                                          TextButton(
                                                            onPressed: () => Navigator.pop(ctx),
                                                            child: const Text('انصراف'),
                                                          ),
                                                          ElevatedButton.icon(
                                                            onPressed: () {
                                                              Navigator.pop(ctx);
                                                              ref.read(crmControllerProvider.notifier).deleteLead(lead.leadId);
                                                              ScaffoldMessenger.of(context).showSnackBar(
                                                                const SnackBar(
                                                                  backgroundColor: Colors.red,
                                                                  content: Text('سرنخ با موفقیت حذف شد.'),
                                                                ),
                                                              );
                                                            },
                                                            icon: const Icon(Icons.delete, size: 16),
                                                            label: const Text('حذف سرنخ'),
                                                            style: ElevatedButton.styleFrom(
                                                              backgroundColor: Colors.red,
                                                              foregroundColor: Colors.white,
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    );
                                                  },
                                                );
                                            },
                                          ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
  }
}
