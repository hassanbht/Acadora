import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/jalali_utils.dart';
import '../../../../core/network/api_client.dart';
import '../../auth/application/auth_controller.dart';
import '../data/payment_repository.dart';
import 'widgets/payping_payment_sheet.dart';
import '../../../../core/widgets/thousands_separator_input_formatter.dart';

final invoicesLoadingProvider = StateProvider.autoDispose<bool>((ref) => false);

final walletBalanceProvider = StateProvider.autoDispose<int>((ref) => 850000);
final invoicesListProvider = StateProvider.autoDispose<List<InvoiceModel>>(
    (ref) => List.of(PaymentRepository.mockInvoices));
final invoicesErrorMessageProvider =
    StateProvider.autoDispose<String?>((ref) => null);
final receiptDialogImageProvider =
    StateProvider.autoDispose<String>((ref) => '');
final receiptDialogSubmittingProvider =
    StateProvider.autoDispose<bool>((ref) => false);

class InvoicesAndWalletScreen extends ConsumerStatefulWidget {
  final PaymentRepository? repository;
  final bool autoFetch;

  const InvoicesAndWalletScreen({
    super.key,
    this.repository,
    this.autoFetch = false,
  });

  @override
  ConsumerState<InvoicesAndWalletScreen> createState() =>
      _InvoicesAndWalletScreenState();
}

