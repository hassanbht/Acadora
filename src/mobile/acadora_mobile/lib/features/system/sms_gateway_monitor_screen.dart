import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class SmsGatewayModel {
  final String name;
  final String status;
  final int latencyMs;
  final double deliveryRatePercent;
  bool isPrimary;

  SmsGatewayModel({
    required this.name,
    required this.status,
    required this.latencyMs,
    required this.deliveryRatePercent,
    required this.isPrimary,
  });
}

final primarySmsGatewayProvider =
    StateProvider.autoDispose<String>((ref) => 'کاوه‌نگار (Kavenegar)');

class SmsGatewayMonitorScreen extends ConsumerStatefulWidget {
  final List<SmsGatewayModel>? sampleGateways;
  final Function(String gatewayName)? onSwitchPrimary;

  const SmsGatewayMonitorScreen({
    super.key,
    this.sampleGateways,
    this.onSwitchPrimary,
  });

  @override
  ConsumerState<SmsGatewayMonitorScreen> createState() => _SmsGatewayMonitorScreenState();
}

class _SmsGatewayMonitorScreenState extends ConsumerState<SmsGatewayMonitorScreen> {
  late List<SmsGatewayModel> _gateways;

  @override
  void initState() {
    super.initState();
    _gateways = widget.sampleGateways ?? [
      SmsGatewayModel(name: 'کاوه‌نگار (Kavenegar)', status: 'پایدار و فعال', latencyMs: 120, deliveryRatePercent: 99.4, isPrimary: true),
      SmsGatewayModel(name: 'فراز اس‌ام‌اس (FarazSMS)', status: 'آماده‌باش رزرو', latencyMs: 145, deliveryRatePercent: 98.8, isPrimary: false),
      SmsGatewayModel(name: 'پیام‌رسان (PayamResan)', status: 'درگاه فال‌بک ۳', latencyMs: 210, deliveryRatePercent: 97.5, isPrimary: false),
    ];
  }

  void _setPrimary(SmsGatewayModel g) {
    ref.read(primarySmsGatewayProvider.notifier).state = g.name;
    for (var item in _gateways) {
      item.isPrimary = (item.name == g.name);
    }
    widget.onSwitchPrimary?.call(g.name);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('درگاه اصلی ارسال پیامک به «${g.name}» تغییر یافت.'),
        backgroundColor: AcadoraTheme.successColor,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final primaryName = ref.watch(primarySmsGatewayProvider);
    for (var item in _gateways) {
      item.isPrimary = (item.name == primaryName);
    }
    return Scaffold(
      appBar: AppBar(
        title: const Text('پایش و روتینگ درگاه‌های پیامک'),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _gateways.length,
        itemBuilder: (context, index) {
          final g = _gateways[index];

          return Card(
            margin: const EdgeInsets.only(bottom: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: g.isPrimary ? const BorderSide(color: AcadoraTheme.primary, width: 2) : BorderSide.none,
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
                          Icon(Icons.sms, color: g.isPrimary ? AcadoraTheme.primary : Colors.grey, size: 20),
                          const SizedBox(width: 8),
                          Text(g.name, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: g.isPrimary ? AcadoraTheme.successColor.withAlpha(25) : Colors.grey[200],
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          g.isPrimary ? 'درگاه پیش‌فرض' : 'درگاه رزرو',
                          style: TextStyle(
                            color: g.isPrimary ? AcadoraTheme.successColor : Colors.grey[800],
                            fontWeight: FontWeight.bold,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('تاخیر پاسخ‌دهی: ${JalaliUtils.toPersianDigits(g.latencyMs.toString())} میلی‌ثانیه', style: const TextStyle(fontSize: 11, color: Colors.grey)),
                      Text('نرخ تحویل: ${JalaliUtils.toPersianDigits(g.deliveryRatePercent.toString())}٪', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: AcadoraTheme.successColor)),
                    ],
                  ),
                  if (!g.isPrimary) ...[
                    const Divider(height: 18),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: OutlinedButton(
                        onPressed: () => _setPrimary(g),
                        child: const Text('تنظیم به عنوان درگاه اصلی'),
                      ),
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
