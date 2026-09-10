import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/events_repository.dart';
import '../application/events_controller.dart';
import '../../../core/jalali_utils.dart';

final eventsReportSearchProvider =
    StateProvider.autoDispose<String>((ref) => '');

final eventsReportInstructorProvider =
    StateProvider.autoDispose<String>((ref) => 'همه مدرسین');

final eventsReportStatusProvider =
    StateProvider.autoDispose<String>((ref) => 'همه وضعیت‌ها');

class EventsComprehensiveReportScreen extends ConsumerStatefulWidget {
  const EventsComprehensiveReportScreen({super.key});

  @override
  ConsumerState<EventsComprehensiveReportScreen> createState() =>
      _EventsComprehensiveReportScreenState();
}

class _EventsComprehensiveReportScreenState
    extends ConsumerState<EventsComprehensiveReportScreen> {
  @override
  Widget build(BuildContext context) {
    final state = ref.watch(eventsControllerProvider);
    final searchQuery = ref.watch(eventsReportSearchProvider);
    final selectedInstructor = ref.watch(eventsReportInstructorProvider);
    final statusFilter = ref.watch(eventsReportStatusProvider);
    final allEvents = state.events;

    // Build distinct instructors list
    final instructorsSet = <String>{'همه مدرسین'};
    for (final ev in allEvents) {
      if (ev.instructorNames.isNotEmpty) {
        for (final item in ev.instructorNames.split(RegExp(r'[,،]'))) {
          final trimmed = item.trim();
          if (trimmed.isNotEmpty) instructorsSet.add(trimmed);
        }
      }
    }

    final effectiveInstructor = instructorsSet.contains(selectedInstructor)
        ? selectedInstructor
        : 'همه مدرسین';

    const statusOptions = [
      'همه وضعیت‌ها',
      'فعال/در حال ثبت‌نام',
      'تکمیل ظرفیت',
      'برگزارشده',
    ];
    final effectiveStatus = statusOptions.contains(statusFilter)
        ? statusFilter
        : 'همه وضعیت‌ها';

    final filteredEvents = allEvents.where((e) {
      if (effectiveInstructor != 'همه مدرسین' &&
          !e.instructorNames.contains(effectiveInstructor)) {
        return false;
      }
      if (effectiveStatus == 'فعال/در حال ثبت‌نام' && e.isPast) return false;
      if (effectiveStatus == 'برگزارشده' && !e.isPast) return false;
      if (effectiveStatus == 'تکمیل ظرفیت' && e.capacityRemaining > 0) return false;

      if (searchQuery.isNotEmpty) {
        final q = searchQuery.toLowerCase();
        return e.title.toLowerCase().contains(q) ||
            e.locationDetails.toLowerCase().contains(q) ||
            e.instructorNames.toLowerCase().contains(q);
      }
      return true;
    }).toList();

    // Summary calculations
    final totalCount = filteredEvents.length;
    final totalCapacity = filteredEvents.fold<int>(0, (s, e) => s + e.capacityTotal);
    final totalRegistered = filteredEvents.fold<int>(0, (s, e) => s + e.registeredCount);
    final totalRevenue = filteredEvents.fold<int>(0, (s, e) => s + (e.registeredCount * e.priceTomans));
    final occupancyRate = totalCapacity > 0 ? ((totalRegistered / totalCapacity) * 100).toStringAsFixed(1) : '0';

    return Scaffold(
      appBar: AppBar(
        title: const Text('گزارش تحلیلی و تجمیعی رویدادها و کارگاه‌ها'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'بارگذاری مجدد',
            onPressed: () => ref.read(eventsControllerProvider.notifier).loadEvents(),
          ),
        ],
      ),
      body: Column(
        children: [
          // Filter card
          Container(
            padding: const EdgeInsets.all(12),
            color: Colors.grey.shade50,
            child: Column(
              children: [
                TextField(
                  onChanged: (val) => ref.read(eventsReportSearchProvider.notifier).state = val.trim(),
                  decoration: InputDecoration(
                    hintText: 'جستجو در نام رویداد، استاد یا محل برگزاری...',
                    prefixIcon: const Icon(Icons.search, size: 20),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: effectiveInstructor,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'مدرس',
                          contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        ),
                        items: instructorsSet.map((ins) => DropdownMenuItem(value: ins, child: Text(ins, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12)))).toList(),
                        onChanged: (val) {
                          if (val != null) ref.read(eventsReportInstructorProvider.notifier).state = val;
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: DropdownButtonFormField<String>(
                        value: effectiveStatus,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'وضعیت',
                          contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                        ),
                        items: const [
                          DropdownMenuItem(value: 'همه وضعیت‌ها', child: Text('همه وضعیت‌ها', style: TextStyle(fontSize: 12))),
                          DropdownMenuItem(value: 'فعال/در حال ثبت‌نام', child: Text('در حال ثبت‌نام', style: TextStyle(fontSize: 12))),
                          DropdownMenuItem(value: 'تکمیل ظرفیت', child: Text('تکمیل ظرفیت', style: TextStyle(fontSize: 12))),
                          DropdownMenuItem(value: 'برگزارشده', child: Text('برگزارشده', style: TextStyle(fontSize: 12))),
                        ],
                        onChanged: (val) {
                          if (val != null) ref.read(eventsReportStatusProvider.notifier).state = val;
                        },
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Aggregate KPI Dashboard Banner
          Container(
            margin: const EdgeInsets.all(12),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0F766E), Color(0xFF0D9488)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildKpiItem('تعداد دوره‌ها', '$totalCount مورد'),
                _buildKpiItem('کل ظرفیت', '$totalCapacity نفر'),
                _buildKpiItem('ثبت‌نامی', '$totalRegistered نفر'),
                _buildKpiItem('ضریب اشغال', '$occupancyRate ٪'),
                _buildKpiItem('کل درآمد', '${_formatNumber(totalRevenue)} ت'),
              ],
            ),
          ),

          // Results List
          Expanded(
            child: filteredEvents.isEmpty
                ? const Center(child: Text('هیچ کارگاه یا رویدادی با این فیلترها یافت نشد.'))
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: filteredEvents.length,
                    itemBuilder: (context, idx) {
                      final ev = filteredEvents[idx];
                      final isFull = ev.capacityRemaining <= 0;

                      return Card(
                        margin: const EdgeInsets.only(bottom: 10),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        child: Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      ev.title,
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: isFull ? Colors.red.shade50 : Colors.teal.shade50,
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(color: isFull ? Colors.red.shade200 : Colors.teal.shade200),
                                    ),
                                    child: Text(
                                      isFull ? 'تکمیل ظرفیت' : 'ظرفیت باقیمانده: ${ev.capacityRemaining}',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.bold,
                                        color: isFull ? Colors.red.shade800 : Colors.teal.shade800,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  const Icon(Icons.calendar_today, size: 13, color: Colors.grey),
                                  const SizedBox(width: 4),
                                  Text(ev.jalaliDate, style: TextStyle(fontSize: 11, color: Colors.grey.shade700)),
                                  const SizedBox(width: 12),
                                  const Icon(Icons.person_pin_outlined, size: 14, color: Color(0xFF0D9488)),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      ev.instructorNames,
                                      style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600),
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'محل: ${ev.locationDetails}',
                                    style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                                  ),
                                  Text(
                                    'درآمد: ${_formatNumber(ev.registeredCount * ev.priceTomans)} تومان',
                                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Color(0xFF0F766E)),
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
    );
  }

  Widget _buildKpiItem(String label, String val) {
    return Column(
      children: [
        Text(val, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13)),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(color: Colors.white70, fontSize: 10)),
      ],
    );
  }

  String _formatNumber(num number) {
    return number.toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]}،',
        );
  }
}
