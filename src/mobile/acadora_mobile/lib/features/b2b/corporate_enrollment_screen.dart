import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';
import 'application/corporate_enrollment_controller.dart';

class CorporatePartnerModel {
  final String id;
  final String orgName;
  final String registrationNumber;
  final String contactPhone;
  final double employerSharePercentage;
  final double employeeSharePercentage;
  final int maxQuota;
  final int usedQuota;

  CorporatePartnerModel({
    required this.id,
    required this.orgName,
    required this.registrationNumber,
    this.contactPhone = '02100000000',
    required this.employerSharePercentage,
    required this.employeeSharePercentage,
    required this.maxQuota,
    required this.usedQuota,
  });
}

/// ثبت‌نام سازمانی و قرارداد B2B2C — متصل به API واقعی:
/// POST /corporate-accounts → POST /contracts/calculate-shares → POST /bulk-enroll
final corporateEmployeesListProvider =
    StateProvider.autoDispose<List<String>>((ref) => ['مهندس علی رضایی', 'خانم مریم صادقی', 'مهندس پویا نیکزاد']);

class CorporateEnrollmentScreen extends ConsumerStatefulWidget {
  final CorporatePartnerModel? samplePartner;
  final Function(int employeeCount, int totalAmountTomans)? onCompleteEnrollment;

  const CorporateEnrollmentScreen({
    super.key,
    this.samplePartner,
    this.onCompleteEnrollment,
  });

  @override
  ConsumerState<CorporateEnrollmentScreen> createState() => _CorporateEnrollmentScreenState();
}

class _CorporateEnrollmentScreenState extends ConsumerState<CorporateEnrollmentScreen> {
  late CorporatePartnerModel _partner;
  final _employeeNameController = TextEditingController();
  final _classGroupIdController = TextEditingController();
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

  @override
  void dispose() {
    _employeeNameController.dispose();
    _classGroupIdController.dispose();
    super.dispose();
  }

  void _addEmployee() {
    if (_employeeNameController.text.trim().isNotEmpty) {
      final current = ref.read(corporateEmployeesListProvider);
      ref.read(corporateEmployeesListProvider.notifier).state = [
        ...current,
        _employeeNameController.text.trim(),
      ];
      _employeeNameController.clear();
    }
  }

  Future<void> _completeEnrollment(int totalTuitionTomans) async {
    final classGroupId = _classGroupIdController.text.trim();
    if (classGroupId.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('شناسه گروه کلاسی الزامی است')),
      );
      return;
    }

    final success = await ref.read(corporateEnrollmentControllerProvider.notifier).completeEnrollment(
          orgName: _partner.orgName,
          registrationNumber: _partner.registrationNumber,
          contactPhone: _partner.contactPhone,
          employerSharePercentage: _partner.employerSharePercentage,
          employeeSharePercentage: _partner.employeeSharePercentage,
          maxStudentsQuota: _partner.maxQuota,
          classGroupId: classGroupId,
          employeeNames: ref.read(corporateEmployeesListProvider),
          totalAmountTomans: totalTuitionTomans,
        );

    if (!mounted) return;

    if (success) {
      final empCount = ref.read(corporateEmployeesListProvider).length;
      widget.onCompleteEnrollment?.call(empCount, totalTuitionTomans);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('ثبت‌نام گروهی $empCount نفر از پرسنل با موفقیت قطعی و فاکتور شرکتی صادر گردید.'),
          backgroundColor: AcadoraTheme.successColor,
        ),
      );
    } else {
      final error = ref.read(corporateEnrollmentControllerProvider).errorMessage;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error ?? 'خطا در ثبت‌نام سازمانی'), backgroundColor: Colors.red),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final enrolledEmployees = ref.watch(corporateEmployeesListProvider);
    final state = ref.watch(corporateEnrollmentControllerProvider);
    final totalTuitionTomans = enrolledEmployees.length * _coursePricePerPersonTomans;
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
                    ...enrolledEmployees.map((emp) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Row(
                            children: [
                              const Icon(Icons.check_circle, color: AcadoraTheme.successColor, size: 16),
                              const SizedBox(width: 6),
                              Text(emp, style: const TextStyle(fontSize: 12)),
                            ],
                          ),
                        )),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _classGroupIdController,
                      decoration: const InputDecoration(
                        labelText: 'شناسه گروه کلاسی (Class Group ID)',
                        border: OutlineInputBorder(),
                        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            if (state.errorMessage != null)
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Row(
                  children: [
                    Icon(Icons.error_outline, color: Colors.red.shade700, size: 18),
                    const SizedBox(width: 8),
                    Expanded(child: Text(state.errorMessage!, style: TextStyle(color: Colors.red.shade800, fontSize: 12))),
                  ],
                ),
              ),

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
                      Text('${JalaliUtils.toPersianDigits(enrolledEmployees.length.toString())} نفر', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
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
              onPressed: state.isLoading ? null : () => _completeEnrollment(totalTuitionTomans),
              icon: state.isLoading
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Icon(Icons.receipt_long),
              label: Text(state.isLoading ? 'در حال ثبت‌نام...' : 'تأیید ثبت‌نام سازمانی و صدور فاکتور B2B'),
              style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
            ),
          ],
        ),
      ),
    );
  }
}
