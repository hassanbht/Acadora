import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/result.dart';
import '../../../core/sync/sync_ownership.dart';
import '../data/checkout_repository.dart';

/// Phase 4 §57 payment states. They mirror the backend (`paymentState` of the attempt + invoice status); the app
/// never decides that a payment succeeded.
enum CheckoutStatus { paymentRequired, paymentInitiating, paymentPending, paymentSucceeded, paymentFailed, paymentExpired, alreadyPaid, blocked }

class CheckoutState {
  const CheckoutState({
    this.status = CheckoutStatus.paymentRequired,
    this.amountRials,
    this.paymentCode,
    this.redirectUrl,
    this.idempotencyKey,
    this.trackingCode,
    this.registrationStatus,
    this.error,
    this.checking = false,
  });

  final CheckoutStatus status;
  final int? amountRials;
  final String? paymentCode;
  final String? redirectUrl;
  final String? idempotencyKey;
  final String? trackingCode;
  final String? registrationStatus;
  final AppError? error;
  final bool checking;

  bool get enrollmentConfirmed => registrationStatus == 'Approved';

  CheckoutState copyWith({
    CheckoutStatus? status,
    int? amountRials,
    String? paymentCode,
    String? redirectUrl,
    String? idempotencyKey,
    bool clearKey = false,
    String? trackingCode,
    String? registrationStatus,
    AppError? error,
    bool clearError = false,
    bool? checking,
  }) =>
      CheckoutState(
        status: status ?? this.status,
        amountRials: amountRials ?? this.amountRials,
        paymentCode: paymentCode ?? this.paymentCode,
        redirectUrl: redirectUrl ?? this.redirectUrl,
        idempotencyKey: clearKey ? null : (idempotencyKey ?? this.idempotencyKey),
        trackingCode: trackingCode ?? this.trackingCode,
        registrationStatus: registrationStatus ?? this.registrationStatus,
        error: clearError ? null : (error ?? this.error),
        checking: checking ?? this.checking,
      );
}

/// Opens the gateway page outside the app (injectable for tests).
typedef PaymentUrlLauncher = Future<bool> Function(Uri uri);

final paymentUrlLauncherProvider = Provider<PaymentUrlLauncher>((ref) => (uri) => launchUrl(uri, mode: LaunchMode.externalApplication));

/// One online payment of one invoice: initiate (server decides amount/gateway) → open the gateway → the server
/// verifies (callback or on request) → show the server's result. The idempotency key is created once per logical
/// attempt and reused if the initiate call has to be retried; a failed/expired attempt starts a new one.
class CheckoutController extends StateNotifier<CheckoutState> {
  CheckoutController(this._repo, this._launch, this.invoiceId) : super(const CheckoutState());

  final CheckoutRepository _repo;
  final PaymentUrlLauncher _launch;
  final String invoiceId;

  Future<void> start() async {
    if (state.status == CheckoutStatus.paymentInitiating) return; // double tap
    final key = state.idempotencyKey ?? SyncOwnership.newCommandId();
    state = state.copyWith(status: CheckoutStatus.paymentInitiating, idempotencyKey: key, clearError: true);
    final res = await _repo.initiate(invoiceId, key);
    if (!mounted) return;
    if (res.isFailure) return _onInitiateError(res.error);
    final start = res.value;
    state = state.copyWith(status: CheckoutStatus.paymentPending, paymentCode: start.paymentCode, amountRials: start.amountRials, redirectUrl: start.redirectUrl);
    final url = start.redirectUrl == null ? null : Uri.tryParse(start.redirectUrl!);
    if (url != null) await _launch(url);
  }

  /// Re-opens the gateway page of the live attempt (e.g. the user closed the browser).
  Future<void> reopenGateway() async {
    final url = state.redirectUrl == null ? null : Uri.tryParse(state.redirectUrl!);
    if (url != null) await _launch(url);
  }

  /// Server-side result of the live attempt. Pending stays pending (never "failed" before the gateway answered).
  Future<void> checkStatus() async {
    final code = state.paymentCode;
    if (code == null || state.checking) return;
    state = state.copyWith(checking: true, clearError: true);
    final res = await _repo.verify(code);
    if (!mounted) return;
    if (res.isFailure) {
      final e = res.error;
      final status = switch (e.code) {
        'payment.failed' => CheckoutStatus.paymentFailed,
        'payment.transaction_not_found' => CheckoutStatus.paymentFailed,
        _ => state.status, // connectivity / gateway unreachable: keep the attempt as it is and let the user retry
      };
      state = state.copyWith(checking: false, status: status, error: e, clearKey: status == CheckoutStatus.paymentFailed);
      return;
    }
    final info = res.value;
    final status = switch (info.paymentState) {
      'PaymentSucceeded' => CheckoutStatus.paymentSucceeded,
      'PaymentFailed' => CheckoutStatus.paymentFailed,
      'PaymentExpired' => CheckoutStatus.paymentExpired,
      _ => CheckoutStatus.paymentPending,
    };
    state = state.copyWith(
      checking: false,
      status: status,
      trackingCode: info.trackingCode,
      registrationStatus: info.registrationStatus,
      clearKey: status == CheckoutStatus.paymentFailed || status == CheckoutStatus.paymentExpired,
    );
  }

  /// A new logical attempt after a failure/expiry (new idempotency key).
  Future<void> retry() async {
    state = const CheckoutState();
    await start();
  }

  void _onInitiateError(AppError e) {
    switch (e.code) {
      case 'payment.already_paid_or_not_payable':
        state = state.copyWith(status: CheckoutStatus.alreadyPaid, error: e, clearKey: true);
      case 'payment.pending_exists':
        final details = e.details is Map ? e.details as Map : const {};
        state = state.copyWith(status: CheckoutStatus.paymentPending, paymentCode: details['paymentCode']?.toString(), error: e, clearKey: true);
      case 'contract.signature_required':
        state = state.copyWith(status: CheckoutStatus.blocked, error: e, clearKey: true);
      default:
        // Network failure: keep the key so a retry of the same attempt is replayed by the server, not duplicated.
        state = state.copyWith(status: CheckoutStatus.paymentRequired, error: e, clearKey: !e.isConnectivityFailure);
    }
  }
}

/// Per invoice, disposed with the sheet and invalidated on logout/user switch.
final checkoutControllerProvider = StateNotifierProvider.autoDispose.family<CheckoutController, CheckoutState, String>(
    (ref, invoiceId) => CheckoutController(ref.watch(checkoutRepositoryProvider), ref.watch(paymentUrlLauncherProvider), invoiceId));
