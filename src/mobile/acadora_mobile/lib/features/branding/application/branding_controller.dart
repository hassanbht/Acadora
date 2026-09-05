import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/flavor_config.dart';
import '../data/branding_repository.dart';
import '../../../core/result.dart';

class BrandingState {
  final AcademyBrandingModel? branding;
  final String selectedPrimaryHex;
  final String selectedSecondaryHex;
  final bool isLoading;
  final bool isSaving;
  final bool isSuccess;
  final bool isDomainVerified;
  final String? errorMessage;

  const BrandingState({
    this.branding,
    this.selectedPrimaryHex = '#E11D48',
    this.selectedSecondaryHex = '#BE123C',
    this.isLoading = false,
    this.isSaving = false,
    this.isSuccess = false,
    this.isDomainVerified = false,
    this.errorMessage,
  });

  BrandingState copyWith({
    AcademyBrandingModel? branding,
    String? selectedPrimaryHex,
    String? selectedSecondaryHex,
    bool? isLoading,
    bool? isSaving,
    bool? isSuccess,
    bool? isDomainVerified,
    String? errorMessage,
  }) {
    return BrandingState(
      branding: branding ?? this.branding,
      selectedPrimaryHex: selectedPrimaryHex ?? this.selectedPrimaryHex,
      selectedSecondaryHex: selectedSecondaryHex ?? this.selectedSecondaryHex,
      isLoading: isLoading ?? this.isLoading,
      isSaving: isSaving ?? this.isSaving,
      isSuccess: isSuccess ?? this.isSuccess,
      isDomainVerified: isDomainVerified ?? this.isDomainVerified,
      errorMessage: errorMessage,
    );
  }
}

final brandingControllerProvider = StateNotifierProvider<BrandingController, BrandingState>((ref) {
  final repository = ref.watch(brandingRepositoryProvider);
  return BrandingController(repository);
});

class BrandingController extends StateNotifier<BrandingState> {
  final BrandingRepository _repository;

  BrandingController(this._repository)
      : super(BrandingState(
          selectedPrimaryHex: FlavorConfig.current.primaryColorHex,
          selectedSecondaryHex: FlavorConfig.current.secondaryColorHex,
        )) {
    loadBranding();
  }

  Future<void> loadBranding() async {
    state = state.copyWith(isLoading: true);
    final result = await _repository.getTenantBranding();
    if (result.isSuccess) {
      final b = result.value;
      state = state.copyWith(
        isLoading: false,
        branding: b,
        selectedPrimaryHex: b.primaryColorHex,
        selectedSecondaryHex: b.secondaryColorHex,
      );
    }
  }

  void selectPreset(ColorPreset preset) {
    state = state.copyWith(
      selectedPrimaryHex: preset.primaryHex,
      selectedSecondaryHex: preset.secondaryHex,
    );
  }

  Future<Result<AcademyBrandingModel>> saveThemeColors({
    required String primaryHex,
    required String secondaryHex,
  }) async {
    state = state.copyWith(
      isSaving: true,
      selectedPrimaryHex: primaryHex,
      selectedSecondaryHex: secondaryHex,
    );

    final current = state.branding ?? (await _repository.getTenantBranding()).value;
    final updated = current.copyWith(
      primaryColorHex: primaryHex,
      secondaryColorHex: secondaryHex,
    );

    final result = await _repository.updateBranding(updated);
    if (result.isSuccess) {
      state = state.copyWith(
        isSaving: false,
        isSuccess: true,
        branding: updated,
      );
    } else {
      state = state.copyWith(
        isSaving: false,
        errorMessage: result.error.message,
      );
    }
    return result;
  }

  Future<Result<AcademyBrandingModel>> saveBranding({
    required String academyNamePersian,
    required String academyNameEnglish,
    required String customDomain,
    required String receiptWatermarkText,
    String? studentLabel,
  }) async {
    state = state.copyWith(isSaving: true);

    final current = state.branding ??
        AcademyBrandingModel(
          tenantId: 'tenant-demo',
          academyNamePersian: academyNamePersian,
          academyNameEnglish: academyNameEnglish,
          logoUrlOrPlaceholder: 'assets/logo.png',
          primaryColorHex: state.selectedPrimaryHex,
          secondaryColorHex: state.selectedSecondaryHex,
          customSubdomain: 'demo',
          customDomain: customDomain,
          sslActive: true,
          smsSenderPatternName: 'ACADORA',
          receiptWatermarkText: receiptWatermarkText,
          isDarkModeAllowed: true,
          studentLabel: studentLabel ?? 'هنرجو',
        );

    final updated = current.copyWith(
      academyNamePersian: academyNamePersian,
      academyNameEnglish: academyNameEnglish,
      primaryColorHex: state.selectedPrimaryHex,
      secondaryColorHex: state.selectedSecondaryHex,
      customDomain: customDomain,
      receiptWatermarkText: receiptWatermarkText,
      studentLabel: studentLabel ?? current.studentLabel,
    );

    final result = await _repository.updateBranding(updated);

    if (result.isSuccess) {
      state = state.copyWith(
        isSaving: false,
        isSuccess: true,
        branding: result.value,
      );
      return Result.success(result.value);
    } else {
      state = state.copyWith(
        isSaving: false,
        errorMessage: result.error.message,
      );
      return result;
    }
  }

  Future<Result<bool>> verifyCustomDomain(String domain) async {
    final result = await _repository.verifyCustomDomain(domain);
    if (result.isSuccess) {
      state = state.copyWith(isDomainVerified: true);
    }
    return result;
  }
}

final studentLabelProvider = Provider<String>((ref) {
  final branding = ref.watch(brandingControllerProvider).branding;
  return branding?.studentLabel ?? 'هنرجو';
});
