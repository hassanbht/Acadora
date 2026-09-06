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
    _initDefaultDiscounts();
    fetchDiscounts();
  }

  factory DiscountsRepository([ApiClient? apiClient]) {
    if (apiClient != null) {
      return DiscountsRepository._internal(apiClient);
    }
    return instance;
  }

  final List<DiscountCouponModel> _discounts = [];

  List<DiscountCouponModel> get discounts => List.unmodifiable(_discounts);

  void _initDefaultDiscounts() {
    _discounts.addAll([
      const DiscountCouponModel(
        id: 'dsc-sibava',
        code: 'SIBAVA',
        title: 'تخفیف جشنواره سیب',
        discountType: 'fixed',
        value: 300000,
        description: 'تخفیف ۳۰۰,۰۰۰ تومانی جشنواره هنر سیب',
        expiresAtJalali: '۱۴۰۵/۱۲/۲۹',
      ),
      const DiscountCouponModel(
        id: 'dsc-01',
        code: 'WELCOME300',
        title: 'تخفیف خوش‌آمدگویی ثبت‌نام اولیه',
        discountType: 'fixed',
        value: 300000,
        description: 'تخفیف ویژه اولین ثبت‌نام هنرجویان جدید',
        expiresAtJalali: '۱۴۰۵/۱۲/۲۹',
      ),
      const DiscountCouponModel(
        id: 'dsc-02',
        code: 'NOROOZ',
        title: 'جشنواره عیدانه نوروز',
        discountType: 'percentage',
        value: 20,
        maxDiscountTomans: 1000000,
        description: '۲۰٪ تخفیف کلیه دوره‌ها به مناسبت سال نو',
        expiresAtJalali: '۱۴۰۵/۰۱/۳۱',
      ),
      const DiscountCouponModel(
        id: 'dsc-03',
        code: 'FAMILY10',
        title: 'تخفیف ثبت‌نام همزمان خانوادگی',
        discountType: 'percentage',
        value: 10,
        description: '۱۰٪ تخفیف ثبت‌نام چند عضو از یک خانواده',
      ),
      const DiscountCouponModel(
        id: 'dsc-04',
        code: 'SIBLING15',
        title: 'تخفیف خواهر و برادری',
        discountType: 'percentage',
        value: 15,
        description: '۱۵٪ تخفیف ثبت‌نام فرزند دوم به بعد',
      ),
      const DiscountCouponModel(
        id: 'dsc-05',
        code: 'STAFF10',
        title: 'تخفیف پرسنلی و همکاران',
        discountType: 'percentage',
        value: 10,
        description: '۱۰٪ تخفیف ویژه پرسنل و اساتید آموزشگاه',
      ),
    ]);
  }

  Future<void> fetchDiscounts() async {
    if (_apiClient == null) return;
    try {
      final res = await _apiClient.get<List<DiscountCouponModel>>(
        ApiEndpoints.coupons,
        fromJson: (json) {
          if (json is List) {
            return json
                .map((e) => DiscountCouponModel.fromJson(e as Map<String, dynamic>))
                .toList();
          }
          return [];
        },
      );
      if (res.isSuccess && res.value.isNotEmpty) {
        _discounts.clear();
        _discounts.addAll(res.value);
        notifyListeners();
      }
    } catch (_) {}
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

  Future<Result<Map<String, dynamic>>> validateCouponOnline(
      String code, int tuitionAmountTomans) async {
    if (_apiClient != null) {
      try {
        final res = await _apiClient.post<Map<String, dynamic>>(
          ApiEndpoints.validateCoupon,
          data: {
            'code': code.trim().toUpperCase(),
            'tuitionAmountTomans': tuitionAmountTomans,
          },
          fromJson: (json) => json is Map<String, dynamic> ? json : {},
        );
        if (res.isSuccess) {
          return res;
        }
      } catch (_) {}
    }

    // Fallback locally
    final coupon = findActiveCoupon(code);
    if (coupon == null) {
      return Result.failure(const AppError(
          code: 'coupon.invalid', message: 'کد تخفیف معتبر نمی‌باشد'));
    }

    final discountAmount = coupon.calculateDiscount(tuitionAmountTomans);
    return Result.success({
      'isValid': true,
      'couponId': coupon.id,
      'code': coupon.code,
      'title': coupon.title,
      'discountTomans': discountAmount,
      'payableTomans': tuitionAmountTomans - discountAmount,
      'message': 'کد تخفیف با موفقیت اعمال شد',
    });
  }

  Future<void> addDiscount(DiscountCouponModel discount) async {
    _discounts.insert(0, discount);
    notifyListeners();

    if (_apiClient != null) {
      try {
        await _apiClient.post<Map<String, dynamic>>(
          ApiEndpoints.coupons,
          data: discount.toJson(),
          fromJson: (json) => json is Map<String, dynamic> ? json : {},
        );
      } catch (_) {}
    }
  }

  void updateDiscount(DiscountCouponModel updated) {
    final index = _discounts.indexWhere((d) => d.id == updated.id);
    if (index != -1) {
      _discounts[index] = updated;
      notifyListeners();
    }
  }

  Future<void> deleteDiscount(String id) async {
    _discounts.removeWhere((d) => d.id == id);
    notifyListeners();

    if (_apiClient != null) {
      try {
        await _apiClient.delete<bool>(
          ApiEndpoints.couponDetail(id),
          fromJson: (_) => true,
        );
      } catch (_) {}
    }
  }

  Future<void> toggleStatus(String id) async {
    final index = _discounts.indexWhere((d) => d.id == id);
    if (index != -1) {
      final current = _discounts[index];
      _discounts[index] = current.copyWith(isActive: !current.isActive);
      notifyListeners();

      if (_apiClient != null) {
        try {
          await _apiClient.put<bool>(
            ApiEndpoints.toggleCouponActive(id),
            fromJson: (_) => true,
          );
        } catch (_) {}
      }
    }
  }
}

final discountsRepositoryProvider =
    ChangeNotifierProvider<DiscountsRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return DiscountsRepository(apiClient);
});
