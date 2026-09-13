import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../application/events_controller.dart';
import '../data/events_repository.dart';
import 'event_types_management_screen.dart';
import 'events_comprehensive_report_screen.dart';
import '../../academic/data/academic_repository.dart';
import '../../branches/data/branches_repository.dart';
import '../../auth/application/auth_controller.dart';
import '../../../core/theme.dart';
import '../../../core/jalali_utils.dart';
import '../../../core/widgets/thousands_separator_input_formatter.dart';
import 'package:shamsi_date/shamsi_date.dart';

final eventsCategoryFilterProvider =
    StateProvider.autoDispose<String>((ref) => 'همه رویدادها');

class EventsManagementScreen extends ConsumerStatefulWidget {
  const EventsManagementScreen({super.key});

  @override
  ConsumerState<EventsManagementScreen> createState() =>
      _EventsManagementScreenState();
}

class _EventsManagementScreenState
    extends ConsumerState<EventsManagementScreen> {
  String _selectedCategory = 'همه';

  Color _parseColor(String hex) {
    try {
      final clean = hex.replaceAll('#', '').trim();
      return Color(int.parse('FF$clean', radix: 16));
    } catch (_) {
      return AcadoraTheme.primary;
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(eventsControllerProvider);
    final selectedCategory = ref.watch(eventsCategoryFilterProvider);
    final controller = ref.read(eventsControllerProvider.notifier);
    final authState = ref.watch(authControllerProvider);
    final user = authState.session?.user;

    final canCreateOrEditEvents = authState.isAdmin ||
        authState.activeExperience == 'staff' ||
        authState.activeExperience == 'manager' ||
        (user?.capabilities.contains('events.manage') ?? false) ||
        user?.role == 'staff' ||
        user?.role == 'manager' ||
        user?.role == 'owner';

    final filteredEvents = state.events.where((e) {
      if (_selectedCategory == 'همه') return true;
      return e.typePersian == _selectedCategory ||
          e.category == _selectedCategory ||
          e.type == _selectedCategory;
    }).toList();

    final activeCategories = [
      'همه',
      ...state.eventTypes.where((t) => t.isActive).map((t) => t.name),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('مدیریت رویدادها و کارگاه‌ها'),
        actions: [
          if (canCreateOrEditEvents)
            IconButton(
              icon: const Icon(Icons.style_outlined),
              tooltip: 'تعریف و مدیریت انواع رویداد',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) => const EventTypesManagementScreen()),
                );
              },
            ),
          IconButton(
            icon: const Icon(Icons.analytics_outlined),
            tooltip: 'گزارش تجمیعی کارگاه‌ها',
            onPressed: () => _showGlobalSummaryReport(context, state.events),
          ),
          IconButton(
            icon: const Icon(Icons.table_chart_outlined),
            tooltip: 'گزارش تحلیلی و جامع رویدادها',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (_) => const EventsComprehensiveReportScreen()),
              );
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'به‌روزرسانی لیست',
            onPressed: () => controller.loadEvents(),
          ),
        ],
      ),
      floatingActionButton: canCreateOrEditEvents
          ? FloatingActionButton.extended(
              onPressed: () => _showCreateEditDialog(context),
              icon: const Icon(Icons.add),
              label: const Text('تعریف رویداد / کارگاه جدید'),
              backgroundColor: AcadoraTheme.primary,
            )
          : null,
      body: Column(
        children: [
          // Filter Chips Row
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: Colors.grey.shade50,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: activeCategories.map((cat) {
                  final isSelected = selectedCategory == cat;
                  return Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: ChoiceChip(
                      label: Text(cat),
                      selected: isSelected,
                      onSelected: (selected) {
                        if (selected) {
                          ref.read(eventsCategoryFilterProvider.notifier).state = cat;
                        }
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
          ),

          const Divider(height: 1),

          // Content List
          Expanded(
            child: state.isLoading
                ? const Center(child: CircularProgressIndicator())
                : filteredEvents.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.event_busy,
                                size: 64, color: Colors.grey[400]),
                            const SizedBox(height: 12),
                            const Text(
                              'هیچ رویداد یا کارگاهی تعریف نشده است',
                              style: TextStyle(
                                  fontSize: 14,
                                  color: Colors.grey,
                                  fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 16),
                            ElevatedButton.icon(
                              onPressed: () => _showCreateEditDialog(context),
                              icon: const Icon(Icons.add, size: 18),
                              label: const Text('تعریف اولین کارگاه'),
                            ),
                          ],
                        ),
                      )
                    : RefreshIndicator(
                        onRefresh: () => controller.loadEvents(),
                        child: ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: filteredEvents.length,
                          itemBuilder: (context, index) {
                            final ev = filteredEvents[index];
                            return _buildEventCard(context, ev,
                                canManage: canCreateOrEditEvents);
                          },
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildEventCard(BuildContext context, EventModel ev,
      {required bool canManage}) {
    final controller = ref.read(eventsControllerProvider.notifier);

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Title & Type Badge
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: AcadoraTheme.primary.withAlpha(25),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    ev.typePersian,
                    style: const TextStyle(
                      color: AcadoraTheme.primaryDark,
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    ev.title,
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 15),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              ev.description,
              style:
                  TextStyle(color: Colors.grey[800], fontSize: 13, height: 1.4),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 12),

            // Badges Grid: Capacity, Duration, Price
            Wrap(
              spacing: 12,
              runSpacing: 8,
              children: [
                _buildInfoBadge(
                  icon: Icons.people_alt_outlined,
                  text:
                      'ظرفیت: ${JalaliUtils.formatNumber(ev.registeredCount)} از ${JalaliUtils.formatNumber(ev.capacity)} نفر (مانده: ${JalaliUtils.formatNumber(ev.remainingCapacity)})',
                  color: ev.remainingCapacity <= 3 ? Colors.red : Colors.teal,
                ),
                _buildInfoBadge(
                  icon: Icons.access_time,
                  text: 'مدت: ${JalaliUtils.toPersianDigits(ev.durationHours.toStringAsFixed(1))} ساعت',
                  color: Colors.blue[700]!,
                ),
                _buildInfoBadge(
                  icon: Icons.payments_outlined,
                  text: 'شهریه: ${JalaliUtils.formatPrice(ev.ticketPriceTomans, unit: 'تومان')}',
                  color: Colors.purple[700]!,
                ),
              ],
            ),
            const SizedBox(height: 10),

            // Instructor & Location
            Row(
              children: [
                const Icon(Icons.person_pin, size: 16, color: Colors.grey),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'مدرس: ${ev.instructorNames}',
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w600),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.location_on_outlined,
                    size: 16, color: Colors.grey),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    'محل برگزاری: ${ev.locationDetails}',
                    style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                  ),
                ),
              ],
            ),
            const Divider(height: 20),

            // Action Buttons Row: Attendees Report, Edit & Delete
            Row(
              children: [
                ElevatedButton.icon(
                  onPressed: () => _showAttendeesReport(context, ev),
                  icon: const Icon(Icons.people_alt_outlined, size: 16),
                  label: Text('گزارش افراد ثبت‌نامی (${ev.registeredCount})'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0D9488),
                    foregroundColor: Colors.white,
                    padding:
                        const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8)),
                  ),
                ),
                const Spacer(),
                if (canManage) ...[
                  OutlinedButton.icon(
                    onPressed: () =>
                        _showCreateEditDialog(context, eventToEdit: ev),
                    icon: const Icon(Icons.edit_outlined, size: 16),
                    label: const Text('ویرایش'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AcadoraTheme.primaryDark,
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8),
                    ),
                  ),
                  const SizedBox(width: 6),
                  OutlinedButton.icon(
                    onPressed: () => _confirmDelete(context, ev),
                    icon: const Icon(Icons.delete_outline, size: 16),
                    label: const Text('حذف'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red[700],
                      side: BorderSide(color: Colors.red.shade300),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 8),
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

  Widget _buildInfoBadge(
      {required IconData icon, required String text, required Color color}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withAlpha(20),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withAlpha(60)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            text,
            style: TextStyle(
                fontSize: 11, fontWeight: FontWeight.bold, color: color),
          ),
        ],
      ),
    );
  }

  void _showCreateEditDialog(BuildContext context, {EventModel? eventToEdit}) {
    final isEditing = eventToEdit != null;
    final titleController =
        TextEditingController(text: eventToEdit?.title ?? '');
    final descriptionController =
        TextEditingController(text: eventToEdit?.description ?? '');
    final instructorController =
        TextEditingController(text: eventToEdit?.instructorNames ?? '');
    final locationController =
        TextEditingController(text: eventToEdit?.locationDetails ?? '');
    final capacityController = TextEditingController(
        text: JalaliUtils.formatNumber(eventToEdit?.capacity ?? 20,
            persianDigits: false));
    final durationController = TextEditingController(
        text: (eventToEdit?.durationHours ?? 4.0).toString());
    final priceController = TextEditingController(
        text: JalaliUtils.formatNumber(eventToEdit?.ticketPriceTomans ?? 450000,
            persianDigits: false));
    final dateController = TextEditingController(
      text: eventToEdit != null
          ? JalaliUtils.toPersianDigits(
              JalaliUtils.formatJalali(eventToEdit.startDateTimeUtc))
          : JalaliUtils.toPersianDigits(JalaliUtils.formatJalali(
              DateTime.now().add(const Duration(days: 4)))),
    );

    final availableEventTypes = ref
        .read(eventsControllerProvider)
        .eventTypes
        .where((t) => t.isActive)
        .toList();
    String selectedTypeCode = availableEventTypes.isNotEmpty
        ? availableEventTypes.first.code
        : 'workshop';
    if (eventToEdit != null) {
      final match = availableEventTypes.firstWhere(
        (t) =>
            t.code.toLowerCase() == eventToEdit.type.toLowerCase() ||
            t.name == eventToEdit.type ||
            t.name == eventToEdit.typePersian,
        orElse: () => availableEventTypes.isNotEmpty
            ? availableEventTypes.first
            : EventTypeModel(id: '1', name: 'ورکشاپ آموزشی', code: 'workshop'),
      );
      selectedTypeCode = match.code;
    }

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(isEditing
                  ? 'ویرایش مشخصات کارگاه / رویداد'
                  : 'تعریف رویداد / کارگاه جدید'),
              content: SingleChildScrollView(
                child: SizedBox(
                  width: 460,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextField(
                        controller: titleController,
                        decoration: const InputDecoration(
                          labelText: 'عنوان کارگاه / رویداد *',
                          prefixIcon: Icon(Icons.title),
                        ),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        isExpanded: true,
                        value: availableEventTypes
                                .any((t) => t.code == selectedTypeCode)
                            ? selectedTypeCode
                            : (availableEventTypes.isNotEmpty
                                ? availableEventTypes.first.code
                                : null),
                        decoration: InputDecoration(
                          labelText: 'نوع رویداد',
                          prefixIcon: const Icon(Icons.category_outlined),
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.settings_outlined, size: 18),
                            tooltip: 'مدیریت انواع رویداد',
                            onPressed: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                    builder: (_) =>
                                        const EventTypesManagementScreen()),
                              );
                            },
                          ),
                        ),
                        items: availableEventTypes.map((t) {
                          final tColor = _parseColor(t.colorHex);
                          return DropdownMenuItem<String>(
                            value: t.code,
                            child: Row(
                              children: [
                                CircleAvatar(
                                    radius: 5, backgroundColor: tColor),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    t.name,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                        onChanged: (val) {
                          if (val != null) {
                            setDialogState(() => selectedTypeCode = val);
                          }
                        },
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: capacityController,
                              keyboardType: TextInputType.number,
                              inputFormatters: [
                                ThousandsSeparatorInputFormatter()
                              ],
                              decoration: const InputDecoration(
                                labelText: 'تعداد نفرات (ظرفیت) *',
                                prefixIcon: Icon(Icons.people_outline),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextField(
                              controller: durationController,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                      decimal: true),
                              decoration: const InputDecoration(
                                labelText: 'مدت زمان (ساعت) *',
                                prefixIcon: Icon(Icons.timer_outlined),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: priceController,
                        keyboardType: TextInputType.number,
                        inputFormatters: [ThousandsSeparatorInputFormatter()],
                        decoration: const InputDecoration(
                          labelText: 'شهریه / قیمت بلیت (تومان) *',
                          prefixIcon: Icon(Icons.monetization_on_outlined),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: dateController,
                        decoration: InputDecoration(
                          labelText: 'تاریخ برگزاری رویداد (شمسی) *',
                          hintText: 'مثال: ۱۴۰۵/۰۲/۱۵',
                          prefixIcon:
                              const Icon(Icons.calendar_today, size: 20),
                          suffixIcon: IconButton(
                            icon: const Icon(Icons.calendar_month,
                                color: Color(0xFF0D9488)),
                            tooltip: 'انتخاب از تقویم شمسی',
                            onPressed: () async {
                              final picked =
                                  await JalaliUtils.showJalaliDatePicker(
                                context,
                                initialDate: dateController.text,
                              );
                              if (picked != null) {
                                setDialogState(
                                    () => dateController.text = picked);
                              }
                            },
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: instructorController,
                        decoration: InputDecoration(
                          labelText: 'نام اساتید / مدرسان *',
                          prefixIcon: const Icon(Icons.person_pin_outlined),
                          suffixIcon: PopupMenuButton<String>(
                            icon: const Icon(
                                Icons.arrow_drop_down_circle_outlined,
                                color: Color(0xFF0D9488)),
                            tooltip: 'انتخاب از لیست اساتید آکادمی',
                            onSelected: (teacherName) {
                              setDialogState(() {
                                final current =
                                    instructorController.text.trim();
                                if (current.isEmpty) {
                                  instructorController.text = teacherName;
                                } else if (!current.contains(teacherName)) {
                                  instructorController.text =
                                      '$current، $teacherName';
                                }
                              });
                            },
                            itemBuilder: (ctx) =>
                                AcademicRepository.instance.teachers.map((t) {
                              return PopupMenuItem<String>(
                                value: t.fullName,
                                child: Row(
                                  children: [
                                    const Icon(Icons.person,
                                        size: 16, color: Color(0xFF0D9488)),
                                    const SizedBox(width: 8),
                                    Text(
                                        '${t.fullName} (${t.skills ?? "مدرس تخصصی"})'),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: locationController,
                        decoration: InputDecoration(
                          labelText: 'محل برگزاری (اتاق / شعبه / لینک)',
                          prefixIcon: const Icon(Icons.place_outlined),
                          suffixIcon: PopupMenuButton<String>(
                            icon: const Icon(Icons.room_outlined,
                                color: Color(0xFF0D9488)),
                            tooltip: 'انتخاب از اتاق‌ها و شعب تعریف‌شده',
                            onSelected: (locName) {
                              setDialogState(() {
                                locationController.text = locName;
                              });
                            },
                            itemBuilder: (ctx) => [
                              ...BranchesRepository.sampleBranches
                                  .map((b) => PopupMenuItem<String>(
                                        value: b.name,
                                        child: Row(
                                          children: [
                                            const Icon(Icons.domain,
                                                size: 16,
                                                color: Color(0xFF0F766E)),
                                            const SizedBox(width: 8),
                                            Text(b.name),
                                          ],
                                        ),
                                      )),
                              ...BranchesRepository.sampleRoomSchedules
                                  .map((r) => PopupMenuItem<String>(
                                        value:
                                            '${r.roomName} (ظرفیت ${r.capacity})',
                                        child: Row(
                                          children: [
                                            const Icon(Icons.meeting_room,
                                                size: 16,
                                                color: Color(0xFF0D9488)),
                                            const SizedBox(width: 8),
                                            Text(
                                                '${r.roomName} (ظرفیت ${r.capacity})'),
                                          ],
                                        ),
                                      )),
                            ],
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: descriptionController,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'توضیحات و سرفصل‌ها',
                          alignLabelWithHint: true,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(dialogCtx),
                  child: const Text('انصراف'),
                ),
                ElevatedButton(
                  onPressed: () async {
                    final title = titleController.text.trim();
                    if (title.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                            content: Text('عنوان کارگاه الزامی است')),
                      );
                      return;
                    }

                    final capacity =
                        ThousandsSeparatorInputFormatter.toInt(
                            capacityController.text, 20);
                    final durationHours =
                        double.tryParse(durationController.text.trim()) ?? 3.0;
                    final priceTomans =
                        ThousandsSeparatorInputFormatter.toInt(
                            priceController.text, 0);
                    final instructors = instructorController.text.trim();
                    final location = locationController.text.trim();
                    final description = descriptionController.text.trim();

                    DateTime start;
                    try {
                      final clean = JalaliUtils.toEnglishDigits(
                          dateController.text.trim());
                      final parts = clean.split(RegExp(r'[/\\-]'));
                      if (parts.length == 3) {
                        final y = int.parse(parts[0]);
                        final m = int.parse(parts[1]);
                        final d = int.parse(parts[2]);
                        start = Jalali(y, m, d, 16, 0).toDateTime();
                      } else {
                        start = DateTime.now().add(const Duration(days: 4));
                      }
                    } catch (_) {
                      start = DateTime.now().add(const Duration(days: 4));
                    }
                    final end = start
                        .add(Duration(minutes: (durationHours * 60).round()));

                    final typeInt = selectedTypeCode == 'seminar'
                        ? 2
                        : selectedTypeCode == 'exhibition'
                            ? 3
                            : selectedTypeCode == 'competition'
                                ? 4
                                : 1;

                    Navigator.pop(dialogCtx);

                    if (isEditing) {
                      final res = await ref
                          .read(eventsControllerProvider.notifier)
                          .updateEvent(
                            id: eventToEdit.id,
                            title: title,
                            description: description,
                            type: selectedTypeCode,
                            typeInt: typeInt,
                            startDateTimeUtc: start,
                            endDateTimeUtc: end,
                            capacity: capacity,
                            ticketPriceTomans: priceTomans,
                            instructorNames: instructors,
                            locationDetails: location,
                          );

                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(res.isSuccess
                                ? 'کارگاه با موفقیت به روز شد'
                                : 'خطا: ${res.error.message}'),
                            backgroundColor:
                                res.isSuccess ? Colors.green : Colors.red,
                          ),
                        );
                      }
                    } else {
                      final res = await ref
                          .read(eventsControllerProvider.notifier)
                          .createEvent(
                            title: title,
                            description: description,
                            type: selectedTypeCode,
                            typeInt: typeInt,
                            startDateTimeUtc: start,
                            endDateTimeUtc: end,
                            capacity: capacity,
                            ticketPriceTomans: priceTomans,
                            instructorNames: instructors,
                            locationDetails: location,
                          );

                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(res.isSuccess
                                ? 'کارگاه جدید با موفقیت ایجاد شد'
                                : 'خطا: ${res.error.message}'),
                            backgroundColor:
                                res.isSuccess ? Colors.green : Colors.red,
                          ),
                        );
                      }
                    }
                  },
                  child: Text(isEditing ? 'ذخیره تغییرات' : 'ایجاد کارگاه'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _confirmDelete(BuildContext context, EventModel ev) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف رویداد / کارگاه'),
        content: Text('آیا از حذف کارگاه «${ev.title}» اطمینان دارید؟'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              Navigator.pop(ctx);
              final res = await ref
                  .read(eventsControllerProvider.notifier)
                  .deleteEvent(ev.id);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(res.isSuccess
                        ? 'کارگاه با موفقیت حذف گردید'
                        : 'خطا در حذف کارگاه'),
                    backgroundColor: res.isSuccess ? Colors.green : Colors.red,
                  ),
                );
              }
            },
            child: const Text('حذف نهایی'),
          ),
        ],
      ),
    );
  }

  void _showAttendeesReport(BuildContext context, EventModel ev) async {
    final attendees = await ref
        .read(eventsControllerProvider.notifier)
        .getAttendeesForEvent(ev.eventId);
    if (!context.mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        String searchQuery = '';
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final filteredAttendees = attendees.where((a) {
              if (searchQuery.isEmpty) return true;
              final clean = searchQuery.trim().toLowerCase();
              return a.attendeeName.toLowerCase().contains(clean) ||
                  a.phoneNumber.contains(clean);
            }).toList();

            final totalPaidTomans = attendees.fold<int>(
                0,
                (sum, a) =>
                    sum +
                    (a.paidAmountTomans > 0
                        ? a.paidAmountTomans
                        : a.seatsCount * ev.priceTomans));

            return Container(
              height: MediaQuery.of(context).size.height * 0.85,
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Drag handle
                  Center(
                    child: Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey.shade300,
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),

                  // Header
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0D9488).withOpacity(0.12),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.people_alt,
                            color: Color(0xFF0D9488), size: 24),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'گزارش ثبت‌نام‌شدگان: ${ev.title}',
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 15),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${ev.jalaliDate} • مدرس: ${ev.instructorNames}',
                              style: TextStyle(
                                  fontSize: 11, color: Colors.grey.shade600),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(ctx),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),

                  // Statistics Banner
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        _buildMetricCol('کل صندلی‌ها',
                            '${ev.capacityTotal} نفر', Colors.grey.shade800),
                        _buildMetricCol(
                            'ثبت‌نام شده',
                            '${ev.registeredCount} نفر',
                            const Color(0xFF0D9488)),
                        _buildMetricCol(
                            'باقیمانده',
                            '${ev.capacityRemaining} نفر',
                            Colors.amber.shade800),
                        _buildMetricCol(
                            'درآمد حاصله',
                            '${_formatNumber(totalPaidTomans)} ت',
                            Colors.teal.shade800),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),

                  // Search Field
                  TextField(
                    onChanged: (val) => setSheetState(() => searchQuery = val),
                    decoration: InputDecoration(
                      hintText: 'جستجو نام یا شماره شرکت‌کننده...',
                      prefixIcon: const Icon(Icons.search, size: 20),
                      filled: true,
                      fillColor: Colors.grey.shade100,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14, vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // Attendees List
                  Expanded(
                    child: filteredAttendees.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.person_off_outlined,
                                    size: 48, color: Colors.grey.shade400),
                                const SizedBox(height: 8),
                                Text(
                                  attendees.isEmpty
                                      ? 'هنوز فردی در این کارگاه ثبت‌نام نکرده است'
                                      : 'موردی با این مشخصات یافت نشد',
                                  style: TextStyle(
                                      fontSize: 13,
                                      color: Colors.grey.shade600),
                                ),
                              ],
                            ),
                          )
                        : ListView.separated(
                            itemCount: filteredAttendees.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 8),
                            itemBuilder: (context, idx) {
                              final item = filteredAttendees[idx];
                              final isCheckedIn = item.status == 'checked_in';

                              return Container(
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(12),
                                  border:
                                      Border.all(color: Colors.grey.shade200),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.02),
                                      blurRadius: 4,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                child: Row(
                                  children: [
                                    CircleAvatar(
                                      backgroundColor: isCheckedIn
                                          ? Colors.blue.shade50
                                          : const Color(0xFF0D9488)
                                              .withOpacity(0.12),
                                      child: Icon(
                                        isCheckedIn
                                            ? Icons.verified
                                            : Icons.person,
                                        color: isCheckedIn
                                            ? Colors.blue
                                            : const Color(0xFF0D9488),
                                        size: 20,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Text(
                                                item.attendeeName,
                                                style: const TextStyle(
                                                    fontWeight: FontWeight.bold,
                                                    fontSize: 13),
                                              ),
                                              const SizedBox(width: 8),
                                              Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                        horizontal: 6,
                                                        vertical: 2),
                                                decoration: BoxDecoration(
                                                  color: isCheckedIn
                                                      ? Colors.blue.shade50
                                                      : Colors.green.shade50,
                                                  borderRadius:
                                                      BorderRadius.circular(4),
                                                ),
                                                child: Text(
                                                  isCheckedIn
                                                      ? 'حضور یافته'
                                                      : 'بلیت معتبر',
                                                  style: TextStyle(
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.bold,
                                                    color: isCheckedIn
                                                        ? Colors.blue.shade800
                                                        : Colors.green.shade800,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            'تلفن: ${item.phoneNumber} • ${item.seatsCount} صندلی • ثبت: ${item.bookedAtJalali}',
                                            style: TextStyle(
                                                fontSize: 11,
                                                color: Colors.grey.shade600),
                                          ),
                                        ],
                                      ),
                                    ),
                                    if (!isCheckedIn)
                                      OutlinedButton(
                                        onPressed: () async {
                                          await ref
                                              .read(eventsControllerProvider
                                                  .notifier)
                                              .checkinTicket(item.ticketId);
                                          setSheetState(() {
                                            final targetIdx =
                                                attendees.indexWhere((t) =>
                                                    t.ticketId ==
                                                    item.ticketId);
                                            if (targetIdx != -1) {
                                              attendees[targetIdx] =
                                                  attendees[targetIdx].copyWith(
                                                      status: 'checked_in');
                                            }
                                          });
                                          if (context.mounted) {
                                            ScaffoldMessenger.of(context)
                                                .showSnackBar(
                                              SnackBar(
                                                  content: Text(
                                                      'ورود «${item.attendeeName}» ثبت شد.')),
                                            );
                                          }
                                        },
                                        style: OutlinedButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 10, vertical: 4),
                                          side: const BorderSide(
                                              color: Color(0xFF0D9488)),
                                          shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(8)),
                                        ),
                                        child: const Text('ثبت ورود',
                                            style: TextStyle(
                                                fontSize: 11,
                                                color: Color(0xFF0D9488))),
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
        );
      },
    );
  }

  Widget _buildMetricCol(String label, String value, Color color) {
    return Column(
      children: [
        Text(value,
            style: TextStyle(
                fontWeight: FontWeight.bold, fontSize: 13, color: color)),
        const SizedBox(height: 2),
        Text(label,
            style: TextStyle(fontSize: 10, color: Colors.grey.shade600)),
      ],
    );
  }

  void _showGlobalSummaryReport(BuildContext context, List<EventModel> events) {
    final totalEvents = events.length;
    final totalCapacity = events.fold<int>(0, (s, e) => s + e.capacityTotal);
    final totalRegistered =
        events.fold<int>(0, (s, e) => s + e.registeredCount);
    final totalRevenue =
        events.fold<int>(0, (s, e) => s + (e.registeredCount * e.priceTomans));
    final occupancyRate = totalCapacity > 0
        ? ((totalRegistered / totalCapacity) * 100).toStringAsFixed(1)
        : '0';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.analytics, color: Color(0xFF0D9488)),
            SizedBox(width: 8),
            Text('گزارش جامع رویدادها و کارگاه‌ها',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _buildSummaryTile('تعداد کل رویدادها و کارگاه‌ها',
                '$totalEvents دوره', Icons.celebration_outlined),
            _buildSummaryTile('مجموع کل صندلی‌ها و ظرفیت',
                '$totalCapacity صندلی', Icons.event_seat_outlined),
            _buildSummaryTile('تعداد افراد ثبت‌نامی تا امروز',
                '$totalRegistered نفر', Icons.group_outlined),
            _buildSummaryTile('درصد تکمیل ظرفیت (ضریب اشغال)',
                '$occupancyRate ٪', Icons.pie_chart_outline),
            const Divider(height: 20),
            _buildSummaryTile(
              'مجموع درآمدهای بلیت و کارگاه‌ها',
              '${_formatNumber(totalRevenue)} تومان',
              Icons.account_balance_wallet_outlined,
              isHighlight: true,
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0D9488),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('بستن گزارش'),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryTile(String title, String value, IconData icon,
      {bool isHighlight = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Row(
        children: [
          Icon(icon,
              size: 18,
              color:
                  isHighlight ? const Color(0xFF0D9488) : Colors.grey.shade600),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 12,
                color: isHighlight
                    ? const Color(0xFF0D9488)
                    : Colors.grey.shade800,
                fontWeight: isHighlight ? FontWeight.bold : FontWeight.normal,
              ),
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.bold,
              color: isHighlight ? const Color(0xFF0D9488) : Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  String _formatNumber(num number) {
    return number.toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]}،',
        );
  }
}
