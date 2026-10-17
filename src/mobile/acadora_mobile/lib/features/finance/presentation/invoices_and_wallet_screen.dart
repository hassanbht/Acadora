import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/jalali_utils.dart';
import '../../../../core/network/api_client.dart';
import '../../../../core/network/file_storage_repository.dart';
import '../../auth/application/auth_controller.dart';
import '../../parent/application/parent_controller.dart';
import '../data/payment_repository.dart';
import 'widgets/payping_payment_sheet.dart';

final invoicesLoadingProvider = StateProvider.autoDispose<bool>((ref) => false);

// Phase 2 (P0): the starting balance used to be a hard-coded 850,000 Tomans shown as the user's real money until
// (and if) the server answered. It starts at 0 and is only ever set from the server statement.
final walletBalanceProvider = StateProvider.autoDispose<int>((ref) => 0);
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
    final parentState = ref.read(parentControllerProvider);
    final activeChild = parentState.activeChild;
    final personId = (experience == 'parent' && activeChild != null && activeChild.studentId.isNotEmpty)
        ? activeChild.studentId
        : (authState.session?.user.personId ?? '');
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
                        // Phase 2 (P0): the "افزایش موجودی" button is removed. It opened a dialog whose only
                        // "success" was a local `balance += topUp` + a green snackbar — no server call — and the
                        // sheet it opened needs an invoice id it never had, so it always errored. Wallet top-up is a
                        // staff operation (POST /api/v1/wallet/topup needs finance.collect; guardians only have
                        // finance.pay_online), so the app cannot perform it and must not pretend it can.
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

  /// Phase 4: online payment through the server (amount, gateway and result are the server's). After the sheet
  /// closes the list is reloaded from the server — nothing is marked "Paid" locally (the old wallet button, which
  /// deducted a local balance and marked the invoice paid without any server call, was removed).
  void _payOnline(InvoiceModel invoice) {
    PayPingPaymentSheet.show(
      context,
      amountTomans: invoice.remainingAmountTomans > 0 ? invoice.remainingAmountTomans : invoice.totalAmountTomans,
      title: 'پرداخت فاکتور ${invoice.invoiceNumber}',
      invoiceId: invoice.id,
      onPaymentSuccess: _loadFinancialData,
    );
  }

  void _uploadReceiptDialog(InvoiceModel invoice) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => _UploadReceiptDialog(invoice: invoice),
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
              height: 220,
              width: double.infinity,
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(15),
                child: (invoice.receiptImageUrl != null &&
                        (invoice.receiptImageUrl!.startsWith('http://') ||
                            invoice.receiptImageUrl!.startsWith('https://')) &&
                        !invoice.receiptImageUrl!.toLowerCase().endsWith('.pdf'))
                    ? Image.network(
                        invoice.receiptImageUrl!,
                        fit: BoxFit.contain,
                        loadingBuilder: (context, child, loadingProgress) {
                          if (loadingProgress == null) return child;
                          return const Center(
                            child: CircularProgressIndicator(),
                          );
                        },
                        errorBuilder: (context, error, stackTrace) =>
                            _buildFallbackReceiptInfo(invoice),
                      )
                    : _buildFallbackReceiptInfo(invoice),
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

  Widget _buildFallbackReceiptInfo(InvoiceModel invoice) {
    return Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.receipt, size: 64, color: Color(0xFF0D9488)),
        const SizedBox(height: 8),
        Text(
          invoice.receiptFileName ?? 'رسید تراکنش بانکی / دستگاه POS',
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
        ),
        const SizedBox(height: 4),
        Text(
          'شناسه پیگیری: ${invoice.receiptTrackingNumber ?? "TRK-981245-POS"}',
          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
        ),
        if (invoice.receiptUploadedAtJalali != null)
          Text(
            'زمان ثبت: ${invoice.receiptUploadedAtJalali}',
            style: TextStyle(fontSize: 10, color: Colors.grey.shade500),
          ),
      ],
    );
  }

  String _formatNumber(num number) {
    return number.toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]}،',
        );
  }
}

/// دیالوگ تعاملی انتخاب فایل رسید و بارگذاری بر روی سرور
class _UploadReceiptDialog extends ConsumerStatefulWidget {
  final InvoiceModel invoice;

