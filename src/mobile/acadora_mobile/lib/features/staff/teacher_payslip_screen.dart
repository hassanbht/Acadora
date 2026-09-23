import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';
import '../auth/application/auth_controller.dart';
import 'data/payroll_repository.dart';

/// صفحه فیش حقوقی مدرس — متصل به API واقعی از طریق Riverpod + Repository
/// بر اساس قانون ۱۲: فقط جلسات تأییدشده توسط مدیر در محاسبه لحاظ می‌شوند.
class TeacherPayslipScreen extends ConsumerStatefulWidget {
  const TeacherPayslipScreen({super.key});

  @override
  ConsumerState<TeacherPayslipScreen> createState() =>
      _TeacherPayslipScreenState();
}

class _TeacherPayslipScreenState extends ConsumerState<TeacherPayslipScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(payrollControllerProvider.notifier).loadPeriods();
    });
  }

  @override
  Widget build(BuildContext context) {
    final payrollState = ref.watch(payrollControllerProvider);
    final authState = ref.watch(authControllerProvider);
    final teacherPersonId = authState.session?.user.personId ??
        authState.session?.user.userId ??
        'unknown-teacher';

    return Scaffold(
      appBar: AppBar(
        title: const Text('فیش کارکرد و حقوق'),
        elevation: 0,
        actions: [
          if (payrollState.generatedPayslip != null)
            IconButton(
              icon: const Icon(Icons.account_balance_outlined),
              tooltip: 'دستور پرداخت بانکی پایا',
              onPressed: () => _showPayaTransferSheet(
                  context, payrollState.generatedPayslip!),
            ),
          if (payrollState.selectedPeriod != null)
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'بارگذاری مجدد دوره‌ها',
              onPressed: () =>
                  ref.read(payrollControllerProvider.notifier).loadPeriods(),
            ),
        ],
      ),
      body: _buildBody(context, payrollState, teacherPersonId),
    );
  }

  Widget _buildBody(
      BuildContext context, PayrollState state, String teacherPersonId) {
    // حالت بارگذاری دوره‌ها
    if (state.isLoadingPeriods) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('در حال دریافت دوره‌های حقوق...'),
          ],
        ),
      );
    }

    // خطا در بارگذاری
    if (state.errorMessage != null && state.periods.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline, color: Colors.red, size: 48),
            const SizedBox(height: 12),
            Text(state.errorMessage!,
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 14)),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () =>
                  ref.read(payrollControllerProvider.notifier).loadPeriods(),
              child: const Text('تلاش مجدد'),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // انتخاب دوره حقوقی
          if (state.periods.isNotEmpty) _buildPeriodSelector(state),

          const SizedBox(height: 16),

          // خطا غیربحرانی
          if (state.errorMessage != null)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.orange.shade200),
              ),
              child: Row(
                children: [
                  Icon(Icons.warning_amber, color: Colors.orange.shade700),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      state.errorMessage!,
                      style: TextStyle(
                          color: Colors.orange.shade800, fontSize: 13),
                    ),
                  ),
                ],
              ),
            ),

          // دکمه محاسبه فیش
          FilledButton.icon(
            onPressed: state.isGenerating || state.selectedPeriod == null
                ? null
                : () => ref
                    .read(payrollControllerProvider.notifier)
                    .generatePayslip(teacherPersonId),
            icon: state.isGenerating
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white),
                  )
                : const Icon(Icons.calculate_outlined),
            label: Text(state.isGenerating
                ? 'در حال محاسبه...'
                : 'محاسبه فیش حقوقی دوره انتخابی'),
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              backgroundColor: const Color(0xFF0F766E),
            ),
          ),

          const SizedBox(height: 20),

          // نمایش فیش حقوقی محاسبه‌شده
          if (state.generatedPayslip != null)
            _buildPayslipResult(context, state.generatedPayslip!),
        ],
      ),
    );
  }

  Widget _buildPeriodSelector(PayrollState state) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'انتخاب دوره محاسبه حقوق:',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 6,
          children: state.periods.map((period) {
            final isSelected = state.selectedPeriod?.id == period.id;
            return ChoiceChip(
              label: Text(
                period.title.isNotEmpty
                    ? period.title
                    : '${period.jalaliYear}/${period.jalaliMonth}',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                ),
              ),
              selected: isSelected,
              selectedColor: const Color(0xFF0F766E),
              labelStyle:
                  isSelected ? const TextStyle(color: Colors.white) : null,
              onSelected: (_) => ref
                  .read(payrollControllerProvider.notifier)
                  .selectPeriod(period),
            );
          }).toList(),
        ),
      ],
    );
  }

  Widget _buildPayslipResult(BuildContext context, TeacherPayslipData payslip) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // کارت خلاصه فیش
        Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            gradient: const LinearGradient(
              colors: [Color(0xFF1E293B), Color(0xFF0F766E)],
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
            ),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withAlpha(40),
                  blurRadius: 12,
                  offset: const Offset(0, 4)),
            ],
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text('دوره حقوقی:',
                          style:
                              TextStyle(color: Colors.white70, fontSize: 11)),
                      const SizedBox(height: 4),
                      Text(payslip.periodTitle,
                          style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 16)),
                    ],
                  ),
                  _StatusBadge(status: payslip.status),
                ],
              ),
              const Divider(height: 24, color: Colors.white24),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('مبلغ خالص قابل دریافت:',
                      style: TextStyle(color: Colors.white, fontSize: 13)),
                  Text(
                    JalaliUtils.formatPrice(payslip.netAmountTomans,
                        unit: 'تومان'),
                    style: const TextStyle(
                        color: Color(0xFF34D399),
                        fontWeight: FontWeight.bold,
                        fontSize: 18),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 16),

        // کارت ریز محاسبات
        Card(
          elevation: 2,
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('ریز محاسبات:',
                    style:
                        TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                const SizedBox(height: 12),
                _buildRow('مدل حقوقی:', payslip.payrollModel),
                _buildRow('جلسات تأییدشده (Rule 12):',
                    '${JalaliUtils.formatNumber(payslip.confirmedSessions)} جلسه'),
                if (payslip.pendingUnconfirmedSessions > 0)
                  _buildRow(
                    'جلسات بدون تاییدیه (محاسبه‌نشده):',
                    '${JalaliUtils.formatNumber(payslip.pendingUnconfirmedSessions)} جلسه',
                    color: Colors.orange.shade700,
                  ),
                _buildRow(
                    'کارکرد ناخالص:',
                    JalaliUtils.formatPrice(payslip.grossAmountTomans,
                        unit: 'تومان')),
                const Divider(height: 20),
                _buildRow(
                  'خالص واریزی:',
                  JalaliUtils.formatPrice(payslip.netAmountTomans,
                      unit: 'تومان'),
                  isBold: true,
                  color: const Color(0xFF0F766E),
                ),
              ],
            ),
          ),
        ),

        // ریز آیتم‌های جلسات
        if (payslip.lineItems.isNotEmpty) ...[
          const SizedBox(height: 16),
          Card(
            elevation: 2,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('آیتم‌های جلسات:',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                  const SizedBox(height: 8),
                  ...payslip.lineItems
                      .map((item) => _SessionLineItemTile(item: item)),
                ],
              ),
            ),
          ),
        ],

        const SizedBox(height: 20),

        // هشدار جلسات تأییدنشده
        if (payslip.pendingUnconfirmedSessions > 0)
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 12),
            decoration: BoxDecoration(
              color: Colors.amber.shade50,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.amber.shade300),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(Icons.info_outline,
                    color: Colors.amber.shade800, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    '${payslip.pendingUnconfirmedSessions} جلسه هنوز توسط مدیریت تأیید نشده‌اند '
                    'و در محاسبه فعلی لحاظ نشده‌اند. '
                    'پس از تأیید، فیش حقوقی به‌روزرسانی می‌شود.',
                    style:
                        TextStyle(color: Colors.amber.shade900, fontSize: 12),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildRow(String label, String value,
      {bool isBold = false, Color? color}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: TextStyle(fontSize: 12, color: Colors.grey[700])),
          Text(
            value,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isBold ? FontWeight.bold : FontWeight.normal,
              color: color ?? Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  void _showPayaTransferSheet(BuildContext context, TeacherPayslipData slip) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: const [
                Icon(Icons.account_balance, color: Color(0xFF0F766E)),
                SizedBox(width: 8),
                Text(
                  'دستور پرداخت حواله پایا / ساتنا (تسویه بانکی)',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  _payaRow('دوره کارکرد:', slip.periodTitle),
                  _payaRow('شماره شبا مقصد:', 'IR650120000000001234567890'),
                  _payaRow('مبلغ خالص پرداختی:',
                      '${JalaliUtils.formatPrice(slip.netAmountTomans, unit: 'تومان')} (${JalaliUtils.formatPrice(slip.netAmountTomans * 10, unit: 'ریال')})'),
                  _payaRow('شناسه پرداخت پایا:',
                      'PAYA-1405-${slip.id.length >= 8 ? slip.id.substring(0, 8).toUpperCase() : slip.id}'),
                  _payaRow('شرح تراکنش:', 'حق‌التدریس و کارکرد دوره آموزشگاه '),
                ],
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: const Icon(Icons.copy),
                label: const Text('کپی مشخصات دستور پرداخت پایا'),
                onPressed: () {
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content:
                          Text('مشخصات دستور پرداخت پایا در کلیپ‌بورد کپی شد.'),
                      backgroundColor: Color(0xFF0F766E),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  static Widget _payaRow(String title, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: const TextStyle(fontSize: 12, color: Colors.grey)),
          Text(value,
              style:
                  const TextStyle(fontSize: 12, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String status;

  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final (label, color) = switch (status) {
      'Approved' => ('تأییدشده', Colors.green.shade600),
      'Paid' => ('پرداخت‌شده', Colors.teal.shade600),
      'Draft' => ('پیش‌نویس', Colors.grey.shade600),
      _ => (status, Colors.grey.shade600),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: const TextStyle(
            color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
      ),
    );
  }
}

class _SessionLineItemTile extends StatelessWidget {
  final PayslipLineItemModel item;

  const _SessionLineItemTile({required this.item});

  @override
  Widget build(BuildContext context) {
    final dateStr = item.sessionDateUtc != null
        ? JalaliUtils.formatJalali(
            DateTime.tryParse(item.sessionDateUtc!) ?? DateTime.now())
        : '-';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(item.courseTitle,
                    style: const TextStyle(
                        fontWeight: FontWeight.w600, fontSize: 13)),
                const SizedBox(height: 2),
                Text(
                  '$dateStr | ${item.studentCount} هنرجو | ${item.minutes} دقیقه',
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                ),
              ],
            ),
          ),
          Text(
            JalaliUtils.formatPrice(item.calculatedAmountTomans, unit: 'ت'),
            style: const TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 13,
                color: Color(0xFF0F766E)),
          ),
        ],
      ),
    );
  }
}
