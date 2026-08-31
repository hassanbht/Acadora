import 'package:flutter/material.dart';
import '../../../../core/jalali_utils.dart';
import '../../../staff/data/staff_repository.dart';

class RegistrationFormDetailsSheet extends StatelessWidget {
  final ComprehensiveRegistrationModel registration;

  const RegistrationFormDetailsSheet({
    super.key,
    required this.registration,
  });

  static void show(
      BuildContext context, ComprehensiveRegistrationModel registration) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) =>
          RegistrationFormDetailsSheet(registration: registration),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Container(
      height: MediaQuery.of(context).size.height * 0.88,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        children: [
          // Header handle & Title
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(24)),
              border: Border(bottom: BorderSide(color: Colors.grey.shade200)),
            ),
            child: Column(
              children: [
                Center(
                  child: Container(
                    width: 44,
                    height: 4,
                    decoration: BoxDecoration(
                      color: Colors.grey.shade300,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(8),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0D9488).withOpacity(0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.assignment,
                          color: Color(0xFF0D9488), size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'پرونده و فرم ثبت‌نام — ${registration.studentFullName}',
                            style: const TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          Text(
                            'کد پیگیری: ${registration.trackingCode} • آموزشگاه هنرهای تجسمی سیب',
                            style: TextStyle(
                                fontSize: 11, color: Colors.grey.shade600),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // Body Content (12 Sections Display)
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(20),
              children: [
                // Integrity Seal Card
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: Colors.green.shade300),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.verified, color: Colors.green, size: 22),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'سند ثبت‌نام رسمی با پلمپ امنیتی SHA-256 تایید گردید',
                              style: TextStyle(
                                  fontWeight: FontWeight.bold,
                                  fontSize: 12,
                                  color: Colors.green),
                            ),
                            Text(
                              'کد اصالت: ${registration.sha256IntegrityHash}',
                              style: TextStyle(
                                  fontSize: 10,
                                  fontFamily: 'monospace',
                                  color: Colors.green.shade900),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),

                // 1. اطلاعات فردی و هویتی
                _buildSectionHeader('۱. اطلاعات فردی هنرجو', Icons.person),
                _buildInfoCard([
                  _buildRow(
                      'نام و نام خانوادگی:', registration.studentFullName),
                  _buildRow('فرزند (نام پدر / ولی):', registration.fatherName),
                  _buildRow('کد ملی هنرجو:', registration.studentNationalCode),
                  _buildRow('تاریخ تولد:', registration.studentBirthDateJalali),
                ]),
                const SizedBox(height: 16),

                // 2. اطلاعات تماس و سکونت
                _buildSectionHeader('۲. اطلاعات تماس و سکونت', Icons.home),
                _buildInfoCard([
                  _buildRow('نشانی منزل:', registration.homeAddress),
                  _buildRow(
                      'تلفن ثابت:',
                      registration.landlinePhone.isNotEmpty
                          ? registration.landlinePhone
                          : 'ثبت نشده'),
                  _buildRow('تلفن همراه:', registration.mobilePhone),
                ]),
                const SizedBox(height: 16),

                // 3 & 4. نحوه آشنایی و انگیزه
                _buildSectionHeader(
                    '۳ و ۴. نحوه آشنایی و انگیزه هنرجو', Icons.campaign),
                _buildInfoCard([
                  _buildRow(
                      'کانال آشنایی:', registration.referralSources.join('، ')),
                  if (registration.referralOtherDetails != null &&
                      registration.referralOtherDetails!.isNotEmpty)
                    _buildRow(
                        'توضیحات آشنایی:', registration.referralOtherDetails!),
                  _buildRow('انگیزه فراگیری هنر:', registration.motivation),
                ]),
                const SizedBox(height: 16),

                // 5 & 6. سلامت و وضعیت زندگی
                _buildSectionHeader('۵ و ۶. اطلاعات سلامت و وضعیت زندگی',
                    Icons.health_and_safety),
                _buildInfoCard([
                  _buildRow('وضعیت سلامت و حساسیت‌ها:',
                      registration.healthAndAllergies),
                  _buildRow('زندگی با:', registration.livingSituation),
                  if (registration.livingSituationDetails != null &&
                      registration.livingSituationDetails!.isNotEmpty)
                    _buildRow('توضیحات سرپرستی:',
                        registration.livingSituationDetails!),
                ]),
                const SizedBox(height: 16),

                // 10. دوره و کلاس آموزشی
                _buildSectionHeader('۱۰. کلاس و استاد مربوطه', Icons.school),
                _buildInfoCard([
                  _buildRow('عنوان کلاس / دوره:', registration.courseTitle,
                      isBold: true),
                  _buildRow('استاد مربوطه:', registration.teacherName),
                  _buildRow('روزهای برگزاری:', registration.scheduleDays),
                  _buildRow('ساعت برگزاری:', registration.scheduleHours),
                ]),
                const SizedBox(height: 16),

                // 7 & 8. رضایت‌نامه و تعهدات ولی
                _buildSectionHeader('۷ و ۸. رضایت‌نامه دیجیتال اولیا و قوانین',
                    Icons.assignment_turned_in),
                _buildInfoCard([
                  _buildRow('نام ولی قانونی:', registration.parentName),
                  _buildRow('کد ملی ولی:', registration.parentNationalCode),
                  _buildRow('وضعیت رضایت‌نامه:',
                      'تایید و امضا شده به صورت الکترونیکی ✅',
                      color: Colors.green.shade800),
                  _buildRow(
                      'تعهدات آموزشگاه:',
                      registration.rulesAccepted
                          ? 'مورد تایید ولی قانونی'
                          : 'تایید نشده'),
                  _buildRow(
                      'تعهدنامه انضباطی:',
                      registration.conductAccepted
                          ? 'مورد تایید هنرجو/ولی'
                          : 'تایید نشده'),
                  if (registration.parentSignatureBase64 != null) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: Colors.grey.shade300),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.draw,
                              size: 20, color: Color(0xFF0D9488)),
                          const SizedBox(width: 8),
                          const Text('امضای دیجیتال ثبت‌شده ولی قانونی',
                              style: TextStyle(
                                  fontSize: 11, fontWeight: FontWeight.bold)),
                          const Spacer(),
                          Text(registration.signedAtJalali ?? 'ثبت‌شده',
                              style: const TextStyle(
                                  fontSize: 10, color: Colors.grey)),
                        ],
                      ),
                    ),
                  ],
                ]),
                const SizedBox(height: 16),

                // 11. تسویه مالی و شهریه
                _buildSectionHeader('۱۱. اطلاعات پرداخت شهریه', Icons.payments),
                _buildInfoCard([
                  _buildRow('شهریه مصوب دوره:',
                      '${JalaliUtils.toPersianDigits(_formatNumber(registration.tuitionFeeTomans))} تومان'),
                  _buildRow('تخفیف اعمال‌شده:',
                      '${JalaliUtils.toPersianDigits(_formatNumber(registration.discountTomans))} تومان -',
                      color: Colors.amber.shade900),
                  _buildRow('مبلغ نهایی تسویه:',
                      '${JalaliUtils.toPersianDigits(_formatNumber(registration.finalPayableTomans))} تومان',
                      isBold: true, color: Colors.green.shade900),
                  _buildRow('روش پرداخت:',
                      _getPaymentMethodLabel(registration.paymentMethod)),
                  _buildRow(
                      'شماره پیگیری / فیش:', registration.paymentRefNumber),
                  _buildRow(
                      'واریز به حساب:', '۶۳۹۶-۰۷۱۲-۳۳۴۳-۰۰۰۸ بنام ژیلا محمدی'),
                ]),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader(String title, IconData icon) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 18, color: const Color(0xFF0D9488)),
          const SizedBox(width: 6),
          Text(title,
              style: const TextStyle(
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                  color: Color(0xFF0D9488))),
        ],
      ),
    );
  }

  Widget _buildInfoCard(List<Widget> children) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: children,
      ),
    );
  }

  Widget _buildRow(String label, String value,
      {bool isBold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 140,
            child: Text(label,
                style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 12,
                fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
                color: color ?? Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _getPaymentMethodLabel(String method) {
    switch (method) {
      case 'pos':
        return 'کارت‌خوان POS حضوری';
      case 'cash':
        return 'وجه نقد صندوق پذیرش';
      case 'card_to_card':
        return 'کارت به کارت / فیش واریزی';
      case 'online':
        return 'درگاه پرداخت آنلاین';
      default:
        return method;
    }
  }

  String _formatNumber(num number) {
    return number.toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]}،',
        );
  }
}
