import 'package:flutter/material.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';
import '../../core/widgets/digital_signature_pad_widget.dart';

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
  String? _digitalSignatureToken = 'SIG-DEFAULT-DIGITAL-TOKEN';
  bool _isSubmitted = false;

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
                color: AcadoraTheme.primary.withOpacity(0.08),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AcadoraTheme.primary.withOpacity(0.2)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.explore, color: AcadoraTheme.primary),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          widget.excursionTitle,
                          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AcadoraTheme.primary),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text('مقصد: ${widget.destination}', style: const TextStyle(fontSize: 12)),
                  const SizedBox(height: 4),
                  Text('تاریخ برگزاری: ${widget.eventDateJalali}', style: const TextStyle(fontSize: 12)),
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
                      enabled: !_isSubmitted,
                      decoration: const InputDecoration(
                        labelText: 'نام و نام خانوادگی ولی / سرپرست قانونی',
                        prefixIcon: Icon(Icons.person),
                      ),
                      onChanged: (v) => setState(() {}),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: _emergencyPhoneController,
                      enabled: !_isSubmitted,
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
              onChanged: _isSubmitted
                  ? null
                  : (val) {
                      setState(() => _agreedToTerms = val ?? false);
                    },
            ),
            const SizedBox(height: 14),

            // Digital Signature Pad
            DigitalSignaturePadWidget(
              signerName: _guardianNameController.text.trim().isEmpty ? 'ولی قانونی' : _guardianNameController.text.trim(),
              signerRole: 'ولی / سرپرست قانونی هنرجو',
              initialSignature: _digitalSignatureToken,
              readOnly: _isSubmitted,
              onSignatureConfirmed: (token) {
                setState(() {
                  _digitalSignatureToken = token;
                });
              },
            ),
            if (!_isSubmitted)
              ElevatedButton.icon(
                onPressed: _agreedToTerms && _digitalSignatureToken != null
                    ? () {
                        setState(() {
                          _isSubmitted = true;
                        });
                        widget.onSubmitConsent?.call(_guardianNameController.text.trim(), _emergencyPhoneController.text.trim());
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                            content: Text('رضایت‌نامه دیجیتال اردوی آموزشی با موفقیت امضا و ثبت شد.'),
                            backgroundColor: AcadoraTheme.successColor,
                          ),
                        );
                      }
                    : null,
                icon: const Icon(Icons.verified),
                label: Text(
                  _digitalSignatureToken == null ? 'لطفاً ابتدا امضای دیجیتال را تایید کنید' : 'امضای دیجیتال و تایید نهایی رضایت‌نامه',
                ),
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(46),
                  backgroundColor: const Color(0xFF0D9488),
                  foregroundColor: Colors.white,
                ),
              )
            else
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.green.shade200),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.check_circle, color: Colors.green),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'رضایت‌نامه به صورت رسمی و دیجیتال امضا و در پرونده ثبت شد.',
                        style: TextStyle(color: Colors.green, fontWeight: FontWeight.bold, fontSize: 12),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
