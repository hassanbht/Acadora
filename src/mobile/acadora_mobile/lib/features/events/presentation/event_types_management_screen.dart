import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../application/events_controller.dart';
import '../data/events_repository.dart';
import '../../auth/application/auth_controller.dart';
import '../../../core/theme.dart';

final eventTypesSearchQueryProvider =
    StateProvider.autoDispose<String>((ref) => '');

class EventTypesManagementScreen extends ConsumerStatefulWidget {
  const EventTypesManagementScreen({super.key});

  @override
  ConsumerState<EventTypesManagementScreen> createState() => _EventTypesManagementScreenState();
}

class _EventTypesManagementScreenState extends ConsumerState<EventTypesManagementScreen> {


  static const List<Map<String, dynamic>> _presetColors = [
    {'name': 'فیروزه‌ای (پیش‌فرض)', 'hex': '#0D9488', 'color': Color(0xFF0D9488)},
    {'name': 'آبی نفتی', 'hex': '#2563EB', 'color': Color(0xFF2563EB)},
    {'name': 'بنفش سلطنتی', 'hex': '#7C3AED', 'color': Color(0xFF7C3AED)},
    {'name': 'کهربایی / طلایی', 'hex': '#D97706', 'color': Color(0xFFD97706)},
    {'name': 'قرمز یاقوتی', 'hex': '#DC2626', 'color': Color(0xFFDC2626)},
    {'name': 'سبز زمردی', 'hex': '#059669', 'color': Color(0xFF059669)},
    {'name': 'صورتی فانتزی', 'hex': '#DB2777', 'color': Color(0xFFDB2777)},
    {'name': 'نیلی تیره', 'hex': '#4F46E5', 'color': Color(0xFF4F46E5)},
  ];

  static const List<Map<String, dynamic>> _presetIcons = [
    {'name': 'آموزش و کلاس', 'key': 'school', 'icon': Icons.school_outlined},
    {'name': 'کارگاه هنری', 'key': 'palette', 'icon': Icons.palette_outlined},
    {'name': 'همایش و سمینار', 'key': 'groups', 'icon': Icons.groups_outlined},
    {'name': 'مسابقه و جام', 'key': 'emoji_events', 'icon': Icons.emoji_events_outlined},
    {'name': 'مسترکلاس برتر', 'key': 'workspace_premium', 'icon': Icons.workspace_premium_outlined},
    {'name': 'خانواده و کودک', 'key': 'family_restroom', 'icon': Icons.family_restroom_outlined},
    {'name': 'عکاسی و تصویر', 'key': 'camera_alt', 'icon': Icons.camera_alt_outlined},
    {'name': 'موسیقی و صدا', 'key': 'music_note', 'icon': Icons.music_note_outlined},
    {'name': 'کدنویسی و بازی', 'key': 'code', 'icon': Icons.code_outlined},
    {'name': 'رویداد عمومی', 'key': 'category', 'icon': Icons.category_outlined},
  ];

  IconData _resolveIcon(String iconName) {
    final found = _presetIcons.firstWhere(
      (i) => i['key'] == iconName,
      orElse: () => _presetIcons.last,
    );
    return found['icon'] as IconData;
  }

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
    final authState = ref.watch(authControllerProvider);
    final user = authState.session?.user;
    final searchQuery = ref.watch(eventTypesSearchQueryProvider);

    final canManage = authState.isAdmin ||
        authState.activeExperience == 'staff' ||
        authState.activeExperience == 'manager' ||
        (user?.capabilities.contains('events.manage') ?? false) ||
        user?.role == 'staff' ||
        user?.role == 'manager' ||
        user?.role == 'owner';

    final filteredTypes = state.eventTypes.where((t) {
      if (searchQuery.isEmpty) return true;
      final q = searchQuery.toLowerCase().trim();
      return t.name.toLowerCase().contains(q) ||
          t.code.toLowerCase().contains(q) ||
          (t.description?.toLowerCase().contains(q) ?? false);
    }).toList();

    final activeCount = state.eventTypes.where((t) => t.isActive).length;

