import 'package:drift/drift.dart' show Value;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/database/app_database.dart';
import '../../../core/database/local_database.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';

final equipmentRepositoryProvider = Provider<EquipmentRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  final database = ref.watch(localDatabaseProvider);
  return EquipmentRepository(apiClient, database);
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

  factory AssetModel.fromLocalData(LocalEquipmentAssetData data) {
    return AssetModel(
      assetId: data.assetId,
      assetName: data.assetName,
      category: data.category,
      serialNumber: data.serialNumber,
      condition: data.condition,
      location: data.location,
      status: data.status,
      currentBorrowerName: data.currentBorrowerName,
      borrowedJalaliDate: data.borrowedJalaliDate,
      dueJalaliDate: data.dueJalaliDate,
    );
  }

  factory AssetModel.fromJson(Map<String, dynamic> json) {
    return AssetModel(
      assetId: json['assetId'] as String? ?? '',
      assetName: json['assetName'] as String? ?? '',
      category: json['category'] as String? ?? 'عمومی',
      serialNumber: json['serialNumber'] as String? ?? '',
      condition: json['condition'] as String? ?? 'عالی',
      location: json['location'] as String? ?? '',
      status: json['status'] as String? ?? 'available',
      currentBorrowerName: json['currentBorrowerName'] as String?,
      borrowedJalaliDate: json['borrowedJalaliDate'] as String?,
      dueJalaliDate: json['dueJalaliDate'] as String?,
    );
  }

  Map<String, dynamic> toJson() => {
        'assetId': assetId,
        'assetName': assetName,
        'category': category,
        'serialNumber': serialNumber,
        'condition': condition,
        'location': location,
        'status': status,
        'currentBorrowerName': currentBorrowerName,
        'borrowedJalaliDate': borrowedJalaliDate,
        'dueJalaliDate': dueJalaliDate,
      };

  AssetModel copyWith({
    String? assetName,
    String? category,
    String? serialNumber,
    String? condition,
    String? location,
    String? status,
    String? currentBorrowerName,
    String? borrowedJalaliDate,
    String? dueJalaliDate,
  }) {
    return AssetModel(
      assetId: assetId,
      assetName: assetName ?? this.assetName,
      category: category ?? this.category,
      serialNumber: serialNumber ?? this.serialNumber,
      condition: condition ?? this.condition,
      location: location ?? this.location,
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
  final LocalAppDatabase _database;

  EquipmentRepository(this._apiClient, this._database);

  /// دریافت لیست کامل اموال و تجهیزات از API سرور با fallback دیتابیس محلی
  Future<Result<List<AssetModel>>> getAssets() async {
    // 1. Try online API if authenticated
    if (_apiClient.isAuthenticated) {
      final apiResult = await _apiClient.get<List<AssetModel>>(
        ApiEndpoints.equipment,
        fromJson: (json) {
          final list = (json as List<dynamic>?) ?? [];
          return list.map((item) => AssetModel.fromJson(item as Map<String, dynamic>)).toList();
        },
      );

      if (apiResult.isSuccess) {
        return apiResult;
      }
    }

    // 2. Local Drift SQLite database fallback
    await _database.getAllEquipment(); // Seed initial if needed
    final localRows = await _database.getAllEquipment();
    final assets = localRows.map((r) => AssetModel.fromLocalData(r)).toList();
    return Result.success(assets);
  }

  /// تعریف مال / تجهیز جدید در سیستم
  Future<Result<AssetModel>> createAsset({
    required String assetName,
    required String category,
    required String serialNumber,
    required String condition,
    required String location,
  }) async {
    final now = DateTime.now().toUtc();
    final newAssetId = 'ast-${DateTime.now().millisecondsSinceEpoch}';

    final asset = AssetModel(
      assetId: newAssetId,
      assetName: assetName.trim(),
      category: category.trim(),
      serialNumber: serialNumber.trim(),
      condition: condition.trim(),
      location: location.trim(),
      status: 'available',
    );

    // 1. Try online API
    final apiResult = await _apiClient.post<AssetModel>(
      ApiEndpoints.equipment,
      data: asset.toJson(),
      fromJson: (json) => AssetModel.fromJson(json as Map<String, dynamic>),
    );

    // 2. Save into Drift local database
    await _database.upsertEquipment(
      LocalEquipmentAssetsCompanion.insert(
        assetId: newAssetId,
        assetName: assetName.trim(),
        category: category.trim(),
        serialNumber: serialNumber.trim(),
        condition: Value(condition.trim()),
        location: location.trim(),
        status: const Value('available'),
        createdAtUtc: now,
        updatedAtUtc: now,
      ),
    );

    if (apiResult.isSuccess) {
      return apiResult;
    }
    return Result.success(asset);
  }

  /// ویرایش اطلاعات مال / تجهیز موجود
  Future<Result<AssetModel>> updateAsset({
    required String assetId,
    required String assetName,
    required String category,
    required String serialNumber,
    required String condition,
    required String location,
    required String status,
    String? currentBorrowerName,
    String? borrowedJalaliDate,
    String? dueJalaliDate,
  }) async {
    final now = DateTime.now().toUtc();

    final asset = AssetModel(
      assetId: assetId,
      assetName: assetName.trim(),
      category: category.trim(),
      serialNumber: serialNumber.trim(),
      condition: condition.trim(),
      location: location.trim(),
      status: status,
      currentBorrowerName: currentBorrowerName,
      borrowedJalaliDate: borrowedJalaliDate,
      dueJalaliDate: dueJalaliDate,
    );

    // 1. Try online API
    final apiResult = await _apiClient.put<AssetModel>(
      ApiEndpoints.equipmentItem(assetId),
      data: asset.toJson(),
      fromJson: (json) => AssetModel.fromJson(json as Map<String, dynamic>),
    );

    // 2. Update Drift local database
    await _database.upsertEquipment(
      LocalEquipmentAssetsCompanion.insert(
        assetId: assetId,
        assetName: assetName.trim(),
        category: category.trim(),
        serialNumber: serialNumber.trim(),
        condition: Value(condition.trim()),
        location: location.trim(),
        status: Value(status),
        currentBorrowerName: Value(currentBorrowerName),
        borrowedJalaliDate: Value(borrowedJalaliDate),
        dueJalaliDate: Value(dueJalaliDate),
        createdAtUtc: now,
        updatedAtUtc: now,
      ),
    );

    if (apiResult.isSuccess) {
      return apiResult;
    }
    return Result.success(asset);
  }

  /// حذف مال / تجهیز با چک کردن عدم حضور در حالت امانت
  Future<Result<bool>> deleteAsset(String assetId) async {
    // Check if asset is currently loaned
    final inUse = await _database.isEquipmentInUse(assetId);
    if (inUse) {
      return Result.failure(const AppError(
        code: 'equipment.currently_loaned',
        message: 'امکان حذف کالایی که هم‌اکنون به امانت رفته وجود ندارد. ابتدا عودت کالا را ثبت نمایید.',
      ));
    }

    // 1. Try online API
    await _apiClient.delete<bool>(
      ApiEndpoints.equipmentItem(assetId),
      fromJson: (_) => true,
    );

    // 2. Delete from local database
    await _database.deleteEquipment(assetId);

    return Result.success(true);
  }

  /// ثبت امانت دادن مال
  Future<Result<AssetModel>> borrowAsset({
    required String assetId,
    required String borrowerName,
    required String borrowerType,
    required String dueDateJalali,
    String? depositNotes,
  }) async {
    final now = DateTime.now().toUtc();
    final localRows = await _database.getAllEquipment();
    final existing = localRows.firstWhere(
      (e) => e.assetId == assetId,
      orElse: () => LocalEquipmentAssetData(
        assetId: assetId,
        assetName: 'تجهیز کاربردی',
        category: 'عمومی',
        serialNumber: 'SN-001',
        condition: 'عالی',
        location: 'انبار',
        status: 'available',
        createdAtUtc: now,
        updatedAtUtc: now,
      ),
    );

    await _database.upsertEquipment(
      LocalEquipmentAssetsCompanion.insert(
        assetId: assetId,
        assetName: existing.assetName,
        category: existing.category,
        serialNumber: existing.serialNumber,
        condition: Value(existing.condition),
        location: existing.location,
        status: const Value('loaned'),
        currentBorrowerName: Value(borrowerName),
        borrowedJalaliDate: const Value('امروز'),
        dueJalaliDate: Value(dueDateJalali),
        createdAtUtc: existing.createdAtUtc,
        updatedAtUtc: now,
      ),
    );

    return Result.success(
      AssetModel(
        assetId: assetId,
        assetName: existing.assetName,
        category: existing.category,
        serialNumber: existing.serialNumber,
        condition: existing.condition,
        location: existing.location,
        status: 'loaned',
        currentBorrowerName: borrowerName,
        borrowedJalaliDate: 'امروز',
        dueJalaliDate: dueDateJalali,
      ),
    );
  }

  /// ثبت عودت مال
  Future<Result<AssetModel>> returnAsset({
    required String assetId,
    required String conditionOnReturn,
  }) async {
    final now = DateTime.now().toUtc();
    final localRows = await _database.getAllEquipment();
    final existing = localRows.firstWhere(
      (e) => e.assetId == assetId,
      orElse: () => LocalEquipmentAssetData(
        assetId: assetId,
        assetName: 'تجهیز کاربردی',
        category: 'عمومی',
        serialNumber: 'SN-001',
        condition: 'عالی',
        location: 'انبار',
        status: 'available',
        createdAtUtc: now,
        updatedAtUtc: now,
      ),
    );

    await _database.upsertEquipment(
      LocalEquipmentAssetsCompanion.insert(
        assetId: assetId,
        assetName: existing.assetName,
        category: existing.category,
        serialNumber: existing.serialNumber,
        condition: Value(conditionOnReturn),
        location: existing.location,
        status: const Value('available'),
        currentBorrowerName: const Value(null),
        borrowedJalaliDate: const Value(null),
        dueJalaliDate: const Value(null),
        createdAtUtc: existing.createdAtUtc,
        updatedAtUtc: now,
      ),
    );

    return Result.success(
      AssetModel(
        assetId: assetId,
        assetName: existing.assetName,
        category: existing.category,
        serialNumber: existing.serialNumber,
        condition: conditionOnReturn,
        location: existing.location,
        status: 'available',
        currentBorrowerName: null,
        borrowedJalaliDate: null,
        dueJalaliDate: null,
      ),
    );
  }
}

