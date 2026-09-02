import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../data/safety_alert_repository.dart';
import '../../../../core/jalali_utils.dart';
import '../../../../core/theme.dart';

/// نمایش هشدارهای ایمنی فعال با امکان رویت و مختومه‌سازی
/// این ویجت در بالای صفحه حضور و غیاب نمایش داده می‌شود.
class SafetyAlertBanner extends ConsumerStatefulWidget {
  const SafetyAlertBanner({super.key});

  @override
  ConsumerState<SafetyAlertBanner> createState() => _SafetyAlertBannerState();
}

class _SafetyAlertBannerState extends ConsumerState<SafetyAlertBanner> {
  @override
  void initState() {
    super.initState();
    // بارگذاری هشدارهای فعال هنگام نمایش ویجت
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(safetyAlertControllerProvider.notifier).loadActiveAlerts();
    });
  }

  @override
  Widget build(BuildContext context) {
    final alertState = ref.watch(safetyAlertControllerProvider);

    if (alertState.isLoading) {
      return const SizedBox(
        height: 48,
        child: Center(
          child: SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }

    final activeAlerts = alertState.alerts
        .where((a) => a.status == SafetyAlertStatus.active)
        .toList();

    if (activeAlerts.isEmpty) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.red.shade900.withOpacity(0.95),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.red.shade400, width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.red.withOpacity(0.3),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // هدر بنر
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            decoration: BoxDecoration(
              color: Colors.red.shade800,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(11)),
            ),
            child: Row(
              children: [
                const Icon(Icons.warning_amber_rounded,
                    color: Colors.amber, size: 20),
                const SizedBox(width: 8),
                Text(
                  '${activeAlerts.length} هشدار ایمنی فعال',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                const Spacer(),
                TextButton(
                  onPressed: () => _showAllAlertsSheet(context, activeAlerts),
                  style: TextButton.styleFrom(
                    foregroundColor: Colors.amber,
                    padding: EdgeInsets.zero,
                    minimumSize: const Size(60, 30),
                  ),
                  child: const Text('مشاهده همه', style: TextStyle(fontSize: 12)),
                ),
              ],
            ),
          ),
          // اولین هشدار به عنوان پیش‌نمایش
          _AlertPreviewTile(alert: activeAlerts.first),
          if (activeAlerts.length > 1)
            Padding(
              padding: const EdgeInsets.only(bottom: 8, right: 16),
              child: Text(
                'و ${activeAlerts.length - 1} هشدار دیگر...',
                style: TextStyle(
                  color: Colors.red.shade200,
                  fontSize: 12,
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _showAllAlertsSheet(
      BuildContext context, List<SafetyAlertModel> alerts) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => SafetyAlertListSheet(alerts: alerts),
    );
  }
}

class _AlertPreviewTile extends ConsumerWidget {
  final SafetyAlertModel alert;

  const _AlertPreviewTile({required this.alert});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return ListTile(
      dense: true,
      leading: CircleAvatar(
        radius: 16,
        backgroundColor: Colors.red.shade700,
        child: const Icon(Icons.child_care, color: Colors.white, size: 16),
      ),
      title: Text(
        alert.studentName ?? 'هنرجو',
        style: const TextStyle(
            color: Colors.white, fontWeight: FontWeight.w600, fontSize: 13),
      ),
      subtitle: Text(
        alert.type.displayLabel,
        style: TextStyle(color: Colors.red.shade200, fontSize: 12),
      ),
      trailing: FilledButton.tonal(
        onPressed: () => _acknowledge(context, ref),
        style: FilledButton.styleFrom(
          backgroundColor: Colors.amber.shade800,
          foregroundColor: Colors.white,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          textStyle: const TextStyle(fontSize: 11),
          minimumSize: const Size(60, 28),
        ),
        child: const Text('رویت'),
      ),
    );
  }

  Future<void> _acknowledge(BuildContext context, WidgetRef ref) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('رویت هشدار'),
        content: Text(
            'آیا هشدار غیبت هنرجو «${alert.studentName}» رویت شد؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('خیر'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('بله، رویت شد'),
          ),
        ],
      ),
    );
    if (confirmed == true && context.mounted) {
      await ref
          .read(safetyAlertControllerProvider.notifier)
          .acknowledgeAlert(alert.id, notes: 'رویت شد توسط مربی');
    }
  }
}

/// شیت کامل لیست هشدارهای ایمنی با قابلیت مختومه‌سازی
class SafetyAlertListSheet extends ConsumerStatefulWidget {
  final List<SafetyAlertModel> alerts;

  const SafetyAlertListSheet({super.key, required this.alerts});

