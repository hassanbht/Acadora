import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';

final paymentRepositoryProvider = Provider<PaymentRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return PaymentRepository(apiClient);
});

class PaymentInitiationModel {
  final String paymentCode;
  final String authority;
  final String redirectUrl;
  final int amountTomans;
  final int amountRials;
  final String gateway;
  final String idempotencyKey;
  final String message;

  PaymentInitiationModel({
    required this.paymentCode,
    required this.authority,
    required this.redirectUrl,
    required this.amountTomans,
    required this.amountRials,
    required this.gateway,
    required this.idempotencyKey,
    required this.message,
  });

  factory PaymentInitiationModel.fromJson(Map<String, dynamic> json) {
    return PaymentInitiationModel(
      paymentCode: json['paymentCode'] as String? ?? json['authority'] as String? ?? '',
      authority: json['authority'] as String? ?? json['paymentCode'] as String? ?? '',
      redirectUrl: json['redirectUrl'] as String? ?? '',
      amountTomans: (json['amountTomans'] as num?)?.toInt() ?? 0,
      amountRials: (json['amountRials'] as num?)?.toInt() ?? 0,
      gateway: json['gateway'] as String? ?? 'PayPing',
      idempotencyKey: json['idempotencyKey'] as String? ?? '',
      message: json['message'] as String? ?? '',
    );
  }
}

class PaymentVerificationModel {
  final bool isSuccess;
  final String trackingCode;
  final String? referenceId;
  final String? cardNumberMasked;
  final int paidAmountTomans;
  final String status;
  final String? invoiceStatus;
  final String message;

  PaymentVerificationModel({
    required this.isSuccess,
    required this.trackingCode,
    this.referenceId,
    this.cardNumberMasked,
    required this.paidAmountTomans,
    required this.status,
    this.invoiceStatus,
    required this.message,
  });

  factory PaymentVerificationModel.fromJson(Map<String, dynamic> json) {
    return PaymentVerificationModel(
      isSuccess: json['isSuccess'] as bool? ?? false,
      trackingCode: json['trackingCode'] as String? ?? '',
      referenceId: json['referenceId'] as String?,
      cardNumberMasked: json['cardNumberMasked'] as String?,
      paidAmountTomans: (json['paidAmountTomans'] as num?)?.toInt() ?? 0,
      status: json['status'] as String? ?? 'Verified',
      invoiceStatus: json['invoiceStatus'] as String?,
      message: json['message'] as String? ?? '',
    );
  }
}

class InvoiceModel {
  final String id;
  final String title;
  final String invoiceNumber;
  final String? studentPersonId;
  final String? billingAccountId;
  final int totalAmountTomans;
  final int paidAmountTomans;
  final int remainingAmountTomans;
  final String status;
  final String dueDate;
  final String? receiptImageUrl;
  final String? receiptFileName;
  final String? receiptUploadedAtJalali;
  final String? receiptTrackingNumber;

  InvoiceModel({
    required this.id,
    this.title = '',
    required this.invoiceNumber,
    this.studentPersonId,
    this.billingAccountId,
    required this.totalAmountTomans,
    required this.paidAmountTomans,
    required this.remainingAmountTomans,
    required this.status,
    required this.dueDate,
    this.receiptImageUrl,
    this.receiptFileName,
    this.receiptUploadedAtJalali,
    this.receiptTrackingNumber,
  });

  InvoiceModel copyWith({
    String? id,
    String? title,
    String? invoiceNumber,
    String? studentPersonId,
    String? billingAccountId,
    int? totalAmountTomans,
    int? paidAmountTomans,
    int? remainingAmountTomans,
    String? status,
    String? dueDate,
    String? receiptImageUrl,
    String? receiptFileName,
    String? receiptUploadedAtJalali,
    String? receiptTrackingNumber,
  }) {
    return InvoiceModel(
      id: id ?? this.id,
      title: title ?? this.title,
      invoiceNumber: invoiceNumber ?? this.invoiceNumber,
      studentPersonId: studentPersonId ?? this.studentPersonId,
      billingAccountId: billingAccountId ?? this.billingAccountId,
      totalAmountTomans: totalAmountTomans ?? this.totalAmountTomans,
      paidAmountTomans: paidAmountTomans ?? this.paidAmountTomans,
      remainingAmountTomans: remainingAmountTomans ?? this.remainingAmountTomans,
      status: status ?? this.status,
      dueDate: dueDate ?? this.dueDate,
      receiptImageUrl: receiptImageUrl ?? this.receiptImageUrl,
      receiptFileName: receiptFileName ?? this.receiptFileName,
      receiptUploadedAtJalali: receiptUploadedAtJalali ?? this.receiptUploadedAtJalali,
      receiptTrackingNumber: receiptTrackingNumber ?? this.receiptTrackingNumber,
    );
  }

