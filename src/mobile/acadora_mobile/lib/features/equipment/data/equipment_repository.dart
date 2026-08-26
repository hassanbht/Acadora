import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';

final equipmentRepositoryProvider = Provider<EquipmentRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return EquipmentRepository(apiClient);
});

class AssetModel {
  final String assetId;
  final String assetName;
  final String category; // 'سازهای موسیقی', 'ابزارهای دیجیتال', 'تجهیزات عکاسی'
  final String serialNumber;
  final String condition; // 'عالی', 'سالم', 'نیازمند سرویس'
  final String location;
  final String status; // 'available', 'loaned', 'maintenance'
  final String? currentBorrowerName;
  final String? borrowedJalaliDate;
  final String? dueJalaliDate;

  AssetModel({
    required this.assetId,
    required this.assetName,
    required this.category,
    required this.serialNumber,
    required this.condition,
    required this.location,
    required this.status,
    this.currentBorrowerName,
    this.borrowedJalaliDate,
    this.dueJalaliDate,
  });

  AssetModel copyWith({
    String? status,
    String? currentBorrowerName,
    String? borrowedJalaliDate,
    String? dueJalaliDate,
    String? condition,
  }) {
    return AssetModel(
      assetId: assetId,
      assetName: assetName,
      category: category,
      serialNumber: serialNumber,
      condition: condition ?? this.condition,
      location: location,
      status: status ?? this.status,
      currentBorrowerName: currentBorrowerName,
      borrowedJalaliDate: borrowedJalaliDate,
      dueJalaliDate: dueJalaliDate,
    );
  }
}

class LoanRecordModel {
  final String loanId;
  final String assetId;
  final String assetName;
  final String borrowerName;
  final String borrowerType; // 'student', 'teacher'
  final String borrowDateJalali;
  final String dueDateJalali;
  final String? returnDateJalali;
  final String depositStatus;
  final String? conditionOnReturn;

  LoanRecordModel({
    required this.loanId,
    required this.assetId,
    required this.assetName,
    required this.borrowerName,
    required this.borrowerType,
    required this.borrowDateJalali,
    required this.dueDateJalali,
    this.returnDateJalali,
    required this.depositStatus,
    this.conditionOnReturn,
  });
}

class EquipmentRepository {
  final ApiClient _apiClient;

  EquipmentRepository(this._apiClient);

  Future<Result<List<AssetModel>>> getAssets() async {
    return Result.success([
      AssetModel(
        assetId: 'ast-01',
        assetName: 'قلم نوری Wacom Intuos Pro M',
        category: 'ابزارهای دیجیتال',
        serialNumber: 'WCM-9942-881',
        condition: 'عالی',
        location: 'آتلیه انیمیشن و کامپیوتر (میز ۴)',
        status: 'available',
      ),
      AssetModel(
        assetId: 'ast-02',
        assetName: 'گیتار کلاسیک یاماها C40',
        category: 'سازهای موسیقی',
        serialNumber: 'YMH-C40-773',
        condition: 'سالم',
        location: 'کلاس موسیقی ۱ (کمد سازها)',
        status: 'loaned',
        currentBorrowerName: 'آوا کاظمی (هنرجو)',
        borrowedJalaliDate: '۱۴۰۳/۰۶/۰۱',
        dueJalaliDate: '۱۴۰۳/۰۶/۱۵',
      ),
      AssetModel(
        assetId: 'ast-03',
        assetName: 'دوربین عکاسی Canon EOS 850D + لنز ۱۸-۵۵',
        category: 'تجهیزات عکاسی',
        serialNumber: 'CAN-850D-102',
        condition: 'عالی',
        location: 'آتلیه عکاسی و نورپردازی',
        status: 'available',
      ),
      AssetModel(
        assetId: 'ast-04',
        assetName: 'ویولن آماتی سایز ۴/۴',
        category: 'سازهای موسیقی',
        serialNumber: 'AMT-VL-552',
        condition: 'نیازمند سرویس',
        location: 'انبار مرکزی',
        status: 'maintenance',
      ),
    ]);
  }

  Future<Result<AssetModel>> borrowAsset({
    required String assetId,
    required String borrowerName,
    required String borrowerType,
    required String dueDateJalali,
    String? depositNotes,
  }) async {
    return Result.success(
      AssetModel(
        assetId: assetId,
        assetName: 'قلم نوری Wacom Intuos Pro M',
        category: 'ابزارهای دیجیتال',
        serialNumber: 'WCM-9942-881',
        condition: 'عالی',
        location: 'آتلیه انیمیشن',
        status: 'loaned',
        currentBorrowerName: borrowerName,
        borrowedJalaliDate: 'امروز',
        dueJalaliDate: dueDateJalali,
      ),
    );
  }

  Future<Result<AssetModel>> returnAsset({
    required String assetId,
    required String conditionOnReturn,
  }) async {
    return Result.success(
      AssetModel(
        assetId: assetId,
        assetName: 'گیتار کلاسیک یاماها C40',
        category: 'سازهای موسیقی',
        serialNumber: 'YMH-C40-773',
        condition: conditionOnReturn,
        location: 'کلاس موسیقی ۱',
        status: 'available',
        currentBorrowerName: null,
        borrowedJalaliDate: null,
        dueJalaliDate: null,
      ),
    );
  }
}
