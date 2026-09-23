import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/jalali_utils.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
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

    String jalaliDate = json['jalaliDate']?.toString() ?? '';
    if (jalaliDate.isEmpty && json['createdAt'] != null) {
      try {
        final dt = DateTime.tryParse(json['createdAt'].toString());
        if (dt != null) jalaliDate = JalaliUtils.formatJalali(dt);
      } catch (_) {}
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

  Future<void> addSettlement(CashierSettlementModel settlement) async {
    if (_apiClient == null) {
      _settlements.insert(0, settlement);
      notifyListeners();
      return;
    }
    try {
      final res = await _apiClient.post<CashierSettlementModel>(
        ApiEndpoints.cashierSettlements,
        data: settlement.toJson(),
        fromJson: (json) =>
            CashierSettlementModel.fromJson(json as Map<String, dynamic>),
      );
      if (res.isSuccess) {
        _settlements.insert(0, res.value);
      } else {
        _settlements.insert(
          0,
          settlement.copyWith(
              id: 'local-${DateTime.now().millisecondsSinceEpoch}'),
        );
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> approveSettlement(String id, String? note) async {
    final index = _settlements.indexWhere((s) => s.id == id);
    if (index == -1) return;
    _settlements[index] = _settlements[index].copyWith(
      status: SettlementStatus.approved,
      managerNote: note,
    );
    notifyListeners();

    if (_apiClient == null) return;
    try {
      await _apiClient.put<bool>(
        ApiEndpoints.approveCashierSettlement(id),
        data: {'managerNote': note},
        fromJson: (_) => true,
      );
    } catch (_) {}
  }

  /// ویرایش تسویه صندوق (فقط برای تسویه‌های در وضعیت pending)
  Future<void> updateSettlement(
      String id, CashierSettlementModel updated) async {
    final index = _settlements.indexWhere((s) => s.id == id);
    if (index == -1) return;
    _settlements[index] = updated;
    notifyListeners();

    if (_apiClient == null) return;
    try {
      await _apiClient.put<bool>(
        ApiEndpoints.cashierSettlementById(id),
        data: updated.toJson(),
        fromJson: (_) => true,
      );
    } catch (_) {}
  }

  /// حذف تسویه صندوق (فقط برای تسویه‌های در وضعیت pending)
  Future<bool> deleteSettlement(String id) async {
    final index = _settlements.indexWhere((s) => s.id == id);
    if (index == -1) return false;
    if (_settlements[index].status == SettlementStatus.approved) return false;

    _settlements.removeAt(index);
    notifyListeners();

    if (_apiClient == null) return true;
    try {
      await _apiClient.delete<bool>(
        ApiEndpoints.cashierSettlementById(id),
        fromJson: (_) => true,
      );
      return true;
    } catch (_) {
      return true; // Optimistic delete
    }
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
