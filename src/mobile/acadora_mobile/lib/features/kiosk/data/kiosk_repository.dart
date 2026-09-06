import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/result.dart';

import '../../../core/jalali_utils.dart';
import '../../staff/data/staff_repository.dart';

final kioskRepositoryProvider = Provider<KioskRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return KioskRepository(apiClient);
});

enum AccessEventType {
  entry,
  exit,
}

class AuthorizedPickupPersonModel {
  final String personId;
  final String fullName;
  final String relation; // پدر، مادر، راننده سرویس، پدربزرگ
  final String phoneNumber;
  final String? photoUrl;
  final bool isAuthorized;

  AuthorizedPickupPersonModel({
    required this.personId,
    required this.fullName,
    required this.relation,
    required this.phoneNumber,
    this.photoUrl,
    this.isAuthorized = true,
  });
}

class KioskScanResultModel {
  final String studentId;
  final String studentName;
  final String courseTitle;
  final String roomName;
  final AccessEventType eventType;
  final String timestampJalali;
  final List<AuthorizedPickupPersonModel> authorizedPickupPersons;

  KioskScanResultModel({
    required this.studentId,
    required this.studentName,
    required this.courseTitle,
    required this.roomName,
    required this.eventType,
    required this.timestampJalali,
    this.authorizedPickupPersons = const [],
  });
}

class KioskRepository {
  final ApiClient _apiClient;

  KioskRepository(this._apiClient);

  Future<Result<KioskScanResultModel>> processQrScan(String qrPayload) async {
    final cleanPayload = qrPayload.trim();
    if (cleanPayload.isEmpty) {
      return Result.failure(
        AppError(
            code: 'invalid_qr', message: 'بارکد اسکن‌شده خالی یا نامعتبر است.'),
      );
    }

    // Check against registered students in StaffRepository
    final staffRepo = StaffRepository.instance;
    final forms = staffRepo.registeredForms;
    final formMatch = forms.where((f) {
      return f.id == cleanPayload ||
          f.trackingCode == cleanPayload ||
          f.studentNationalCode == cleanPayload ||
          f.studentFullName == cleanPayload;
    }).firstOrNull;

    final now = DateTime.now();
    final timeStr = JalaliUtils.toPersianDigits(
      '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}',
    );

    if (formMatch != null) {
      return Result.success(
        KioskScanResultModel(
          studentId: formMatch.id,
          studentName: formMatch.studentFullName,
          courseTitle: formMatch.courseTitle,
          roomName: 'اتاق آموزشی',
          eventType: AccessEventType.entry,
          timestampJalali: timeStr,
          authorizedPickupPersons: [
            AuthorizedPickupPersonModel(
              personId: 'guard-1',
              fullName: formMatch.parentName,
              relation: 'ولی قانونی',
              phoneNumber: formMatch.mobilePhone,
            ),
          ],
        ),
      );
    }

    final profiles = staffRepo.studentProfiles;
    final profileMatch = profiles.values.where((p) {
      return p.studentId == cleanPayload ||
          p.nationalCode == cleanPayload ||
          p.fullName == cleanPayload;
    }).firstOrNull;

    if (profileMatch != null) {
      return Result.success(
        KioskScanResultModel(
          studentId: profileMatch.studentId,
          studentName: profileMatch.fullName,
          courseTitle: profileMatch.enrolledCourses.isNotEmpty
              ? profileMatch.enrolledCourses.first
              : 'کلاس آموزشی',
          roomName: 'اتاق',
          eventType: AccessEventType.entry,
          timestampJalali: timeStr,
          authorizedPickupPersons: [
            AuthorizedPickupPersonModel(
              personId: 'guard-1',
              fullName: profileMatch.guardianName,
              relation: 'ولی قانونی',
              phoneNumber: profileMatch.guardianPhone,
            ),
          ],
        ),
      );
    }

    return Result.failure(
      AppError(
        code: 'not_found',
        message: 'هنرجویی با این بارکد در آموزشگاه ثبت‌نام نشده است.',
      ),
    );
  }

  Future<Result<bool>> confirmChildPickup(
      String studentId, String pickupPersonId) async {
    return Result.success(true);
  }
}
