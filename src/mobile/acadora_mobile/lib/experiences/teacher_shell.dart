import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../core/jalali_utils.dart';

class TeacherShell extends StatefulWidget {
  const TeacherShell({super.key});

  @override
  State<TeacherShell> createState() => _TeacherShellState();
}

class _TeacherShellState extends State<TeacherShell> {
  int _selectedNavIndex = 0;

  // Mock class sessions for today
  final List<Map<String, dynamic>> _students = [
    {'id': 's1', 'name': 'امیرحسین کاظمی', 'status': 'Present'},
    {'id': 's2', 'name': 'سارا احمدی', 'status': 'Present'},
    {'id': 's3', 'name': 'محمد طاها نوری', 'status': 'Absent'},
    {'id': 's4', 'name': 'کیانا رضایی', 'status': 'Present'},
    {'id': 's5', 'name': 'آراد حسینی', 'status': 'Late'},
    {'id': 's6', 'name': 'درسا سلیمانی', 'status': 'Present'},
  ];

  bool _isFinalized = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('میز کار استاد — آکادورا'),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () {},
          ),
        ],
      ),
      body: _selectedNavIndex == 0 ? _buildAttendanceView() : _buildClassesView(),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedNavIndex,
        onDestinationSelected: (index) => setState(() => _selectedNavIndex = index),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.check_circle_outline),
            selectedIcon: Icon(Icons.check_circle),
            label: 'حضور و غیاب سریع',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_today_outlined),
            selectedIcon: Icon(Icons.calendar_today),
            label: 'جلسات امروز',
          ),
          NavigationDestination(
            icon: Icon(Icons.person_outline),
            selectedIcon: Icon(Icons.person),
            label: 'پروفایل',
          ),
        ],
      ),
    );
  }

  Widget _buildAttendanceView() {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Class Card Banner
          Card(
            color: AcadoraTheme.surfaceDark,
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text(
                          'کارگاه نقاشی و طراحی خلاق (کد ART-101)',
                          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 16),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        decoration: BoxDecoration(
                          color: _isFinalized ? AcadoraTheme.successColor : AcadoraTheme.accent,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          _isFinalized ? 'نهایی شده' : 'جلسه ۴ از ۱۲',
                          style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'امروز: ${JalaliUtils.getTodayPersianString()}',
                    style: TextStyle(color: Colors.white.withValues(alpha: 0.8), fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  const Text('محل برگزاری: کارگاه شماره ۱ • ساعت: ۱۶:۰۰ الی ۱۸:۰۰',
                    style: TextStyle(color: Colors.white70, fontSize: 12),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          // Attendance Checklist Header
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                'لیست هنرجویان (ثبت سریع)',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
              ),
              Text(
                'حاضر: ${_students.where((s) => s['status'] == 'Present').length} از ${_students.length}',
                style: const TextStyle(color: AcadoraTheme.primary, fontWeight: FontWeight.bold),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Fast Attendance Student Tiles
          ListView.separated(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: _students.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, index) {
              final student = _students[index];
              final status = student['status'] as String;

              return Card(
                elevation: 1,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: AcadoraTheme.primary.withValues(alpha: 0.1),
                        child: Text('${index + 1}', style: const TextStyle(color: AcadoraTheme.primary, fontWeight: FontWeight.bold)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          student['name'] as String,
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14),
                        ),
                      ),
                      // Status Buttons
                      _buildStatusChip('حاضر', 'Present', status, () {
                        if (!_isFinalized) setState(() => student['status'] = 'Present');
                      }),
                      const SizedBox(width: 4),
                      _buildStatusChip('غایب', 'Absent', status, () {
                        if (!_isFinalized) setState(() => student['status'] = 'Absent');
                      }),
                      const SizedBox(width: 4),
                      _buildStatusChip('تأخیر', 'Late', status, () {
                        if (!_isFinalized) setState(() => student['status'] = 'Late');
                      }),
                    ],
                  ),
                ),
              );
            },
          ),
          const SizedBox(height: 24),

          // Finalize Button
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isFinalized
                  ? null
                  : () {
                      setState(() => _isFinalized = true);
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('جلسه با موفقیت نهایی شد و رویداد کسر اعتبار ثبت گردید.'),
                          backgroundColor: AcadoraTheme.successColor,
                        ),
                      );
                    },
              icon: const Icon(Icons.lock_clock),
              label: Text(_isFinalized ? 'جلسه نهایی شده است' : 'ثبت قطعی و نهایی‌سازی جلسه'),
              style: ElevatedButton.styleFrom(
                backgroundColor: _isFinalized ? Colors.grey : AcadoraTheme.primary,
                padding: const EdgeInsets.symmetric(vertical: 16),
              ),
            ),
          ),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  Widget _buildStatusChip(String label, String value, String currentStatus, VoidCallback onTap) {
    final isSelected = currentStatus == value;
    Color color;
    if (value == 'Present') {
      color = AcadoraTheme.successColor;
    } else if (value == 'Absent') {
      color = AcadoraTheme.errorColor;
    } else {
      color = AcadoraTheme.accent;
    }

    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected ? color : color.withValues(alpha: 0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: isSelected ? color : Colors.transparent),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : color,
            fontSize: 12,
            fontWeight: FontWeight.bold,
          ),
        ),
      ),
    );
  }

  Widget _buildClassesView() {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('برنامه هفتگی کلاس‌ها', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: const Icon(Icons.school, color: AcadoraTheme.primary),
            title: const Text('طراحی پرتره مقدماتی'),
            subtitle: const Text('دوشنبه و چهارشنبه • ساعت ۱۸:۰۰'),
            trailing: const Text('ظرفیت: ۱۰/۱۲'),
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: const Icon(Icons.brush, color: AcadoraTheme.secondary),
            title: const Text('مبانی رنگ و نقاشی دیجیتال'),
            subtitle: const Text('سه‌شنبه‌ها • ساعت ۱۵:۰۰'),
            trailing: const Text('ظرفیت: ۸/۸ (تکمیل)'),
          ),
        ),
      ],
    );
  }
}
