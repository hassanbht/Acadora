import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/equipment_repository.dart';
import '../../../core/result.dart';

class EquipmentState {
  final List<AssetModel> assets;
  final String selectedCategory;
  final String searchQuery;
  final bool isLoading;
  final bool isLoanSuccess;
  final bool isReturnSuccess;
  final String? errorMessage;

  const EquipmentState({
    this.assets = const [],
    this.selectedCategory = 'همه',
    this.searchQuery = '',
    this.isLoading = false,
    this.isLoanSuccess = false,
    this.isReturnSuccess = false,
    this.errorMessage,
  });

  EquipmentState copyWith({
    List<AssetModel>? assets,
    String? selectedCategory,
    String? searchQuery,
    bool? isLoading,
    bool? isLoanSuccess,
    bool? isReturnSuccess,
    String? errorMessage,
  }) {
    return EquipmentState(
      assets: assets ?? this.assets,
      selectedCategory: selectedCategory ?? this.selectedCategory,
      searchQuery: searchQuery ?? this.searchQuery,
      isLoading: isLoading ?? this.isLoading,
      isLoanSuccess: isLoanSuccess ?? this.isLoanSuccess,
      isReturnSuccess: isReturnSuccess ?? this.isReturnSuccess,
      errorMessage: errorMessage,
    );
  }
}

final equipmentControllerProvider = StateNotifierProvider<EquipmentController, EquipmentState>((ref) {
  final repository = ref.watch(equipmentRepositoryProvider);
  return EquipmentController(repository);
});

class EquipmentController extends StateNotifier<EquipmentState> {
  final EquipmentRepository _repository;

  EquipmentController(this._repository) : super(const EquipmentState()) {
    loadAssets();
  }

  Future<void> loadAssets() async {
    state = state.copyWith(isLoading: true);
    final result = await _repository.getAssets();
    if (result.isSuccess) {
      state = state.copyWith(
        isLoading: false,
        assets: result.value,
      );
    }
  }

  void setCategory(String category) {
    state = state.copyWith(selectedCategory: category);
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  Future<Result<AssetModel>> loanAsset({
    required String assetId,
    required String borrowerName,
    required String borrowerType,
    required String dueDateJalali,
    String? depositNotes,
  }) async {
    final result = await _repository.borrowAsset(
      assetId: assetId,
      borrowerName: borrowerName,
      borrowerType: borrowerType,
      dueDateJalali: dueDateJalali,
      depositNotes: depositNotes,
    );

    if (result.isSuccess) {
      final updated = state.assets.map((a) {
        if (a.assetId == assetId) {
          return a.copyWith(
            status: 'loaned',
            currentBorrowerName: borrowerName,
            borrowedJalaliDate: 'امروز',
            dueJalaliDate: dueDateJalali,
          );
        }
        return a;
      }).toList();

      state = state.copyWith(
        isLoanSuccess: true,
        assets: updated,
      );
      return result;
    } else {
      state = state.copyWith(errorMessage: result.error.message);
      return result;
    }
  }

  Future<Result<AssetModel>> createAsset({
    required String assetName,
    required String category,
    required String serialNumber,
    required String condition,
    required String location,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);

    final result = await _repository.createAsset(
      assetName: assetName,
      category: category,
      serialNumber: serialNumber,
      condition: condition,
      location: location,
    );

    if (result.isSuccess) {
      final updatedList = [result.value, ...state.assets];
      state = state.copyWith(isLoading: false, assets: updatedList);
      return Result.success(result.value);
    } else {
      state = state.copyWith(isLoading: false, errorMessage: result.error.message);
      return Result.failure(result.error);
    }
  }

  Future<Result<AssetModel>> updateAsset({
    required String assetId,
    required String assetName,
    required String category,
    required String serialNumber,
    required String condition,
    required String location,
    required String status,
    String? currentBorrowerName,
    String? borrowedJalaliDate,
    String? dueJalaliDate,
  }) async {
    state = state.copyWith(isLoading: true, errorMessage: null);

    final result = await _repository.updateAsset(
      assetId: assetId,
      assetName: assetName,
      category: category,
      serialNumber: serialNumber,
      condition: condition,
      location: location,
      status: status,
      currentBorrowerName: currentBorrowerName,
      borrowedJalaliDate: borrowedJalaliDate,
      dueJalaliDate: dueJalaliDate,
    );

    if (result.isSuccess) {
      final updatedList = state.assets.map((a) {
        if (a.assetId == assetId) {
          return result.value;
        }
        return a;
      }).toList();
      state = state.copyWith(isLoading: false, assets: updatedList);
      return Result.success(result.value);
    } else {
      state = state.copyWith(isLoading: false, errorMessage: result.error.message);
      return Result.failure(result.error);
    }
  }

  Future<Result<bool>> deleteAsset(String assetId) async {
    state = state.copyWith(isLoading: true, errorMessage: null);

    final result = await _repository.deleteAsset(assetId);

    if (result.isSuccess) {
      final updatedList = state.assets.where((a) => a.assetId != assetId).toList();
      state = state.copyWith(isLoading: false, assets: updatedList);
      return Result.success(true);
    } else {
      state = state.copyWith(isLoading: false, errorMessage: result.error.message);
      return Result.failure(result.error);
    }
  }

  Future<Result<AssetModel>> returnAsset({
    required String assetId,
    required String conditionOnReturn,
  }) async {
    final result = await _repository.returnAsset(
      assetId: assetId,
      conditionOnReturn: conditionOnReturn,
    );

    if (result.isSuccess) {
      final updated = state.assets.map((a) {
        if (a.assetId == assetId) {
          return a.copyWith(
            status: 'available',
            condition: conditionOnReturn,
            currentBorrowerName: null,
            borrowedJalaliDate: null,
            dueJalaliDate: null,
          );
        }
        return a;
      }).toList();

      state = state.copyWith(
        isReturnSuccess: true,
        assets: updated,
      );
      return result;
    } else {
      state = state.copyWith(errorMessage: result.error.message);
      return result;
    }
  }
}
