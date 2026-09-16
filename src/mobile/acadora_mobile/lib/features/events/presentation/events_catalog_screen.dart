import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../application/events_controller.dart';
import '../data/events_repository.dart';
import 'widgets/event_card_widget.dart';
import 'event_ticket_wallet_screen.dart';
import 'events_management_screen.dart';
import 'event_types_management_screen.dart';
import 'widgets/create_edit_event_dialog.dart';
import '../../auth/application/auth_controller.dart';
import '../../../core/jalali_utils.dart';
import '../../../core/widgets/thousands_separator_input_formatter.dart';
import 'package:shamsi_date/shamsi_date.dart';

class EventsCatalogScreen extends ConsumerStatefulWidget {
  const EventsCatalogScreen({super.key});

  @override
  ConsumerState<EventsCatalogScreen> createState() =>
      _EventsCatalogScreenState();
}

class _EventsCatalogScreenState extends ConsumerState<EventsCatalogScreen> {
  Color _parseColor(String hex) {
    try {
      final clean = hex.replaceAll('#', '').trim();
      return Color(int.parse('FF$clean', radix: 16));
    } catch (_) {
      return const Color(0xFF0D9488);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(eventsControllerProvider);
    final authState = ref.watch(authControllerProvider);
    final user = authState.session?.user;
    final isParentOrStudent = authState.activeExperience == 'parent' ||
        authState.activeExperience == 'student';
    final canManageEvents = !isParentOrStudent &&
        (authState.isAdmin ||
            authState.activeExperience == 'staff' ||
            authState.activeExperience == 'manager' ||
            (user?.capabilities.contains('events.manage') ?? false) ||
            user?.role == 'staff' ||
            user?.role == 'manager' ||
            user?.role == 'owner' ||
            user?.role == 'admin');
    final theme = Theme.of(context);

    final filteredEvents = state.events.where((e) {
      if (state.selectedCategory == 'همه') return true;
      return e.category == state.selectedCategory ||
          e.typePersian == state.selectedCategory ||
          e.type == state.selectedCategory;
    }).toList();

    final availableCategories = [
      'همه',
      ...state.eventTypes.where((t) => t.isActive).map((t) => t.name),
    ];

    return Scaffold(
      appBar: AppBar(
        title: const Text('رویدادها و کارگاه‌های ویژه'),
        actions: [
          if (canManageEvents) ...[
            IconButton(
              icon: const Icon(Icons.style_outlined),
              tooltip: 'مدیریت انواع رویداد',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) => const EventTypesManagementScreen()),
                );
              },
            ),
            IconButton(
              icon: const Icon(Icons.add_circle_outline),
              tooltip: 'تعریف رویداد جدید',
              onPressed: () => _showCreateEditDialog(context),
            ),
            IconButton(
              icon: const Icon(Icons.admin_panel_settings_outlined),
              tooltip: 'مدیریت و تعریف رویدادها',
              onPressed: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                      builder: (context) => const EventsManagementScreen()),
                );
              },
            ),
          ],
          IconButton(
            icon: const Icon(Icons.confirmation_number_outlined),
            tooltip: 'کیف بلیت‌های من',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                    builder: (context) => const EventTicketWalletScreen()),
              );
            },
          ),
        ],
      ),
      floatingActionButton: canManageEvents
          ? FloatingActionButton.extended(
              onPressed: () => _showCreateEditDialog(context),
              icon: const Icon(Icons.add),
              label: const Text('تعریف رویداد / کارگاه جدید'),
              backgroundColor: const Color(0xFF0D9488),
            )
          : null,
      body: Column(
        children: [
          // Category Choice Chips Row
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: Colors.grey.shade50,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: availableCategories.map((cat) {
                  final isSelected = state.selectedCategory == cat;
                  return Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: ChoiceChip(
                      label: Text(cat),
                      selected: isSelected,
                      onSelected: (selected) {
                        if (selected) {
                          ref
                              .read(eventsControllerProvider.notifier)
                              .setCategory(cat);
                        }
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
          ),

          const Divider(height: 1),

          // Events List
          Expanded(
            child: state.isLoading && state.events.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : state.events.isEmpty
                    ? const Center(
                        child: Text('هیچ کارگاهی یافت نشد',
                            style: TextStyle(color: Colors.grey)))
                    : filteredEvents.isEmpty
                        ? const Center(
                            child: Text('کارگاهی در این دسته‌بندی یافت نشد',
                                style: TextStyle(color: Colors.grey)))
                        : ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: filteredEvents.length,
                            itemBuilder: (context, index) {
                              final event = filteredEvents[index];
                              return EventCardWidget(
                                event: event,
                                canManage: canManageEvents,
                                onBook: () => _showBookingModal(context, event),
                                onEdit: canManageEvents
                                    ? () => _showCreateEditDialog(context,
                                        eventToEdit: event)
                                    : null,
                                onDelete: canManageEvents
                                    ? () => _confirmDelete(context, event)
                                    : null,
                              );
                            },
                          ),
          ),
        ],
      ),
    );
  }

  void _showBookingModal(BuildContext context, EventModel event) {
    var seats = 1;
    final currentUser = ref.read(authControllerProvider).session?.user;
    final nameController =
        TextEditingController(text: currentUser?.fullName ?? '');
    final phoneController =
        TextEditingController(text: currentUser?.phoneNumber ?? '');
    final formKey = GlobalKey<FormState>();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (modalContext) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final total = event.priceTomans * seats;

            return Padding(
              padding: EdgeInsets.only(
                bottom: MediaQuery.of(context).viewInsets.bottom,
              ),
              child: SafeArea(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(24),
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color:
                                    const Color(0xFF0D9488).withOpacity(0.12),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(Icons.event_seat,
                                  color: Color(0xFF0D9488), size: 22),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'رزرو بلیت: ${event.title}',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 15),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    '${event.jalaliDate} • ${event.location}',
                                    style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.grey.shade600),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 24),

                        // Attendee Name Input
                        TextFormField(
                          controller: nameController,
                          decoration: InputDecoration(
                            labelText: 'نام و نام خانوادگی شرکت‌کننده *',
                            hintText: '',
                            prefixIcon: const Icon(Icons.person_outline),
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12)),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 12),
                          ),
                          validator: (v) => (v == null || v.trim().isEmpty)
                              ? 'نام شرکت‌کننده الزامی است'
                              : null,
                        ),
                        const SizedBox(height: 12),

                        // Contact Mobile Input
                        TextFormField(
                          controller: phoneController,
                          keyboardType: TextInputType.phone,
                          decoration: InputDecoration(
                            labelText: 'شماره همراه جهت هماهنگی و پیامک *',
                            hintText: '',
                            prefixIcon:
                                const Icon(Icons.phone_android_outlined),
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12)),
                            contentPadding: const EdgeInsets.symmetric(
                                horizontal: 14, vertical: 12),
                          ),
                          validator: (v) => JalaliUtils.validateIranianMobile(v,
                              isRequired: true),
                        ),
                        const SizedBox(height: 16),

                        // Seats count selector
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('تعداد صندلی / بلیت:',
                                    style: TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 13)),
                                Text(
                                    'ظرفیت باقیمانده: ${JalaliUtils.formatNumber(event.capacityRemaining)} صندلی',
                                    style: TextStyle(
                                        fontSize: 11,
                                        color: Colors.grey.shade600)),
                              ],
                            ),
                            Row(
                              children: [
                                IconButton(
                                  icon: const Icon(Icons.remove_circle_outline,
                                      color: Color(0xFF0D9488)),
                                  onPressed: seats > 1
                                      ? () => setModalState(() => seats--)
                                      : null,
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: Colors.grey.shade100,
                                    borderRadius: BorderRadius.circular(8),
                                    border:
                                        Border.all(color: Colors.grey.shade300),
                                  ),
                                  child: Text(
                                    JalaliUtils.formatNumber(seats),
                                    style: const TextStyle(
                                        fontWeight: FontWeight.bold,
                                        fontSize: 16),
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.add_circle_outline,
                                      color: Color(0xFF0D9488)),
                                  onPressed: seats < event.capacityRemaining
                                      ? () => setModalState(() => seats++)
                                      : null,
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 16),

                        // Price Row
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: const Color(0xFF0D9488).withOpacity(0.08),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(
                                color:
                                    const Color(0xFF0D9488).withOpacity(0.2)),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('مبلغ نهایی پرداخت:',
                                  style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 13)),
                              Text(
                                JalaliUtils.formatPrice(total, unit: 'تومان'),
                                style: const TextStyle(
                                    fontWeight: FontWeight.bold,
                                    fontSize: 16,
                                    color: Color(0xFF0D9488)),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),

                        // Submit Button
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () async {
                              if (!formKey.currentState!.validate()) return;
                              Navigator.pop(modalContext);
                              final res = await ref
                                  .read(eventsControllerProvider.notifier)
                                  .bookTicket(
                                    eventId: event.eventId,
                                    attendeeName: nameController.text.trim(),
                                    phoneNumber: phoneController.text.trim(),
                                    seatsCount: seats,
                                  );
                              if (res.isSuccess && mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    backgroundColor: const Color(0xFF10B981),
                                    duration: const Duration(seconds: 4),
                                    content: Text(
                                        'بلیت برای «${nameController.text.trim()}» با موفقیت صادر و به کیف بلیت اضافه شد.'),
                                    action: SnackBarAction(
                                      label: 'مشاهده بلیت',
                                      textColor: Colors.white,
                                      onPressed: () {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                              builder: (context) =>
                                                  const EventTicketWalletScreen()),
                                        );
                                      },
                                    ),
                                  ),
                                );
                              }
                            },
                            icon: const Icon(Icons.check_circle_outline,
                                size: 18),
                            label:
                                const Text('تایید نهایی و صدور بلیت دیجیتال'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF0D9488),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12)),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _showCreateEditDialog(BuildContext context, {EventModel? eventToEdit}) {
    showDialog(
      context: context,
      builder: (dialogCtx) => CreateEditEventDialog(eventToEdit: eventToEdit),
    );
  }

  void _confirmDelete(BuildContext context, EventModel ev) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red),
            SizedBox(width: 8),
            Text('حذف رویداد / کارگاه',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Text(
            'آیا از حذف کارگاه «${ev.title}» اطمینان دارید؟ این عملیات قابل بازگشت نیست.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () async {
              Navigator.pop(ctx);
              final res = await ref
                  .read(eventsControllerProvider.notifier)
                  .deleteEvent(ev.id);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(res.isSuccess
                        ? 'کارگاه با موفقیت حذف گردید'
                        : 'خطا در حذف کارگاه'),
                    backgroundColor:
                        res.isSuccess ? const Color(0xFF10B981) : Colors.red,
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
}
