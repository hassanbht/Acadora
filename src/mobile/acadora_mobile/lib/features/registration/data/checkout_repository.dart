import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/result.dart';

/// Phase 4 — online payment of one invoice through the server (`/api/v1/finance/payments/*`).
///
/// The app sends only the invoice id and an idempotency key. Amount, gateway, callback and the final result are the
/// server's: the gateway return is verified server-to-server, and a failed request is never turned into a local
/// "success" (the old simulated fallbacks are gone).
class CheckoutRepository {
  CheckoutRepository(this._api);

  final ApiClient _api;

  static const String _base = '/api/v1/finance/payments';

  Future<Result<PaymentStart>> initiate(String invoiceId, String idempotencyKey) => _api.postWithHeaders(
        '$_base/initiate',
        data: {'invoiceId': invoiceId, 'idempotencyKey': idempotencyKey},
        headers: {'Idempotency-Key': idempotencyKey},
        fromJson: (json) => PaymentStart.fromJson(json as Map<String, dynamic>),
      );

  /// Asks the server for the attempt's verified result (it contacts the gateway when needed).
  Future<Result<PaymentStatusInfo>> verify(String paymentCode) => _api.post(
        '$_base/verify',
        data: {'paymentCode': paymentCode},
        fromJson: (json) => PaymentStatusInfo.fromJson(json as Map<String, dynamic>),
      );
}

final checkoutRepositoryProvider = Provider<CheckoutRepository>((ref) => CheckoutRepository(ref.watch(apiClientProvider)));

int _int(dynamic v) => v is int ? v : int.tryParse(v?.toString() ?? '') ?? 0;

class PaymentStart {
  const PaymentStart({required this.paymentCode, required this.amountRials, this.transactionId, this.redirectUrl, this.gateway, this.expiresAtUtc});
  final String paymentCode;
  final int amountRials;
  final String? transactionId;
  final String? redirectUrl;
  final String? gateway;
  final String? expiresAtUtc;

  factory PaymentStart.fromJson(Map<String, dynamic> j) => PaymentStart(
        paymentCode: (j['paymentCode'] ?? '').toString(),
        amountRials: _int(j['amountRials']),
        transactionId: j['transactionId']?.toString(),
        redirectUrl: j['redirectUrl']?.toString(),
        gateway: j['gateway']?.toString(),
        expiresAtUtc: j['expiresAtUtc']?.toString(),
      );
}

/// Server view of a payment attempt; [paymentState] is the backend's own state name
/// (PaymentPending / PaymentSucceeded / PaymentFailed / PaymentExpired).
class PaymentStatusInfo {
  const PaymentStatusInfo({
    required this.paymentState,
    required this.amountRials,
    this.trackingCode,
    this.invoiceStatus,
    this.registrationStatus,
    this.enrollmentId,
  });
  final String paymentState;
  final int amountRials;
  final String? trackingCode;
  final String? invoiceStatus;
  final String? registrationStatus;
  final String? enrollmentId;

  factory PaymentStatusInfo.fromJson(Map<String, dynamic> j) => PaymentStatusInfo(
        paymentState: (j['paymentState'] ?? 'PaymentPending').toString(),
        amountRials: _int(j['amountRials']),
        trackingCode: j['trackingCode']?.toString(),
        invoiceStatus: j['invoiceStatus']?.toString(),
        registrationStatus: j['registrationStatus']?.toString(),
        enrollmentId: j['enrollmentId']?.toString(),
      );
}
