import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/result.dart';
import '../data/discounts_repository.dart';

class DiscountsState {
  final List<DiscountCouponModel> discounts;
  final bool isLoading;
  final String? searchQuery;

  /// Phase 6: last failed server read (null when [discounts] is the server's list).
  final String? loadError;

  const DiscountsState({
    required this.discounts,
    this.isLoading = false,
    this.searchQuery,
    this.loadError,
  });

  DiscountsState copyWith({
    List<DiscountCouponModel>? discounts,
    bool? isLoading,
    String? searchQuery,
    String? Function()? loadError,
  }) {
    return DiscountsState(
      discounts: discounts ?? this.discounts,
      isLoading: isLoading ?? this.isLoading,
      searchQuery: searchQuery ?? this.searchQuery,
      loadError: loadError != null ? loadError() : this.loadError,
    );
  }
}

class DiscountsController extends StateNotifier<DiscountsState> {
  final DiscountsRepository _repository;

  DiscountsController(this._repository)
      : super(DiscountsState(
            discounts: _repository.discounts,
            loadError: _repository.loadError)) {
    _repository.addListener(_onRepoChanged);
  }

  void _onRepoChanged() {
    state = state.copyWith(
        discounts: _repository.discounts,
        loadError: () => _repository.loadError);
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

  /// Phase 6: server-authoritative — no client id is invented; the caller must check the result
  /// before telling the user the coupon was created.
  Future<Result<DiscountCouponModel>> addDiscount({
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
      id: '',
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
    return _repository.addDiscount(newDiscount);
  }

  Future<Result<DiscountCouponModel>> updateDiscount(DiscountCouponModel updated) {
    return _repository.updateDiscount(updated);
  }

  Future<Result<bool>> deleteDiscount(String id) {
    return _repository.deleteDiscount(id);
  }

  Future<Result<bool>> toggleStatus(String id) {
    return _repository.toggleStatus(id);
  }
}

final discountsControllerProvider =
    StateNotifierProvider<DiscountsController, DiscountsState>((ref) {
  final repository = ref.watch(discountsRepositoryProvider);
  return DiscountsController(repository);
});
