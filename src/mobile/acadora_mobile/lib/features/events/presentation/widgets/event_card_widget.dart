import 'package:flutter/material.dart';
import '../../data/events_repository.dart';
import '../../../../core/jalali_utils.dart';
import '../../../../core/widgets/rich_text_editor.dart';

class EventCardWidget extends StatelessWidget {
  final EventModel event;
  final VoidCallback onBook;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final bool canManage;

  const EventCardWidget({
    super.key,
    required this.event,
    required this.onBook,
    this.onEdit,
    this.onDelete,
    this.canManage = false,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.only(bottom: 16),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Banner Gradient Header
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                colors: [Color(0xFF0F766E), Color(0xFF0D9488)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.white.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    event.category,
                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
                const Spacer(),
                if (canManage) ...[
                  IconButton(
                    icon: const Icon(Icons.edit_outlined, color: Colors.white, size: 18),
                    tooltip: 'ویرایش رویداد',
                    onPressed: onEdit,
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                  const SizedBox(width: 10),
                  IconButton(
                    icon: const Icon(Icons.delete_outline, color: Colors.white, size: 18),
                    tooltip: 'حذف رویداد',
                    onPressed: onDelete,
                    visualDensity: VisualDensity.compact,
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                  ),
                  const SizedBox(width: 10),
                ],
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: event.capacityRemaining <= 3 ? Colors.red.shade700 : Colors.black26,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    '${JalaliUtils.toPersianDigits(event.capacityRemaining.toString())} صندلی باقیمانده',
                    style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
          ),

          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  event.title,
                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.person_pin, size: 16, color: Color(0xFF0D9488)),
                    const SizedBox(width: 6),
                    Text(event.instructorName, style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.calendar_month, size: 16, color: Colors.grey),
                    const SizedBox(width: 6),
                    Text(event.jalaliDate, style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  children: [
                    const Icon(Icons.location_on_outlined, size: 16, color: Colors.grey),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(event.location, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                    ),
                  ],
                ),

                const SizedBox(height: 10),
                Text(
                  parseQuillDocument(event.description).toPlainText().trim(),
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade800),
                ),

                const Divider(height: 20),

                // Pricing & Booking Action
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('شهریه کارگاه:', style: TextStyle(fontSize: 11, color: Colors.grey)),
                        Text(
                          '${JalaliUtils.toPersianDigits(_formatNumber(event.priceTomans))} تومان',
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Color(0xFF0D9488)),
                        ),
                      ],
                    ),
                    ElevatedButton.icon(
                      onPressed: event.capacityRemaining > 0 ? onBook : null,
                      icon: const Icon(Icons.confirmation_number_outlined, size: 16),
                      label: Text(event.capacityRemaining > 0 ? 'رزرو و صدور بلیت' : 'تکمیل ظرفیت'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0D9488),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ],
                ),
              ],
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
