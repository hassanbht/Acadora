import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/jalali_utils.dart';
import '../data/cashier_settlement_repository.dart';

// ---------------------------------------------------------------------------
// Local UI providers
// ---------------------------------------------------------------------------

final _settlementSelectedBranchProvider =
    StateProvider.autoDispose<String>((ref) => 'همه شعب');

// ---------------------------------------------------------------------------
// Screen
// ---------------------------------------------------------------------------

class CashierSettlementReportScreen extends ConsumerStatefulWidget {
  const CashierSettlementReportScreen({super.key});

  @override
  ConsumerState<CashierSettlementReportScreen> createState() =>
      _CashierSettlementReportScreenState();
}

class _CashierSettlementReportScreenState
    extends ConsumerState<CashierSettlementReportScreen> {

  // ---------- Dialog: ثبت تسویه جدید ----------------------------------------

  void _showNewSettlementDialog() {
    final repo = ref.read(cashierSettlementRepositoryProvider);
    final branches = repo.branches;

    final formKey = GlobalKey<FormState>();
    final cashierCtrl = TextEditingController();
    final cashCtrl = TextEditingController(text: '0');
    final posCtrl = TextEditingController(text: '0');
    final cardToCardCtrl = TextEditingController(text: '0');
    final actualSubmittedCtrl = TextEditingController(text: '0');

    String? selectedBranchId =
        branches.isNotEmpty ? branches.first.id : null;
    String selectedBranchName =
        branches.isNotEmpty ? branches.first.name : '';

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20)),
          title: const Row(
            children: [
              Icon(Icons.point_of_sale, color: Color(0xFF0D9488)),
              SizedBox(width: 8),
              Expanded(
                child: Text('ثبت بستن صندوق روزانه',
                    style: TextStyle(
                        fontSize: 16, fontWeight: FontWeight.bold)),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // نام صندوقدار
                  TextFormField(
                    controller: cashierCtrl,
                    decoration: InputDecoration(
                      labelText: 'نام صندوقدار / مسئول شیفت *',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                    validator: (v) =>
                        v == null || v.trim().isEmpty
                            ? 'نام صندوقدار الزامی است'
                            : null,
                  ),
                  const SizedBox(height: 12),

                  // شعبه از API
                  branches.isEmpty
                      ? TextFormField(
                          initialValue: selectedBranchName,
                          decoration: InputDecoration(
                            labelText: 'نام شعبه *',
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                          onChanged: (v) => selectedBranchName = v,
                        )
                      : DropdownButtonFormField<String>(
                          value: selectedBranchId,
                          decoration: InputDecoration(
                            labelText: 'شعبه *',
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                          items: branches
                              .map((b) => DropdownMenuItem(
                                  value: b.id, child: Text(b.name)))
                              .toList(),
                          onChanged: (val) {
                            if (val != null) {
                              setDialogState(() {
                                selectedBranchId = val;
                                selectedBranchName = branches
                                    .firstWhere((b) => b.id == val)
                                    .name;
                              });
                            }
                          },
                          validator: (v) =>
                              v == null ? 'انتخاب شعبه الزامی است' : null,
                        ),
                  const SizedBox(height: 12),

                  // دریافتی نقد
                  TextFormField(
                    controller: cashCtrl,
                    keyboardType: TextInputType.number,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(
                      labelText: 'کل دریافتی نقد (ریال) *',
                      prefixIcon: const Icon(Icons.money),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // دریافتی POS
                  TextFormField(
                    controller: posCtrl,
                    keyboardType: TextInputType.number,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(
                      labelText: 'کل دریافتی کارتخوان POS (ریال) *',
                      prefixIcon: const Icon(Icons.credit_card),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // کارت به کارت
                  TextFormField(
                    controller: cardToCardCtrl,
                    keyboardType: TextInputType.number,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(
                      labelText: 'دریافتی کارت‌به‌کارت (ریال)',
                      prefixIcon: const Icon(Icons.swap_horiz),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 12),

                  // مبلغ تحویلی
                  TextFormField(
                    controller: actualSubmittedCtrl,
                    keyboardType: TextInputType.number,
                    textDirection: TextDirection.ltr,
                    decoration: InputDecoration(
                      labelText:
                          'مبلغ واقعی تحویلی به صندوق (ریال) *',
                      hintText: 'جمع کل نقد، پوز و فیش‌ها',
                      prefixIcon:
                          const Icon(Icons.account_balance_wallet),
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('انصراف'),
            ),
            ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0D9488),
                foregroundColor: Colors.white,
              ),
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                Navigator.pop(ctx);

                final cash =
                    int.tryParse(JalaliUtils.toEnglishDigits(cashCtrl.text.trim())) ?? 0;
                final pos =
                    int.tryParse(JalaliUtils.toEnglishDigits(posCtrl.text.trim())) ?? 0;
                final c2c = int.tryParse(
                        JalaliUtils.toEnglishDigits(cardToCardCtrl.text.trim())) ??
                    0;
                final actual = int.tryParse(
                        JalaliUtils.toEnglishDigits(actualSubmittedCtrl.text.trim())) ??
                    0;
                final expected = cash + pos + c2c;
                final disc = actual - expected;

                final settlement = CashierSettlementModel(
                  id: '',
                  cashierName: cashierCtrl.text.trim(),
                  branchId: selectedBranchId ?? '',
                  branchName: selectedBranchName,
                  jalaliDate: JalaliUtils.formatJalali(DateTime.now()),
                  cashAmountRials: cash,
                  posAmountRials: pos,
                  cardToCardAmountRials: c2c,
                  expectedTotalRials: expected,
                  actualSubmittedRials: actual,
                  discrepancyRials: disc,
                  status: disc == 0
                      ? SettlementStatus.pending
                      : SettlementStatus.discrepancy,
                );

                await ref
                    .read(cashierSettlementRepositoryProvider)
                    .addSettlement(settlement);

                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      backgroundColor: Color(0xFF0D9488),
                      content: Text(
                          'گزارش تسویه صندوق با موفقیت ثبت شد.'),
                    ),
                  );
                }
              },
              child: const Text('ثبت و ارسال تسویه'),
            ),
          ],
        ),
      ),
    );
  }

  // ---------- Dialog: تأیید مدیر مالی ----------------------------------------

  void _showApproveDialog(CashierSettlementModel item) {
    final noteCtrl = TextEditingController(text: item.managerNote ?? '');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('تایید نهایی تسویه صندوق',
            style:
                TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('صندوقدار: ${item.cashierName}'),
            Text('شعبه: ${item.branchName}'),
            Text('تاریخ: ${item.jalaliDate}'),
            Text(
                'مبلغ کل: ${(item.expectedTotalRials / 10).toStringAsFixed(0)} تومان'),
            if (item.discrepancyRials != 0)
              Text(
                'مغایرت: ${(item.discrepancyRials / 10).toStringAsFixed(0)} تومان',
                style: const TextStyle(
                    color: Colors.red, fontWeight: FontWeight.bold),
              ),
            const SizedBox(height: 12),
            TextField(
              controller: noteCtrl,
              decoration: InputDecoration(
                labelText: 'توضیحات / یادداشت مدیریت مالی',
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('انصراف')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF0D9488),
                foregroundColor: Colors.white),
            onPressed: () async {
              Navigator.pop(ctx);
              await ref
                  .read(cashierSettlementRepositoryProvider)
                  .approveSettlement(item.id, noteCtrl.text.trim());
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                      backgroundColor: Colors.green,
                      content:
                          Text('تسویه صندوق با موفقیت تایید شد.')),
                );
              }
            },
            child: const Text('تایید نهایی تسویه'),
          ),
        ],
      ),
    );
  }

  // ---------- Build ---------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final repo = ref.watch(cashierSettlementRepositoryProvider);
    final selectedBranch = ref.watch(_settlementSelectedBranchProvider);

    final branchNames = [
      'همه شعب',
      ...repo.branches.map((b) => b.name),
    ];

    final filtered = repo.settlements.where((s) {
      if (selectedBranch != 'همه شعب' && s.branchName != selectedBranch) {
        return false;
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('گزارش و تسویه حساب صندوقداران'),
        actions: [
          if (repo.isLoading)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 16),
              child: Center(
                child: SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white)),
              ),
            )
          else
            IconButton(
              icon: const Icon(Icons.refresh),
              tooltip: 'بروزرسانی',
              onPressed: () =>
                  ref.read(cashierSettlementRepositoryProvider).refresh(),
            ),
          IconButton(
            icon: const Icon(Icons.post_add),
            tooltip: 'ثبت تسویه صندوق جدید',
            onPressed: () => _showNewSettlementDialog(),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => _showNewSettlementDialog(),
        icon: const Icon(Icons.receipt_long),
        label: const Text('ثبت بستن صندوق'),
        backgroundColor: const Color(0xFF0D9488),
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          // فیلتر شعبه (از API)
          Padding(
            padding: const EdgeInsets.all(12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: branchNames.map((branch) {
                  final isSelected = selectedBranch == branch;
                  return Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: ChoiceChip(
                      label: Text(branch),
                      selected: isSelected,
                      selectedColor:
                          const Color(0xFF0D9488).withOpacity(0.2),
                      onSelected: (selected) {
                        if (selected) {
                          ref
                              .read(_settlementSelectedBranchProvider
                                  .notifier)
                              .state = branch;
                        }
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          const Divider(height: 1),

          // بنر خطا
          if (repo.error != null)
            Padding(
              padding:
                  const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  const Icon(Icons.error_outline,
                      color: Colors.red, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                      child: Text(repo.error!,
                          style: const TextStyle(
                              color: Colors.red, fontSize: 13))),
                  TextButton(
                    onPressed: () => ref
                        .read(cashierSettlementRepositoryProvider)
                        .refresh(),
                    child: const Text('تلاش مجدد'),
                  ),
                ],
              ),
            ),

          // لیست تسویه‌ها
          Expanded(
            child: repo.isLoading && repo.settlements.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : filtered.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.receipt_long_outlined,
                                size: 64, color: Colors.grey.shade400),
                            const SizedBox(height: 12),
                            const Text(
                                'هیچ گزارش تسویه‌ای یافت نشد',
                                style: TextStyle(color: Colors.grey)),
                            const SizedBox(height: 8),
                            TextButton.icon(
                              onPressed: () => _showNewSettlementDialog(),
                              icon: const Icon(Icons.add),
                              label: const Text('ثبت اولین تسویه'),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: const EdgeInsets.all(16),
                        itemCount: filtered.length,
                        itemBuilder: (context, index) {
                          final item = filtered[index];
                          return _buildSettlementCard(item);
                        },
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildSettlementCard(CashierSettlementModel item) {
    final isApproved = item.status == SettlementStatus.approved;
    final isDiscrepancy = item.status == SettlementStatus.discrepancy;

    return Card(
      shape:
          RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      elevation: 2,
      margin: const EdgeInsets.only(bottom: 14),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  backgroundColor: isApproved
                      ? Colors.green.shade100
                      : isDiscrepancy
                          ? Colors.red.shade100
                          : Colors.amber.shade100,
                  child: Icon(
                    isApproved
                        ? Icons.check_circle
                        : isDiscrepancy
                            ? Icons.warning
                            : Icons.hourglass_top,
                    color: isApproved
                        ? Colors.green.shade700
                        : isDiscrepancy
                            ? Colors.red.shade700
                            : Colors.amber.shade900,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(item.cashierName,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 15)),
                      Text(
                          '${item.branchName} — تاریخ: ${item.jalaliDate}',
                          style: const TextStyle(
                              fontSize: 12, color: Colors.grey)),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: isApproved
                        ? Colors.green.shade50
                        : isDiscrepancy
                            ? Colors.red.shade50
                            : Colors.amber.shade50,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    isApproved
                        ? 'تایید شده'
                        : isDiscrepancy
                            ? 'دارای مغایرت'
                            : 'در انتظار بررسی',
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.bold,
                      color: isApproved
                          ? Colors.green.shade700
                          : isDiscrepancy
                              ? Colors.red.shade700
                              : Colors.amber.shade900,
                    ),
                  ),
                ),
              ],
            ),
            const Divider(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                    'نقد: ${(item.cashAmountRials / 10).toStringAsFixed(0)} تومان',
                    style: const TextStyle(fontSize: 12)),
                Text(
                    'پوز: ${(item.posAmountRials / 10).toStringAsFixed(0)} تومان',
                    style: const TextStyle(fontSize: 12)),
                Text(
                    'کارت: ${(item.cardToCardAmountRials / 10).toStringAsFixed(0)} تومان',
                    style: const TextStyle(fontSize: 12)),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                    'جمع کل سیستم: ${(item.expectedTotalRials / 10).toStringAsFixed(0)} تومان',
                    style: const TextStyle(
                        fontSize: 13, fontWeight: FontWeight.bold)),
                Text(
                    'تحویلی: ${(item.actualSubmittedRials / 10).toStringAsFixed(0)} تومان',
                    style: const TextStyle(
                        fontSize: 13, color: Colors.teal)),
              ],
            ),
            if (item.discrepancyRials != 0) ...[
              const SizedBox(height: 6),
              Text(
                'مغایرت صندوق: ${(item.discrepancyRials / 10).toStringAsFixed(0)} تومان',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.bold,
                    color: item.discrepancyRials < 0
                        ? Colors.red.shade700
                        : Colors.green.shade700),
              ),
            ],
            if (item.managerNote != null &&
                item.managerNote!.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text('یادداشت مدیر: ${item.managerNote}',
                  style: const TextStyle(
                      fontSize: 11,
                      fontStyle: FontStyle.italic,
                      color: Colors.blueGrey)),
            ],
            if (!isApproved) ...[
              const SizedBox(height: 8),
              Align(
                alignment: Alignment.centerLeft,
                child: ElevatedButton.icon(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF0D9488),
                    foregroundColor: Colors.white,
                  ),
                  onPressed: () => _showApproveDialog(item),
                  icon: const Icon(Icons.check, size: 16),
                  label: const Text('بررسی و تایید مدیر مالی'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
