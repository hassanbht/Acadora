import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../application/events_controller.dart';
import '../data/events_repository.dart';
import 'widgets/event_card_widget.dart';
import 'event_ticket_wallet_screen.dart';

class EventsCatalogScreen extends ConsumerStatefulWidget {
  const EventsCatalogScreen({super.key});

  @override
  ConsumerState<EventsCatalogScreen> createState() => _EventsCatalogScreenState();
}

class _EventsCatalogScreenState extends ConsumerState<EventsCatalogScreen> {
  final List<String> _categories = ['همه', 'مسترکلاس', 'ورکشاپ یک‌روزه', 'کودک و خلاقیت'];

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(eventsControllerProvider);
    final theme = Theme.of(context);

    final filteredEvents = state.events.where((e) {
      if (state.selectedCategory == 'همه') return true;
      return e.category == state.selectedCategory;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('رویدادها و کارگاه‌های ویژه'),
        actions: [
          IconButton(
            icon: const Icon(Icons.confirmation_number_outlined),
            tooltip: 'کیف بلیت‌های من',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const EventTicketWalletScreen()),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Category Choice Chips Row
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: Colors.grey.shade50,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _categories.map((cat) {
                  final isSelected = state.selectedCategory == cat;
                  return Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: ChoiceChip(
                      label: Text(cat),
                      selected: isSelected,
                      onSelected: (selected) {
                        if (selected) {
                          ref.read(eventsControllerProvider.notifier).setCategory(cat);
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
            child: state.events.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : filteredEvents.isEmpty
                    ? const Center(child: Text('کارگاهی در این دسته‌بندی یافت نشد', style: TextStyle(color: Colors.grey)))
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: filteredEvents.length,
                        itemBuilder: (context, index) {
                          final event = filteredEvents[index];
                          return EventCardWidget(
                            event: event,
                            onBook: () => _showBookingModal(context, event),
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

            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'رزرو بلیت: ${event.title}',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                  const SizedBox(height: 8),
                  Text(
                    '${event.jalaliDate} • ${event.location}',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                  const Divider(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('تعداد صندلی:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      Row(
                        children: [
                          IconButton(
                            icon: const Icon(Icons.remove_circle_outline),
                            onPressed: seats > 1 ? () => setModalState(() => seats--) : null,
                          ),
                          Text(
                            '$seats',
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
                          ),
                          IconButton(
                            icon: const Icon(Icons.add_circle_outline),
                            onPressed: seats < event.capacityRemaining ? () => setModalState(() => seats++) : null,
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('مبلغ قابل پرداخت:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      Text(
                        '${_formatNumber(total)} تومان',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF0D9488)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () async {
                        Navigator.pop(modalContext);
                        final res = await ref.read(eventsControllerProvider.notifier).bookTicket(
                              eventId: event.eventId,
                              attendeeName: 'آوا کاظمی',
                              seatsCount: seats,
                            );
                        if (res.isSuccess && mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              backgroundColor: Color(0xFF10B981),
                              content: Text('بلیت الکترونیک صادر شد و به کیف بلیت‌های شما اضافه گردید.'),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.check, size: 18),
                      label: const Text('تایید نهایی و صدور بلیت'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0D9488),
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      );
    },
  );
}

  String _formatNumber(num number) {
    return number.toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]}،',
        );
  }
}
