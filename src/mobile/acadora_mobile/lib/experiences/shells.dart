import 'package:flutter/material.dart';
import '../core/theme.dart';

class StudentShell extends StatelessWidget {
  const StudentShell({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('پرتال هنرجو — آکادورا')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            color: AcadoraTheme.primary,
            child: const Padding(
              padding: EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('خوش آمدید، امیرحسین', style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold)),
                  SizedBox(height: 8),
                  Text('جلسه بعدی شما: فردا ساعت ۱۶:۰۰ (کارگاه رنگ و نور)', style: TextStyle(color: Colors.white70)),
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          const Text('دوره‌های فعال من', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Card(
            child: ListTile(
              leading: const Icon(Icons.palette_outlined, color: AcadoraTheme.primary),
              title: const Text('دوره جامع طراحی و نقاشی'),
              subtitle: const Text('استاد: سهراب سپهری • پیشرفت: ۵ از ۱۲ جلسه'),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            ),
          ),
        ],
      ),
    );
  }
}

class StaffShell extends StatelessWidget {
  const StaffShell({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('کنسول منشی و مدیریت — آکادورا')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text('عملیات سریع (Quick Actions)', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 12),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            crossAxisSpacing: 12,
            mainAxisSpacing: 12,
            childAspectRatio: 1.6,
            children: [
              _buildActionCard(context, Icons.person_add, 'ثبت‌نام هنرجو جدید', AcadoraTheme.primary),
              _buildActionCard(context, Icons.receipt_long, 'صدور فاکتور و پرداخت', AcadoraTheme.secondary),
              _buildActionCard(context, Icons.how_to_reg, 'ثبت حضور و غیاب دستی', AcadoraTheme.accent),
              _buildActionCard(context, Icons.add_alarm, 'کلاس جبرانی / Make-up', Colors.teal),
            ],
          ),
          const SizedBox(height: 20),
          const Text('داشبورد عملیاتی امروز', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          const SizedBox(height: 8),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                children: [
                  _buildDashboardRow('کلاس‌های امروز', '۱۲ کلاس'),
                  const Divider(),
                  _buildDashboardRow('غیبت‌های نیازمند پیگیری', '۴ هنرجو', isWarning: true),
                  const Divider(),
                  _buildDashboardRow('اقساط معوقه امروز', '۲ مورد', isWarning: true),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActionCard(BuildContext context, IconData icon, String title, Color color) {
    return Card(
      elevation: 2,
      child: InkWell(
        onTap: () {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('انتخاب عملیات: $title')),
          );
        },
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(icon, size: 30, color: color),
              const SizedBox(height: 8),
              Text(title, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDashboardRow(String title, String value, {bool isWarning = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(title),
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: isWarning ? AcadoraTheme.errorColor : AcadoraTheme.primary,
          ),
        ),
      ],
    );
  }
}

class KioskShell extends StatelessWidget {
  const KioskShell({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AcadoraTheme.backgroundDark,
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.qr_code_scanner, size: 100, color: AcadoraTheme.primary),
              const SizedBox(height: 24),
              const Text(
                'کیوسک ثبت ورود و خروج هنرجویان',
                style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              const Text(
                'کارت یا QR کد خود را مقابل دوربین قرار دهید',
                style: TextStyle(color: Colors.white70, fontSize: 16),
              ),
              const SizedBox(height: 40),
              ElevatedButton(
                onPressed: () {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('کد اسکن شد: ورود با موفقیت ثبت گردید.')),
                  );
                },
                child: const Text('شبیه‌سازی اسکن QR کد ورود'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
