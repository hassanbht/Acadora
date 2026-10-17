import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';
import '../../auth/application/auth_controller.dart';

/// Phase 1 — self-service data of the signed-in user. The server resolves the caller (user → person →
/// student/guardian/teacher) from the access token; nothing here sends a user/person/student id to say
/// "who am I". Everything returned is already scoped by the server.
final meRepositoryProvider = Provider<MeRepository>((ref) {
  return MeRepository(ref.watch(apiClientProvider));
});

/// کلاس‌ها/ثبت‌نام‌های خود هنرجو (autoDispose تا پس از تعویض کاربر دوباره از سرور خوانده شود).
final myStudentEnrollmentsProvider =
    FutureProvider.autoDispose<Result<List<MyEnrollmentModel>>>((ref) {
  final authState = ref.watch(authControllerProvider);
  if (!authState.isAuthenticated) {
    return Future.value(Result.success<List<MyEnrollmentModel>>(<MyEnrollmentModel>[]));
  }
  return ref.watch(meRepositoryProvider).getMyStudentEnrollments();
});

class MyEnrollmentModel {
  final String enrollmentId;
  final String classGroupId;
  final String classTitle;
  final String classStatus;
  final String status;
  final DateTime? classStartDateUtc;

  const MyEnrollmentModel({
    required this.enrollmentId,
    required this.classGroupId,
    required this.classTitle,
    required this.classStatus,
    required this.status,
    this.classStartDateUtc,
  });

  factory MyEnrollmentModel.fromJson(Map<String, dynamic> json) {
    return MyEnrollmentModel(
      enrollmentId: json['enrollmentId']?.toString() ?? '',
      classGroupId: json['classGroupId']?.toString() ?? '',
      classTitle: json['classTitle'] as String? ?? '',
      classStatus: json['classStatus'] as String? ?? '',
      status: json['status'] as String? ?? '',
      classStartDateUtc: DateTime.tryParse(json['classStartDateUtc']?.toString() ?? ''),
    );
  }

  bool get isActive => status == 'Confirmed' || status == 'PendingPayment';
}

class MeRepository {
  final ApiClient _apiClient;

  MeRepository(this._apiClient);

  Future<Result<List<MyEnrollmentModel>>> getMyStudentEnrollments() {
    return _apiClient.get<List<MyEnrollmentModel>>(
      ApiEndpoints.meStudentEnrollments,
      fromJson: (json) => json is List
          ? json.whereType<Map<String, dynamic>>().map(MyEnrollmentModel.fromJson).toList()
          : <MyEnrollmentModel>[],
    );
  }
}
