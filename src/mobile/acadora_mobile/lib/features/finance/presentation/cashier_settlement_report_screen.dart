import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

enum SettlementStatus { pending, approved, discrepancy }

class CashierSettlementModel {
  final String id;
  final String cashierName;
  final String branchName;
  final String jalaliDate;
  final int cashAmountRials;
  final int posAmountRials;
  final int cardToCardAmountRials;
  final int expectedTotalRials;
  final int actualSubmittedRials;
  final int discrepancyRials;
  final SettlementStatus status;
  final String? managerNote;

  const CashierSettlementModel({
    required this.id,
    required this.cashierName,
    required this.branchName,
    required this.jalaliDate,
    required this.cashAmountRials,
    required this.posAmountRials,
    required this.cardToCardAmountRials,
    required this.expectedTotalRials,
    required this.actualSubmittedRials,
    required this.discrepancyRials,
    required this.status,
    this.managerNote,
  });

  CashierSettlementModel copyWith({
    String? id,
    String? cashierName,
    String? branchName,
    String? jalaliDate,
    int? cashAmountRials,
    int? posAmountRials,
    int? cardToCardAmountRials,
    int? expectedTotalRials,
    int? actualSubmittedRials,
    int? discrepancyRials,
    SettlementStatus? status,
    String? managerNote,
  }) {
    return CashierSettlementModel(
      id: id ?? this.id,
      cashierName: cashierName ?? this.cashierName,
      branchName: branchName ?? this.branchName,
      jalaliDate: jalaliDate ?? this.jalaliDate,
      cashAmountRials: cashAmountRials ?? this.cashAmountRials,
      posAmountRials: posAmountRials ?? this.posAmountRials,
      cardToCardAmountRials: cardToCardAmountRials ?? this.cardToCardAmountRials,
      expectedTotalRials: expectedTotalRials ?? this.expectedTotalRials,
      actualSubmittedRials: actualSubmittedRials ?? this.actualSubmittedRials,
      discrepancyRials: discrepancyRials ?? this.discrepancyRials,
      status: status ?? this.status,
      managerNote: managerNote ?? this.managerNote,
    );
  }
}

class CashierSettlementsNotifier extends StateNotifier<List<CashierSettlementModel>> {
  CashierSettlementsNotifier()
      : super([
          const CashierSettlementModel(
            id: 'set-101',
            cashierName: 'مریم حسینی (پذیرش شیفت صبح)',
            branchName: 'شعبه مرکزی',
            jalaliDate: '۱۴۰۳/۰۶/۰۷',
            cashAmountRials: 15000000,
            posAmountRials: 85000000,
            cardToCardAmountRials: 20000000,
            expectedTotalRials: 120000000,
            actualSubmittedRials: 120000000,
            discrepancyRials: 0,
            status: SettlementStatus.approved,
            managerNote: 'تراکنش‌ها دقیق و بدون مغایرت تایید شد.',
          ),
          const CashierSettlementModel(
            id: 'set-102',
            cashierName: 'امیررضا تقوی (صندوق‌دار تجریش)',
            branchName: 'شعبه تجریش',
            jalaliDate: '۱۴۰۳/۰۶/۰۷',
            cashAmountRials: 8000000,
            posAmountRials: 42000000,
            cardToCardAmountRials: 10000000,
            expectedTotalRials: 60000000,
            actualSubmittedRials: 58500000,
            discrepancyRials: -1500000,
            status: SettlementStatus.discrepancy,
            managerNote: 'کسری ۱۵۰,۰۰۰ تومانی در حال بررسی صورت‌حساب کارتخوان است.',
          ),
          const CashierSettlementModel(
            id: 'set-103',
            cashierName: 'سعید محمدی (پذیرش شیفت عصر)',
            branchName: 'شعبه مرکزی',
            jalaliDate: '۱۴۰۳/۰۶/۰۸',
            cashAmountRials: 22000000,
            posAmountRials: 110000000,
            cardToCardAmountRials: 15000000,
            expectedTotalRials: 147000000,
            actualSubmittedRials: 147000000,
            discrepancyRials: 0,
            status: SettlementStatus.pending,
          ),
        ]);

  void addSettlement(CashierSettlementModel settlement) {
    state = [settlement, ...state];
  }

