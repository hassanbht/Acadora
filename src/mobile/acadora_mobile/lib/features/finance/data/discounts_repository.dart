import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/jalali_utils.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';

class DiscountCouponModel {
  final String id;
  final String code;
  final String title;
  final String discountType; // 'percentage' or 'fixed'
  final double value; // percentage (e.g. 20) or fixed amount in Tomans (e.g. 300000)
  final int? maxDiscountTomans;
  final int? minTuitionTomans;
  final String? expiresAtJalali;
  final bool isActive;
  final String? applicableCourseId;
  final String? description;

  const DiscountCouponModel({
    required this.id,
    required this.code,
    required this.title,
    required this.discountType,
    required this.value,
    this.maxDiscountTomans,
    this.minTuitionTomans,
    this.expiresAtJalali,
    this.isActive = true,
    this.applicableCourseId,
    this.description,
  });

  factory DiscountCouponModel.fromJson(Map<String, dynamic> json) {
    final typeStr = json['discountType']?.toString().toLowerCase() ?? 'fixed';
    final isPercent = typeStr == 'percentage' || typeStr == '1';

    double parsedValue = 0;
    if (json['value'] is num) {
      parsedValue = (json['value'] as num).toDouble();
    }

    return DiscountCouponModel(
      id: json['id']?.toString() ?? '',
      code: json['code']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      discountType: isPercent ? 'percentage' : 'fixed',
      value: parsedValue,
      maxDiscountTomans: (json['maxDiscountTomans'] as num?)?.toInt(),
      minTuitionTomans: (json['minInvoiceAmountTomans'] as num?)?.toInt() ??
          (json['minTuitionTomans'] as num?)?.toInt(),
      isActive: json['isActive'] == null ? true : json['isActive'] == true,
      description: json['description']?.toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'code': code,
        'title': title,
        'discountType': discountType == 'percentage' ? 'Percentage' : 'Fixed',
        'value': value,
        'maxDiscountTomans': maxDiscountTomans,
        'minTuitionTomans': minTuitionTomans,
        'description': description,
      };

  int calculateDiscount(int tuitionFee) {
    if (!isActive) return 0;
    if (minTuitionTomans != null && tuitionFee < minTuitionTomans!) return 0;

    int discount;
    if (discountType == 'percentage') {
      discount = (tuitionFee * (value / 100)).round();
      if (maxDiscountTomans != null && discount > maxDiscountTomans!) {
        discount = maxDiscountTomans!;
      }
    } else {
      discount = value.round();
    }
    return discount.clamp(0, tuitionFee);
  }

  bool get isPercentage => discountType == 'percentage';

  String get formattedValue {
    if (discountType == 'percentage') {
      return '${JalaliUtils.toPersianDigits(value.toInt().toString())}٪';
    }
    return '${JalaliUtils.toPersianDigits(value.toInt().toString())} تومان';
  }

  DiscountCouponModel copyWith({
    String? id,
    String? code,
    String? title,
    String? discountType,
    double? value,
    int? maxDiscountTomans,
    int? minTuitionTomans,
    String? expiresAtJalali,
    bool? isActive,
    String? applicableCourseId,
    String? description,
  }) {
    return DiscountCouponModel(
      id: id ?? this.id,
      code: code ?? this.code,
      title: title ?? this.title,
      discountType: discountType ?? this.discountType,
      value: value ?? this.value,
      maxDiscountTomans: maxDiscountTomans ?? this.maxDiscountTomans,
      minTuitionTomans: minTuitionTomans ?? this.minTuitionTomans,
      expiresAtJalali: expiresAtJalali ?? this.expiresAtJalali,
      isActive: isActive ?? this.isActive,
      applicableCourseId: applicableCourseId ?? this.applicableCourseId,
      description: description ?? this.description,
    );
  }
}

class DiscountsRepository extends ChangeNotifier {
  static final DiscountsRepository instance = DiscountsRepository._internal();
  final ApiClient? _apiClient;

  DiscountsRepository._internal([this._apiClient]) {
    fetchDiscounts();
  }

  factory DiscountsRepository([ApiClient? apiClient]) {
    if (apiClient != null) {
      return DiscountsRepository._internal(apiClient);
    }
    return instance;
  }

  static final List<DiscountCouponModel> _discounts = [];

  List<DiscountCouponModel> get discounts => List.unmodifiable(_discounts);

  static void resetForTesting() {
    _discounts.clear();
  }

  static void seedForTesting(List<DiscountCouponModel> coupons) {
    _discounts.clear();
    _discounts.addAll(coupons);
  }

  void reset() => resetForTesting();
  void seed(List<DiscountCouponModel> coupons) => seedForTesting(coupons);

  String? _loadError;

  /// Phase 6: last server read error (null when the list is the server's).
  String? get loadError => _loadError;

