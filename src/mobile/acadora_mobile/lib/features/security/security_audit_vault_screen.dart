import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class SecurityAlertItemModel {
  final String id;
  final String eventType;
  final String severity; // Warning, Critical, Info
  final String description;
  final String actorUsername;
  final DateTime timestamp;
  bool isResolved;

  SecurityAlertItemModel({
    required this.id,
    required this.eventType,
    required this.severity,
    required this.description,
    required this.actorUsername,
    required this.timestamp,
    this.isResolved = false,
  });
}

final resolvedSecurityAlertIdsProvider =
    StateProvider.autoDispose<Set<String>>((ref) => {});

class SecurityAuditVaultScreen extends ConsumerStatefulWidget {
  final List<SecurityAlertItemModel>? sampleAlerts;
  final Function(String alertId)? onResolveAlert;

  const SecurityAuditVaultScreen({
    super.key,
    this.sampleAlerts,
    this.onResolveAlert,
  });

  @override
  ConsumerState<SecurityAuditVaultScreen> createState() => _SecurityAuditVaultScreenState();
}

class _SecurityAuditVaultScreenState extends ConsumerState<SecurityAuditVaultScreen> {
  late List<SecurityAlertItemModel> _alerts;

  @override
  void initState() {
    super.initState();
    _alerts = widget.sampleAlerts ?? [
      SecurityAlertItemModel(
        id: 'sec-101',
        eventType: 'عدم تطابق موقعیت مکانی (Geofence Mismatch)',
        severity: 'Warning',
        description: 'ثبت حضور و غیاب خارج از محدوده مجاز شعبه سعادت‌آباد (فاصله ۵۰۰ متر از موقعیت مصوب)',
        actorUsername: 'teacher_bahrami',
        timestamp: DateTime.now().subtract(const Duration(minutes: 35)),
        isResolved: false,
      ),
      SecurityAlertItemModel(
        id: 'sec-102',
        eventType: 'اصلاح نمره کارنامه نهایی (Grade Override)',
        severity: 'Info',
        description: 'اصلاح نمره معیار خلاقیت هنرجو آرتین بهتویی توسط مدیر دپارتمان آموزشی',
        actorUsername: 'staff_admin',
        timestamp: DateTime.now().subtract(const Duration(hours: 2)),
        isResolved: true,
      ),
    ];
  }

  void _resolve(SecurityAlertItemModel alert) {
    alert.isResolved = true;
    final current = ref.read(resolvedSecurityAlertIdsProvider);
    ref.read(resolvedSecurityAlertIdsProvider.notifier).state = {...current, alert.id};
    widget.onResolveAlert?.call(alert.id);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('هشدار امنیتی بررسی و وضعیت آن به «مختومه‌شده» تغییر یافت.'),
        backgroundColor: AcadoraTheme.successColor,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(resolvedSecurityAlertIdsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('گاوصندوق ممیزی امنیتی و ضدتقلب'),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _alerts.length,
        itemBuilder: (context, index) {
          final alert = _alerts[index];
          final isWarning = alert.severity == 'Warning';

          return Card(
            margin: const EdgeInsets.only(bottom: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: isWarning && !alert.isResolved
                  ? const BorderSide(color: AcadoraTheme.errorColor, width: 1.5)
                  : BorderSide.none,
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(
                            isWarning ? Icons.security : Icons.info,
                            color: isWarning ? AcadoraTheme.errorColor : AcadoraTheme.primary,
                            size: 20,
                          ),
                          const SizedBox(width: 8),
                          Text(alert.eventType, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: alert.isResolved ? AcadoraTheme.successColor.withAlpha(25) : (isWarning ? AcadoraTheme.errorColor.withAlpha(25) : Colors.grey[200]),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          alert.isResolved ? 'بررسی شده' : (isWarning ? 'هشدار فعال' : 'اطلاع‌رسانی'),
                          style: TextStyle(
                            color: alert.isResolved ? AcadoraTheme.successColor : (isWarning ? AcadoraTheme.errorColor : Colors.black87),
                            fontWeight: FontWeight.bold,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(alert.description, style: TextStyle(fontSize: 12, color: Colors.grey[800], height: 1.4)),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('کاربر اقدام‌کننده: ${alert.actorUsername}', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                      Text(
                        JalaliUtils.toPersianDigits(JalaliUtils.formatJalali(alert.timestamp)),
                        style: const TextStyle(fontSize: 10, color: Colors.grey),
                      ),
                    ],
                  ),
                  if (!alert.isResolved) ...[
                    const Divider(height: 18),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => _resolve(alert),
                          icon: const Icon(Icons.check, size: 16),
                          label: const Text('تایید بررسی و بایگانی هشدار'),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