class _InvoicesAndWalletScreenState
    extends ConsumerState<InvoicesAndWalletScreen> {
  late final PaymentRepository _repository;

  @override
  void initState() {
    super.initState();
    // Phase 1: همان ApiClient مشترک (نه نمونه مستقل که توکن کاربر قبلی را cache کند).
    _repository = widget.repository ?? PaymentRepository(ref.read(apiClientProvider));
    if (widget.autoFetch) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _loadFinancialData();
      });
    }
  }

  Future<void> _loadFinancialData() async {
    ref.read(invoicesLoadingProvider.notifier).state = true;
    // Phase 1: هنرجو/ولی فقط فاکتورهای خود/فرزندان دارای دسترسی مالی را از /api/v1/me/* می‌گیرند؛
    // شناسه شخص از نشست (سرور) — قبلاً یک GUID ثابت برای کیف پول ارسال می‌شد.
    final authState = ref.read(authControllerProvider);
    final experience = authState.activeExperience;
    final personId = authState.session?.user.personId ?? '';
    final invoicesResult = experience == 'student'
        ? await _repository.getMyStudentInvoices()
        : experience == 'parent'
            ? await _repository.getMyGuardianInvoices()
            : await _repository.getInvoices();
    final statementResult = personId.isEmpty
        ? null
        : await _repository.getWalletStatement(personId);

    if (mounted) {
      if (invoicesResult.isSuccess && invoicesResult.value.isNotEmpty) {
        ref.read(invoicesListProvider.notifier).state = invoicesResult.value;
      } else if (!invoicesResult.isSuccess) {
        ref.read(invoicesErrorMessageProvider.notifier).state =
            invoicesResult.error.message;
      }
      if (statementResult != null && statementResult.isSuccess) {
        ref.read(walletBalanceProvider.notifier).state =
            statementResult.value.balanceTomans;
      }
      ref.read(invoicesLoadingProvider.notifier).state = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final walletBalanceTomans = ref.watch(walletBalanceProvider);
    final invoices = ref.watch(invoicesListProvider);
    final errorMessage = ref.watch(invoicesErrorMessageProvider);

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
      body: ref.watch(invoicesLoadingProvider)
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
                  if (errorMessage != null)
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
                              errorMessage,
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
                          '${JalaliUtils.toPersianDigits(_formatNumber(walletBalanceTomans))} تومان',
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
                    'فاکتورها و اقساط شهریه (${invoices.length})',
                    style: theme.textTheme.titleMedium
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),

                  if (invoices.isEmpty)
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
                    ...invoices.map((inv) {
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
                                      isPending
                                          ? 'در انتظار پرداخت'
                                          : 'پرداخت شده',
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
                              const SizedBox(height: 10),
                              // Receipt attachment status banner / button
                              if (inv.receiptImageUrl != null ||
                                  inv.receiptFileName != null)
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 10, vertical: 6),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF0D9488)
                                        .withOpacity(0.08),
                                    borderRadius: BorderRadius.circular(8),
                                    border: Border.all(
                                        color: const Color(0xFF0D9488)
                                            .withOpacity(0.3)),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(Icons.receipt_long,
                                          size: 16, color: Color(0xFF0D9488)),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'فیش پرداخت: ${inv.receiptFileName ?? "رسید پیوست‌شده"}',
                                          style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFF0D9488)),
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                      ),
                                      TextButton(
                                        onPressed: () =>
                                            _viewReceiptDialog(inv),
                                        style: TextButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(
                                              horizontal: 8, vertical: 2),
                                          minimumSize: Size.zero,
                                          tapTargetSize:
                                              MaterialTapTargetSize.shrinkWrap,
                                        ),
                                        child: const Text('مشاهده فیش',
                                            style: TextStyle(
                                                fontSize: 11,
                                                fontWeight: FontWeight.bold)),
                                      ),
                                    ],
                                  ),
                                )
                              else
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    TextButton.icon(
                                      onPressed: () =>
                                          _uploadReceiptDialog(inv),
                                      icon: const Icon(
                                          Icons.add_photo_alternate_outlined,
                                          size: 15),
                                      label: const Text(
                                          'الصاق عکس فیش / رسید واریز',
                                          style: TextStyle(fontSize: 11)),
                                    ),
                                  ],
                                ),
                              if (isPending) ...[
                                const Divider(height: 16),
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
    final currentBalance = ref.read(walletBalanceProvider);
    if (currentBalance >= amount) {
      ref.read(walletBalanceProvider.notifier).state -= amount;
      final list = List<InvoiceModel>.from(ref.read(invoicesListProvider));
      final index = list.indexWhere((i) => i.id == invoice.id);
      if (index != -1) {
        list[index] = InvoiceModel(
          id: invoice.id,
          invoiceNumber: invoice.invoiceNumber,
          studentPersonId: invoice.studentPersonId,
          totalAmountTomans: invoice.totalAmountTomans,
          paidAmountTomans: invoice.totalAmountTomans,
          remainingAmountTomans: 0,
          status: 'Paid',
          dueDate: invoice.dueDate,
        );
        ref.read(invoicesListProvider.notifier).state = list;
      }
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
        final list = List<InvoiceModel>.from(ref.read(invoicesListProvider));
        final index = list.indexWhere((i) => i.id == invoice.id);
        if (index != -1) {
          list[index] = InvoiceModel(
            id: invoice.id,
            invoiceNumber: invoice.invoiceNumber,
            studentPersonId: invoice.studentPersonId,
            totalAmountTomans: invoice.totalAmountTomans,
            paidAmountTomans: invoice.totalAmountTomans,
            remainingAmountTomans: 0,
            status: 'Paid',
            dueDate: invoice.dueDate,
          );
          ref.read(invoicesListProvider.notifier).state = list;
        }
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
    final amountController = TextEditingController(text: '1,000,000');
    showDialog(
      context: context,
      builder: (dialogCtx) {
        return AlertDialog(
          title: const Text('شارژ کیف پول'),
          content: TextField(
            controller: amountController,
            keyboardType: TextInputType.number,
            textDirection: TextDirection.ltr,
            inputFormatters: [ThousandsSeparatorInputFormatter()],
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
                final topUp = ThousandsSeparatorInputFormatter.toInt(
                    amountController.text);
                if (topUp > 0) {
                  Navigator.pop(dialogCtx);
                  PayPingPaymentSheet.show(
                    context,
                    amountTomans: topUp,
                    title: 'شارژ کیف پول کاربری ',
                    onPaymentSuccess: () {
                      ref.read(walletBalanceProvider.notifier).state += topUp;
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

  void _uploadReceiptDialog(InvoiceModel invoice) {
    final trackingCodeController = TextEditingController();
    ref.read(receiptDialogImageProvider.notifier).state =
        'receipt_${invoice.invoiceNumber}.jpg';
    ref.read(receiptDialogSubmittingProvider.notifier).state = false;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Consumer(
        builder: (context, ref, _) {
          final simulatedImageName = ref.watch(receiptDialogImageProvider);
          final isSubmitting = ref.watch(receiptDialogSubmittingProvider);
          return AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: Row(
              children: [
                const Icon(Icons.add_photo_alternate_outlined,
                    color: Color(0xFF0D9488)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'الصاق فیش واریز / رسید کارت‌خوان',
                    style: const TextStyle(
                        fontSize: 14, fontWeight: FontWeight.bold),
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'فاکتور: ${invoice.title.isNotEmpty ? invoice.title : invoice.invoiceNumber}',
                    style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade700,
                        fontWeight: FontWeight.w600),
                  ),
                  Text(
                    'مبلغ: ${JalaliUtils.toPersianDigits(_formatNumber(invoice.totalAmountTomans))} تومان',
                    style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF0D9488),
                        fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 16),

                  // Simulated File Picker box
                  InkWell(
                    onTap: isSubmitting
                        ? null
                        : () {
                            ref
                                    .read(receiptDialogImageProvider.notifier)
                                    .state =
                                'pos_slip_${DateTime.now().millisecondsSinceEpoch.toString().substring(7)}.jpg';
                          },
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                          vertical: 20, horizontal: 16),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0D9488).withOpacity(0.06),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                            color: const Color(0xFF0D9488).withOpacity(0.35),
                            style: BorderStyle.solid),
                      ),
                      child: Column(
                        children: [
                          const Icon(Icons.cloud_upload_outlined,
                              size: 36, color: Color(0xFF0D9488)),
                          const SizedBox(height: 8),
                          Text(
                            simulatedImageName,
                            style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF0D9488)),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'برای تغییر یا انتخاب عکس رسید کلیک کنید (JPEG/PNG)',
                            style: TextStyle(
                                fontSize: 10, color: Colors.grey.shade600),
                          ),
                        ],
                      ),
                    ),
                  ),

                  const SizedBox(height: 16),
                  TextField(
                    controller: trackingCodeController,
                    enabled: !isSubmitting,
                    textDirection: TextDirection.ltr,
                    decoration: const InputDecoration(
                      labelText: 'شماره پیگیری / کد ارجاع رسید',
                      hintText: 'مثال: TRK-9831204',
                      prefixIcon: Icon(Icons.tag, size: 18),
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: isSubmitting ? null : () => Navigator.pop(ctx),
                child: const Text('انصراف'),
              ),
              ElevatedButton.icon(
                onPressed: isSubmitting
                    ? null
                    : () async {
                        ref
                            .read(receiptDialogSubmittingProvider.notifier)
                            .state = true;

                        // Simulated network upload latency
                        await Future.delayed(const Duration(milliseconds: 650));

                        final trackingCode = trackingCodeController.text.trim();
                        final nowJalali = JalaliUtils.toPersianDigits(
                            JalaliUtils.formatJalali(DateTime.now()));
                        if (mounted) {
                          final list = List<InvoiceModel>.from(
                              ref.read(invoicesListProvider));
                          final index =
                              list.indexWhere((i) => i.id == invoice.id);
                          if (index != -1) {
                            list[index] = list[index].copyWith(
                              receiptFileName: simulatedImageName,
                              receiptImageUrl:
                                  'https://storage.acadora.ir/receipts/$simulatedImageName',
                              receiptTrackingNumber: trackingCode.isNotEmpty
                                  ? trackingCode
                                  : 'TRK-${DateTime.now().millisecondsSinceEpoch.toString().substring(6)}',
                              receiptUploadedAtJalali: nowJalali,
                            );
                            ref.read(invoicesListProvider.notifier).state =
                                list;
                          }
                        }

                        if (ctx.mounted) {
                          Navigator.pop(ctx);
                        }
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                  'عکس فیش واریزی با موفقیت به فاکتور الصاق گردید.'),
                              backgroundColor: Color(0xFF0D9488),
                            ),
                          );
                        }
                      },
                icon: isSubmitting
                    ? const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : const Icon(Icons.check, size: 16),
                label: Text(
                    isSubmitting ? 'در حال ارسال رسید...' : 'ثبت و ارسال فیش'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: isSubmitting
                      ? Colors.grey.shade400
                      : const Color(0xFF0D9488),
                  foregroundColor: Colors.white,
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  void _viewReceiptDialog(InvoiceModel invoice) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                const Icon(Icons.receipt_long, color: Color(0xFF0D9488)),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'رسید پرداخت فاکتور ${invoice.invoiceNumber}',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              height: 200,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(Icons.receipt, size: 64, color: Color(0xFF0D9488)),
                  const SizedBox(height: 8),
                  Text(
                    invoice.receiptFileName ?? 'رسید تراکنش بانکی / دستگاه POS',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'شناسه پیگیری: ${invoice.receiptTrackingNumber ?? "TRK-981245-POS"}',
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                  ),
                  if (invoice.receiptUploadedAtJalali != null)
                    Text(
                      'زمان ثبت: ${invoice.receiptUploadedAtJalali}',
                      style:
                          TextStyle(fontSize: 10, color: Colors.grey.shade500),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.pop(ctx);
                      _uploadReceiptDialog(invoice);
                    },
                    icon: const Icon(Icons.refresh, size: 16),
                    label: const Text('بارگذاری مجدد فیش',
                        style: TextStyle(fontSize: 12)),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.check, size: 16),
                    label: const Text('بستن', style: TextStyle(fontSize: 12)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0D9488),
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _formatNumber(num number) {
    return number.toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]}،',
        );
  }
}
