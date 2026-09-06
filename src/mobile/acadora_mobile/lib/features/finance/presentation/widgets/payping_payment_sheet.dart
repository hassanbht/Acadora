import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/jalali_utils.dart';
import '../../../../core/theme.dart';
import '../../application/payment_controller.dart';
import '../../data/payment_repository.dart';

/// باتم‌شیت و دیالوگ اختصاصی پرداخت آنلاین از طریق درگاه PayPing v3
class PayPingPaymentSheet extends ConsumerStatefulWidget {
  final int amountTomans;
  final String title;
  final String? invoiceId;
  final String? studentName;
  final VoidCallback? onPaymentSuccess;

  const PayPingPaymentSheet({
    super.key,
    required this.amountTomans,
    required this.title,
    this.invoiceId,
    this.studentName,
    this.onPaymentSuccess,
  });

  static Future<bool?> show(
    BuildContext context, {
    required int amountTomans,
    required String title,
    String? invoiceId,
    String? studentName,
    VoidCallback? onPaymentSuccess,
  }) {
    return showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => PayPingPaymentSheet(
        amountTomans: amountTomans,
        title: title,
        invoiceId: invoiceId,
        studentName: studentName,
        onPaymentSuccess: onPaymentSuccess,
      ),
    );
  }

  @override
  ConsumerState<PayPingPaymentSheet> createState() =>
      _PayPingPaymentSheetState();
}

final paypingStepProvider = StateProvider.autoDispose<int>((ref) => 0);
final paypingInitiationProvider =
    StateProvider.autoDispose<PaymentInitiationModel?>((ref) => null);
final paypingVerificationProvider =
    StateProvider.autoDispose<PaymentVerificationModel?>((ref) => null);

