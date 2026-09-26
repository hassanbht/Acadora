import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../l10n/app_localizations.dart';
import '../application/checkout_controller.dart';
import 'registration_labels.dart';
import 'registration_wizard_screen.dart' show registrationErrorText;

/// Phase 4 — online checkout of one invoice. The amount shown is the server's; the gateway opens outside the app;
/// the result is only what the server verified (checked on return to the app or on request). There is no local
/// "success" path.
class OnlineCheckoutSheet extends ConsumerStatefulWidget {
  const OnlineCheckoutSheet({super.key, required this.invoiceId, this.title, this.onFinished});

  final String invoiceId;
  final String? title;

  /// Called when the sheet closes after a server-confirmed payment (callers reload their server data).
  final VoidCallback? onFinished;

  static Future<void> show(BuildContext context, {required String invoiceId, String? title, VoidCallback? onFinished}) =>
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => OnlineCheckoutSheet(invoiceId: invoiceId, title: title, onFinished: onFinished),
      );

  @override
  ConsumerState<OnlineCheckoutSheet> createState() => _OnlineCheckoutSheetState();
}

class _OnlineCheckoutSheetState extends ConsumerState<OnlineCheckoutSheet> with WidgetsBindingObserver {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  CheckoutController get _c => ref.read(checkoutControllerProvider(widget.invoiceId).notifier);

  /// Returning from the gateway (browser) → ask the server for the verified result.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && ref.read(checkoutControllerProvider(widget.invoiceId)).status == CheckoutStatus.paymentPending) {
      _c.checkStatus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = ref.watch(checkoutControllerProvider(widget.invoiceId));
    final done = s.status == CheckoutStatus.paymentSucceeded;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 16, 20, 20 + MediaQuery.of(context).viewInsets.bottom),
        child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Text(widget.title ?? l.pay_title, style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          if (s.amountRials != null)
            ListTile(title: Text(l.pay_amount_from_server), trailing: Text(regToman(l, s.amountRials!), style: const TextStyle(fontWeight: FontWeight.bold))),
          ..._body(context, l, s),
          if (s.error != null && s.status != CheckoutStatus.alreadyPaid)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(s.status == CheckoutStatus.blocked ? l.reg_err_contract_required : registrationErrorText(l, s.error!),
                  key: const Key('checkout-error'), style: TextStyle(color: Theme.of(context).colorScheme.error), textAlign: TextAlign.center),
            ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () {
              Navigator.of(context).pop();
              if (done) widget.onFinished?.call();
            },
            child: Text(l.pay_close),
          ),
        ]),
      ),
    );
  }

  List<Widget> _body(BuildContext context, AppLocalizations l, CheckoutState s) => switch (s.status) {
        CheckoutStatus.paymentRequired => [
            FilledButton.icon(key: const Key('checkout-start'), onPressed: _c.start, icon: const Icon(Icons.lock), label: Text(l.pay_start)),
          ],
        CheckoutStatus.paymentInitiating => [
            const Center(child: CircularProgressIndicator()),
            const SizedBox(height: 8),
            Text(l.pay_initiating, textAlign: TextAlign.center),
          ],
        CheckoutStatus.paymentPending => [
            const Icon(Icons.hourglass_top, size: 48, color: Colors.orange),
            Text(l.pay_pending, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton.icon(
              key: const Key('checkout-check'),
              onPressed: s.checking ? null : _c.checkStatus,
              icon: s.checking ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)) : const Icon(Icons.refresh),
              label: Text(l.pay_check_status),
            ),
            if (s.redirectUrl != null) TextButton(onPressed: _c.reopenGateway, child: Text(l.pay_reopen)),
          ],
        CheckoutStatus.paymentSucceeded => [
            const Icon(Icons.verified, size: 56, color: Colors.green),
            Text(l.pay_succeeded, key: const Key('checkout-succeeded'), textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
            if (s.enrollmentConfirmed) Text(l.pay_enrolled, textAlign: TextAlign.center),
            if (s.trackingCode != null) Text(l.pay_tracking(s.trackingCode!), textAlign: TextAlign.center),
          ],
        CheckoutStatus.paymentFailed || CheckoutStatus.paymentExpired => [
            const Icon(Icons.error_outline, size: 48, color: Colors.red),
            Text(s.status == CheckoutStatus.paymentFailed ? l.pay_failed : l.pay_expired, key: const Key('checkout-failed'), textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton.icon(onPressed: _c.retry, icon: const Icon(Icons.replay), label: Text(l.pay_retry)),
          ],
        CheckoutStatus.alreadyPaid => [
            const Icon(Icons.check_circle, size: 48, color: Colors.green),
            Text(l.pay_already_paid, key: const Key('checkout-already-paid'), textAlign: TextAlign.center),
          ],
        CheckoutStatus.blocked => [const Icon(Icons.draw, size: 48)],
      };
}
