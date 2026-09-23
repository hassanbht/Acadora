import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../application/manager_controller.dart';
import '../data/manager_repository.dart';
import '../../finance/presentation/cashier_settlement_report_screen.dart';
import '../../users/data/users_repository.dart';
import '../../../../core/jalali_utils.dart';
import '../../../../core/widgets/thousands_separator_input_formatter.dart';

class PosCashReconciliationScreen extends ConsumerStatefulWidget {
  const PosCashReconciliationScreen({super.key});

  @override
  ConsumerState<PosCashReconciliationScreen> createState() =>
      _PosCashReconciliationScreenState();
}

class _PosCashReconciliationScreenState
    extends ConsumerState<PosCashReconciliationScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(managerControllerProvider.notifier).loadAllData();
    });
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(managerControllerProvider);
    final recon = state.reconciliation;

    return Scaffold(
      appBar: AppBar(
        title: const Text('مغایرت‌گیری و تسویه روزانه کارت‌خوان و صندوق'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'به‌روزرسانی اطلاعات از سرور',
            onPressed: () {
              ref.read(managerControllerProvider.notifier).loadAllData();
            },
          ),
          IconButton(
            icon: const Icon(Icons.history_outlined),
            tooltip: 'تاریخچه و گزارش جامع تسویه‌های صندوق',
            onPressed: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const CashierSettlementReportScreen()),
              );
            },
          ),
        ],
      ),
      body: recon == null && state.isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: () => ref.read(managerControllerProvider.notifier).loadAllData(),
              child: recon == null
                  ? ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      children: const [
                        Padding(
                          padding: EdgeInsets.all(40),
                          child: Center(
                            child: Text(
                              'در حال حاضر اطلاعات تسویه‌ای یافت نشد.\nجهت بارگذاری مجدد، صفحه را به پایین بکشید.',
                              textAlign: TextAlign.center,
                              style: TextStyle(color: Colors.grey),
                            ),
                          ),
                        ),
                      ],
                    )
                  : SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Terminal Status Header
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF0F766E), Color(0xFF0D9488)],
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                              ),
                              borderRadius: BorderRadius.circular(16),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.point_of_sale, color: Colors.white, size: 36),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'پایانه فروشگاهی: ${recon.terminalId}${recon.terminalTitle != null ? " (${recon.terminalTitle})" : ""}',
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14,
                                        ),
                                      ),
                                      if (recon.bankName != null && recon.bankName!.isNotEmpty) ...[
                                        const SizedBox(height: 2),
                                        Text(
                                          'حساب بانکی متصل: ${recon.bankName!}',
                                          style: const TextStyle(color: Colors.white70, fontSize: 11),
                                        ),
                                      ],
                                      const SizedBox(height: 4),
                                      Text(
                                        recon.settlementStatusJalali,
                                        style: const TextStyle(color: Colors.white70, fontSize: 12),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),

                          const SizedBox(height: 20),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text(
                                'گزارش فروش و صندوق شیفت جاری',
                                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                              ),
                              Text(
                                'تاریخ: ${JalaliUtils.toPersianDigits(JalaliUtils.formatJalali(DateTime.now()))}',
                                style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),

                          // POS Card Reader Totals Card
                          Card(
                            elevation: 1.5,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                children: [
                                  const CircleAvatar(
                                    backgroundColor: Color(0xFFDCFCE7),
                                    child: Icon(Icons.credit_card, color: Color(0xFF16A34A)),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'تراکنش‌های کارت‌خوان (POS)',
                                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                        ),
                                        Text(
                                          recon.totalPosTransactionsCount > 0
                                              ? '${JalaliUtils.toPersianDigits(recon.totalPosTransactionsCount.toString())} تراکنش موفق بانکی ثبت‌شده'
                                              : 'بدون تراکنش کارت‌خوان ثبت‌شده در شیفت جاری',
                                          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    '${JalaliUtils.toPersianDigits(JalaliUtils.formatNumber(recon.totalPosAmountTomans))} تومان',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: Color(0xFF16A34A),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          const SizedBox(height: 10),

                          // Cash Drawer Totals Card
                          Card(
                            elevation: 1.5,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                children: [
                                  const CircleAvatar(
                                    backgroundColor: Color(0xFFFEF3C7),
                                    child: Icon(Icons.payments_outlined, color: Color(0xFFD97706)),
                                  ),
                                  const SizedBox(width: 14),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'دریافتی نقد صندوق پذیرش',
                                          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                                        ),
                                        Text(
                                          'موجودی فیزیکی در صندوق منشی',
                                          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                                        ),
                                      ],
                                    ),
                                  ),
                                  Text(
                                    '${JalaliUtils.toPersianDigits(JalaliUtils.formatNumber(recon.totalCashAmountTomans))} تومان',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: Color(0xFFD97706),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          const SizedBox(height: 10),

                          // Grand Total
                          Card(
                            color: Colors.grey.shade50,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                              side: BorderSide(color: Colors.grey.shade300),
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  const Text('مجموع وصولی شیفت:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                                  Text(
                                    '${JalaliUtils.toPersianDigits(JalaliUtils.formatNumber(recon.totalPosAmountTomans + recon.totalCashAmountTomans))} تومان',
                                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: Color(0xFF0F766E)),
                                  ),
                                ],
                              ),
                            ),
                          ),

                          // Discrepancy & Shift Status Summary if settled
                          if (recon.isSettled) ...[
                            const SizedBox(height: 16),
                            Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                color: recon.discrepancyTomans == 0 ? Colors.green.shade50 : Colors.amber.shade50,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: recon.discrepancyTomans == 0 ? Colors.green.shade200 : Colors.amber.shade300,
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Icon(
                                        recon.discrepancyTomans == 0 ? Icons.check_circle : Icons.warning_amber_rounded,
                                        color: recon.discrepancyTomans == 0 ? Colors.green.shade700 : Colors.amber.shade900,
                                        size: 20,
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          recon.discrepancyTomans == 0
                                              ? 'تراز صندوق و کارت‌خوان کاملاً منطبق و تایید شد'
                                              : 'مغایرت صندوق: ${JalaliUtils.toPersianDigits(JalaliUtils.formatNumber(recon.discrepancyTomans.abs()))} تومان (${recon.discrepancyTomans > 0 ? "مازاد" : "کسری"})',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            fontSize: 12,
                                            color: recon.discrepancyTomans == 0 ? Colors.green.shade900 : Colors.amber.shade900,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'جمع رول فیزیکی POS: ${JalaliUtils.toPersianDigits(JalaliUtils.formatNumber(recon.actualPosSlipAmountTomans))} تومان • نقد شمارش‌شده: ${JalaliUtils.toPersianDigits(JalaliUtils.formatNumber(recon.actualCashCountTomans))} تومان',
                                    style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                                  ),
                                  if (recon.supervisorName != null) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      'تاییدکننده شیفت: ${recon.supervisorName!} (${recon.settledAtJalali ?? ""})',
                                      style: TextStyle(fontSize: 10, color: Colors.grey.shade600),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],

                          const SizedBox(height: 24),

                          // Settle Shift Action Button
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  onPressed: recon.isSettled
                                      ? null
                                      : () => _showShiftSettlementDialog(context, ref, recon),
                                  icon: const Icon(Icons.tune, size: 18),
                                  label: const Text('مغایرت‌گیری تفصیلی', style: TextStyle(fontSize: 12)),
                                  style: OutlinedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(vertical: 14),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: ElevatedButton.icon(
                                  onPressed: recon.isSettled
                                      ? null
                                      : () async {
                                          final res = await ref.read(managerControllerProvider.notifier).settleDailyShift();
                                          if (res.isSuccess && context.mounted) {
                                            ScaffoldMessenger.of(context).showSnackBar(
                                              const SnackBar(
                                                backgroundColor: Color(0xFF10B981),
                                                content: Text('شیفت کاری و تراکنش‌های کارت‌خوان با موفقیت تسویه و بسته شد.'),
                                              ),
                                            );
                                          }
                                        },
                                  icon: Icon(recon.isSettled ? Icons.check_circle : Icons.lock_clock_outlined, size: 18),
                                  label: Text(
                                    recon.isSettled ? 'تسویه شده و شیفت بسته شد' : 'بستن شیفت و چاپ گزارش تسویه',
                                    style: const TextStyle(fontSize: 12),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF0D9488),
                                    foregroundColor: Colors.white,
                                    padding: const EdgeInsets.symmetric(vertical: 14),
                                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
            ),
    );
  }

  void _showShiftSettlementDialog(BuildContext context, WidgetRef ref, PosReconciliationModel recon) {
    final posRollController = TextEditingController(
      text: recon.totalPosAmountTomans > 0
          ? JalaliUtils.formatNumber(recon.totalPosAmountTomans, persianDigits: false)
          : '0',
    );
    final cashCountController = TextEditingController(
      text: recon.totalCashAmountTomans > 0
          ? JalaliUtils.formatNumber(recon.totalCashAmountTomans, persianDigits: false)
          : '0',
    );
    final notesController = TextEditingController();
    final supervisorController = TextEditingController(text: 'مدیریت کشیک آموزشگاه');
    String? selectedSupervisor;
    bool isManualSupervisor = false;

    showDialog(
      context: context,
      builder: (dialogCtx) => StatefulBuilder(
        builder: (context, setDialogState) {
          final enteredPos = ThousandsSeparatorInputFormatter.toInt(posRollController.text);
          final enteredCash = ThousandsSeparatorInputFormatter.toInt(cashCountController.text);
          final totalEntered = enteredPos + enteredCash;
          final systemTotal = recon.systemTotalAmountTomans;
          final discrepancy = totalEntered - systemTotal;

          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: const Row(
              children: [
                Icon(Icons.lock_clock_outlined, color: Color(0xFF0D9488)),
                SizedBox(width: 8),
                Text('فرم بستن شیفت و مغایرت‌گیری صندوق', style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold)),
              ],
            ),
            content: SingleChildScrollView(
              child: SizedBox(
                width: 440,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // System Totals Info Box
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade100,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('مجموع سیستمی کارت‌خوان:', style: TextStyle(fontSize: 11)),
                              Text(
                                '${JalaliUtils.toPersianDigits(JalaliUtils.formatNumber(recon.totalPosAmountTomans))} تومان',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
                              ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('مجموع سیستمی نقد ثبت‌شده:', style: TextStyle(fontSize: 11)),
                              Text(
                                '${JalaliUtils.toPersianDigits(JalaliUtils.formatNumber(recon.totalCashAmountTomans))} تومان',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 11),
                              ),
                            ],
                          ),
                          const Divider(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              const Text('مجموع مورد انتظار سیستم:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 12)),
                              Text(
                                '${JalaliUtils.toPersianDigits(JalaliUtils.formatNumber(systemTotal))} تومان',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: Color(0xFF0D9488)),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    TextField(
                      controller: posRollController,
                      keyboardType: TextInputType.number,
                      textDirection: TextDirection.ltr,
                      inputFormatters: [ThousandsSeparatorInputFormatter()],
                      onChanged: (_) => setDialogState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'مجموع فیزیکی رول پایانه POS (تومان) *',
                        prefixIcon: Icon(Icons.receipt_long_outlined),
                      ),
                    ),
                    const SizedBox(height: 10),

                    TextField(
                      controller: cashCountController,
                      keyboardType: TextInputType.number,
                      textDirection: TextDirection.ltr,
                      inputFormatters: [ThousandsSeparatorInputFormatter()],
                      onChanged: (_) => setDialogState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'موجودی نقد شمارش‌شده در کشوی صندوق (تومان) *',
                        prefixIcon: Icon(Icons.money_outlined),
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Discrepancy Live Status Indicator
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      decoration: BoxDecoration(
                        color: discrepancy == 0 ? Colors.green.shade50 : (discrepancy < 0 ? Colors.red.shade50 : Colors.blue.shade50),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: discrepancy == 0 ? Colors.green.shade300 : (discrepancy < 0 ? Colors.red.shade300 : Colors.blue.shade300),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            discrepancy == 0 ? Icons.check_circle_outline : Icons.info_outline,
                            size: 18,
                            color: discrepancy == 0 ? Colors.green.shade800 : (discrepancy < 0 ? Colors.red.shade800 : Colors.blue.shade800),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              discrepancy == 0
                                  ? 'مغایرت صفر (تراز کامل)'
                                  : 'مغایرت: ${JalaliUtils.toPersianDigits(JalaliUtils.formatNumber(discrepancy.abs()))} تومان (${discrepancy < 0 ? "کسری صندوق" : "مازاد صندوق"})',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: discrepancy == 0 ? Colors.green.shade900 : (discrepancy < 0 ? Colors.red.shade900 : Colors.blue.shade900),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),

                    // Supervisor / Cashier Picker
                    Consumer(
                      builder: (context, ref, _) {
                        final usersAsync = ref.watch(cashierEligibleUsersProvider);
                        return usersAsync.when(
                          loading: () => TextField(
                            controller: supervisorController,
                            decoration: const InputDecoration(
                              labelText: 'نام سرپرست / تاییدکننده شیفت *',
                              prefixIcon: Icon(Icons.person_pin),
                            ),
                          ),
                          error: (_, __) => TextField(
                            controller: supervisorController,
                            decoration: const InputDecoration(
                              labelText: 'نام سرپرست / تاییدکننده شیفت *',
                              prefixIcon: Icon(Icons.person_pin),
                            ),
                          ),
                          data: (users) {
                            if (users.isEmpty || isManualSupervisor) {
                              return Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  TextField(
                                    controller: supervisorController,
                                    decoration: InputDecoration(
                                      labelText: 'نام سرپرست / تاییدکننده شیفت *',
                                      prefixIcon: const Icon(Icons.person_pin),
                                      suffixIcon: users.isNotEmpty
                                          ? IconButton(
                                              icon: const Icon(Icons.list),
                                              tooltip: 'انتخاب از لیست کارکنان',
                                              onPressed: () {
                                                setDialogState(() {
                                                  isManualSupervisor = false;
                                                });
                                              },
                                            )
                                          : null,
                                    ),
                                  ),
                                ],
                              );
                            }

                            return DropdownButtonFormField<String>(
                              value: selectedSupervisor,
                              decoration: InputDecoration(
                                labelText: 'مسئول / تاییدکننده شیفت *',
                                prefixIcon: const Icon(Icons.person_pin),
                                suffixIcon: IconButton(
                                  icon: const Icon(Icons.edit),
                                  tooltip: 'ورود دستی نام',
                                  onPressed: () {
                                    setDialogState(() {
                                      isManualSupervisor = true;
                                    });
                                  },
                                ),
                              ),
                              hint: const Text('انتخاب از پرسنل و مدیران'),
                              items: users.map((u) {
                                return DropdownMenuItem<String>(
                                  value: u.fullName,
                                  child: Text(
                                    '${u.fullName} (${_roleLabel(u.role)})',
                                    style: const TextStyle(fontSize: 13),
                                  ),
                                );
                              }).toList(),
                              onChanged: (val) {
                                if (val != null) {
                                  setDialogState(() {
                                    selectedSupervisor = val;
                                    supervisorController.text = val;
                                  });
                                }
                              },
                            );
                          },
                        );
                      },
                    ),
                    const SizedBox(height: 10),

                    TextField(
                      controller: notesController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'توضیحات و علت مغایرت (در صورت وجود)',
                        prefixIcon: Icon(Icons.notes),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: const Text('انصراف'),
              ),
              ElevatedButton.icon(
                onPressed: () async {
                  final res = await ref.read(managerControllerProvider.notifier).settleDailyShift(
                        actualPosSlipAmountTomans: enteredPos,
                        actualCashCountTomans: enteredCash,
                        notes: notesController.text.trim(),
                        supervisorName: supervisorController.text.trim(),
                      );
                  Navigator.pop(dialogCtx);
                  if (res.isSuccess && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        backgroundColor: Color(0xFF10B981),
                        content: Text('شیفت کاری و مغایرت‌گیری با موفقیت تسویه و ثبت گردید.'),
                      ),
                    );
                  }
                },
                icon: const Icon(Icons.check, size: 16),
                label: const Text('ثبت و بستن نهایی شیفت'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0D9488),
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  String _roleLabel(String role) {
    final r = role.toLowerCase();
    if (r.contains('manager') || r.contains('مدیر')) return 'مدیریت';
    if (r.contains('reception') || r.contains('پذیرش')) return 'پذیرش';
    if (r.contains('financial') || r.contains('مالی')) return 'امور مالی';
    return 'کارمند اداری';
  }
}


