import 'package:flutter/material.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class ActionAlertModel {
  final String id;
  final String title;
  final String description;
  final String actionLabel;
  final IconData icon;
  final Color color;

  ActionAlertModel({
    required this.id,
    required this.title,
    required this.description,
    required this.actionLabel,
    required this.icon,
    required this.color,
  });
}

class ActionableOperationalDashboard extends StatefulWidget {
  final Function(String actionName)? onQuickAction;
  final Function(ActionAlertModel alert)? onAlertAction;

  const ActionableOperationalDashboard({
    super.key,
    this.onQuickAction,
    this.onAlertAction,
  });

  @override
  State<ActionableOperationalDashboard> createState() => _ActionableOperationalDashboardState();
}

class _ActionableOperationalDashboardState extends State<ActionableOperationalDashboard> {
  late List<ActionAlertModel> _alerts;

  @override
  void initState() {
    super.initState();
    _alerts = [
      ActionAlertModel(
        id: 'alt-1',
        title: '۳ مورد غیبت ثبت‌شده امروز',
        description: 'کلاس تصویرسازی دیجیتال (ساعت ۱۶:۰۰)',
        actionLabel: 'ثبت جلسه جبرانی / تماس با والد',
        icon: Icons.person_off,
        color: AcadoraTheme.errorColor,
      ),
      ActionAlertModel(
        id: 'alt-2',
        title: '۴ قسط معوقه دارای تاخیر سررسید',
        description: 'مجموع بدهی: ۲,۴۰۰,۰۰۰ تومان',
        actionLabel: 'ارسال خودکار پیامک یادآوری',
        icon: Icons.warning_amber_rounded,
        color: AcadoraTheme.accent,
      ),
      ActionAlertModel(
        id: 'alt-3',
        title: 'تکمیل ظرفیت کلاس انیمیشن سه‌بعدی',
        description: 'ظرفیت ۱۲ از ۱۲ نفر تکمیل شد',
        actionLabel: 'تعریف گروه موازی جدید',
        icon: Icons.group_add,
        color: AcadoraTheme.secondary,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('داشبورد عملیاتی و اقدامات سریع'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Today Status Header
            Text(
              JalaliUtils.getTodayPersianString(),
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.grey),
            ),
            const SizedBox(height: 12),

            // Metrics Row
            Row(
              children: [
                _buildMetricCard('کلاس‌های امروز', '۶', AcadoraTheme.primary, Icons.class_outlined),
                const SizedBox(width: 8),
                _buildMetricCard('حاضران', '۴۲', AcadoraTheme.successColor, Icons.how_to_reg),
                const SizedBox(width: 8),
                _buildMetricCard('غایبان', '۳', AcadoraTheme.errorColor, Icons.person_off_outlined),
                const SizedBox(width: 8),
                _buildMetricCard('اقساط معوق', '۴', AcadoraTheme.accent, Icons.pending_actions),
              ],
            ),
            const SizedBox(height: 20),

            // Actionable Alerts
            const Row(
              children: [
                Icon(Icons.bolt, color: AcadoraTheme.accent),
                SizedBox(width: 6),
                Text('هشدارهای عملیاتی فوری (نیازمند اقدام)', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
              ],
            ),
            const SizedBox(height: 10),

            ..._alerts.map((alert) {
              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14),
                  side: BorderSide(color: alert.color.withAlpha(90), width: 1.5),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 14,
                            backgroundColor: alert.color.withAlpha(30),
                            child: Icon(alert.icon, size: 16, color: alert.color),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(alert.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(alert.description, style: TextStyle(color: Colors.grey[700], fontSize: 12)),
                      const SizedBox(height: 10),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: ElevatedButton(
                          onPressed: () {
                            widget.onAlertAction?.call(alert);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('اقدام انجام شد: ${alert.actionLabel}'),
                                backgroundColor: AcadoraTheme.successColor,
                              ),
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: alert.color,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            textStyle: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold),
                          ),
                          child: Text(alert.actionLabel),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }),

            const SizedBox(height: 16),
            const Text('منوی ثبت سریع (Quick Actions):', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
            const SizedBox(height: 10),

            // Quick Actions Grid
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              childAspectRatio: 2.5,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              children: [
                _buildQuickActionButton('+ ثبت‌نام هنرجو', Icons.person_add, AcadoraTheme.primary),
                _buildQuickActionButton('+ دریافت شهریه', Icons.payment, AcadoraTheme.successColor),
                _buildQuickActionButton('+ حضور و غیاب', Icons.checklist, AcadoraTheme.secondary),
                _buildQuickActionButton('+ ثبت هزینه', Icons.receipt, AcadoraTheme.accent),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetricCard(String label, String value, Color color, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
        decoration: BoxDecoration(
          color: color.withAlpha(20),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withAlpha(60)),
        ),
        child: Column(
          children: [
            Icon(icon, size: 18, color: color),
            const SizedBox(height: 4),
            Text(
              JalaliUtils.toPersianDigits(value),
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 18, color: color),
            ),
            Text(
              label,
              style: TextStyle(fontSize: 10, color: Colors.grey[800]),
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildQuickActionButton(String label, IconData icon, Color color) {
    return OutlinedButton.icon(
      onPressed: () {
        widget.onQuickAction?.call(label);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('انتخاب شد: $label')),
        );
      },
      icon: Icon(icon, size: 16, color: color),
      label: Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: color)),
      style: OutlinedButton.styleFrom(
        side: BorderSide(color: color.withAlpha(100)),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      ),
    );
  }
}
