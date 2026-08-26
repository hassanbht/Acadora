import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/staff_repository.dart';
import '../../../core/result.dart';

class StaffState {
  final bool isSearching;
  final List<SearchResultItem> searchResults;
  final Student360ProfileModel? selectedStudent360;
  final List<AvailableClassModel> availableClasses;
  final bool isEnrollmentSuccess;
  final String? errorMessage;

  const StaffState({
    this.isSearching = false,
    this.searchResults = const [],
    this.selectedStudent360,
    this.availableClasses = const [],
    this.isEnrollmentSuccess = false,
    this.errorMessage,
  });

  StaffState copyWith({
    bool? isSearching,
    List<SearchResultItem>? searchResults,
    Student360ProfileModel? selectedStudent360,
    List<AvailableClassModel>? availableClasses,
    bool? isEnrollmentSuccess,
    String? errorMessage,
  }) {
    return StaffState(
      isSearching: isSearching ?? this.isSearching,
      searchResults: searchResults ?? this.searchResults,
      selectedStudent360: selectedStudent360 ?? this.selectedStudent360,
      availableClasses: availableClasses ?? this.availableClasses,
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
  }

  Future<void> search(String query) async {
    state = state.copyWith(isSearching: true);
    final result = await _repository.searchOmni(query);
    if (result.isSuccess) {
      state = state.copyWith(isSearching: false, searchResults: result.value);
    } else {
      state = state.copyWith(isSearching: false, errorMessage: result.error.message);
    }
  }

  Future<void> loadStudent360(String studentId) async {
    final result = await _repository.getStudent360(studentId);
    if (result.isSuccess) {
      state = state.copyWith(selectedStudent360: result.value);
    }
  }

  Future<void> loadAvailableClasses() async {
    final result = await _repository.getAvailableClasses();
    if (result.isSuccess) {
      state = state.copyWith(availableClasses: result.value);
    }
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
