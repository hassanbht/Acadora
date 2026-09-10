import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/branches_controller.dart';
import '../../data/branches_repository.dart';
import 'create_edit_room_dialog.dart';

/// دیالوگ مدیریت کامل اتاق‌های یک شعبه: لیست، ویرایش، حذف و افزودن
class RoomManagementDialog extends ConsumerWidget {
  final String branchId;
  final String branchName;

  const RoomManagementDialog({
    super.key,
    required this.branchId,
    required this.branchName,
  });

  static Future<void> show(
    BuildContext context, {
    required String branchId,
    required String branchName,
  }) {
    return showDialog(
      context: context,
      builder: (_) => RoomManagementDialog(
        branchId: branchId,
        branchName: branchName,
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(branchesControllerProvider);
    final rooms = state.roomSchedules
        .where((r) => r.branchId == branchId)
        .toList();

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(22)),
      child: Container(
        width: 560,
        constraints: const BoxConstraints(maxHeight: 680),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // ─── Header ───
            Container(
              padding: const EdgeInsets.fromLTRB(20, 18, 12, 14),
              decoration: BoxDecoration(
                color: const Color(0xFF0D9488).withOpacity(0.08),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(22)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0D9488).withOpacity(0.15),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.meeting_room_outlined,
                        color: Color(0xFF0D9488), size: 24),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'مدیریت اتاق‌ها',
                          style: TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                        Text(
                          branchName,
                          style: const TextStyle(
                              color: Colors.grey, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                  TextButton.icon(
                    onPressed: () => _showAddRoom(context),
                    icon: const Icon(Icons.add, size: 18),
                    label: const Text('اتاق جدید'),
                    style: TextButton.styleFrom(
                      foregroundColor: const Color(0xFF0D9488),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),

            // ─── Body ───
            Flexible(
              child: rooms.isEmpty
                  ? _buildEmptyState(context)
                  : ListView.separated(
                      padding: const EdgeInsets.all(16),
                      itemCount: rooms.length,
                      separatorBuilder: (_, __) => const SizedBox(height: 8),
                      itemBuilder: (ctx, i) =>
                          _RoomTile(room: rooms[i], branchName: branchName),
                    ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(40),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.meeting_room_outlined,
              size: 56, color: Colors.grey.shade300),
          const SizedBox(height: 12),
          Text(
            'هیچ اتاقی برای این شعبه تعریف نشده',
            style: TextStyle(color: Colors.grey.shade500, fontSize: 14),
          ),
          const SizedBox(height: 16),
          ElevatedButton.icon(
            onPressed: () => _showAddRoom(context),
            icon: const Icon(Icons.add, size: 18),
            label: const Text('افزودن اتاق جدید'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF0D9488),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
          ),
        ],
      ),
    );
  }

  void _showAddRoom(BuildContext context) {
    showDialog(
      context: context,
      builder: (_) =>
          CreateEditRoomDialog(defaultBranchId: branchId),
    );
  }
}

class _RoomTile extends ConsumerWidget {
  final RoomScheduleModel room;
  final String branchName;

  const _RoomTile({required this.room, required this.branchName});

  static const Map<String, String> _roomTypeLabels = {
    'art_studio': 'اتاق طراحی و نقاشی',
    'digital_lab': 'سایت دیجیتال (Wacom)',
    'pottery_workshop': 'کارگاه سفال و مجسمه',
    'voice_studio': 'استودیو صدا و دوبلاژ',
    'general_class': 'کلاس عمومی',
  };

  static const Map<String, Color> _statusColors = {
    'available': Color(0xFF0D9488),
    'in_session': Color(0xFF2563EB),
    'cleaning': Color(0xFFD97706),
  };

  static const Map<String, String> _statusLabels = {
    'available': 'آزاد',
    'in_session': 'در جریان',
    'cleaning': 'نظافت',
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statusColor =
        _statusColors[room.status] ?? const Color(0xFF0D9488);
    final statusLabel = _statusLabels[room.status] ?? room.status;
    final typeLabel =
        _roomTypeLabels[room.roomType] ?? room.roomType;

    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: ListTile(
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
        leading: CircleAvatar(
          backgroundColor: statusColor.withOpacity(0.12),
          child: Icon(Icons.meeting_room_outlined,
              color: statusColor, size: 20),
        ),
        title: Text(
          room.roomName,
          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
        ),
        subtitle: Text(
          '$typeLabel  •  ظرفیت: ${room.capacity} نفر',
          style: const TextStyle(fontSize: 12, color: Colors.grey),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // وضعیت badge
            Container(
              padding:
                  const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: statusColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                statusLabel,
                style: TextStyle(
                    color: statusColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w600),
              ),
            ),
            const SizedBox(width: 8),
            // ویرایش
            IconButton(
              icon: const Icon(Icons.edit_outlined,
                  size: 19, color: Colors.blueGrey),
              tooltip: 'ویرایش اتاق',
              onPressed: () {
                showDialog(
                  context: context,
                  builder: (_) => CreateEditRoomDialog(
                    roomToEdit: room,
                    defaultBranchId: room.branchId.isNotEmpty ? room.branchId : null,
                  ),
                );
              },
            ),
            // حذف
            IconButton(
              icon: const Icon(Icons.delete_outline,
                  size: 19, color: Colors.red),
              tooltip: 'حذف اتاق',
              onPressed: () => _confirmDelete(context, ref),
            ),
          ],
        ),
      ),
    );
  }

  void _confirmDelete(BuildContext context, WidgetRef ref) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            const Icon(Icons.warning_amber_rounded, color: Colors.red),
            const SizedBox(width: 8),
            Flexible(
                child: Text('حذف اتاق «${room.roomName}»',
                    style: const TextStyle(fontSize: 15))),
          ],
        ),
        content: const Text(
          'آیا مطمئن هستید؟ اتاق‌هایی که کلاس فعال دارند قابل حذف نیستند.',
          style: TextStyle(fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('انصراف'),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              final result = await ref
                  .read(branchesControllerProvider.notifier)
                  .deleteRoom(room.branchId, room.roomId);
              if (context.mounted) {
                if (result.isSuccess) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('اتاق با موفقیت حذف شد'),
                      backgroundColor: Color(0xFF0D9488),
                    ),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text(result.error.message),
                      backgroundColor: Colors.red,
                    ),
                  );
                }
              }
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
            ),
            child: const Text('حذف اتاق'),
          ),
        ],
      ),
    );
  }
}
