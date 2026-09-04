import 'package:flutter/material.dart';
import '../../../../core/jalali_utils.dart';
import '../../../../core/network/api_client.dart';
import '../data/payment_repository.dart';
import 'widgets/payping_payment_sheet.dart';

class InvoicesAndWalletScreen extends StatefulWidget {
  final PaymentRepository? repository;
  final bool autoFetch;

  const InvoicesAndWalletScreen({
    super.key,
    this.repository,
    this.autoFetch = false,
  });

  @override
  State<InvoicesAndWalletScreen> createState() =>
      _InvoicesAndWalletScreenState();
}

class _InvoicesAndWalletScreenState extends State<InvoicesAndWalletScreen> {
  int _walletBalanceTomans = 850000;
  List<InvoiceModel> _invoices = List.of(PaymentRepository.defaultInvoices);
  bool _isLoading = false;
  String? _errorMessage;
  late final PaymentRepository _repository;

  @override
  void initState() {
    super.initState();
    _repository = widget.repository ?? PaymentRepository(ApiClient());
    if (widget.autoFetch) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _loadFinancialData();
      });
    }
  }

  Future<void> _loadFinancialData() async {
    final userId = '00000000-0000-0000-0000-000000000001';
    final invoicesResult = await _repository.getInvoices();
    final statementResult = await _repository.getWalletStatement(userId);

    if (mounted) {
      setState(() {
        if (invoicesResult.isSuccess && invoicesResult.value.isNotEmpty) {
          _invoices = invoicesResult.value;
        } else if (!invoicesResult.isSuccess) {
          _errorMessage = invoicesResult.error.message;
        }
        if (statementResult.isSuccess) {
          _walletBalanceTomans = statementResult.value.balanceTomans;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('صورتحساب‌ها و کیف پول'),
        elevation: 1,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'بارگذاری مجدد',
            onPressed: _loadFinancialData,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 12),
                  Text('در حال واکشی اطلاعات مالی و کیف پول...'),
                ],
              ),
            )
          : RefreshIndicator(
              onRefresh: _loadFinancialData,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (_errorMessage != null)
                    Container(
                      margin: const EdgeInsets.only(bottom: 12),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.amber.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.amber.shade200),
                      ),
                      child: Row(
                        children: [
                          Icon(Icons.info_outline,
                              color: Colors.amber.shade800),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _errorMessage!,
                              style: TextStyle(
                                  color: Colors.amber.shade900, fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ),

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
                              style: TextStyle(
                                  color: Colors.white70, fontSize: 13),
                            ),
                            Icon(Icons.account_balance_wallet,
                                color: Colors.white, size: 24),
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
                            padding: const EdgeInsets.symmetric(
                                horizontal: 16, vertical: 10),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12)),
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 24),
                  Text(
                    'فاکتورها و اقساط شهریه (${_invoices.length})',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),

                  if (_invoices.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 32),
                      child: Center(
                        child: Text(
                          'هیچ فاکتور فعالی در سیستم ثبت نشده است',
                          style: TextStyle(color: Colors.grey),
                        ),
                      ),
                    )
                  else
                    ..._invoices.map((inv) {
                      final isPending = inv.status == 'Pending' ||
                          inv.status == 'Issued' ||
                          inv.remainingAmountTomans > 0;

                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16)),
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Expanded(
                                    child: Text(
                                      inv.title.isNotEmpty
                                          ? inv.title
                                          : 'صورت‌حساب شماره ${inv.invoiceNumber}',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold,
                                          fontSize: 14),
                                    ),
                                  ),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 4),
                                    decoration: BoxDecoration(
                                      color: isPending
                                          ? Colors.amber.shade50
                                          : Colors.green.shade50,
                                      borderRadius: BorderRadius.circular(8),
                                      border: Border.all(
                                        color: isPending
                                            ? Colors.amber.shade300
                                            : Colors.green.shade300,
                                      ),
                                    ),
                                    child: Text(
                                      isPending ? 'در انتظار پرداخت' : 'پرداخت شده',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.bold,
                                        color: isPending
                                            ? Colors.amber.shade900
                                            : Colors.green.shade900,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    inv.dueDate.isNotEmpty
                                        ? 'سررسید: ${inv.dueDate}'
                                        : 'سررسید فوری',
                                    style: TextStyle(
                                        fontSize: 12,
                                        color: Colors.grey.shade600),
                                  ),
                                  Text(
                                    '${JalaliUtils.toPersianDigits(_formatNumber(inv.totalAmountTomans))} تومان',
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
                                        icon:
                                            const Icon(Icons.wallet, size: 16),
                                        label: const Text('پرداخت از کیف پول',
                                            style: TextStyle(fontSize: 12)),
                                        style: OutlinedButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 10),
                                          shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10)),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: ElevatedButton.icon(
                                        onPressed: () {
                                          _payOnline(inv);
                                        },
                                        icon: const Icon(Icons.credit_card,
                                            size: 16),
                                        label: const Text('درگاه بانکی',
                                            style: TextStyle(fontSize: 12)),
                                        style: ElevatedButton.styleFrom(
                                          backgroundColor:
                                              theme.colorScheme.primary,
                                          foregroundColor: Colors.white,
                                          padding: const EdgeInsets.symmetric(
                                              vertical: 10),
                                          shape: RoundedRectangleBorder(
                                              borderRadius:
                                                  BorderRadius.circular(10)),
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
            ),
    );
  }

  void _payWithWallet(InvoiceModel invoice) {
    final amount = invoice.remainingAmountTomans > 0
        ? invoice.remainingAmountTomans
        : invoice.totalAmountTomans;
    if (_walletBalanceTomans >= amount) {
      setState(() {
        _walletBalanceTomans -= amount;
        final index = _invoices.indexWhere((i) => i.id == invoice.id);
        if (index != -1) {
          _invoices[index] = InvoiceModel(
            id: invoice.id,
            invoiceNumber: invoice.invoiceNumber,
            studentPersonId: invoice.studentPersonId,
            totalAmountTomans: invoice.totalAmountTomans,
            paidAmountTomans: invoice.totalAmountTomans,
            remainingAmountTomans: 0,
            status: 'Paid',
            dueDate: invoice.dueDate,
          );
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('پرداخت با موفقیت از موجودی کیف پول انجام شد')),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text(
                'موجودی کیف پول کافی نیست. لطفاً کیف پول را شارژ نمایید.')),
      );
    }
  }

  void _payOnline(InvoiceModel invoice) {
    final amount = invoice.remainingAmountTomans > 0
        ? invoice.remainingAmountTomans
        : invoice.totalAmountTomans;
    PayPingPaymentSheet.show(
      context,
      amountTomans: amount,
      title: 'پرداخت فاکتور ${invoice.invoiceNumber}',
      invoiceId: invoice.id,
      onPaymentSuccess: () {
        setState(() {
          final index = _invoices.indexWhere((i) => i.id == invoice.id);
          if (index != -1) {
            _invoices[index] = InvoiceModel(
              id: invoice.id,
              invoiceNumber: invoice.invoiceNumber,
              studentPersonId: invoice.studentPersonId,
              totalAmountTomans: invoice.totalAmountTomans,
              paidAmountTomans: invoice.totalAmountTomans,
              remainingAmountTomans: 0,
              status: 'Paid',
              dueDate: invoice.dueDate,
            );
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content:
                Text('تراکنش با موفقیت در درگاه PayPing v3 تایید و ثبت شد'),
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
            TextButton(
                onPressed: () => Navigator.pop(dialogCtx),
                child: const Text('انصراف')),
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
                          content: Text(
                              'کیف پول با موفقیت از طریق درگاه PayPing شارژ شد'),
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
