import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/certificates_repository.dart';
import '../../../core/result.dart';

class CertificatesState {
  final List<CourseCertificateModel> certificates;
  final CourseCertificateModel? selectedCertificate;
  final String? selectedCourseId;
  final bool isLoading;
  final bool isSubmitting;
  final String? errorMessage;

  const CertificatesState({
    this.certificates = const [],
    this.selectedCertificate,
    this.selectedCourseId,
    this.isLoading = false,
    this.isSubmitting = false,
    this.errorMessage,
  });

  CertificatesState copyWith({
    List<CourseCertificateModel>? certificates,
    CourseCertificateModel? selectedCertificate,
    String? selectedCourseId,
    bool? isLoading,
    bool? isSubmitting,
    String? errorMessage,
  }) {
    return CertificatesState(
      certificates: certificates ?? this.certificates,
      selectedCertificate: selectedCertificate ?? this.selectedCertificate,
      selectedCourseId: selectedCourseId ?? this.selectedCourseId,
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: errorMessage,
    );
  }
}

final certificatesControllerProvider =
    StateNotifierProvider<CertificatesController, CertificatesState>((ref) {
  final repository = ref.watch(certificatesRepositoryProvider);
  return CertificatesController(repository);
});

class CertificatesController extends StateNotifier<CertificatesState> {
  final CertificatesRepository _repository;

  CertificatesController(this._repository)
      : super(CertificatesState(certificates: _repository.getCertificates())) {
    _repository.addListener(_onRepositoryChanged);
    loadCertificates();
  }

  @override
  void dispose() {
    _repository.removeListener(_onRepositoryChanged);
    super.dispose();
  }

  void _onRepositoryChanged() {
    final list = _repository.getCertificates(courseId: state.selectedCourseId);
    state = state.copyWith(
      certificates: list,
      selectedCertificate: list.isNotEmpty ? list.first : null,
    );
  }

  Future<void> loadCertificates({String? courseId, String? studentId, String? teacherName}) async {
    state = state.copyWith(isLoading: true, selectedCourseId: courseId);
    await _repository.fetchCertificates(
      courseId: courseId,
      studentId: studentId,
      teacherName: teacherName,
    );
    final list = _repository.getCertificates(
      courseId: courseId,
      studentId: studentId,
      teacherName: teacherName,
    );
    state = state.copyWith(
      isLoading: false,
      certificates: list,
      selectedCertificate: list.isNotEmpty ? list.first : null,
    );
  }

  void selectCertificate(String certId) {
    final found = state.certificates.firstWhere(
      (c) => c.certificateId == certId,
      orElse: () => state.certificates.first,
    );
    state = state.copyWith(selectedCertificate: found);
  }

  Future<Result<CourseCertificateModel>> createCertificate({
    required String studentId,
    required String studentName,
    required String courseId,
    required String courseTitle,
    required int courseHours,
    required String instructorName,
    required String grade,
    required double scorePercent,
    required String issueDateJalali,
    String? customCertNumber,
    String? descriptionEn,
    bool isPublished = true,
  }) async {
    state = state.copyWith(isSubmitting: true);
    final result = await _repository.createCertificate(
      studentId: studentId,
      studentName: studentName,
      courseId: courseId,
      courseTitle: courseTitle,
      courseHours: courseHours,
      instructorName: instructorName,
      grade: grade,
      scorePercent: scorePercent,
      issueDateJalali: issueDateJalali,
      customCertNumber: customCertNumber,
      descriptionEn: descriptionEn,
      isPublished: isPublished,
    );
    state = state.copyWith(isSubmitting: false);
    return result;
  }

  Future<Result<CourseCertificateModel>> updateCertificate(
      CourseCertificateModel cert) async {
    state = state.copyWith(isSubmitting: true);
    final result = await _repository.updateCertificate(cert);
    state = state.copyWith(isSubmitting: false);
    return result;
  }

  Future<Result<bool>> deleteCertificate(String certId) async {
    state = state.copyWith(isSubmitting: true);
    final result = await _repository.deleteCertificate(certId);
    state = state.copyWith(isSubmitting: false);
    return result;
  }

  Future<Result<bool>> togglePublish(String certId, bool isPublished) async {
    return await _repository.togglePublish(certId, isPublished);
  }
}