  @override
  ConsumerState<SafetyAlertListSheet> createState() =>
      _SafetyAlertListSheetState();
}

class _SafetyAlertListSheetState extends ConsumerState<SafetyAlertListSheet> {
  final Map<String, TextEditingController> _resolutionControllers = {};

  @override
  void dispose() {
    for (final c in _resolutionControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  TextEditingController _controllerFor(String id) {
    return _resolutionControllers.putIfAbsent(id, TextEditingController.new);
  }

  @override
  Widget build(BuildContext context) {
    final alertState = ref.watch(safetyAlertControllerProvider);
    final activeAlerts = alertState.alerts
        .where((a) => a.status == SafetyAlertStatus.active)
        .toList();

    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      maxChildSize: 0.95,
      minChildSize: 0.4,
      builder: (_, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.surface,
            borderRadius:
                const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Handle
              Center(
                child: Container(
                  margin: const EdgeInsets.only(top: 12),
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade400,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              Padding(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                child: Row(
                  children: [
                    const Icon(Icons.warning_amber_rounded,
                        color: Colors.red, size: 22),
                    const SizedBox(width: 8),
                    Text(
                      'هشدارهای ایمنی فعال (${activeAlerts.length})',
                      style: const TextStyle(
                          fontSize: 16, fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              if (alertState.resolveError != null)
                Container(
                  margin: const EdgeInsets.all(12),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Text(
                    alertState.resolveError!,
                    style: TextStyle(color: Colors.red.shade700, fontSize: 13),
                  ),
                ),
              Expanded(
                child: activeAlerts.isEmpty
                    ? const Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.check_circle_outline,
                                size: 48, color: Colors.green),
                            SizedBox(height: 12),
                            Text('همه هشدارها مختومه شدند',
                                style: TextStyle(fontSize: 15)),
                          ],
                        ),
                      )
                    : ListView.separated(
                        controller: scrollController,
                        padding: const EdgeInsets.all(16),
                        itemCount: activeAlerts.length,
                        separatorBuilder: (_, __) => const SizedBox(height: 12),
                        itemBuilder: (_, index) {
                          final alert = activeAlerts[index];
                          return _SafetyAlertCard(
                            alert: alert,
                            resolutionController: _controllerFor(alert.id),
                            onResolve: () => _resolveAlert(alert.id),
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _resolveAlert(String alertId) async {
    final notes = _controllerFor(alertId).text;
    final success = await ref
        .read(safetyAlertControllerProvider.notifier)
        .resolveAlert(alertId, resolutionNotes: notes);
    if (success && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('هشدار با موفقیت مختومه شد'),
          backgroundColor: Colors.green,
        ),
      );
    }
  }
}

class _SafetyAlertCard extends StatelessWidget {
  final SafetyAlertModel alert;
  final TextEditingController resolutionController;
  final VoidCallback onResolve;

  const _SafetyAlertCard({
    required this.alert,
    required this.resolutionController,
    required this.onResolve,
  });

  @override
  Widget build(BuildContext context) {
    final raisedAt = JalaliUtils.formatJalaliWithTime(alert.raisedAtUtc);

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: Colors.red.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: Colors.red.shade50,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: Colors.red.shade200),
                  ),
                  child: Text(
                    alert.type.displayLabel,
                    style: TextStyle(
                      color: Colors.red.shade800,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const Spacer(),
                Text(
                  raisedAt,
                  style: const TextStyle(fontSize: 11, color: Colors.grey),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                CircleAvatar(
                  radius: 20,
                  backgroundColor:
                      Theme.of(context).colorScheme.primaryContainer,
                  child: Text(
                    (alert.studentName ?? '؟').substring(0, 1),
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      alert.studentName ?? 'هنرجوی ناشناس',
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    if (alert.notes != null && alert.notes!.isNotEmpty)
                      Text(
                        alert.notes!,
                        style:
                            const TextStyle(fontSize: 12, color: Colors.grey),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            // فیلد یادداشت مختومه‌سازی
            TextField(
              controller: resolutionController,
              maxLines: 2,
              decoration: InputDecoration(
                hintText:
                    'یادداشت مختومه‌سازی (حداقل ۱۰ کاراکتر)',
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12, vertical: 10),
                filled: true,
                fillColor: Colors.grey.shade50,
              ),
              style: const TextStyle(fontSize: 13),
            ),
            const SizedBox(height: 8),
            FilledButton.icon(
              onPressed: onResolve,
              icon: const Icon(Icons.check_circle_outline, size: 18),
              label: const Text('مختومه‌سازی هشدار'),
              style: FilledButton.styleFrom(
                backgroundColor: Colors.green.shade700,
                foregroundColor: Colors.white,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
