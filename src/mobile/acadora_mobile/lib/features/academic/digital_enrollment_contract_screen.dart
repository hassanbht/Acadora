import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

final contractRevisionProvider = StateProvider.autoDispose<int>((ref) => 0);
final contractAcceptedTermsProvider =
    StateProvider.autoDispose<bool>((ref) => false);

class EnrollmentContractModel {
  final String id;
  final String trackingCode;
  final String studentName;
  final String courseTitle;
  final String termsText;
  bool isSigned;
  DateTime? signedAt;
  String? parentNationalCode;

  EnrollmentContractModel({
    required this.id,
    required this.trackingCode,
    required this.studentName,
    required this.courseTitle,
    required this.termsText,
    this.isSigned = false,
    this.signedAt,
    this.parentNationalCode,
  });
}

class DigitalEnrollmentContractScreen extends ConsumerStatefulWidget {
  final EnrollmentContractModel? sampleContract;
  final Function(String nationalCode)? onSignContract;

  const DigitalEnrollmentContractScreen({
    super.key,
    this.sampleContract,
    this.onSignContract,
  });

  @override
  ConsumerState<DigitalEnrollmentContractScreen> createState() =>
      _DigitalEnrollmentContractScreenState();
}

class _DigitalEnrollmentContractScreenState
    extends ConsumerState<DigitalEnrollmentContractScreen> {
  late EnrollmentContractModel _contract;
  final _nationalCodeController = TextEditingController(text: '0010345671');

  @override
  void initState() {
    super.initState();
    _contract = widget.sampleContract ??
        EnrollmentContractModel(
          id: 'ctr-1405-88',
          trackingCode: 'CTR-1405-9B2A41',
          studentName: 'آرتین بهتویی',
          courseTitle: 'دوره جامع تصویرسازی دیجیتال سطح پیشرفته',
          termsText:
              '''مفاد و شرایط ثبت‌نام و مقررات انضباطی آکادمی هنر و فناوری :

۱. ولی قانونی هنرجو متعهد می‌گردد فرزند خود را ۱۰ دقیقه پیش از شروع کلاس به آموزشگاه تحویل داده و بلافاصله پس از اتمام جلسه، از طریق شخص مجاز ثبت‌شده در سیستم ترخیص نماید.
۲. حفظ اموال کارگاه‌ها، قلم‌های نوری و رایانه‌ها بر عهده هنرجو بوده و هرگونه خسارت عمدی مشمول جبران خسارت خواهد بود.
۳. غیبت غیرموجه بیش از ۳ جلسه متوالی منجر به عدم صدور گواهینامه پایان دوره خواهد شد.
۴. شهریه ثبت‌نام مطابق تقویم اقساط یا پرداخت نقدی قطعی بوده و کنسلی دوره تا ۷۲ ساعت پیش از شروع اولین جلسه مشمول کسر ۱۰٪ هزینه ثبت‌نام است.
۵. تصاویر و آثار تولیدشده در طول دوره با رضایت قبلی در گالری آکادمی به نمایش درمی‌آید.''',
          isSigned: false,
        );
  }

  void _signContract() {
    final nc = _nationalCodeController.text.trim();
    if (nc.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('لطفاً کد ملی ولی امضاکننده را وارد فرمایید.')),
      );
      return;
    }

    if (!JalaliUtils.isValidIranianNationalCode(nc)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content:
              Text('کد ملی ۱۰ رقمی وارد شده نامعتبر است (الگوریتم ثبت احوال).'),
          backgroundColor: Colors.red,
        ),
      );
      return;
    }

    _contract.isSigned = true;
    _contract.signedAt = DateTime.now();
    _contract.parentNationalCode = _nationalCodeController.text.trim();
    ref.read(contractRevisionProvider.notifier).state++;

    widget.onSignContract?.call(_nationalCodeController.text.trim());

    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('قرارداد با موفقیت به صورت دیجیتال امضا و تایید شد.'),
        backgroundColor: AcadoraTheme.successColor,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    ref.watch(contractRevisionProvider);
    final acceptedTerms = ref.watch(contractAcceptedTermsProvider);
    return Scaffold(
      appBar: AppBar(
        title: const Text('قرارداد الکترونیکی و تعهدنامه ثبت‌نام'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Contract Tracking Header
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AcadoraTheme.surfaceLight,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.withAlpha(50)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('هنرجو: ${_contract.studentName}',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 13)),
                      const SizedBox(height: 4),
                      Text(_contract.courseTitle,
                          style: const TextStyle(
                              fontSize: 11, color: AcadoraTheme.primary)),
                    ],
                  ),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: _contract.isSigned
                          ? AcadoraTheme.successColor.withAlpha(25)
                          : AcadoraTheme.accent.withAlpha(25),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _contract.isSigned ? 'امضا شده ✅' : 'در انتظار امضا',
                      style: TextStyle(
                        color: _contract.isSigned
                            ? AcadoraTheme.successColor
                            : AcadoraTheme.accent,
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Terms & Conditions text container
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey[300]!),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Expanded(
                        child: Text(
                          'متن رسمی توافق‌نامه و قوانین آموزشگاه:',
                          style: TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'کد رهگیری: ${_contract.trackingCode}',
                        style: const TextStyle(
                            fontSize: 10,
                            fontFamily: 'monospace',
                            color: Colors.grey),
                      ),
                    ],
                  ),
                  const Divider(height: 20),
                  Text(
                    _contract.termsText,
                    style: TextStyle(
                        fontSize: 12, color: Colors.grey[800], height: 1.6),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Signing Pad Section
            if (!_contract.isSigned) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextField(
                        controller: _nationalCodeController,
                        decoration: const InputDecoration(
                          labelText: 'کد ملی ولی امضاکننده قرارداد',
                          prefixIcon: Icon(Icons.badge),
                        ),
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          const IranDigitsOnlyFormatter(maxLength: 10),
                        ],
                      ),
                      const SizedBox(height: 12),
                      CheckboxListTile(
                        value: acceptedTerms,
                        onChanged: (val) => ref
                            .read(contractAcceptedTermsProvider.notifier)
                            .state = val ?? false,
                        title: const Text(
                          'تمام مفاد، مقررات انضباطی و تعهدات مالی فوق را مطالعه نموده و می‌پذیرم.',
                          style: TextStyle(fontSize: 12),
                        ),
                        contentPadding: EdgeInsets.zero,
                        controlAffinity: ListTileControlAffinity.leading,
                      ),
                      const SizedBox(height: 12),
                      ElevatedButton.icon(
                        onPressed: acceptedTerms ? _signContract : null,
                        icon: const Icon(Icons.draw),
                        label: const Text('ثبت امضای دیجیتال و تایید قرارداد'),
                        style: ElevatedButton.styleFrom(
                            minimumSize: const Size.fromHeight(44)),
                      ),
                    ],
                  ),
                ),
              ),
            ] else ...[
              // Signed Seal Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AcadoraTheme.successColor.withAlpha(15),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AcadoraTheme.successColor),
                ),
                child: Column(
                  children: [
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.verified,
                            color: AcadoraTheme.successColor, size: 22),
                        SizedBox(width: 8),
                        Text(
                          'این سند با موفقیت به صورت الکترونیکی امضا شد',
                          style: TextStyle(
                              color: AcadoraTheme.successColor,
                              fontWeight: FontWeight.bold,
                              fontSize: 13),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'کد ملی امضاکننده: ${JalaliUtils.toPersianDigits(_contract.parentNationalCode ?? '')} | زمان ثبت: ${JalaliUtils.toPersianDigits(JalaliUtils.formatJalali(_contract.signedAt ?? DateTime.now()))}',
                      style: TextStyle(fontSize: 11, color: Colors.grey[800]),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
