import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/equipment_repository.dart';
import '../../../core/result.dart';
import '../../auth/application/auth_controller.dart';

class EquipmentState {
  final List<AssetModel> assets;
  final String selectedCategory;
  final String selectedLocation;
  final String searchQuery;
  final List<String> customCategories;
  final List<String> customLocations;
  final bool isLoading;
  final bool isLoanSuccess;
  final bool isReturnSuccess;
  final String? errorMessage;

  const EquipmentState({
    this.assets = const [],
    this.selectedCategory = 'همه',
    this.selectedLocation = 'همه',
    this.searchQuery = '',
    this.customCategories = const [],
    this.customLocations = const [],
    this.isLoading = false,
    this.isLoanSuccess = false,
    this.isReturnSuccess = false,
    this.errorMessage,
  });

  List<String> get categories {
    final set = <String>{
      'ابزارهای دیجیتال',
      ...customCategories,
      ...assets.map((a) => a.category).where((c) => c.isNotEmpty),
    };
    return ['همه', ...set];
  }

  List<String> get locations {
    final set = <String>{
      'انبار مرکزی',
      ...customLocations,
      ...assets.map((a) => a.location).where((l) => l.isNotEmpty),
    };
    return ['همه', ...set];
  }

  EquipmentState copyWith({
    List<AssetModel>? assets,
    String? selectedCategory,
    String? selectedLocation,
    String? searchQuery,
    List<String>? customCategories,
    List<String>? customLocations,
    bool? isLoading,
    bool? isLoanSuccess,
    bool? isReturnSuccess,
    String? errorMessage,
  }) {
    return EquipmentState(
      assets: assets ?? this.assets,
      selectedCategory: selectedCategory ?? this.selectedCategory,
      selectedLocation: selectedLocation ?? this.selectedLocation,
      searchQuery: searchQuery ?? this.searchQuery,
      customCategories: customCategories ?? this.customCategories,
      customLocations: customLocations ?? this.customLocations,
      isLoading: isLoading ?? this.isLoading,
      isLoanSuccess: isLoanSuccess ?? this.isLoanSuccess,
      isReturnSuccess: isReturnSuccess ?? this.isReturnSuccess,
      errorMessage: errorMessage,
    );
  }
}

final equipmentControllerProvider =
    StateNotifierProvider<EquipmentController, EquipmentState>((ref) {
  final repository = ref.watch(equipmentRepositoryProvider);
  final authState = ref.watch(authControllerProvider);
  return EquipmentController(repository, isAuthenticated: authState.isAuthenticated);
});

class EquipmentController extends StateNotifier<EquipmentState> {
  final EquipmentRepository _repository;

