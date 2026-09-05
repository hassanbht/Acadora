import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/discounts_repository.dart';

class DiscountsState {
  final List<DiscountCouponModel> discounts;
  final bool isLoading;
  final String? searchQuery;

  const DiscountsState({
    required this.discounts,
    this.isLoading = false,
    this.searchQuery,
  });

  DiscountsState copyWith({
    List<DiscountCouponModel>? discounts,
    bool? isLoading,
    String? searchQuery,
  }) {
    return DiscountsState(
      discounts: discounts ?? this.discounts,
      isLoading: isLoading ?? this.isLoading,
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }
}

class DiscountsController extends StateNotifier<DiscountsState> {
  final DiscountsRepository _repository;

  DiscountsController(this._repository)
      : super(DiscountsState(discounts: _repository.discounts)) {
    _repository.addListener(_onRepoChanged);
  }

  void _onRepoChanged() {
    state = state.copyWith(discounts: _repository.discounts);
  }

  @override
  void dispose() {
    _repository.removeListener(_onRepoChanged);
    super.dispose();
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query.trim());
  }

  DiscountCouponModel? findActiveCoupon(String code) {
    return _repository.findActiveCoupon(code);
  }

  void addDiscount({
    required String code,
    required String title,
    required String discountType,
    required double value,
    int? maxDiscountTomans,
    int? minTuitionTomans,
    String? expiresAtJalali,
    bool isActive = true,
    String? applicableCourseId,
    String? description,
  }) {
    final newDiscount = DiscountCouponModel(
      id: 'dsc-${DateTime.now().millisecondsSinceEpoch}',
      code: code.trim().toUpperCase(),
      title: title.trim(),
      discountType: discountType,
      value: value,
      maxDiscountTomans: maxDiscountTomans,
      minTuitionTomans: minTuitionTomans,
      expiresAtJalali: expiresAtJalali?.trim(),
      isActive: isActive,
      applicableCourseId: applicableCourseId,
      description: description?.trim(),
    );
    _repository.addDiscount(newDiscount);
  }

  void updateDiscount(DiscountCouponModel updated) {
    _repository.updateDiscount(updated);
  }

  void deleteDiscount(String id) {
    _repository.deleteDiscount(id);
  }

  void toggleStatus(String id) {
    _repository.toggleStatus(id);
  }
}

final discountsControllerProvider =
    StateNotifierProvider<DiscountsController, DiscountsState>((ref) {
  final repository = ref.watch(discountsRepositoryProvider);
  return DiscountsController(repository);
});
