import 'package:flutter/material.dart';
import '../../../../core/jalali_utils.dart';
import 'widgets/payping_payment_sheet.dart';

class InvoicesAndWalletScreen extends StatefulWidget {
  const InvoicesAndWalletScreen({super.key});

  @override
  State<InvoicesAndWalletScreen> createState() => _InvoicesAndWalletScreenState();
}

class _InvoicesAndWalletScreenState extends State<InvoicesAndWalletScreen> {
  long _walletBalanceTomans = 850000;

  final List<Map<String, dynamic>> _invoices = [
    {
      'id': 'inv-101',
      'title': 'قسط دوم شهریه ترم تابستان — آوا',
      'amountTomans': 1200000,
      'dueDate': '۱۴۰۵/۰۶/۰۱',
      'status': 'Pending', // Pending, Paid
    },
    {
      'id': 'inv-100',
      'title': 'پیش‌پرداخت و ثبت‌نام کارگاه نقاشی — آوا',
      'amountTomans': 2500000,
      'dueDate': '۱۴۰۵/۰۴/۱۵',
      'status': 'Paid',
    },
  ];

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('صورتحساب‌ها و کیف پول'),
        elevation: 1,
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Wallet Balance Card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF0D9488), Color(0xFF047857)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(24),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFF0D9488).withOpacity(0.3),
                  blurRadius: 12,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: const [
                    Text(
                      'موجودی کیف پول اختصاصی',
                      style: TextStyle(color: Colors.white70, fontSize: 13),
                    ),
                    Icon(Icons.account_balance_wallet, color: Colors.white, size: 24),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  '${JalaliUtils.toPersianDigits(_formatNumber(_walletBalanceTomans))} تومان',
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 24,
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () {
                    _showTopUpDialog(context);
                  },
                  icon: const Icon(Icons.add_card, size: 18),
                  label: const Text('افزایش موجودی کیف پول'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: const Color(0xFF0D9488),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: 24),
          Text(
            'فاکتورها و اقساط شهریه',
            style: theme.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 12),

          ..._invoices.map((inv) {
            final isPending = inv['status'] == 'Pending';

            return Card(
              margin: const EdgeInsets.only(bottom: 12),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
                            inv['title'] as String,
                            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: isPending ? Colors.amber.shade50 : Colors.green.shade50,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color: isPending ? Colors.amber.shade300 : Colors.green.shade300,
                            ),
                          ),
                          child: Text(
                            isPending ? 'در انتظار پرداخت' : 'پرداخت شده',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              color: isPending ? Colors.amber.shade900 : Colors.green.shade900,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'سررسید: ${inv['dueDate']}',
                          style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                        ),
                        Text(
                          '${JalaliUtils.toPersianDigits(_formatNumber(inv['amountTomans'] as int))} تومان',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 14,
                            color: theme.colorScheme.primary,
                          ),
                        ),
                      ],
                    ),
                    if (isPending) ...[
                      const Divider(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () {
                                _payWithWallet(inv);
                              },
                              icon: const Icon(Icons.wallet, size: 16),
                              label: const Text('پرداخت از کیف پول', style: TextStyle(fontSize: 12)),
                              style: OutlinedButton.styleFrom(
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ElevatedButton.icon(
                              onPressed: () {
                                _payOnline(inv);
                              },
                              icon: const Icon(Icons.credit_card, size: 16),
                              label: const Text('درگاه بانکی', style: TextStyle(fontSize: 12)),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: theme.colorScheme.primary,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(vertical: 10),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  void _payWithWallet(Map<String, dynamic> invoice) {
    final amount = invoice['amountTomans'] as int;
    if (_walletBalanceTomans >= amount) {
      setState(() {
        _walletBalanceTomans -= amount;
        invoice['status'] = 'Paid';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('پرداخت با موفقیت از موجودی کیف پول انجام شد')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('موجودی کیف پول کافی نیست. لطفاً کیف پول را شارژ نمایید.')),
      );
    }
  }

  void _payOnline(Map<String, dynamic> invoice) {
    PayPingPaymentSheet.show(
      context,
      amountTomans: invoice['amountTomans'] as int,
      title: invoice['title'] as String,
      invoiceId: invoice['id'] as String,
      onPaymentSuccess: () {
        setState(() {
          invoice['status'] = 'Paid';
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('تراکنش با موفقیت در درگاه PayPing v3 تایید و ثبت شد'),
            backgroundColor: Color(0xFF059669),
          ),
        );
      },
    );
  }

  void _showTopUpDialog(BuildContext context) {
    final amountController = TextEditingController(text: '1000000');
    showDialog(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          title: const Text('شارژ کیف پول'),
          content: TextField(
            controller: amountController,
            keyboardType: TextInputType.number,
            textDirection: TextDirection.ltr,
            decoration: const InputDecoration(
              labelText: 'مبلغ به تومان',
              suffixText: 'تومان',
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogCtx), child: const Text('انصراف')),
            ElevatedButton(
              onPressed: () {
                final topUp = int.tryParse(amountController.text) ?? 0;
                if (topUp > 0) {
                  Navigator.pop(dialogCtx);
                  PayPingPaymentSheet.show(
                    context,
                    amountTomans: topUp,
                    title: 'شارژ کیف پول کاربری آکادورا',
                    onPaymentSuccess: () {
                      setState(() {
                        _walletBalanceTomans += topUp;
                      });
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('کیف پول با موفقیت از طریق درگاه PayPing شارژ شد'),
                          backgroundColor: Color(0xFF059669),
                        ),
                      );
                    },
                  );
                }
              },
              child: const Text('پرداخت و شارژ'),
            ),
          ],
        );
      },
    );
  }

  String _formatNumber(num number) {
    return number.toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]}،',
        );
  }
}

typedef long = int;
