import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/result.dart';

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
    // Simulated verification of dynamic 30s TOTP QR payload
    final samplePickupPersons = [
      AuthorizedPickupPersonModel(
        personId: 'p-1',
        fullName: 'مهندس علیرضا کاظمی',
        relation: 'پدر',
        phoneNumber: '۰۹۱۲۱۱۱۰۰۰۱',
      ),
      AuthorizedPickupPersonModel(
        personId: 'p-2',
        fullName: 'خانم مریم ناصری',
        relation: 'مادر',
        phoneNumber: '۰۹۱۲۱۱۱۰۰۰۲',
      ),
      AuthorizedPickupPersonModel(
        personId: 'p-3',
        fullName: 'آقای اصغر مرادی (راننده سرویس ۴)',
        relation: 'راننده سرویس مجاز',
        phoneNumber: '۰۹۳۵۲۲۲۰۰۰۳',
      ),
    ];

    return Result.success(
      KioskScanResultModel(
        studentId: 'std-101',
        studentName: 'آوا کاظمی',
        courseTitle: 'کارگاه تصویرسازی دیجیتال ۲',
        roomName: 'آتلیه هنر ۲',
        eventType: AccessEventType.entry,
        timestampJalali: '۱۵:۴۸:۲۲',
        authorizedPickupPersons: samplePickupPersons,
      ),
    );
  }

  Future<Result<bool>> confirmChildPickup(String studentId, String pickupPersonId) async {
    return Result.success(true);
  }
}
