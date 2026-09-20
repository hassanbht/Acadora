import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';

import '../../../core/jalali_utils.dart';
import '../../staff/data/staff_repository.dart';

/// اعتبار کد QR کیوسک: هر بازه ۵ دقیقه‌ای (KioskQrStepSeconds در بک‌اند) به‌علاوه
/// یک بازه رواداری قبل و بعد — همان منطقی که سرور با ValidateDynamicToken چک می‌کند.
const int _kioskQrStepSeconds = 300;
const int _kioskQrToleranceSeconds =
    _kioskQrStepSeconds; // یک گام رواداری هر طرف

class KioskUserScanResultModel {
  final String userId;
  final String displayName;
  final AccessEventType eventType;
  final DateTime recordedAtUtc;

  KioskUserScanResultModel({
    required this.userId,
    required this.displayName,
    required this.eventType,
    required this.recordedAtUtc,
  });

  factory KioskUserScanResultModel.fromJson(Map<String, dynamic> json) {
    return KioskUserScanResultModel(
      userId: json['userId'] as String? ?? '',
      displayName: json['displayName'] as String? ?? '',
      eventType:
          (json['eventType'] as String? ?? '').toLowerCase() == 'checkout'
              ? AccessEventType.exit
              : AccessEventType.entry,
      recordedAtUtc:
          DateTime.tryParse(json['recordedAtUtc'] as String? ?? '') ??
              DateTime.now().toUtc(),
    );
  }
}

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

  /// اسکن QR کیوسک شخصی کاربر (تولیدشده در صفحه تغییر رمز): «acad://kiosk?uid=..&t=..&ts=..».
  /// ابتدا داده را از تاریخ/ساعت (ts) جدا کرده و در سمت کلاینت بازه اعتبار را بررسی می‌کند،
  /// سپس برای اعتبارسنجی نهایی و ثبت ورود/خروج با بک‌اند تماس می‌گیرد.
  Future<Result<KioskUserScanResultModel>> scanUserQr(String qrPayload) async {
    final raw = qrPayload.trim();
    final uri = Uri.tryParse(raw);
    if (uri == null || uri.host != 'kiosk' || !raw.startsWith('acad://kiosk')) {
      return Result.failure(const AppError(
        code: 'invalid_qr',
        message: 'این کد QR متعلق به کیوسک  نیست.',
      ));
    }

    final userId = uri.queryParameters['uid'];
    final token = uri.queryParameters['t'];
    final tsRaw = uri.queryParameters['ts'];
    final windowStartSeconds = int.tryParse(tsRaw ?? '');

    if (userId == null ||
        userId.isEmpty ||
        token == null ||
        token.isEmpty ||
        windowStartSeconds == null) {
      return Result.failure(const AppError(
        code: 'invalid_qr',
        message: 'ساختار کد QR نامعتبر است.',
      ));
    }

    // بررسی محلی تاریخ/ساعت: قبل از تماس با سرور، ببین کد در بازه اعتبار (۵ دقیقه + رواداری) هست یا نه
    final windowStart = DateTime.fromMillisecondsSinceEpoch(
        windowStartSeconds * 1000,
        isUtc: true);
    final nowUtc = DateTime.now().toUtc();
    final diffSeconds = nowUtc.difference(windowStart).inSeconds;
    final isWithinValidWindow = diffSeconds >= -_kioskQrToleranceSeconds &&
        diffSeconds <= _kioskQrStepSeconds + _kioskQrToleranceSeconds;

    if (!isWithinValidWindow) {
      return Result.failure(const AppError(
        code: 'qr_expired',
        message:
            'کد QR منقضی شده است. کاربر باید کد جدید را از صفحه تغییر رمز باز کند.',
      ));
    }

    return _apiClient.post<KioskUserScanResultModel>(
      ApiEndpoints.kioskScanUser,
      data: {
        'userId': userId,
        'method': 1, // AccessMethod.DynamicQR
        'dynamicToken': token,
      },
      fromJson: (json) =>
          KioskUserScanResultModel.fromJson(json as Map<String, dynamic>),
    );
  }
}
