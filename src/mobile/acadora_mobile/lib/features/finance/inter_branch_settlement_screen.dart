import 'package:flutter/material.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class InterBranchLedgerItemModel {
  final String fromBranch;
  final String toBranch;
  final int netPayableTomans;
  final String status; // Settled, Pending

  InterBranchLedgerItemModel({
    required this.fromBranch,
    required this.toBranch,
    required this.netPayableTomans,
    required this.status,
  });
}

class InterBranchSettlementScreen extends StatefulWidget {
  final List<InterBranchLedgerItemModel>? sampleLedger;
  final Function(String studentName, String fromBranch, String toBranch, int credits)? onTransferStudent;

  const InterBranchSettlementScreen({
    super.key,
    this.sampleLedger,
    this.onTransferStudent,
  });

  @override
  State<InterBranchSettlementScreen> createState() => _InterBranchSettlementScreenState();
}

class _InterBranchSettlementScreenState extends State<InterBranchSettlementScreen> {
  late List<InterBranchLedgerItemModel> _ledger;

  @override
  void initState() {
    super.initState();
    _ledger = widget.sampleLedger ?? [
      InterBranchLedgerItemModel(
        fromBranch: 'شعبه مرکزی (سعادت‌آباد)',
        toBranch: 'شعبه غرب (صادقیه)',
        netPayableTomans: 4500000,
        status: 'Settled',
      ),
      InterBranchLedgerItemModel(
        fromBranch: 'شعبه شرق (تهرانپارس)',
        toBranch: 'شعبه مرکزی (سعادت‌آباد)',
        netPayableTomans: 2800000,
        status: 'Pending',
      ),
    ];
  }

  void _showTransferDialog() {
    final nameCtrl = TextEditingController(text: 'آرتین بهتویی');
    String fromBranch = 'شعبه مرکزی (سعادت‌آباد)';
    String toBranch = 'شعبه غرب (صادقیه)';
    int credits = 6;

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('انتقال پرونده هنرجو بین شعب'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'نام هنرجو'),
            ),
            const SizedBox(height: 10),
            Text('شعبه مبدا: $fromBranch', style: const TextStyle(fontSize: 12)),
            Text('شعبه مقصد: $toBranch', style: const TextStyle(fontSize: 12)),
            const SizedBox(height: 10),
            Text('اعتبار جلسات قابل انتقال: ${JalaliUtils.toPersianDigits(credits.toString())} جلسه', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12, color: AcadoraTheme.primaryDark)),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
          ElevatedButton(
            onPressed: () {
              widget.onTransferStudent?.call(nameCtrl.text.trim(), fromBranch, toBranch, credits);
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('پرونده ${nameCtrl.text.trim()} با انتقال $credits جلسه اعتبار به $toBranch منتقل گردید.'),
                  backgroundColor: AcadoraTheme.successColor,
                ),
              );
            },
            child: const Text('تأیید انتقال و تسویه بین‌شعبه‌ای'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('تراز و تسویه حساب‌های بین‌شعبه‌ای'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showTransferDialog,
        backgroundColor: AcadoraTheme.primary,
        icon: const Icon(Icons.swap_horiz, color: Colors.white),
        label: const Text('انتقال هنرجو به شعبه دیگر', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: _ledger.length,
        itemBuilder: (context, index) {
          final item = _ledger[index];
          final isSettled = item.status == 'Settled';

          return Card(
            margin: const EdgeInsets.only(bottom: 12),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Row(
                          children: [
                            const Icon(Icons.store, color: AcadoraTheme.primary, size: 20),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${item.fromBranch} ← ${item.toBranch}',
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: isSettled ? AcadoraTheme.successColor.withAlpha(25) : AcadoraTheme.accent.withAlpha(25),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          isSettled ? 'تسویه‌شده' : 'در انتظار تسویه',
                          style: TextStyle(
                            color: isSettled ? AcadoraTheme.successColor : AcadoraTheme.accent,
                            fontWeight: FontWeight.bold,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('مبلغ تراز خالص بین‌شعبه‌ای:', style: TextStyle(fontSize: 12, color: Colors.grey)),
                      Text(
                        '${JalaliUtils.toPersianDigits(item.netPayableTomans.toString())} تومان',
                        style: const TextStyle(fontWeight: FontWeight.bold, color: AcadoraTheme.primaryDark, fontSize: 13),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
