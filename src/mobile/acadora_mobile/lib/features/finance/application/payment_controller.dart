import 'package:flutter_riverpod/flutter_riverpod.dart';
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

  const PaymentState({
    this.status = PaymentProcessStatus.idle,
    this.initiation,
    this.verification,
    this.errorMessage,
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
  }) {
    return PaymentState(
      status: status ?? this.status,
      initiation: initiation ?? this.initiation,
      verification: verification ?? this.verification,
      errorMessage: errorMessage,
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
    state = state.copyWith(status: PaymentProcessStatus.initiating, errorMessage: null);

    final result = await _repository.initiateOnlinePayment(
      amountTomans: amountTomans,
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
    state = state.copyWith(status: PaymentProcessStatus.verifying, errorMessage: null);

    final result = await _repository.verifyOnlinePayment(
      paymentCode: paymentCode,
      refId: refId,
      amountTomans: amountTomans,
    );

    if (result.isSuccess && result.value.isSuccess) {
      state = state.copyWith(
        status: PaymentProcessStatus.success,
        verification: result.value,
      );
      return result.value;
    } else {
      state = state.copyWith(
        status: PaymentProcessStatus.failure,
        errorMessage: result.isFailure ? result.error.message : 'تراکنش پرداخت تایید نشد',
      );
      return null;
    }
  }

  void reset() {
    state = const PaymentState();
  }
}