  void approveSettlement(String id, String? note) {
    state = state.map((s) {
      if (s.id == id) {
        return s.copyWith(status: SettlementStatus.approved, managerNote: note ?? s.managerNote);
      }
      return s;
    }).toList();
  }
}

final cashierSettlementsProvider = StateNotifierProvider<CashierSettlementsNotifier, List<CashierSettlementModel>>((ref) {
  return CashierSettlementsNotifier();
});

final cashierSelectedBranchProvider = StateProvider.autoDispose<String>((ref) => 'همه شعب');

class CashierSettlementReportScreen extends ConsumerStatefulWidget {
  const CashierSettlementReportScreen({super.key});

  @override
  ConsumerState<CashierSettlementReportScreen> createState() => _CashierSettlementReportScreenState();
}

class _CashierSettlementReportScreenState extends ConsumerState<CashierSettlementReportScreen> {

  void _showNewSettlementDialog() {
    final formKey = GlobalKey<FormState>();
    final cashierCtrl = TextEditingController(text: 'پذیرش آکادمی');
    final cashCtrl = TextEditingController(text: '0');
    final posCtrl = TextEditingController(text: '0');
    final cardToCardCtrl = TextEditingController(text: '0');
    final actualSubmittedCtrl = TextEditingController(text: '0');
    String branch = 'شعبه مرکزی';

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Row(
          children: [
            Icon(Icons.point_of_sale, color: Color(0xFF0D9488)),
            SizedBox(width: 8),
            Text('ثبت بستن صندوق روزانه صندوق‌دار', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
          ],
        ),
        content: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: cashierCtrl,
                  decoration: InputDecoration(
                    labelText: 'نام صندوق‌دار / مسئول شیفت *',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  validator: (v) => v == null || v.trim().isEmpty ? 'نام صندوق‌دار الزامی است' : null,
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  value: branch,
                  decoration: InputDecoration(
                    labelText: 'شعبه *',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'شعبه مرکزی', child: Text('شعبه مرکزی')),
                    DropdownMenuItem(value: 'شعبه تجریش', child: Text('شعبه تجریش')),
                  ],
                  onChanged: (val) {
                    if (val != null) branch = val;
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: cashCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'کل دریافتی نقد (ریال) *',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: posCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'کل دریافتی کارتخوان POS (ریال) *',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: cardToCardCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'کل دریافتی کارت‌به‌کارت (ریال)',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: actualSubmittedCtrl,
                  keyboardType: TextInputType.number,
                  decoration: InputDecoration(
                    labelText: 'مبلغ واقعی تحویلی به صندوق (ریال) *',
                    hintText: 'جمع کل نقد، پوز و فیش‌ها',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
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
            onPressed: () {
              if (!formKey.currentState!.validate()) return;
              Navigator.pop(ctx);

              final cash = int.tryParse(cashCtrl.text.trim()) ?? 0;
              final pos = int.tryParse(posCtrl.text.trim()) ?? 0;
              final c2c = int.tryParse(cardToCardCtrl.text.trim()) ?? 0;
              final actual = int.tryParse(actualSubmittedCtrl.text.trim()) ?? 0;
              final expected = cash + pos + c2c;
              final disc = actual - expected;

              ref.read(cashierSettlementsProvider.notifier).addSettlement(
                    CashierSettlementModel(
                      id: 'set-${DateTime.now().millisecondsSinceEpoch}',
                      cashierName: cashierCtrl.text.trim(),
                      branchName: branch,
                      jalaliDate: 'امروز',
                      cashAmountRials: cash,
                      posAmountRials: pos,
                      cardToCardAmountRials: c2c,
                      expectedTotalRials: expected,
                      actualSubmittedRials: actual,
                      discrepancyRials: disc,
                      status: disc == 0 ? SettlementStatus.pending : SettlementStatus.discrepancy,
                    ),
                  );

              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  backgroundColor: Color(0xFF0D9488),
                  content: Text('گزارش تسویه صندوق با موفقیت ثبت شد.'),
                ),
              );
            },
            child: const Text('ثبت و ارسال تسویه'),
          ),
        ],
      ),
    );
  }

  void _showApproveDialog(CashierSettlementModel item) {
    final noteCtrl = TextEditingController(text: item.managerNote ?? '');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('تایید نهایی تسویه صندوق', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('صندوق‌دار: ${item.cashierName}'),
            Text('مبلغ کل: ${(item.expectedTotalRials / 10).toStringAsFixed(0)} تومان'),
            if (item.discrepancyRials != 0)
              Text(
                'مغایرت: ${(item.discrepancyRials / 10).toStringAsFixed(0)} تومان',
                style: const TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
              ),
            const SizedBox(height: 12),
            TextField(
              controller: noteCtrl,
              decoration: InputDecoration(
                labelText: 'توضیحات / یادداشت مدیریت مالی',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
          ElevatedButton(
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFF0D9488), foregroundColor: Colors.white),
            onPressed: () {
              Navigator.pop(ctx);
              ref.read(cashierSettlementsProvider.notifier).approveSettlement(item.id, noteCtrl.text.trim());
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(backgroundColor: Colors.green, content: Text('تسویه صندوق با موفقیت تایید شد.')),
              );
            },
            child: const Text('تایید نهایی تسویه'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settlements = ref.watch(cashierSettlementsProvider);
    final selectedBranch = ref.watch(cashierSelectedBranchProvider);

    final filtered = settlements.where((s) {
      if (selectedBranch != 'همه شعب' && s.branchName != selectedBranch) {
        return false;
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('گزارش و تسویه حساب صندوق‌داران'),
        actions: [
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
          // Filter Chips
          Padding(
            padding: const EdgeInsets.all(12),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: ['همه شعب', 'شعبه مرکزی', 'شعبه تجریش'].map((branch) {
                  final isSelected = selectedBranch == branch;
                  return Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: ChoiceChip(
                      label: Text(branch),
                      selected: isSelected,
                      selectedColor: const Color(0xFF0D9488).withOpacity(0.2),
                      onSelected: (selected) {
                        if (selected) {
                          ref.read(cashierSelectedBranchProvider.notifier).state = branch;
                        }
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
          const Divider(height: 1),

          Expanded(
            child: filtered.isEmpty
                ? const Center(child: Text('هیچ گزارش تسویه‌ای یافت نشد', style: TextStyle(color: Colors.grey)))
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: filtered.length,
                    itemBuilder: (context, index) {
                      final item = filtered[index];
                      final isApproved = item.status == SettlementStatus.approved;
                      final isDiscrepancy = item.status == SettlementStatus.discrepancy;

                      return Card(
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
                                        Text(item.cashierName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
                                        Text('${item.branchName} — تاریخ: ${item.jalaliDate}', style: const TextStyle(fontSize: 12, color: Colors.grey)),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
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
                                  Text('نقد: ${(item.cashAmountRials / 10).toStringAsFixed(0)} تومان', style: const TextStyle(fontSize: 12)),
                                  Text('پوز (POS): ${(item.posAmountRials / 10).toStringAsFixed(0)} تومان', style: const TextStyle(fontSize: 12)),
                                  Text('کارت‌به‌کارت: ${(item.cardToCardAmountRials / 10).toStringAsFixed(0)} تومان', style: const TextStyle(fontSize: 12)),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text('جمع کل سیستم: ${(item.expectedTotalRials / 10).toStringAsFixed(0)} تومان', style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                                  Text('تحویلی: ${(item.actualSubmittedRials / 10).toStringAsFixed(0)} تومان', style: const TextStyle(fontSize: 13, color: Colors.teal)),
                                ],
                              ),
                              if (item.discrepancyRials != 0) ...[
                                const SizedBox(height: 6),
                                Text(
                                  'مغایرت صندوق: ${(item.discrepancyRials / 10).toStringAsFixed(0)} تومان',
                                  style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: item.discrepancyRials < 0 ? Colors.red.shade700 : Colors.green.shade700),
                                ),
                              ],
                              if (item.managerNote != null && item.managerNote!.isNotEmpty) ...[
                                const SizedBox(height: 6),
                                Text('یادداشت مدیر: ${item.managerNote}', style: const TextStyle(fontSize: 11, fontStyle: FontStyle.italic, color: Colors.blueGrey)),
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
                    },
                  ),
          ),
        ],
      ),
    );
  }
}
