import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/gamification_repository.dart';
import '../../../core/result.dart';
import '../../auth/application/auth_controller.dart';

class GamificationState {
  final bool isLoading;
  final StudentGamificationProfileModel? profile;
  final String? errorMessage;
  final bool isPurchaseSuccess;

  const GamificationState({
    this.isLoading = false,
    this.profile,
    this.errorMessage,
    this.isPurchaseSuccess = false,
  });

  GamificationState copyWith({
    bool? isLoading,
    StudentGamificationProfileModel? profile,
    String? errorMessage,
    bool? isPurchaseSuccess,
  }) {
    return GamificationState(
      isLoading: isLoading ?? this.isLoading,
      profile: profile ?? this.profile,
      errorMessage: errorMessage,
      isPurchaseSuccess: isPurchaseSuccess ?? this.isPurchaseSuccess,
    );
  }
}

final gamificationControllerProvider =
    StateNotifierProvider<GamificationController, GamificationState>((ref) {
  final repository = ref.watch(gamificationRepositoryProvider);
  return GamificationController(repository);
});

class GamificationController extends StateNotifier<GamificationState> {
  final GamificationRepository _repository;

  GamificationController(this._repository) : super(const GamificationState()) {
    loadProfile();
  }

  Future<void> loadProfile() async {
    state = state.copyWith(isLoading: true);
    final result = await _repository.getProfile('std-101');
    if (result.isSuccess) {
      state = state.copyWith(isLoading: false, profile: result.value);
    } else {
      state = state.copyWith(isLoading: false, errorMessage: result.error.message);
    }
  }

  Future<Result<bool>> purchaseItem(String itemId) async {
    if (state.profile == null) {
      return Result.failure(AppError(code: 'no_profile', message: 'پروفایل یافت نشد'));
    }

    final item = state.profile!.storeItems.firstWhere(
      (i) => i.itemId == itemId,
      orElse: () => throw Exception('Item not found'),
    );

    if (state.profile!.totalSkillCoins < item.requiredCoins) {
      return Result.failure(AppError(code: 'insufficient_coins', message: 'تعداد سکه‌های مهارتی شما کافی نیست'));
    }

    final result = await _repository.purchaseRewardItem(state.profile!.studentId, itemId);

    if (result.isSuccess) {
      final updatedProfile = StudentGamificationProfileModel(
        studentId: state.profile!.studentId,
        studentName: state.profile!.studentName,
        currentLevel: state.profile!.currentLevel,
        levelTitle: state.profile!.levelTitle,
        totalSkillCoins: state.profile!.totalSkillCoins - item.requiredCoins,
        currentXp: state.profile!.currentXp,
        nextLevelXp: state.profile!.nextLevelXp,
        badges: state.profile!.badges,
        storeItems: state.profile!.storeItems,
      );

      state = state.copyWith(profile: updatedProfile, isPurchaseSuccess: true);
    }

    return result;
  }
}