  const _UploadReceiptDialog({required this.invoice});

  @override
  ConsumerState<_UploadReceiptDialog> createState() =>
      _UploadReceiptDialogState();
}

class _UploadReceiptDialogState extends ConsumerState<_UploadReceiptDialog> {
  final _trackingCodeController = TextEditingController();
  final _cardLast4DigitsController = TextEditingController();
  final _notesController = TextEditingController();

  PlatformFile? _pickedFile;
  Uint8List? _fileBytes;
  bool _isUploading = false;
  double _uploadProgress = 0.0;
  String? _errorMessage;

  @override
  void dispose() {
    _trackingCodeController.dispose();
    _cardLast4DigitsController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'webp', 'pdf'],
        withData: true,
      );

      if (result != null && result.files.isNotEmpty) {
        final file = result.files.first;
        Uint8List? bytes = file.bytes;
        if (bytes == null && file.path != null && !kIsWeb) {
          bytes = await File(file.path!).readAsBytes();
        }

        setState(() {
          _pickedFile = file;
          _fileBytes = bytes;
          _errorMessage = null;
        });
      }
    } catch (e) {
      setState(() {
        _errorMessage = 'خطا در انتخاب فایل: $e';
      });
    }
  }

  Future<void> _submit() async {
    if (_pickedFile == null) {
      setState(() {
        _errorMessage = 'لطفاً ابتدا تصویر یا فایل رسید پرداخت را انتخاب نمایید.';
      });
      return;
    }

    final trackingCode = _trackingCodeController.text.trim();
    if (trackingCode.isEmpty) {
      setState(() {
        _errorMessage = 'وارد کردن شماره پیگیری یا کد ارجاع رسید الزامی است.';
      });
      return;
    }

    setState(() {
      _isUploading = true;
      _uploadProgress = 0.05;
      _errorMessage = null;
    });

    try {
      String uploadedUrl = '';
      String uploadedFileName = _pickedFile!.name;

      if (_fileBytes != null) {
        final storageRepo = ref.read(fileStorageRepositoryProvider);
        final uploadResult = await storageRepo.uploadBytes(
          bytes: _fileBytes!,
          fileName: _pickedFile!.name,
          category: 'receipts',
          onProgress: (sent, total) {
            if (total > 0 && mounted) {
              setState(() {
                _uploadProgress = sent / total;
              });
            }
          },
        );

        if (uploadResult.isSuccess) {
          uploadedUrl = uploadResult.value.downloadUrl;
          uploadedFileName = uploadResult.value.fileName;
        } else {
          setState(() {
            _isUploading = false;
            _errorMessage = uploadResult.error.message;
          });
          return;
        }
      }

      final cardDigits = _cardLast4DigitsController.text.trim();
      final notes = _notesController.text.trim();
      final nowJalali = JalaliUtils.toPersianDigits(
          JalaliUtils.formatJalali(DateTime.now()));

      // ارسال متادیتای رسید به ماژول مالی سرور
      final paymentRepo = ref.read(paymentRepositoryProvider);
      await paymentRepo.submitManualReceipt(
        invoiceId: widget.invoice.id,
        trackingNumber: trackingCode,
        receiptAttachmentPath:
            uploadedUrl.isNotEmpty ? uploadedUrl : uploadedFileName,
        billingAccountId: widget.invoice.billingAccountId,
        studentPersonId: widget.invoice.studentPersonId,
        amountRials: (widget.invoice.remainingAmountTomans > 0
                ? widget.invoice.remainingAmountTomans
                : widget.invoice.totalAmountTomans) *
            10,
        cardLast4Digits: cardDigits.isNotEmpty ? cardDigits : null,
        notes: notes.isNotEmpty ? notes : null,
      );

      // به‌روزرسانی فاکتور در وضعیت محلی برنامه
      final list = List<InvoiceModel>.from(ref.read(invoicesListProvider));
      final index = list.indexWhere((i) => i.id == widget.invoice.id);
      if (index != -1) {
        list[index] = list[index].copyWith(
          receiptFileName: uploadedFileName,
          receiptImageUrl: uploadedUrl.isNotEmpty
              ? uploadedUrl
              : 'https://storage.acadora.ir/receipts/$uploadedFileName',
          receiptTrackingNumber: trackingCode,
          receiptUploadedAtJalali: nowJalali,
        );
        ref.read(invoicesListProvider.notifier).state = list;
      }

      if (mounted) {
        Navigator.pop(context);
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('عکس فیش واریزی با موفقیت بارگذاری و الصاق گردید.'),
            backgroundColor: Color(0xFF0D9488),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isUploading = false;
          _errorMessage = 'خطا در ثبت و ارسال فیش: $e';
        });
      }
    }
  }

  String _formatFileSize(int bytes) {
    if (bytes < 1024) return '$bytes بایت';
    if (bytes < 1024 * 1024) {
      final kb = (bytes / 1024).toStringAsFixed(1);
      return '${JalaliUtils.toPersianDigits(kb)} کیلوبایت';
    }
    final mb = (bytes / (1024 * 1024)).toStringAsFixed(2);
    return '${JalaliUtils.toPersianDigits(mb)} مگابایت';
  }

  String _formatNumber(num number) {
    return number.toString().replaceAllMapped(
          RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
          (Match m) => '${m[1]}،',
        );
  }

  @override
  Widget build(BuildContext context) {
    final invoice = widget.invoice;
    final amountTomans = invoice.remainingAmountTomans > 0
        ? invoice.remainingAmountTomans
        : invoice.totalAmountTomans;
    final isImage = _pickedFile != null &&
        ['jpg', 'jpeg', 'png', 'webp']
            .contains(_pickedFile!.extension?.toLowerCase());

    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
      title: Row(
        children: [
          const Icon(Icons.add_photo_alternate_outlined,
              color: Color(0xFF0D9488)),
          const SizedBox(width: 8),
          const Expanded(
            child: Text(
              'الصاق فیش واریز / رسید بانکی',
              style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
            ),
          ),
          IconButton(
            icon: const Icon(Icons.close, size: 20),
            onPressed: _isUploading ? null : () => Navigator.pop(context),
          ),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFF0D9488).withOpacity(0.08),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: const Color(0xFF0D9488).withOpacity(0.25),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'فاکتور: ${invoice.title.isNotEmpty ? invoice.title : invoice.invoiceNumber}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey.shade800,
                            fontWeight: FontWeight.w600,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'مبلغ: ${JalaliUtils.toPersianDigits(_formatNumber(amountTomans))} تومان',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF0D9488),
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // File Picker & Preview Area
            if (_pickedFile == null)
              InkWell(
                onTap: _isUploading ? null : _pickFile,
                borderRadius: BorderRadius.circular(12),
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                      vertical: 22, horizontal: 16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0D9488).withOpacity(0.05),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFF0D9488).withOpacity(0.35),
                      width: 1.5,
                    ),
                  ),
                  child: Column(
                    children: [
                      const Icon(Icons.cloud_upload_outlined,
                          size: 40, color: Color(0xFF0D9488)),
                      const SizedBox(height: 8),
                      const Text(
                        'انتخاب عکس یا فایل رسید پرداخت',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0D9488),
                        ),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'فرمت‌های مجاز: JPG, PNG, WEBP, PDF (حداکثر ۱۰ مگابایت)',
                        style: TextStyle(
                            fontSize: 10, color: Colors.grey.shade600),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 10),
                      ElevatedButton.icon(
                        onPressed: _isUploading ? null : _pickFile,
                        icon: const Icon(Icons.attach_file, size: 15),
                        label: const Text('انتخاب فایل از دستگاه',
                            style: TextStyle(fontSize: 11)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF0D9488),
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(
                              horizontal: 14, vertical: 6),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFF0D9488).withOpacity(0.4),
                  ),
                ),
                child: Column(
                  children: [
                    if (isImage && _fileBytes != null)
                      ClipRRect(
                        borderRadius: const BorderRadius.vertical(
                            top: Radius.circular(11)),
                        child: Container(
                          height: 130,
                          width: double.infinity,
                          color: Colors.black12,
                          child: Image.memory(
                            _fileBytes!,
                            fit: BoxFit.contain,
                          ),
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(vertical: 16),
                        child: Icon(
                          _pickedFile!.extension?.toLowerCase() == 'pdf'
                              ? Icons.picture_as_pdf
                              : Icons.insert_drive_file,
                          size: 44,
                          color: _pickedFile!.extension?.toLowerCase() == 'pdf'
                              ? Colors.red.shade700
                              : const Color(0xFF0D9488),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.all(10),
                      child: Row(
                        children: [
                          const Icon(Icons.check_circle,
                              color: Color(0xFF0D9488), size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _pickedFile!.name,
                                  style: const TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold),
                                  overflow: TextOverflow.ellipsis,
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _formatFileSize(_pickedFile!.size),
                                  style: TextStyle(
                                      fontSize: 10,
                                      color: Colors.grey.shade600),
                                ),
                              ],
                            ),
                          ),
                          if (!_isUploading) ...[
                            IconButton(
                              tooltip: 'تغییر فایل',
                              icon: const Icon(Icons.refresh,
                                  color: Color(0xFF0D9488), size: 20),
                              onPressed: _pickFile,
                            ),
                            IconButton(
                              tooltip: 'حذف فایل',
                              icon: const Icon(Icons.close,
                                  color: Colors.red, size: 20),
                              onPressed: () {
                                setState(() {
                                  _pickedFile = null;
                                  _fileBytes = null;
                                });
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),

            const SizedBox(height: 16),

            // Tracking Number
            TextField(
              controller: _trackingCodeController,
              enabled: !_isUploading,
              textDirection: TextDirection.ltr,
              decoration: const InputDecoration(
                labelText: 'شماره پیگیری / کد ارجاع رسید *',
                hintText: 'مثال: TRK-9831204',
                prefixIcon: Icon(Icons.tag, size: 18),
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),

            // Card Last 4 Digits (Optional)
            TextField(
              controller: _cardLast4DigitsController,
              enabled: !_isUploading,
              textDirection: TextDirection.ltr,
              keyboardType: TextInputType.number,
              maxLength: 4,
              decoration: const InputDecoration(
                labelText: '۴ رقم آخر کارت پرداخت‌کننده (اختیاری)',
                hintText: 'مثال: ۶۰۳۷',
                prefixIcon: Icon(Icons.credit_card, size: 18),
                border: OutlineInputBorder(),
                counterText: '',
              ),
            ),
            const SizedBox(height: 12),

            // Notes (Optional)
            TextField(
              controller: _notesController,
              enabled: !_isUploading,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'یادداشت یا توضیحات پرداخت (اختیاری)',
                hintText: 'توضیحات لازم برای واحد مالی آموزشگاه...',
                prefixIcon: Icon(Icons.comment_outlined, size: 18),
                border: OutlineInputBorder(),
              ),
            ),

            // Upload Progress
            if (_isUploading) ...[
              const SizedBox(height: 14),
              LinearProgressIndicator(
                value: _uploadProgress > 0 ? _uploadProgress : null,
                backgroundColor: Colors.grey.shade200,
                valueColor:
                    const AlwaysStoppedAnimation<Color>(Color(0xFF0D9488)),
              ),
              const SizedBox(height: 6),
              Text(
                'در حال بارگذاری فایل... ${JalaliUtils.toPersianDigits((_uploadProgress * 100).toInt().toString())}٪',
                style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF0D9488),
                    fontWeight: FontWeight.bold),
              ),
            ],

            // Error Message
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.error_outline,
                        size: 16, color: Colors.red),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: TextStyle(
                            fontSize: 11, color: Colors.red.shade800),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: _isUploading ? null : () => Navigator.pop(context),
          child: const Text('انصراف'),
        ),
        ElevatedButton.icon(
          onPressed: _isUploading ? null : _submit,
          icon: _isUploading
              ? const SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: Colors.white),
                )
              : const Icon(Icons.check, size: 16),
          label: Text(_isUploading
              ? 'در حال ارسال رسید...'
              : 'ثبت و ارسال فیش'),
          style: ElevatedButton.styleFrom(
            backgroundColor: _isUploading
                ? Colors.grey.shade400
                : const Color(0xFF0D9488),
            foregroundColor: Colors.white,
          ),
        ),
      ],
    );
  }
}
