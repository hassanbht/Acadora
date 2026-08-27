import 'package:flutter/material.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class ExcursionConsentScreen extends StatefulWidget {
  final String excursionTitle;
  final String destination;
  final String eventDateJalali;
  final Function(String guardianName, String phone)? onSubmitConsent;

  const ExcursionConsentScreen({
    super.key,
    this.excursionTitle = 'اردوی علمی و بازدید از استودیو پویانمایی صبا و موزه سینما',
    this.destination = 'استودیو انیمیشن صبا - باغ فردوس',
    this.eventDateJalali = '۱۴۰۵/۰۶/۲۵',
    this.onSubmitConsent,
  });

  @override
  State<ExcursionConsentScreen> createState() => _ExcursionConsentScreenState();
}

class _ExcursionConsentScreenState extends State<ExcursionConsentScreen> {
  final _guardianNameController = TextEditingController(text: 'حسن بهتویی');
  final _emergencyPhoneController = TextEditingController(text: '09121112233');
  bool _agreedToTerms = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('رضایت‌نامه دیجیتال اردوی آموزشی'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Event Details Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AcadoraTheme.primaryDark,
                borderRadius: BorderRadius.circular(16),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.directions_bus, color: Colors.white, size: 24),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          widget.excursionTitle,
                          style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 20, color: Colors.white24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('مقصد: ${widget.destination}', style: const TextStyle(color: Colors.white70, fontSize: 11)),
                      Text('تاریخ: ${JalaliUtils.toPersianDigits(widget.eventDateJalali)}', style: const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Form
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('مشخصات ولی و تماس اضطراری:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _guardianNameController,
                      decoration: const InputDecoration(
                        labelText: 'نام و نام خانوادگی ولی / سرپرست قانونی',
                        prefixIcon: Icon(Icons.person),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _emergencyPhoneController,
                      decoration: const InputDecoration(
                        labelText: 'شماره تلفن تماس اضطراری در روز اردو',
                        prefixIcon: Icon(Icons.phone),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            CheckboxListTile(
              value: _agreedToTerms,
              activeColor: AcadoraTheme.primary,
              title: const Text(
                'اینجانب به عنوان ولی قانونی، با حضور هنرجو در این برنامه آموزشی و رعایت آیین‌نامه انضباطی و ایمنی آکادمی موافقت می‌نمایم.',
                style: TextStyle(fontSize: 11, height: 1.4),
              ),
              onChanged: (val) {
                setState(() => _agreedToTerms = val ?? false);
              },
            ),
            const SizedBox(height: 16),

            ElevatedButton.icon(
              onPressed: _agreedToTerms
                  ? () {
                      widget.onSubmitConsent?.call(_guardianNameController.text.trim(), _emergencyPhoneController.text.trim());
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('رضایت‌نامه دیجیتال اردوی آموزشی با موفقیت امضا و ثبت شد.'),
                          backgroundColor: AcadoraTheme.successColor,
                        ),
                      );
                    }
                  : null,
              icon: const Icon(Icons.draw),
              label: const Text('امضای دیجیتال و تایید نهایی رضایت‌نامه'),
              style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
            ),
          ],
        ),
      ),
    );
  }
}