    return Scaffold(
      appBar: AppBar(
        title: const Text('تعریف و مدیریت انواع رویداد'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'به‌روزرسانی',
            onPressed: () => ref.read(eventsControllerProvider.notifier).loadEventTypes(),
          ),
        ],
      ),
      floatingActionButton: canManage
          ? FloatingActionButton.extended(
              onPressed: () => _showCreateEditDialog(context),
              icon: const Icon(Icons.add),
              label: const Text('تعریف نوع رویداد جدید'),
              backgroundColor: AcadoraTheme.primary,
            )
          : null,
      body: Column(
        children: [
          // Header Stats Card
          Container(
            margin: const EdgeInsets.all(16),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [AcadoraTheme.primary, const Color(0xFF0F766E)],
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
              ),
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                  color: AcadoraTheme.primary.withAlpha(50),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Row(
              children: [
                const Icon(Icons.style_outlined, color: Colors.white, size: 40),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'دسته‌بندی و انواع رویدادها و کارگاه‌ها',
                        style: TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'مجموع انواع رویداد: ${state.eventTypes.length} مورد ($activeCount فعال)',
                        style: const TextStyle(color: Colors.white70, fontSize: 12),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // Search Field
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: TextField(
              decoration: InputDecoration(
                hintText: 'جستجوی نام یا کد نوع رویداد...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () => ref.read(eventTypesSearchQueryProvider.notifier).state = '',
                      )
                    : null,
                filled: true,
                fillColor: Colors.grey.shade100,
                contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 16),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
              onChanged: (val) => ref.read(eventTypesSearchQueryProvider.notifier).state = val,
            ),
          ),
          const SizedBox(height: 12),

          // List of Event Types
          Expanded(
            child: state.isLoading && state.eventTypes.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : filteredTypes.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.category_outlined, size: 64, color: Colors.grey[400]),
                            const SizedBox(height: 12),
                            const Text(
                              'هیچ نوع رویدادی یافت نشد',
                              style: TextStyle(fontSize: 14, color: Colors.grey, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 12),
                            if (canManage)
                              ElevatedButton.icon(
                                onPressed: () => _showCreateEditDialog(context),
                                icon: const Icon(Icons.add, size: 18),
                                label: const Text('تعریف نوع رویداد'),
                              ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 80),
                        itemCount: filteredTypes.length,
                        itemBuilder: (context, index) {
                          final item = filteredTypes[index];
                          return _buildEventTypeCard(context, item, canManage: canManage);
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildEventTypeCard(BuildContext context, EventTypeModel item, {required bool canManage}) {
    final itemColor = _parseColor(item.colorHex);
    final iconData = _resolveIcon(item.iconName);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 2,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                // Icon Avatar
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: itemColor.withAlpha(30),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: itemColor.withAlpha(80)),
                  ),
                  child: Icon(iconData, color: itemColor, size: 24),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            item.name,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                          ),
                          const SizedBox(width: 8),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            child: Text(
                              item.code,
                              style: TextStyle(fontSize: 11, color: Colors.grey[800], fontFamily: 'monospace'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        item.description ?? 'بدون توضیحات تکمیلی',
                        style: TextStyle(fontSize: 12, color: Colors.grey[700]),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                // Status Chip
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: item.isActive ? Colors.green.shade50 : Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: item.isActive ? Colors.green.shade300 : Colors.grey.shade400),
                  ),
                  child: Text(
                    item.isActive ? 'فعال' : 'غیرفعال',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: item.isActive ? Colors.green.shade800 : Colors.grey.shade700,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 20),
            Row(
              children: [
                // Color Tag Preview
                Container(
                  width: 14,
                  height: 14,
                  decoration: BoxDecoration(
                    color: itemColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  item.colorHex,
                  style: TextStyle(fontSize: 11, color: Colors.grey[600]),
                ),
                const Spacer(),
                if (canManage) ...[
                  OutlinedButton.icon(
                    onPressed: () => _showCreateEditDialog(context, typeToEdit: item),
                    icon: const Icon(Icons.edit_outlined, size: 15),
                    label: const Text('ویرایش'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AcadoraTheme.primaryDark,
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () => _confirmDelete(context, item),
                    icon: const Icon(Icons.delete_outline, size: 15),
                    label: const Text('حذف'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red[700],
                      side: BorderSide(color: Colors.red.shade300),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      visualDensity: VisualDensity.compact,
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

  void _showCreateEditDialog(BuildContext context, {EventTypeModel? typeToEdit}) {
    final isEditing = typeToEdit != null;
    final nameController = TextEditingController(text: typeToEdit?.name ?? '');
    final codeController = TextEditingController(text: typeToEdit?.code ?? '');
    final descController = TextEditingController(text: typeToEdit?.description ?? '');
    String selectedHex = typeToEdit?.colorHex ?? '#0D9488';
    String selectedIcon = typeToEdit?.iconName ?? 'school';
    bool isActive = typeToEdit?.isActive ?? true;

    showDialog(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: Text(isEditing ? 'ویرایش مشخصات نوع رویداد' : 'تعریف نوع رویداد جدید'),
              content: SingleChildScrollView(
                child: SizedBox(
                  width: 440,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: nameController,
                        decoration: const InputDecoration(
                          labelText: 'نام نوع رویداد (فارسی) *',
                          hintText: 'مثال: اردوی عکاسی و طبیعت',
                          prefixIcon: Icon(Icons.title),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: codeController,
                        decoration: const InputDecoration(
                          labelText: 'شناسه لاتین / کد یکتا *',
                          hintText: 'مثال: photo_excursion',
                          prefixIcon: Icon(Icons.tag),
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextField(
                        controller: descController,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'توضیحات دسته‌بندی',
                          alignLabelWithHint: true,
                          prefixIcon: Icon(Icons.description_outlined),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'رنگ شناسه:',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _presetColors.map((c) {
                          final isPicked = selectedHex == c['hex'];
                          return InkWell(
                            onTap: () => setDialogState(() => selectedHex = c['hex'] as String),
                            borderRadius: BorderRadius.circular(20),
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                              decoration: BoxDecoration(
                                color: (c['color'] as Color).withAlpha(isPicked ? 40 : 15),
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: isPicked ? (c['color'] as Color) : Colors.grey.shade300,
                                  width: isPicked ? 2 : 1,
                                ),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  CircleAvatar(
                                    radius: 6,
                                    backgroundColor: c['color'] as Color,
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    c['name'] as String,
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: isPicked ? FontWeight.bold : FontWeight.normal,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),
                      const Text(
                        'آیکون نوع رویداد:',
                        style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _presetIcons.map((ic) {
                          final isPicked = selectedIcon == ic['key'];
                          return InkWell(
                            onTap: () => setDialogState(() => selectedIcon = ic['key'] as String),
                            borderRadius: BorderRadius.circular(10),
                            child: Container(
                              padding: const EdgeInsets.all(8),
                              decoration: BoxDecoration(
                                color: isPicked ? AcadoraTheme.primary.withAlpha(30) : Colors.grey.shade100,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(
                                  color: isPicked ? AcadoraTheme.primary : Colors.grey.shade300,
                                  width: isPicked ? 2 : 1,
                                ),
                              ),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(ic['icon'] as IconData, size: 20, color: isPicked ? AcadoraTheme.primary : Colors.grey[700]),
                                  const SizedBox(height: 2),
                                  Text(
                                    ic['name'] as String,
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: isPicked ? FontWeight.bold : FontWeight.normal,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 14),
                      SwitchListTile(
                        value: isActive,
                        title: const Text('وضعیت فعال / قابل انتخاب در رویدادها', style: TextStyle(fontSize: 13)),
                        contentPadding: EdgeInsets.zero,
                        onChanged: (val) => setDialogState(() => isActive = val),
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
                    final name = nameController.text.trim();
                    final code = codeController.text.trim();
                    if (name.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('نام نوع رویداد الزامی است')),
                      );
                      return;
                    }
                    if (code.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('شناسه لاتین الزامی است')),
                      );
                      return;
                    }

                    Navigator.pop(dialogCtx);

                    if (isEditing) {
                      final res = await ref.read(eventsControllerProvider.notifier).updateEventType(
                            id: typeToEdit.id,
                            name: name,
                            code: code,
                            description: descController.text.trim(),
                            colorHex: selectedHex,
                            iconName: selectedIcon,
                            isActive: isActive,
                          );

                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(res.isSuccess ? 'نوع رویداد با موفقیت ویرایش شد' : 'خطا: ${res.error.message}'),
                            backgroundColor: res.isSuccess ? Colors.green : Colors.red,
                          ),
                        );
                      }
                    } else {
                      final res = await ref.read(eventsControllerProvider.notifier).createEventType(
                            name: name,
                            code: code,
                            description: descController.text.trim(),
                            colorHex: selectedHex,
                            iconName: selectedIcon,
                          );

                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(res.isSuccess ? 'نوع رویداد جدید با موفقیت تعریف شد' : 'خطا: ${res.error.message}'),
                            backgroundColor: res.isSuccess ? Colors.green : Colors.red,
                          ),
                        );
                      }
                    }
                  },
                  child: Text(isEditing ? 'ذخیره تغییرات' : 'ایجاد نوع رویداد'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  void _confirmDelete(BuildContext context, EventTypeModel item) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('حذف نوع رویداد'),
        content: Text('آیا از حذف نوع رویداد «${item.name}» اطمینان دارید؟\nدر صورت وجود رویدادهای وابسته، امکان حذف وجود نخواهد داشت.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () async {
              Navigator.pop(ctx);
              final res = await ref.read(eventsControllerProvider.notifier).deleteEventType(item.id);
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(res.isSuccess ? 'نوع رویداد با موفقیت حذف گردید' : 'خطا: ${res.error.message}'),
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
}
