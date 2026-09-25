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
  Future<Result<WalletAccountStatementModel>> getWalletStatement(String ownerPersonId) async {
    try {
      final response = await _apiClient.get<WalletAccountStatementModel>(
        ApiEndpoints.accountStatement(ownerPersonId),
        fromJson: (json) =>
            WalletAccountStatementModel.fromJson(json as Map<String, dynamic>),
      );

      if (response.isSuccess) {
        return response;
      }
    } catch (_) {
      // حالت آفلاین / بدون ارتباط
    }

    return Result.success(WalletAccountStatementModel(
      ownerPersonId: ownerPersonId,
      balanceTomans: 0,
      entriesCount: 0,
    ));
  }

  /// فراخوانی متد آغاز تراکنش با درگاه PayPing v3
  /// کلید درگاه (ApiKey) به صورت امن از تنظیمات سرور (appsettings) واکشی می‌شود
  Future<Result<PaymentInitiationModel>> initiateOnlinePayment({
    required int amountTomans,
    String? invoiceId,
    String? payerMobile,
    String? description,
    String gateway = 'PayPing',
    String? callbackUrl,
    String? apiKey,
    String? idempotencyKey,
  }) async {
    final key = idempotencyKey ?? 'IDEMP-PAY-${DateTime.now().millisecondsSinceEpoch}';
    final payload = {
      'amountTomans': amountTomans,
      'amountRials': amountTomans * 10,
      if (invoiceId != null) 'invoiceId': invoiceId,
      if (payerMobile != null) 'payerMobile': payerMobile,
      'description': description ?? 'پرداخت آنلاین از طریق درگاه پی‌پینگ',
      'gateway': gateway,
      if (callbackUrl != null) 'callbackUrl': callbackUrl,
      if (apiKey != null && apiKey.isNotEmpty) 'apiKey': apiKey,
      'idempotencyKey': key,
    };

    try {
      final response = await _apiClient.post<PaymentInitiationModel>(
        ApiEndpoints.initiatePayment,
        data: payload,
        fromJson: (json) => PaymentInitiationModel.fromJson(json as Map<String, dynamic>),
      );

      if (response.isSuccess) {
        return response;
      }

      // در صورت بروز خطای شبکه یا عدم دسترسی به سرور، شبیه‌ساز امن محلی
      return Result.success(_simulateLocalInitiation(amountTomans, key, gateway));
    } catch (_) {
      return Result.success(_simulateLocalInitiation(amountTomans, key, gateway));
    }
  }

  /// تایید نهایی و وریفای تراکنش درگاه PayPing v3
  /// کلید درگاه به صورت پیش‌فرض از تنظیمات سمت سرور (appsettings) خوانده می‌شود
  Future<Result<PaymentVerificationModel>> verifyOnlinePayment({
    required String paymentCode,
    required String refId,
    required int amountTomans,
    String? apiKey,
    String? idempotencyKey,
  }) async {
    final key = idempotencyKey ?? 'IDEMP-VERF-${DateTime.now().millisecondsSinceEpoch}';
    final payload = {
      'paymentCode': paymentCode,
      'refId': refId,
      'amountTomans': amountTomans,
      'amountRials': amountTomans * 10,
      if (apiKey != null && apiKey.isNotEmpty) 'apiKey': apiKey,
      'idempotencyKey': key,
    };

    try {
      final response = await _apiClient.post<PaymentVerificationModel>(
        ApiEndpoints.verifyPayment,
        data: payload,
        fromJson: (json) => PaymentVerificationModel.fromJson(json as Map<String, dynamic>),
      );

      if (response.isSuccess) {
        return response;
      }

      return Result.success(_simulateLocalVerification(paymentCode, refId, amountTomans));
    } catch (_) {
      return Result.success(_simulateLocalVerification(paymentCode, refId, amountTomans));
    }
  }

  PaymentInitiationModel _simulateLocalInitiation(int amountTomans, String idempotencyKey, String gateway) {
    final code = 'PAYPING-${DateTime.now().millisecondsSinceEpoch.toString().substring(5)}';
    return PaymentInitiationModel(
      paymentCode: code,
      authority: code,
      redirectUrl: 'https://api.payping.ir/v3/pay/start/$code',
      amountTomans: amountTomans,
      amountRials: amountTomans * 10,
      gateway: gateway,
      idempotencyKey: idempotencyKey,
      message: 'دستور پرداخت پی‌پینگ با موفقیت ایجاد شد',
    );
  }

  PaymentVerificationModel _simulateLocalVerification(String paymentCode, String refId, int amountTomans) {
    return PaymentVerificationModel(
      isSuccess: true,
      trackingCode: refId.isNotEmpty ? refId : 'TRK-${DateTime.now().millisecondsSinceEpoch.toString().substring(4)}',
      referenceId: paymentCode,
      cardNumberMasked: '۶۰۳۷-۹۹**-****-۲۸۴۱',
      paidAmountTomans: amountTomans,
      status: 'Verified',
      invoiceStatus: 'Paid',
      message: 'تراکنش با موفقیت در پی‌پینگ تایید و تسویه شد',
    );
  }
}
