import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../auth/application/auth_controller.dart';
import '../data/staff_repository.dart';
import '../../../core/result.dart';

class StaffState {
  final bool isSearching;
  final List<SearchResultItem> searchResults;
  final Student360ProfileModel? selectedStudent360;
  final List<AvailableClassModel> availableClasses;
  final List<ComprehensiveRegistrationModel> registeredForms;
  final bool isEnrollmentSuccess;
  final String? errorMessage;

  const StaffState({
    this.isSearching = false,
    this.searchResults = const [],
    this.selectedStudent360,
    this.availableClasses = const [],
    this.registeredForms = const [],
    this.isEnrollmentSuccess = false,
    this.errorMessage,
  });

  StaffState copyWith({
    bool? isSearching,
    List<SearchResultItem>? searchResults,
    Student360ProfileModel? selectedStudent360,
    List<AvailableClassModel>? availableClasses,
    List<ComprehensiveRegistrationModel>? registeredForms,
    bool? isEnrollmentSuccess,
    String? errorMessage,
  }) {
    return StaffState(
      isSearching: isSearching ?? this.isSearching,
      searchResults: searchResults ?? this.searchResults,
      selectedStudent360: selectedStudent360 ?? this.selectedStudent360,
      availableClasses: availableClasses ?? this.availableClasses,
      registeredForms: registeredForms ?? this.registeredForms,
      isEnrollmentSuccess: isEnrollmentSuccess ?? this.isEnrollmentSuccess,
      errorMessage: errorMessage,
    );
  }
}

final staffControllerProvider = StateNotifierProvider<StaffController, StaffState>((ref) {
  final repository = ref.watch(staffRepositoryProvider);
  return StaffController(repository);
});

class StaffController extends StateNotifier<StaffState> {
  final StaffRepository _repository;

  StaffController(this._repository) : super(const StaffState()) {
    search('');
    loadAvailableClasses();
    loadRegisteredForms();
  }

  Future<void> search(String query) async {
    state = state.copyWith(isSearching: true);
    final result = await _repository.searchOmni(query);
    if (!mounted) return; // disposed during logout / user switch
    if (result.isSuccess) {
      state = state.copyWith(isSearching: false, searchResults: result.value);
    } else {
      state = state.copyWith(isSearching: false, errorMessage: result.error.message);
    }
  }

  Future<void> loadStudent360(String studentId) async {
    final result = await _repository.getStudent360(studentId);
    if (!mounted) return; // disposed during logout / user switch
    if (result.isSuccess) {
      state = state.copyWith(selectedStudent360: result.value);
    }
  }

  Future<void> loadAvailableClasses() async {
    final result = await _repository.getAvailableClasses();
    if (!mounted) return; // disposed during logout / user switch
    if (result.isSuccess) {
      state = state.copyWith(availableClasses: result.value);
    }
  }

  Future<void> loadRegisteredForms() async {
    final result = await _repository.getRegisteredForms();
    if (!mounted) return; // disposed during logout / user switch
    if (result.isSuccess) {
      state = state.copyWith(registeredForms: result.value);
    }
  }

  Future<Result<ComprehensiveRegistrationModel>> submitFullRegistration(
    ComprehensiveRegistrationModel model,
  ) async {
    final result = await _repository.submitFullRegistration(model);
    if (result.isSuccess) {
      await loadRegisteredForms();
      state = state.copyWith(isEnrollmentSuccess: true);
    }
    return result;
  }

  Future<Result<ComprehensiveRegistrationModel>> updateRegistration(
    ComprehensiveRegistrationModel model,
  ) async {
    final result = await _repository.updateRegistration(model);
    if (result.isSuccess) {
      await loadRegisteredForms();
    }
    return result;
  }

  Future<Result<bool>> deleteRegistration(
    String registrationId, {
    String? trackingCode,
  }) async {
    final currentForms =
        List<ComprehensiveRegistrationModel>.from(state.registeredForms);
    currentForms.removeWhere((f) =>
        (registrationId.isNotEmpty && f.id == registrationId) ||
        (trackingCode != null &&
            trackingCode.isNotEmpty &&
            f.trackingCode == trackingCode) ||
        (registrationId.isNotEmpty && f.trackingCode == registrationId));
    state = state.copyWith(registeredForms: currentForms);

    final result = await _repository.deleteRegistration(
      registrationId,
      trackingCode: trackingCode,
    );
    await loadRegisteredForms();
    return result;
  }

  Future<Result<ComprehensiveRegistrationModel>> verifyCardToCardPayment({
    required String registrationId,
    required bool approve,
    String? rejectReason,
    String? approvedBy,
  }) async {
    final result = await _repository.verifyCardToCardPayment(
      registrationId: registrationId,
      approve: approve,
      rejectReason: rejectReason,
      approvedBy: approvedBy,
    );
    if (result.isSuccess) {
      await loadRegisteredForms();
    }
    return result;
  }

  Future<Result<bool>> quickEnroll({
    required String studentId,
    required String classId,
    required int discountTomans,
    required String paymentMethod,
  }) async {
    final result = await _repository.submitQuickEnrollment(
      studentId: studentId,
      classId: classId,
      discountTomans: discountTomans,
      paymentMethod: paymentMethod,
    );

    if (result.isSuccess) {
      state = state.copyWith(isEnrollmentSuccess: true);
    }

    return result;
  }
}