  static const AppError _noServer = AppError(
      code: 'feature.unavailable',
      message: 'Discount repository has no server connection');

  /// Phase 6: the list always mirrors the server. A failed read is surfaced through [loadError]
  /// instead of silently keeping (or faking) a list.
  Future<Result<List<DiscountCouponModel>>> fetchDiscounts() async {
    final api = _apiClient;
    if (api == null) return Result.failure(_noServer);
    final res = await api.get<List<DiscountCouponModel>>(
      ApiEndpoints.coupons,
      fromJson: (json) {
        if (json is List) {
          return json
              .whereType<Map<String, dynamic>>()
              .map(DiscountCouponModel.fromJson)
              .toList();
        }
        return <DiscountCouponModel>[];
      },
    );
    if (res.isSuccess) {
      _discounts
        ..clear()
        ..addAll(res.value);
      _loadError = null;
    } else {
      _loadError = res.error.message;
    }
    notifyListeners();
    return res;
  }

  DiscountCouponModel? findByCode(String code) {
    final normalized = code.trim().toUpperCase();
    try {
      return _discounts.firstWhere(
        (d) => d.code.toUpperCase() == normalized,
      );
    } catch (_) {
      return null;
    }
  }

  DiscountCouponModel? findActiveCoupon(String code) {
    final coupon = findByCode(code);
    if (coupon != null && coupon.isActive) {
      return coupon;
    }
    return null;
  }

  /// Phase 6: the server is the only authority for coupon validity and discount amount; a server
  /// rejection or an unreachable server is returned as failure, never replaced by a local calculation.
  Future<Result<Map<String, dynamic>>> validateCouponOnline(
      String code, int tuitionAmountTomans) async {
    final api = _apiClient;
    if (api == null) return Result.failure(_noServer);
    return api.post<Map<String, dynamic>>(
      ApiEndpoints.validateCoupon,
      data: {
        'code': code.trim().toUpperCase(),
        'tuitionAmountTomans': tuitionAmountTomans,
      },
      fromJson: (json) => json is Map<String, dynamic> ? json : <String, dynamic>{},
    );
  }

  /// Phase 6: server-authoritative create — the coupon enters the list only with the server's id.
  Future<Result<DiscountCouponModel>> addDiscount(DiscountCouponModel discount) async {
    final api = _apiClient;
    if (api == null) return Result.failure(_noServer);
    final res = await api.post<DiscountCouponModel>(
      ApiEndpoints.coupons,
      data: discount.toJson(),
      fromJson: (json) =>
          DiscountCouponModel.fromJson(json as Map<String, dynamic>),
    );
    if (res.isFailure) return res;
    if (res.value.id.isEmpty) {
      return Result.failure(const AppError(
          code: 'server_error', message: 'Server returned a coupon without id'));
    }
    _discounts.insert(0, res.value);
    notifyListeners();
    return res;
  }

  /// Phase 6: the backend has no coupon edit endpoint (only create / toggle-active / delete), so an
  /// edit is never applied locally.
  Future<Result<DiscountCouponModel>> updateDiscount(DiscountCouponModel updated) async {
    return Result.failure(const AppError(
        code: 'feature.unavailable',
        message: 'Coupon edit endpoint does not exist on the server'));
  }

  /// Phase 6: removed from the list only after the server confirmed the delete.
  Future<Result<bool>> deleteDiscount(String id) async {
    final api = _apiClient;
    if (api == null) return Result.failure(_noServer);
    final res = await api.delete<bool>(
      ApiEndpoints.couponDetail(id),
      fromJson: (_) => true,
    );
    if (res.isFailure) return res;
    _discounts.removeWhere((d) => d.id == id);
    notifyListeners();
    return res;
  }

  /// Phase 6: the new active flag is the one returned by the server.
  Future<Result<bool>> toggleStatus(String id) async {
    final api = _apiClient;
    if (api == null) return Result.failure(_noServer);
    final index = _discounts.indexWhere((d) => d.id == id);
    if (index == -1) {
      return Result.failure(
          const AppError(code: 'not_found', message: 'Coupon not found'));
    }
    final expected = !_discounts[index].isActive;
    final res = await api.put<bool>(
      ApiEndpoints.toggleCouponActive(id),
      fromJson: (json) => json is Map && json['isActive'] is bool
          ? json['isActive'] as bool
          : expected,
    );
    if (res.isFailure) return res;
    final i = _discounts.indexWhere((d) => d.id == id);
    if (i != -1) {
      _discounts[i] = _discounts[i].copyWith(isActive: res.value);
      notifyListeners();
    }
    return res;
  }
}

final discountsRepositoryProvider =
    ChangeNotifierProvider<DiscountsRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return DiscountsRepository(apiClient);
});
