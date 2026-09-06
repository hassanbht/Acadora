import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/application/auth_controller.dart';
import '../application/kiosk_controller.dart';
import '../data/kiosk_repository.dart';
import 'widgets/pickup_guard_dialog.dart';

class KioskScannerScreen extends ConsumerWidget {
  const KioskScannerScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final kioskState = ref.watch(kioskControllerProvider);
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: const Color(0xFF0F172A), // Modern Dark Kiosk background
      body: Row(
        children: [
          // Left Panel: Scanner & Action Area
          Expanded(
            flex: 6,
            child: Container(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  // Kiosk Header
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFF0D9488).withOpacity(0.2),
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: const Icon(Icons.tablet, color: Color(0xFF0D9488), size: 32),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: const [
                            Text(
                              'کیوسک هوشمند حضور و غیاب آکادورا',
                              style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            SizedBox(height: 4),
                            Text(
                              'اسکن کارت NFC یا QR کد پویای ۳۰ ثانیه‌ای',
                              style: TextStyle(color: Colors.white70, fontSize: 11),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      // دکمه بازگشت به پنل اداری (مخصوص منشی و مدیر)
                      IconButton(
                        tooltip: 'بازگشت به پنل اداری',
                        icon: Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: const Icon(Icons.close, color: Colors.white70, size: 20),
                        ),
                        onPressed: () {
                          ref.read(authControllerProvider.notifier).switchExperience('staff');
                        },
                      ),
                    ],
                  ),

                  const Spacer(),

                  // QR Scanner Simulation Box
                  Container(
                    width: 280,
                    height: 280,
                    decoration: BoxDecoration(
                      color: const Color(0xFF1E293B),
                      borderRadius: BorderRadius.circular(28),
                      border: Border.all(color: const Color(0xFF0D9488), width: 3),
                      boxShadow: [
                        BoxShadow(
                          color: const Color(0xFF0D9488).withOpacity(0.3),
                          blurRadius: 24,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.qr_code_scanner,
                          size: 96,
                          color: kioskState.isScanning ? Colors.amber : const Color(0xFF0D9488),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          kioskState.isScanning ? 'در حال اعتبارسنجی توکن...' : 'کارت یا بارکد را مقابل دوربین بگیرید',
                          style: const TextStyle(color: Colors.white70, fontSize: 13),
                          textAlign: TextAlign.center,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),

                  // Interactive Demo Scan Buttons
                  Wrap(
                    spacing: 12,
                    children: [
                      ElevatedButton.icon(
                        onPressed: () {
                          ref.read(kioskControllerProvider.notifier).scanQrCode('TOTP_TOKEN_1405_AVA');
                        },
                        icon: const Icon(Icons.qr_code),
                        label: const Text('اسکن QR کد پویا (ورود)'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0D9488),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                      ),
                      OutlinedButton.icon(
                        onPressed: () {
                          final result = kioskState.lastScanResult;
                          if (result != null && result.authorizedPickupPersons.isNotEmpty) {
                            showDialog(
                              context: context,
                              builder: (context) => PickupGuardDialog(
                                authorizedPersons: result.authorizedPickupPersons,
                                studentName: result.studentName,
                              ),
                            );
                          } else {
                            ref.read(kioskControllerProvider.notifier).scanQrCode('TOTP_TOKEN_1405_AVA');
                          }
                        },
                        icon: const Icon(Icons.family_restroom, color: Colors.amber),
                        label: const Text('تحویل کودک (خروج)', style: TextStyle(color: Colors.amber)),
                        style: OutlinedButton.styleFrom(
                          side: const BorderSide(color: Colors.amber),
                          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                      ),
                    ],
                  ),

                  const Spacer(),
                ],
              ),
            ),
          ),

          // Vertical Divider
          const VerticalDivider(color: Colors.white12, thickness: 1, width: 1),

          // Right Panel: Real-time Scan Status & Attendance Feed
          Expanded(
            flex: 4,
            child: Container(
              color: const Color(0xFF1E293B),
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'آخرین رویدادهای ثبت‌شده',
                    style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                  ),
                  const SizedBox(height: 16),

                  if (kioskState.lastScanResult != null) ...[
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF10B981).withOpacity(0.15),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: const Color(0xFF10B981)),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(Icons.check_circle, color: Color(0xFF10B981), size: 20),
                              const SizedBox(width: 8),
                              Text(
                                kioskState.lastScanResult!.studentName,
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15),
                              ),
                              const Spacer(),
                              Text(
                                kioskState.lastScanResult!.timestampJalali,
                                style: const TextStyle(color: Colors.white70, fontSize: 12),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'کلاس: ${kioskState.lastScanResult!.courseTitle}',
                            style: const TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                          Text(
                            'مکان: ${kioskState.lastScanResult!.roomName}',
                            style: const TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],

                  Expanded(
                    child: kioskState.recentScans.isEmpty
                        ? const Center(
                            child: Text('هنوز ترردی ثبت نشده است', style: TextStyle(color: Colors.white38)),
                          )
                        : ListView.builder(
                            itemCount: kioskState.recentScans.length,
                            itemBuilder: (context, index) {
                              final scan = kioskState.recentScans[index];
                              return Container(
                                margin: const EdgeInsets.only(bottom: 8),
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: Colors.black12,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.access_time, color: Colors.white54, size: 16),
                                    const SizedBox(width: 8),
                                    Text(scan.studentName, style: const TextStyle(color: Colors.white, fontSize: 13)),
                                    const Spacer(),
                                    Text(scan.timestampJalali, style: const TextStyle(color: Colors.white38, fontSize: 11)),
                                  ],
                                ),
                              );
                            },
                          ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
