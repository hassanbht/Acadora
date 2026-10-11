import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/jalali_utils.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';
import 'pos_terminal_repository.dart';

// ---------------------------------------------------------------------------
// Enums & Model
// ---------------------------------------------------------------------------

enum SettlementStatus { pending, approved, discrepancy }

class CashierSettlementModel {
  final String id;
  final String cashierName;
  final String branchId;
  final String branchName;
  final String jalaliDate;
  final int cashAmountRials;
  final int posAmountRials;
  final int cardToCardAmountRials;
  final int expectedTotalRials;
  final int actualSubmittedRials;
  final int discrepancyRials;
  final SettlementStatus status;
  final String? managerNote;
  final DateTime? createdAtUtc;

  const CashierSettlementModel({
    required this.id,
    required this.cashierName,
    required this.branchId,
    required this.branchName,
    required this.jalaliDate,
    required this.cashAmountRials,
    required this.posAmountRials,
    required this.cardToCardAmountRials,
    required this.expectedTotalRials,
    required this.actualSubmittedRials,
    required this.discrepancyRials,
    required this.status,
    this.managerNote,
    this.createdAtUtc,
  });

  factory CashierSettlementModel.fromJson(Map<String, dynamic> json) {
    final statusStr = json['status']?.toString().toLowerCase() ?? 'pending';
    SettlementStatus status;
    if (statusStr == 'approved') {
      status = SettlementStatus.approved;
    } else if (statusStr == 'discrepancy') {
      status = SettlementStatus.discrepancy;
    } else {
      status = SettlementStatus.pending;
    }

    final cashRials = (json['cashAmountRials'] as num?)?.toInt() ?? 0;
    final posRials = (json['posAmountRials'] as num?)?.toInt() ?? 0;
    final c2cRials = (json['cardToCardAmountRials'] as num?)?.toInt() ?? 0;
    final expected = (json['expectedTotalRials'] as num?)?.toInt() ??
        (cashRials + posRials + c2cRials);
    final actual = (json['actualSubmittedRials'] as num?)?.toInt() ?? 0;
    final discrepancy =
        (json['discrepancyRials'] as num?)?.toInt() ?? (actual - expected);

    final rawCreated = json['createdAtUtc'] ?? json['createdAt'];
    DateTime? createdAtUtc;
    if (rawCreated != null) {
      createdAtUtc = DateTime.tryParse(rawCreated.toString());
    }

    String jalaliDate = json['jalaliDate']?.toString() ?? '';
    if (jalaliDate.isEmpty && createdAtUtc != null) {
      jalaliDate = JalaliUtils.formatJalali(createdAtUtc);
    }

    return CashierSettlementModel(
      id: json['id']?.toString() ?? '',
      cashierName: json['cashierName']?.toString() ?? json['staffName']?.toString() ?? '',
      branchId: json['branchId']?.toString() ?? '',
      branchName: json['branchName']?.toString() ??
          json['branch']?['name']?.toString() ?? '',
      jalaliDate: jalaliDate,
      cashAmountRials: cashRials,
      posAmountRials: posRials,
      cardToCardAmountRials: c2cRials,
      expectedTotalRials: expected,
      actualSubmittedRials: actual,
      discrepancyRials: discrepancy,
      status: status,
      managerNote: json['managerNote']?.toString(),
      createdAtUtc: createdAtUtc,
    );
  }

  Map<String, dynamic> toJson() => {
        'cashierName': cashierName,
        'branchId': branchId.isNotEmpty ? branchId : null,
        'branchName': branchName,
        'cashAmountRials': cashAmountRials,
        'posAmountRials': posAmountRials,
        'cardToCardAmountRials': cardToCardAmountRials,
        'expectedTotalRials': expectedTotalRials,
        'actualSubmittedRials': actualSubmittedRials,
        'discrepancyRials': discrepancyRials,
        if (createdAtUtc != null) 'createdAtUtc': createdAtUtc!.toIso8601String(),
      };

  CashierSettlementModel copyWith({
    String? id,
    String? cashierName,
    String? branchId,
    String? branchName,
    String? jalaliDate,
    int? cashAmountRials,
    int? posAmountRials,
    int? cardToCardAmountRials,
    int? expectedTotalRials,
    int? actualSubmittedRials,
    int? discrepancyRials,
    SettlementStatus? status,
    String? managerNote,
    DateTime? createdAtUtc,
  }) {
    return CashierSettlementModel(
      id: id ?? this.id,
      cashierName: cashierName ?? this.cashierName,
      branchId: branchId ?? this.branchId,
      branchName: branchName ?? this.branchName,
      jalaliDate: jalaliDate ?? this.jalaliDate,
      cashAmountRials: cashAmountRials ?? this.cashAmountRials,
      posAmountRials: posAmountRials ?? this.posAmountRials,
      cardToCardAmountRials:
          cardToCardAmountRials ?? this.cardToCardAmountRials,
      expectedTotalRials: expectedTotalRials ?? this.expectedTotalRials,
      actualSubmittedRials: actualSubmittedRials ?? this.actualSubmittedRials,
      discrepancyRials: discrepancyRials ?? this.discrepancyRials,
      status: status ?? this.status,
      managerNote: managerNote ?? this.managerNote,
      createdAtUtc: createdAtUtc ?? this.createdAtUtc,
    );
  }
}