  /// Phase 1: شکل پاسخ /api/v1/me/student/invoices و /api/v1/me/guardian/invoices.
  factory InvoiceModel.fromMeJson(Map<String, dynamic> json) {
    final due = json['dueDateUtc']?.toString() ?? '';
    return InvoiceModel(
      id: json['invoiceId']?.toString() ?? '',
      invoiceNumber: json['invoiceNumber'] as String? ?? '',
      studentPersonId: json['studentPersonId']?.toString(),
      billingAccountId: json['billingAccountId']?.toString(),
      totalAmountTomans: (json['totalTomans'] as num?)?.toInt() ?? 0,
      paidAmountTomans: (json['paidTomans'] as num?)?.toInt() ?? 0,
      remainingAmountTomans: (json['remainingTomans'] as num?)?.toInt() ?? 0,
      status: json['status'] as String? ?? '',
      dueDate: due.length >= 10 ? due.substring(0, 10) : due,
    );
  }

  factory InvoiceModel.fromJson(Map<String, dynamic> json) {
    return InvoiceModel(
      id: json['id']?.toString() ?? '',
      title: json['title'] as String? ?? '',
      invoiceNumber: json['invoiceNumber'] as String? ?? 'INV-100',
      studentPersonId: json['studentPersonId']?.toString(),
      billingAccountId: json['billingAccountId']?.toString(),
      totalAmountTomans: (json['totalAmountTomans'] as num?)?.toInt() ?? 0,
      paidAmountTomans: (json['paidAmountTomans'] as num?)?.toInt() ?? 0,
      remainingAmountTomans: (json['remainingAmountTomans'] as num?)?.toInt() ?? 0,
      status: json['status'] as String? ?? 'Pending',
      dueDate: json['dueDate'] as String? ?? '',
      receiptImageUrl: json['receiptImageUrl'] as String?,
      receiptFileName: json['receiptFileName'] as String?,
      receiptUploadedAtJalali: json['receiptUploadedAtJalali'] as String?,
      receiptTrackingNumber: json['receiptTrackingNumber'] as String?,
    );
  }
}

class WalletAccountStatementModel {
  final String ownerPersonId;
  final int balanceTomans;
  final int entriesCount;

  WalletAccountStatementModel({
    required this.ownerPersonId,
    required this.balanceTomans,
    required this.entriesCount,
  });

  factory WalletAccountStatementModel.fromJson(Map<String, dynamic> json) {
    return WalletAccountStatementModel(
      ownerPersonId: json['ownerPersonId']?.toString() ?? '',
      balanceTomans: (json['balanceTomans'] as num?)?.toInt() ?? 0,
      entriesCount: (json['entriesCount'] as num?)?.toInt() ?? 0,
    );
  }
}

class PaymentRepository {
  final ApiClient _apiClient;

  PaymentRepository(this._apiClient);

  static final List<InvoiceModel> defaultInvoices = const [];
  static final List<InvoiceModel> _mockInvoices = [];
  static List<InvoiceModel> get mockInvoices => _mockInvoices;

  static void resetForTesting() {
    _mockInvoices.clear();
  }

  static void seedForTesting({List<InvoiceModel>? invoices}) {
    resetForTesting();
    if (invoices != null) _mockInvoices.addAll(invoices);
  }

  /// دریافت لیست فاکتورهای واقعی از API
  Future<Result<List<InvoiceModel>>> getInvoices({String? studentPersonId}) async {
    if (_mockInvoices.isNotEmpty) {
      return Result.success(List.from(_mockInvoices));
    }
    try {
      final response = await _apiClient.get<List<InvoiceModel>>(
        ApiEndpoints.invoices,
        fromJson: (json) {
          if (json is List) {
            return json
                .map((e) => InvoiceModel.fromJson(e as Map<String, dynamic>))
                .toList();
          }
          return [];
        },
      );

      if (response.isSuccess) {
        return response;
      }
    } catch (_) {
      // حالت آفلاین / بدون ارتباط
    }

    return Result.success(const <InvoiceModel>[]);
  }

  /// Phase 1: فاکتورهای خود هنرجو (سرور هویت را از توکن می‌گیرد).
  Future<Result<List<InvoiceModel>>> getMyStudentInvoices() => _getMeInvoices(ApiEndpoints.meStudentInvoices);

  /// Phase 1: فاکتورهای فرزندان پیوندشده‌ای که ولی روی آن‌ها دسترسی مالی دارد.
  Future<Result<List<InvoiceModel>>> getMyGuardianInvoices() => _getMeInvoices(ApiEndpoints.meGuardianInvoices);

  Future<Result<List<InvoiceModel>>> _getMeInvoices(String endpoint) async {
    if (_mockInvoices.isNotEmpty) {
      return Result.success(List.from(_mockInvoices));
    }
    return _apiClient.get<List<InvoiceModel>>(
      endpoint,
      fromJson: (json) => json is List
          ? json.whereType<Map<String, dynamic>>().map(InvoiceModel.fromMeJson).toList()
          : <InvoiceModel>[],
    );
  }

