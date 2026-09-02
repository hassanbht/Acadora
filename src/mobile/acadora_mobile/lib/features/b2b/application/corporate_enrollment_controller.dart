import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/corporate_repository.dart';

class CorporateEnrollmentState {
  final bool isLoading;
  final String? errorMessage;
  final BulkEnrollResultModel? lastResult;

  const CorporateEnrollmentState({
    this.isLoading = false,
    this.errorMessage,
    this.lastResult,
  });

  CorporateEnrollmentState copyWith({
    bool? isLoading,
    String? errorMessage,
    BulkEnrollResultModel? lastResult,
    bool clearError = false,
  }) {
    return CorporateEnrollmentState(
      isLoading: isLoading ?? this.isLoading,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      lastResult: lastResult ?? this.lastResult,
    );
  }
}

final corporateEnrollmentControllerProvider = StateNotifierProvider<CorporateEnrollmentController, CorporateEnrollmentState>((ref) {
  final repository = ref.watch(corporateRepositoryProvider);
  return CorporateEnrollmentController(repository);
});

/// جریان کامل ثبت‌نام سازمانی B2B2C: ایجاد سازمان → محاسبه سهم و ایجاد قرارداد → ثبت‌نام گروهی
class CorporateEnrollmentController extends StateNotifier<CorporateEnrollmentState> {
  final CorporateRepository _repository;

  CorporateEnrollmentController(this._repository) : super(const CorporateEnrollmentState());

  Future<bool> completeEnrollment({
    required String orgName,
    required String registrationNumber,
    required String contactPhone,
    required double employerSharePercentage,
    required double employeeSharePercentage,
    required int maxStudentsQuota,
    required String classGroupId,
    required List<String> employeeNames,
    required int totalAmountTomans,
  }) async {
    state = state.copyWith(isLoading: true, clearError: true);

    final orgRes = await _repository.createOrganization(
      orgName: orgName,
      registrationNumber: registrationNumber,
      contactPhone: contactPhone,
    );
    if (orgRes.isFailure) {
      state = state.copyWith(isLoading: false, errorMessage: orgRes.error.message);
      return false;
    }

    final contractRes = await _repository.calculateShares(
      organizationId: orgRes.value.id,
      contractTitle: '$orgName - قرارداد سازمانی',
      employerSharePercentage: employerSharePercentage,
      employeeSharePercentage: employeeSharePercentage,
      maxStudentsQuota: maxStudentsQuota,
      totalTuitionTomans: totalAmountTomans,
    );
    if (contractRes.isFailure) {
      state = state.copyWith(isLoading: false, errorMessage: contractRes.error.message);
      return false;
    }

    final enrollRes = await _repository.bulkEnroll(
      corporateContractId: contractRes.value.contractId,
      classGroupId: classGroupId,
      employeeNames: employeeNames,
      totalAmountTomans: totalAmountTomans,
    );
    if (enrollRes.isFailure) {
      state = state.copyWith(isLoading: false, errorMessage: enrollRes.error.message);
      return false;
    }

    state = state.copyWith(isLoading: false, lastResult: enrollRes.value);
    return true;
  }
}
