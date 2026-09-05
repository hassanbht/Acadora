import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/jalali_utils.dart';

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

  DiscountsRepository._internal() {
    _initDefaultDiscounts();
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

  void addDiscount(DiscountCouponModel discount) {
    _discounts.insert(0, discount);
    notifyListeners();
  }

  void updateDiscount(DiscountCouponModel updated) {
    final index = _discounts.indexWhere((d) => d.id == updated.id);
    if (index != -1) {
      _discounts[index] = updated;
      notifyListeners();
    }
  }

  void deleteDiscount(String id) {
    _discounts.removeWhere((d) => d.id == id);
    notifyListeners();
  }

  void toggleStatus(String id) {
    final index = _discounts.indexWhere((d) => d.id == id);
    if (index != -1) {
      final current = _discounts[index];
      _discounts[index] = current.copyWith(isActive: !current.isActive);
      notifyListeners();
    }
  }
}

final discountsRepositoryProvider = ChangeNotifierProvider<DiscountsRepository>((ref) {
  return DiscountsRepository.instance;
});