// ---------------------------------------------------------------------------
// Repository
// ---------------------------------------------------------------------------

class CashierSettlementRepository extends ChangeNotifier {
  final ApiClient? _apiClient;

  CashierSettlementRepository(this._apiClient) {
    _load();
  }

  final List<CashierSettlementModel> _settlements = [];
  final List<BranchOption> _branches = [];
  bool _isLoading = false;
  String? _error;

  List<CashierSettlementModel> get settlements =>
      List.unmodifiable(_settlements);
  List<BranchOption> get branches => List.unmodifiable(_branches);
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> _load() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    await Future.wait([
      _fetchSettlements(),
      _fetchBranches(),
    ]);

    _isLoading = false;
    notifyListeners();
  }

  Future<void> refresh() => _load();

  Future<void> _fetchSettlements() async {
    if (_apiClient == null) return;
    try {
      final res = await _apiClient.get<List<CashierSettlementModel>>(
        ApiEndpoints.cashierSettlements,
        fromJson: (json) {
          final list = json is List ? json : (json['items'] as List? ?? []);
          return list
              .whereType<Map<String, dynamic>>()
              .map(CashierSettlementModel.fromJson)
              .toList();
        },
      );
      if (res.isSuccess) {
        _settlements
          ..clear()
          ..addAll(res.value);
        _error = null;
      } else {
        _error = res.error.message;
      }
    } catch (_) {
      _error = 'خطا در ارتباط با سرور';
    }
  }

  Future<void> _fetchBranches() async {
    if (_apiClient == null) return;
    try {
      final res = await _apiClient.get<List<BranchOption>>(
        ApiEndpoints.branches,
        fromJson: (json) {
          final list = json is List ? json : (json['items'] as List? ?? []);
          return list
              .whereType<Map<String, dynamic>>()
              .map(BranchOption.fromJson)
              .toList();
        },
      );
      if (res.isSuccess && res.value.isNotEmpty) {
        _branches
          ..clear()
          ..addAll(res.value);
      }
    } catch (_) {}
  }

  static const AppError _noServer = AppError(
      code: 'feature.unavailable',
      message: 'Cashier settlement repository has no server connection');

  /// Phase 6: server-authoritative create — the row is added only with the server's record (id,
  /// status and discrepancy are computed by the server); a rejection adds nothing.
  Future<Result<CashierSettlementModel>> addSettlement(
      CashierSettlementModel settlement) async {
    final api = _apiClient;
    if (api == null) return Result.failure(_noServer);
    final res = await api.post<CashierSettlementModel>(
      ApiEndpoints.cashierSettlements,
      data: settlement.toJson(),
      fromJson: (json) =>
          CashierSettlementModel.fromJson(json as Map<String, dynamic>),
    );
    if (res.isFailure) return res;
    if (res.value.id.isEmpty) {
      return Result.failure(const AppError(
          code: 'server_error', message: 'Server returned a settlement without id'));
    }
    _settlements.insert(0, res.value);
    notifyListeners();
    return res;
  }

  /// Phase 6: the settlement becomes "approved" only when the server approved it; the local row is
  /// replaced with the server's record.
  Future<Result<CashierSettlementModel>> approveSettlement(
      String id, String? note) async {
    final api = _apiClient;
    if (api == null) return Result.failure(_noServer);
    final index = _settlements.indexWhere((s) => s.id == id);
    if (index == -1) {
      return Result.failure(
          const AppError(code: 'not_found', message: 'Settlement not found'));
    }
    final current = _settlements[index];
    final res = await api.put<CashierSettlementModel>(
      ApiEndpoints.approveCashierSettlement(id),
      data: {'managerNote': note},
      fromJson: (json) {
        final body = json is Map<String, dynamic> ? json : <String, dynamic>{};
        final record = body['settlement'];
        if (record is Map<String, dynamic>) {
          return CashierSettlementModel.fromJson(record);
        }
        return current.copyWith(
            status: SettlementStatus.approved, managerNote: note);
      },
    );
    if (res.isFailure) return res;
    final i = _settlements.indexWhere((s) => s.id == id);
    if (i != -1) {
      _settlements[i] = res.value;
      notifyListeners();
    }
    return res;
  }

  /// Phase 6: the backend exposes no edit endpoint for cashier settlements (only list / create /
  /// approve / get), so an edit is never applied on this device only.
  Future<Result<CashierSettlementModel>> updateSettlement(
      String id, CashierSettlementModel updated) async {
    return Result.failure(const AppError(
        code: 'feature.unavailable',
        message: 'Cashier settlement edit endpoint does not exist on the server'));
  }

  /// Phase 6: the backend exposes no delete endpoint for cashier settlements; nothing is removed
  /// locally and the caller gets a failure (the old code reported success even on error).
  Future<Result<bool>> deleteSettlement(String id) async {
    return Result.failure(const AppError(
        code: 'feature.unavailable',
        message: 'Cashier settlement delete endpoint does not exist on the server'));
  }
}

// ---------------------------------------------------------------------------
// Providers
// ---------------------------------------------------------------------------

final cashierSettlementRepositoryProvider =
    ChangeNotifierProvider<CashierSettlementRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return CashierSettlementRepository(apiClient);
});