class _PayPingPaymentSheetState extends ConsumerState<PayPingPaymentSheet> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(paymentControllerProvider.notifier).reset();
      ref.read(paypingStepProvider.notifier).state = 0;
      ref.read(paypingInitiationProvider.notifier).state = null;
      ref.read(paypingVerificationProvider.notifier).state = null;
    });
  }

  Future<void> _startPayment() async {
    ref.read(paypingStepProvider.notifier).state = 1;

    final controller = ref.read(paymentControllerProvider.notifier);
    final initData = await controller.initiateOnlinePayment(
      amountTomans: widget.amountTomans,
      invoiceId: widget.invoiceId,
      description: widget.title,
      gateway: 'PayPing',
    );

    if (initData != null && mounted) {
      ref.read(paypingInitiationProvider.notifier).state = initData;

      // خودکار یا با کلیک کاربر فرآیند تأیید شبیه‌سازی/تراکنش انجام می‌شود
      await Future.delayed(const Duration(milliseconds: 800));
      if (mounted) {
        await _verifyTransaction(initData.paymentCode);
      }
    }
  }

  Future<void> _verifyTransaction(String paymentCode) async {
    final controller = ref.read(paymentControllerProvider.notifier);
    final verifData = await controller.verifyPayment(
      paymentCode: paymentCode,
      refId:
          'TRK-${DateTime.now().millisecondsSinceEpoch.toString().substring(4)}',
      amountTomans: widget.amountTomans,
    );

    if (verifData != null && verifData.isSuccess && mounted) {
      ref.read(paypingVerificationProvider.notifier).state = verifData;
      ref.read(paypingStepProvider.notifier).state = 2;
      widget.onPaymentSuccess?.call();
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentStep = ref.watch(paypingStepProvider);
    final initiation = ref.watch(paypingInitiationProvider);
    final verification = ref.watch(paypingVerificationProvider);
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final paymentState = ref.watch(paymentControllerProvider);

    return Container(
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1E293B) : Colors.white,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.15),
            blurRadius: 20,
            offset: const Offset(0, -5),
          ),
        ],
      ),
      padding: EdgeInsets.only(
        left: 20,
        right: 20,
        top: 16,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 300),
        child: currentStep == 2
            ? _buildSuccessReceipt(theme)
            : currentStep == 1
                ? _buildProcessingView(theme, paymentState)
                : _buildReviewView(theme),
      ),
    );
  }

  Widget _buildReviewView(ThemeData theme) {
    return Column(
      key: const ValueKey('review_view'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Handle bar
        Center(
          child: Container(
            width: 44,
            height: 4,
            decoration: BoxDecoration(
              color: Colors.grey.shade300,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
        ),
        const SizedBox(height: 16),

        // PayPing Header with badge
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0284C7).withOpacity(0.12),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(Icons.payment_rounded,
                      color: Color(0xFF0284C7), size: 24),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: const [
                    Text(
                      'درگاه پرداخت اینترنتی پی‌پینگ',
                      style:
                          TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
                    Text(
                      'نسخه پروتکل امن PayPing API v3',
                      style: TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                  ],
                ),
              ],
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                border: Border.all(color: Colors.green.shade300),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Icon(Icons.verified_user,
                      size: 13, color: Colors.green.shade700),
                  const SizedBox(width: 4),
                  Text(
                    'شاپرک',
                    style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Colors.green.shade800),
                  ),
                ],
              ),
            ),
          ],
        ),

        const SizedBox(height: 20),

        // Bill details card
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: theme.colorScheme.surfaceVariant.withOpacity(0.4),
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: theme.dividerColor.withOpacity(0.4)),
          ),
          child: Column(
            children: [
              _buildDetailRow('عنوان پرداخت:', widget.title),
              if (widget.studentName != null) ...[
                const SizedBox(height: 8),
                _buildDetailRow('نام هنرجو:', widget.studentName!),
              ],
              if (widget.invoiceId != null) ...[
                const SizedBox(height: 8),
                _buildDetailRow('شناسه فاکتور:', widget.invoiceId!),
              ],
              const Divider(height: 20),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text('مبلغ قابل پرداخت:',
                      style: TextStyle(fontWeight: FontWeight.bold)),
                  Text(
                    '${JalaliUtils.toPersianDigits(_formatNumber(widget.amountTomans))} تومان',
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 17,
                      color: Color(0xFF0D9488),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 20),

        // Pay action button
        ElevatedButton(
          onPressed: _startPayment,
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF0284C7),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            elevation: 2,
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: const [
              Icon(Icons.lock_outline, size: 18),
              SizedBox(width: 8),
              Text(
                'انتقال به درگاه پرداخت پی‌پینگ',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.bold),
              ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('انصراف و بازگشت',
              style: TextStyle(color: Colors.grey)),
        ),
      ],
    );
  }

  Widget _buildProcessingView(ThemeData theme, PaymentState paymentState) {
    return Column(
      key: const ValueKey('processing_view'),
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 24),
        const SizedBox(
          width: 56,
          height: 56,
          child: CircularProgressIndicator(
            strokeWidth: 3.5,
            valueColor: AlwaysStoppedAnimation<Color>(Color(0xFF0284C7)),
          ),
        ),
        const SizedBox(height: 20),
        const Text(
          'در حال ارتباط با درگاه شاپرک و پی‌پینگ...',
          style: TextStyle(fontWeight: FontWeight.bold, fontSize: 16),
        ),
        const SizedBox(height: 8),
        Text(
          ref.watch(paypingInitiationProvider) != null
              ? 'کد پرداخت: ${ref.watch(paypingInitiationProvider)!.paymentCode}'
              : 'در حال تولید شناسه پرداخت امن...',
          style: const TextStyle(fontSize: 13, color: Colors.grey),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  Widget _buildSuccessReceipt(ThemeData theme) {
    final tracking =
        ref.watch(paypingVerificationProvider)?.trackingCode ?? '—';
    final card =
        ref.watch(paypingVerificationProvider)?.cardNumberMasked ?? '—';

    return Column(
      key: const ValueKey('success_view'),
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            width: 60,
            height: 60,
            decoration: BoxDecoration(
              color: const Color(0xFFECFDF5),
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0xFF34D399), width: 2),
            ),
            child: const Icon(Icons.check, color: Color(0xFF059669), size: 36),
          ),
        ),
        const SizedBox(height: 14),
        const Center(
          child: Text(
            'پرداخت با موفقیت انجام شد',
            style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 18,
                color: Color(0xFF059669)),
          ),
        ),
        const Center(
          child: Text(
            'رسید پرداخت الکترونیک از طریق درگاه پی‌پینگ',
            style: TextStyle(fontSize: 12, color: Colors.grey),
          ),
        ),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: const Color(0xFFF8FAFC),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: Colors.grey.shade200),
          ),
          child: Column(
            children: [
              _buildDetailRow(
                  'کد رهگیری پی‌پینگ:', JalaliUtils.toPersianDigits(tracking)),
              const SizedBox(height: 8),
              _buildDetailRow(
                  'کارت پرداخت‌کننده:', JalaliUtils.toPersianDigits(card)),
              const SizedBox(height: 8),
              _buildDetailRow('مبلغ کل تسویه شده:',
                  '${JalaliUtils.toPersianDigits(_formatNumber(widget.amountTomans))} تومان'),
              const SizedBox(height: 8),
              _buildDetailRow('وضعیت در دفترکل:', 'تسویه شده و قطعی'),
            ],
          ),
        ),
        const SizedBox(height: 24),
        ElevatedButton(
          onPressed: () => Navigator.of(context).pop(true),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFF059669),
            foregroundColor: Colors.white,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          child: const Text('تکمیل فرآیند و بازگشت',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15)),
        ),
      ],
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: const TextStyle(fontSize: 13, color: Colors.grey)),
        Text(value,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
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
