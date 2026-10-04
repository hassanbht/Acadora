import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/sync/sync_ownership.dart';
import '../data/payment_repository.dart';

enum PaymentProcessStatus {
  idle,
  initiating,
  redirecting,
  verifying,
  success,
  failure,
}

class PaymentState {
  final PaymentProcessStatus status;
  final PaymentInitiationModel? initiation;
  final PaymentVerificationModel? verification;
  final String? errorMessage;

  /// AGENTS rule 8: one key per logical attempt, created on the first call and reused on every retry of that same
  /// attempt. It is only dropped when the attempt definitively ends (server answered), so a network retry cannot
  /// create a second transaction.
  final String? idempotencyKey;
  final String? verifyIdempotencyKey;

  const PaymentState({
    this.status = PaymentProcessStatus.idle,
    this.initiation,
    this.verification,
    this.errorMessage,
    this.idempotencyKey,
    this.verifyIdempotencyKey,
  });

  bool get isProcessing =>
      status == PaymentProcessStatus.initiating ||
      status == PaymentProcessStatus.redirecting ||
      status == PaymentProcessStatus.verifying;

  bool get isSuccess => status == PaymentProcessStatus.success;
  bool get isFailure => status == PaymentProcessStatus.failure;

  PaymentState copyWith({
    PaymentProcessStatus? status,
    PaymentInitiationModel? initiation,
    PaymentVerificationModel? verification,
    String? errorMessage,
    String? idempotencyKey,
    String? verifyIdempotencyKey,
    bool clearIdempotencyKey = false,
    bool clearVerifyIdempotencyKey = false,
  }) {
    return PaymentState(
      status: status ?? this.status,
      initiation: initiation ?? this.initiation,
      verification: verification ?? this.verification,
      errorMessage: errorMessage,
      idempotencyKey:
          clearIdempotencyKey ? null : (idempotencyKey ?? this.idempotencyKey),
      verifyIdempotencyKey: clearVerifyIdempotencyKey
          ? null
          : (verifyIdempotencyKey ?? this.verifyIdempotencyKey),
    );
  }
}

final paymentControllerProvider =
    StateNotifierProvider<PaymentController, PaymentState>((ref) {
  final repository = ref.watch(paymentRepositoryProvider);
  return PaymentController(repository);
});

class PaymentController extends StateNotifier<PaymentState> {
  final PaymentRepository _repository;

  PaymentController(this._repository) : super(const PaymentState());

  /// آغاز فرآیند پرداخت آنلاین از طریق درگاه PayPing v3
  Future<PaymentInitiationModel?> initiateOnlinePayment({
    required int amountTomans,
    String? invoiceId,
    String? payerMobile,
    String? description,
    String gateway = 'PayPing',
  }) async {
    // One key per attempt: reuse it while the attempt is alive (retry after a timeout keeps the same transaction).
    final key = state.idempotencyKey ??
        'IDEMP-PAY-${SyncOwnership.newCommandId()}';
    state = state.copyWith(
      status: PaymentProcessStatus.initiating,
      errorMessage: null,
      idempotencyKey: key,
    );

    final result = await _repository.initiateOnlinePayment(
      amountTomans: amountTomans,
      idempotencyKey: key,
      invoiceId: invoiceId,
      payerMobile: payerMobile,
      description: description,
      gateway: gateway,
    );

    if (result.isSuccess) {
      state = state.copyWith(
        status: PaymentProcessStatus.redirecting,
        initiation: result.value,
      );
      return result.value;
    } else {
      state = state.copyWith(
        status: PaymentProcessStatus.failure,
        errorMessage: result.error.message,
        // Connectivity failure: keep the key so the retry replays the same attempt.
        // A real server answer (rejected/failed) ends this attempt → the next one is a new command with a new key.
        clearIdempotencyKey: !result.error.isConnectivityFailure,
        clearVerifyIdempotencyKey: !result.error.isConnectivityFailure,
      );
      return null;
    }
  }

  /// اعتبارسنجی و تأیید نهایی تراکنش
  Future<PaymentVerificationModel?> verifyPayment({
    required String paymentCode,
    required String refId,
    required int amountTomans,
  }) async {
    // A verification is keyed per paymentCode: the first verify creates it, retries of the same verify reuse it.
    final key = state.verifyIdempotencyKey ??
        'IDEMP-VERF-${SyncOwnership.newCommandId()}';
    state = state.copyWith(
      status: PaymentProcessStatus.verifying,
      errorMessage: null,
      verifyIdempotencyKey: key,
    );

    final result = await _repository.verifyOnlinePayment(
      paymentCode: paymentCode,
      refId: refId,
      amountTomans: amountTomans,
      idempotencyKey: key,
    );

    if (result.isSuccess && result.value.isSuccess) {
      state = state.copyWith(
        status: PaymentProcessStatus.success,
        verification: result.value,
      );
      return result.value;
    } else {
      final connectivityOnly =
          result.isFailure && result.error.isConnectivityFailure;
      state = state.copyWith(
        status: PaymentProcessStatus.failure,
        errorMessage: result.isFailure ? result.error.message : 'تراکنش پرداخت تایید نشد',
        // Retried verify → same key (server replays). Server said "not verified" → the attempt is over.
        clearVerifyIdempotencyKey: !connectivityOnly,
        clearIdempotencyKey: !connectivityOnly,
      );
      return null;
    }
  }

  void reset() {
    state = const PaymentState();
  }
}