  /// دریافت صورتحساب و مانده کیف پول اختصاصی از API
  ///
  /// AGENTS rule 11: a failed/unreachable call used to return `success(balance: 0)` — a fabricated statement that
  /// silently overwrote the real balance with a fake zero. Failures are failures now.
  Future<Result<WalletAccountStatementModel>> getWalletStatement(String ownerPersonId) {
    return _apiClient.get<WalletAccountStatementModel>(
      ApiEndpoints.accountStatement(ownerPersonId),
      fromJson: (json) =>
          WalletAccountStatementModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// فراخوانی متد آغاز تراکنش با درگاه PayPing v3
  /// کلید درگاه (ApiKey) به صورت امن از تنظیمات سرور (appsettings) واکشی می‌شود
  ///
  /// AGENTS rule 8: [idempotencyKey] is REQUIRED and must be stable for the whole logical attempt — the caller
  /// generates it once and reuses it on every retry. A key derived from the clock (the old fallback) gave every retry
  /// a fresh key, which turned a retry into a second real transaction.
  Future<Result<PaymentInitiationModel>> initiateOnlinePayment({
    required int amountTomans,
    required String idempotencyKey,
    String? invoiceId,
    String? payerMobile,
    String? description,
    String gateway = 'PayPing',
    String? callbackUrl,
    String? apiKey,
  }) async {
    final payload = {
      'amountTomans': amountTomans,
      'amountRials': amountTomans * 10,
      if (invoiceId != null) 'invoiceId': invoiceId,
      if (payerMobile != null) 'payerMobile': payerMobile,
      'description': description ?? 'پرداخت آنلاین از طریق درگاه پی‌پینگ',
      'gateway': gateway,
      if (callbackUrl != null) 'callbackUrl': callbackUrl,
      if (apiKey != null && apiKey.isNotEmpty) 'apiKey': apiKey,
      'idempotencyKey': idempotencyKey,
    };

    try {
      final response = await _apiClient.postWithHeaders<PaymentInitiationModel>(
        ApiEndpoints.initiatePayment,
        data: payload,
        headers: {'Idempotency-Key': idempotencyKey},
        fromJson: (json) => PaymentInitiationModel.fromJson(json as Map<String, dynamic>),
      );

      // Phase 4: a failed request is a failed request — never a locally simulated "initiated" payment.
      return response;
    } catch (_) {
      return Result.failure(const AppError(code: 'network.timeout', message: 'network.timeout'));
    }
  }

  /// تایید نهایی و وریفای تراکنش درگاه PayPing v3
  /// کلید درگاه به صورت پیش‌فرض از تنظیمات سمت سرور (appsettings) خوانده می‌شود
  ///
  /// AGENTS rule 8: [idempotencyKey] is REQUIRED and stable per verification attempt (the server replays the stored
  /// answer for the same key instead of settling twice).
  Future<Result<PaymentVerificationModel>> verifyOnlinePayment({
    required String paymentCode,
    required String refId,
    required int amountTomans,
    required String idempotencyKey,
    String? apiKey,
  }) async {
    final payload = {
      'paymentCode': paymentCode,
      'refId': refId,
      'amountTomans': amountTomans,
      'amountRials': amountTomans * 10,
      if (apiKey != null && apiKey.isNotEmpty) 'apiKey': apiKey,
      'idempotencyKey': idempotencyKey,
    };

    try {
      final response = await _apiClient.postWithHeaders<PaymentVerificationModel>(
        ApiEndpoints.verifyPayment,
        data: payload,
        headers: {'Idempotency-Key': idempotencyKey},
        fromJson: (json) => PaymentVerificationModel.fromJson(json as Map<String, dynamic>),
      );

      // Phase 4: only the server decides that a payment succeeded; failures are returned as failures.
      return response;
    } catch (_) {
      return Result.failure(const AppError(code: 'network.timeout', message: 'network.timeout'));
    }
  }

  /// ثبت فیش واریز / رسید پرداخت دستی برای فاکتور
  Future<Result<Map<String, dynamic>>> submitManualReceipt({
    required String invoiceId,
    required String trackingNumber,
    required String receiptAttachmentPath,
    String? billingAccountId,
    String? studentPersonId,
    int? amountRials,
    String method = 'BankTransfer',
    String? cardLast4Digits,
    String? notes,
  }) async {
    final payload = {
      'invoiceId': invoiceId,
      if (billingAccountId != null && billingAccountId.isNotEmpty)
        'billingAccountId': billingAccountId,
      if (studentPersonId != null && studentPersonId.isNotEmpty)
        'studentPersonId': studentPersonId,
      if (amountRials != null && amountRials > 0)
        'amountRials': amountRials,
      'method': method,
      'trackingNumber': trackingNumber,
      'paidAtUtc': DateTime.now().toUtc().toIso8601String(),
      if (cardLast4Digits != null && cardLast4Digits.isNotEmpty)
        'cardLast4Digits': cardLast4Digits,
      'receiptAttachmentPath': receiptAttachmentPath,
      if (notes != null && notes.isNotEmpty) 'notes': notes,
    };

    try {
      final response = await _apiClient.post<Map<String, dynamic>>(
        ApiEndpoints.manualReceipts,
        data: payload,
        fromJson: (json) => json is Map<String, dynamic> ? json : <String, dynamic>{},
      );
      return response;
    } catch (e) {
      return Result.failure(
        AppError(code: 'receipt_submit_failed', message: e.toString()),
      );
    }
  }
}