  EquipmentController(this._repository, {bool isAuthenticated = false}) : super(const EquipmentState()) {
    if (isAuthenticated) {
      loadAssets();
    }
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

  void setLocation(String location) {
    state = state.copyWith(selectedLocation: location);
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  Result<bool> addCategory(String categoryName) {
    final clean = categoryName.trim();
    if (clean.isEmpty) {
      return Result.failure(const AppError(
          code: 'validation.empty',
          message: 'نام دسته‌بندی نمی‌تواند خالی باشد'));
    }
    if (state.categories.contains(clean)) {
      return Result.failure(const AppError(
          code: 'validation.exists',
          message: 'این دسته‌بندی از قبل وجود دارد'));
    }
    state =
        state.copyWith(customCategories: [...state.customCategories, clean]);
    return Result.success(true);
  }

  Result<bool> editCategory(String oldName, String newName) {
    final clean = newName.trim();
    if (clean.isEmpty) {
      return Result.failure(const AppError(
          code: 'validation.empty',
          message: 'نام دسته‌بندی نمی‌تواند خالی باشد'));
    }

    final updatedCategories =
        state.customCategories.map((c) => c == oldName ? clean : c).toList();
    final updatedAssets = state.assets.map((a) {
      if (a.category == oldName) {
        return a.copyWith(category: clean);
      }
      return a;
    }).toList();

    String newSelectedCat = state.selectedCategory;
    if (state.selectedCategory == oldName) {
      newSelectedCat = clean;
    }

    state = state.copyWith(
      customCategories: updatedCategories,
      assets: updatedAssets,
      selectedCategory: newSelectedCat,
    );
    return Result.success(true);
  }

  Result<bool> deleteCategory(String categoryName) {
    final isUsed = state.assets.any((a) => a.category == categoryName);
    if (isUsed) {
      return Result.failure(const AppError(
        code: 'category.in_use',
        message:
            'امکان حذف این دسته‌بندی وجود ندارد؛ زیرا اموالی با این دسته‌بندی ثبت شده‌اند.',
      ));
    }

    final updatedCategories =
        state.customCategories.where((c) => c != categoryName).toList();
    String newSelectedCat = state.selectedCategory;
    if (state.selectedCategory == categoryName) {
      newSelectedCat = 'همه';
    }

    state = state.copyWith(
      customCategories: updatedCategories,
      selectedCategory: newSelectedCat,
    );
    return Result.success(true);
  }

  Result<bool> addLocation(String locationName) {
    final clean = locationName.trim();
    if (clean.isEmpty) {
      return Result.failure(const AppError(
          code: 'validation.empty',
          message: 'نام انبار/محل استقرار نمی‌تواند خالی باشد'));
    }
    if (state.locations.contains(clean)) {
      return Result.failure(const AppError(
          code: 'validation.exists',
          message: 'این انبار/محل استقرار از قبل وجود دارد'));
    }
    state = state.copyWith(customLocations: [...state.customLocations, clean]);
    return Result.success(true);
  }

  Result<bool> editLocation(String oldName, String newName) {
    final clean = newName.trim();
    if (clean.isEmpty) {
      return Result.failure(const AppError(
          code: 'validation.empty',
          message: 'نام انبار/محل استقرار نمی‌تواند خالی باشد'));
    }

    final updatedLocations =
        state.customLocations.map((l) => l == oldName ? clean : l).toList();
    final updatedAssets = state.assets.map((a) {
      if (a.location == oldName) {
        return a.copyWith(location: clean);
      }
      return a;
    }).toList();

    String newSelectedLoc = state.selectedLocation;
    if (state.selectedLocation == oldName) {
      newSelectedLoc = clean;
    }

    state = state.copyWith(
      customLocations: updatedLocations,
      assets: updatedAssets,
      selectedLocation: newSelectedLoc,
    );
    return Result.success(true);
  }

  Result<bool> deleteLocation(String locationName) {
    final isUsed = state.assets.any((a) => a.location == locationName);
    if (isUsed) {
      return Result.failure(const AppError(
        code: 'location.in_use',
        message:
            'امکان حذف این انبار وجود ندارد؛ زیرا اموالی در این انبار ثبت شده‌اند.',
      ));
    }

    final updatedLocations =
        state.customLocations.where((l) => l != locationName).toList();
    String newSelectedLoc = state.selectedLocation;
    if (state.selectedLocation == locationName) {
      newSelectedLoc = 'همه';
    }

    state = state.copyWith(
      customLocations: updatedLocations,
      selectedLocation: newSelectedLoc,
    );
    return Result.success(true);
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
      state =
          state.copyWith(isLoading: false, errorMessage: result.error.message);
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
      state =
          state.copyWith(isLoading: false, errorMessage: result.error.message);
      return Result.failure(result.error);
    }
  }

  Future<Result<bool>> deleteAsset(String assetId) async {
    state = state.copyWith(isLoading: true, errorMessage: null);

    final result = await _repository.deleteAsset(assetId);

    if (result.isSuccess) {
      final updatedList =
          state.assets.where((a) => a.assetId != assetId).toList();
      state = state.copyWith(isLoading: false, assets: updatedList);
      return Result.success(true);
    } else {
      state =
          state.copyWith(isLoading: false, errorMessage: result.error.message);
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
