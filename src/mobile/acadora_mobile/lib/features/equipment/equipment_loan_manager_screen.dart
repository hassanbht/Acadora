import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class EquipmentLoanItemModel {
  final String id;
  final String assetName;
  final String assetCode;
  final String borrowerName;
  final DateTime borrowedDate;
  final DateTime dueDate;
  final bool isOverdue;
  final int dailyFineTomans;
  bool isReturned;

  EquipmentLoanItemModel({
    required this.id,
    required this.assetName,
    required this.assetCode,
    required this.borrowerName,
    required this.borrowedDate,
    required this.dueDate,
    this.isOverdue = false,
    this.dailyFineTomans = 20000,
    this.isReturned = false,
  });
}

class EquipmentLoanListNotifier
    extends StateNotifier<List<EquipmentLoanItemModel>> {
  EquipmentLoanListNotifier() : super(const []);

  void addLoan(EquipmentLoanItemModel loan) {
    state = [loan, ...state];
  }

  void returnLoan(String loanId) {
    state = state.map((l) {
      if (l.id == loanId) {
        l.isReturned = true;
      }
      return l;
    }).toList();
  }
}

final equipmentLoanListProvider = StateNotifierProvider.autoDispose<
    EquipmentLoanListNotifier, List<EquipmentLoanItemModel>>((ref) {
  return EquipmentLoanListNotifier();
});

class EquipmentLoanManagerScreen extends ConsumerStatefulWidget {
  final List<EquipmentLoanItemModel>? sampleLoans;
  final Function(String assetCode, String borrowerName)? onCheckout;
  final Function(String loanId)? onReturn;

  const EquipmentLoanManagerScreen({
    super.key,
    this.sampleLoans,
    this.onCheckout,
    this.onReturn,
  });

  @override
  ConsumerState<EquipmentLoanManagerScreen> createState() =>
      _EquipmentLoanManagerScreenState();
}

class _EquipmentLoanManagerScreenState
    extends ConsumerState<EquipmentLoanManagerScreen> {
  late List<EquipmentLoanItemModel> _loans;

  @override
  void initState() {
    super.initState();
    _loans = widget.sampleLoans ?? [];
  }

  void _showCheckoutDialog() {
    final assetCodeCtrl = TextEditingController();
    final borrowerCtrl = TextEditingController();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('ثبت امانت جدید تجهیزات کارگاهی'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: assetCodeCtrl,
              decoration: const InputDecoration(
                labelText: 'کد بارکد / شناسه تجهیز',
                prefixIcon: Icon(Icons.qr_code),
              ),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: borrowerCtrl,
              decoration: const InputDecoration(
                labelText: 'نام هنرجو / امانت‌گیرنده',
                prefixIcon: Icon(Icons.person),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('انصراف')),
          ElevatedButton(
            onPressed: () {
              if (assetCodeCtrl.text.trim().isNotEmpty &&
                  borrowerCtrl.text.trim().isNotEmpty) {
                final newLoan = EquipmentLoanItemModel(
                  id: 'loan-${DateTime.now().millisecondsSinceEpoch}',
                  assetName: 'قلم نوری وکام قلم متوسط',
                  assetCode: assetCodeCtrl.text.trim(),
                  borrowerName: borrowerCtrl.text.trim(),
                  borrowedDate: DateTime.now(),
                  dueDate: DateTime.now().add(const Duration(days: 7)),
                );
                ref.read(equipmentLoanListProvider.notifier).addLoan(newLoan);
                widget.onCheckout
                    ?.call(assetCodeCtrl.text.trim(), borrowerCtrl.text.trim());
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                        'تجهیز «${assetCodeCtrl.text.trim()}» به ${borrowerCtrl.text.trim()} امانت داده شد.'),
                    backgroundColor: AcadoraTheme.successColor,
                  ),
                );
              }
            },
            child: const Text('ثبت تحویل امانت'),
          ),
        ],
      ),
    );
  }

  void _returnLoan(EquipmentLoanItemModel loan) {
    ref.read(equipmentLoanListProvider.notifier).returnLoan(loan.id);
    widget.onReturn?.call(loan.id);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
            'تجهیز «${loan.assetCode}» با تایید سلامت فیزیکی استرداد گردید.'),
        backgroundColor: AcadoraTheme.successColor,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    // Loans registered through the provider (new checkouts) plus any
    // initial loans passed in; the provider is the source of truth for ids.
    final providerLoans = ref.watch(equipmentLoanListProvider);
    final providerIds = providerLoans.map((l) => l.id).toSet();
    final activeLoans = [
      ...providerLoans,
      ..._loans.where((l) => !providerIds.contains(l.id)),
    ].where((l) => !l.isReturned).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('مدیریت امانت تجهیزات و قلم‌های نوری'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showCheckoutDialog,
        backgroundColor: AcadoraTheme.primary,
        icon: const Icon(Icons.add, color: Colors.white),
        label: const Text('امانت جدید',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(16),
        itemCount: activeLoans.length,
        itemBuilder: (context, index) {
          final loan = activeLoans[index];

          return Card(
            margin: const EdgeInsets.only(bottom: 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16),
              side: loan.isOverdue
                  ? const BorderSide(color: AcadoraTheme.errorColor, width: 1.5)
                  : BorderSide.none,
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Expanded(
                        child: Text(
                          loan.assetName,
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 13),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: loan.isOverdue
                              ? AcadoraTheme.errorColor.withAlpha(25)
                              : AcadoraTheme.successColor.withAlpha(25),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          loan.isOverdue ? 'دارای دیرکرد عودت' : 'امانت جاری',
                          style: TextStyle(
                            color: loan.isOverdue
                                ? AcadoraTheme.errorColor
                                : AcadoraTheme.successColor,
                            fontWeight: FontWeight.bold,
                            fontSize: 10,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(Icons.qr_code, size: 16, color: Colors.grey),
                      const SizedBox(width: 4),
                      Text('شناسه بارکد: ${loan.assetCode}',
                          style: const TextStyle(
                              fontSize: 11,
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.bold)),
                      const SizedBox(width: 16),
                      const Icon(Icons.person, size: 16, color: Colors.grey),
                      const SizedBox(width: 4),
                      Text('امانت‌گیرنده: ${loan.borrowerName}',
                          style: const TextStyle(fontSize: 11)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      const Icon(Icons.event, size: 16, color: Colors.grey),
                      const SizedBox(width: 4),
                      Text(
                          'مهلت عودت: ${JalaliUtils.toPersianDigits(JalaliUtils.formatJalali(loan.dueDate))}',
                          style: TextStyle(
                              fontSize: 11,
                              color: loan.isOverdue
                                  ? AcadoraTheme.errorColor
                                  : Colors.grey[800])),
                    ],
                  ),
                  const Divider(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      OutlinedButton.icon(
                        onPressed: () => _returnLoan(loan),
                        icon: const Icon(Icons.check_circle_outline, size: 16),
                        label: const Text('ثبت استرداد و سلامت کالا'),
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
