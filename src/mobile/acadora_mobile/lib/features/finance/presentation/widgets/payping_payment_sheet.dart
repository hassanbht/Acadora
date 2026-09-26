import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../registration/presentation/online_checkout_sheet.dart';

/// Entry point kept for the existing finance screens (invoices, installments).
///
/// Phase 4: the previous sheet "verified" a payment by itself (a fabricated reference ~800 ms after initiation, without
/// ever opening the gateway) and showed a success receipt even when the server was unreachable. It now delegates to
/// [OnlineCheckoutSheet]: the server decides amount and gateway, the gateway page opens, and success is shown only
/// after the server verified the payment. [amountTomans] is kept for source compatibility and is not sent.
class PayPingPaymentSheet extends ConsumerWidget {
  const PayPingPaymentSheet({
    super.key,
    required this.amountTomans,
    required this.title,
    this.invoiceId,
    this.studentName,
    this.onPaymentSuccess,
  });

  final int amountTomans;
  final String title;
  final String? invoiceId;
  final String? studentName;
  final VoidCallback? onPaymentSuccess;

  static Future<bool?> show(
    BuildContext context, {
    required int amountTomans,
    required String title,
    String? invoiceId,
    String? studentName,
    VoidCallback? onPaymentSuccess,
  }) async {
    if (invoiceId == null || invoiceId.isEmpty) {
      // Online payment always pays a real server invoice.
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).reg_err_not_found)));
      return false;
    }
    await OnlineCheckoutSheet.show(context, invoiceId: invoiceId, title: title, onFinished: onPaymentSuccess);
    return null;
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      invoiceId == null ? const SizedBox.shrink() : OnlineCheckoutSheet(invoiceId: invoiceId!, title: title, onFinished: onPaymentSuccess);
}
