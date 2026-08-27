import 'package:flutter/material.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class CorporatePartnerModel {
  final String id;
  final String orgName;
  final String registrationNumber;
  final double employerSharePercentage;
  final double employeeSharePercentage;
  final int maxQuota;
  final int usedQuota;

  CorporatePartnerModel({
    required this.id,
    required this.orgName,
    required this.registrationNumber,
    required this.employerSharePercentage,
    required this.employeeSharePercentage,
    required this.maxQuota,
    required this.usedQuota,
  });
}

class CorporateEnrollmentScreen extends StatefulWidget {
  final CorporatePartnerModel? samplePartner;
  final Function(int employeeCount, int totalAmountTomans)? onCompleteEnrollment;

  const CorporateEnrollmentScreen({
    super.key,
    this.samplePartner,
    this.onCompleteEnrollment,
  });

  @override
  State<CorporateEnrollmentScreen> createState() => _CorporateEnrollmentScreenState();
}

class _CorporateEnrollmentScreenState extends State<CorporateEnrollmentScreen> {
  late CorporatePartnerModel _partner;
  final _employeeNameController = TextEditingController();
  final List<String> _enrolledEmployees = ['مهندس علی رضایی', 'خانم مریم صادقی', 'مهندس پویا نیکزاد'];
  final int _coursePricePerPersonTomans = 1800000;

  @override
  void initState() {
    super.initState();
    _partner = widget.samplePartner ??
        CorporatePartnerModel(
          id: 'corp-101',
          orgName: 'شرکت فناوران همراه پویا',
          registrationNumber: '10103456789',
          employerSharePercentage: 80.0,
          employeeSharePercentage: 20.0,
          maxQuota: 20,
          usedQuota: 3,
        );
  }

  void _addEmployee() {
    if (_employeeNameController.text.trim().isNotEmpty) {
      setState(() {
        _enrolledEmployees.add(_employeeNameController.text.trim());
        _employeeNameController.clear();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final totalTuitionTomans = _enrolledEmployees.length * _coursePricePerPersonTomans;
    final employerShareTomans = (totalTuitionTomans * (_partner.employerSharePercentage / 100)).toInt();
    final employeeShareTomans = totalTuitionTomans - employerShareTomans;

    return Scaffold(
      appBar: AppBar(
        title: const Text('ثبت‌نام سازمانی و قرارداد B2B2C'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Corporate Organization Card
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: const LinearGradient(
                  colors: [AcadoraTheme.primaryDark, Color(0xFF0F172A)],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.business, color: Colors.white, size: 24),
                          const SizedBox(width: 10),
                          Text(_partner.orgName, style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 15)),
                        ],
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AcadoraTheme.successColor,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text('قرارداد فعال B2B', style: TextStyle(color: Colors.white, fontSize: 10, fontWeight: FontWeight.bold)),
                      ),
                    ],
                  ),
                  const Divider(height: 24, color: Colors.white24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text('سهم حامی سازمانی (کارفرما): ${JalaliUtils.toPersianDigits(_partner.employerSharePercentage.toString())}٪', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                      Text('سهم کارمند: ${JalaliUtils.toPersianDigits(_partner.employeeSharePercentage.toString())}٪', style: const TextStyle(color: Colors.white70, fontSize: 12)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Add employee section
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('افزودن نام پرسنل جهت ثبت‌نام گروهی:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _employeeNameController,
                            decoration: const InputDecoration(
                              labelText: 'نام و نام خانوادگی کارمند / پرسنل',
                              border: OutlineInputBorder(),
                              contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        ElevatedButton(
                          onPressed: _addEmployee,
                          child: const Text('افزودن'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    const Text('لیست پرسنل معرفی‌شده در این دوره:', style: TextStyle(fontSize: 12, color: Colors.grey)),
                    const SizedBox(height: 6),
                    ..._enrolledEmployees.map((emp) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            children: [
                              const Icon(Icons.check_circle, color: AcadoraTheme.successColor, size: 16),
                              const SizedBox(width: 6),
                              Text(emp, style: const TextStyle(fontSize: 12)),
                            ],
                          ),
                        )),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Consolidated Invoice Summary Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AcadoraTheme.surfaceLight,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.withAlpha(60)),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('تعداد کل پرسنل ثبت‌نامی:', style: TextStyle(fontSize: 12)),
                      Text('${JalaliUtils.toPersianDigits(_enrolledEmployees.length.toString())} نفر', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('سهم پرداختی سازمان (۸۰٪):', style: TextStyle(fontSize: 12)),
                      Text('${JalaliUtils.toPersianDigits(employerShareTomans.toString())} تومان', style: const TextStyle(color: AcadoraTheme.primaryDark, fontWeight: FontWeight.bold, fontSize: 12)),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('سهم کسر از حقوق پرسنل (۲۰٪):', style: TextStyle(fontSize: 12, color: Colors.grey)),
                      Text('${JalaliUtils.toPersianDigits(employeeShareTomans.toString())} تومان', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                    ],
                  ),
                  const Divider(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('مجموع صورت‌حساب تجمیعی:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                      Text(
                        '${JalaliUtils.toPersianDigits(totalTuitionTomans.toString())} تومان',
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AcadoraTheme.primaryDark),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            ElevatedButton.icon(
              onPressed: () {
                widget.onCompleteEnrollment?.call(_enrolledEmployees.length, totalTuitionTomans);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('ثبت‌نام گروهی ${_enrolledEmployees.length} نفر از پرسنل با موفقیت قطعی و فاکتور شرکتی صادر گردید.'),
                    backgroundColor: AcadoraTheme.successColor,
                  ),
                );
              },
              icon: const Icon(Icons.receipt_long),
              label: const Text('تأیید ثبت‌نام سازمانی و صدور فاکتور B2B'),
              style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
            ),
          ],
        ),
      ),
    );
  }
}
