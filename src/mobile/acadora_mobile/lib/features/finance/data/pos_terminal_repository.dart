import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';

// ---------------------------------------------------------------------------
// Model
// ---------------------------------------------------------------------------

class PosTerminalModel {
  final String id;
  final String title;
  final String bankName;
  final String merchantId;
  final String terminalId;
  final String branchId;
  final String branchName;
  final String accountNumber;
  final bool isActive;

  const PosTerminalModel({
    required this.id,
    required this.title,
    required this.bankName,
    required this.merchantId,
    required this.terminalId,
    required this.branchId,
    required this.branchName,
    required this.accountNumber,
    this.isActive = true,
  });

  factory PosTerminalModel.fromJson(Map<String, dynamic> json) {
    return PosTerminalModel(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? json['name']?.toString() ?? '',
      bankName: json['bankName']?.toString() ?? json['bank']?.toString() ?? '',
      merchantId: json['merchantId']?.toString() ?? '',
      terminalId: json['terminalId']?.toString() ?? json['terminal']?.toString() ?? '',
      branchId: json['branchId']?.toString() ?? '',
      branchName: json['branchName']?.toString() ?? json['branch']?['name']?.toString() ?? '',
      accountNumber: json['accountNumber']?.toString() ?? json['iban']?.toString() ?? '',
      isActive: json['isActive'] == null ? true : json['isActive'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'title': title,
        'bankName': bankName,
        'merchantId': merchantId,
        'terminalId': terminalId,
        'branchId': branchId.isNotEmpty ? branchId : null,
        'branchName': branchName,
        'accountNumber': accountNumber,
        'isActive': isActive,
      };

  PosTerminalModel copyWith({
    String? id,
    String? title,
    String? bankName,
    String? merchantId,
    String? terminalId,
    String? branchId,
    String? branchName,
    String? accountNumber,
    bool? isActive,
  }) {
    return PosTerminalModel(
      id: id ?? this.id,
      title: title ?? this.title,
      bankName: bankName ?? this.bankName,
      merchantId: merchantId ?? this.merchantId,
      terminalId: terminalId ?? this.terminalId,
      branchId: branchId ?? this.branchId,
      branchName: branchName ?? this.branchName,
      accountNumber: accountNumber ?? this.accountNumber,
      isActive: isActive ?? this.isActive,
    );
  }
}

// ---------------------------------------------------------------------------
// Branch option (shared across finance screens)
// ---------------------------------------------------------------------------

class BranchOption {
  final String id;
  final String name;
  const BranchOption({required this.id, required this.name});

  factory BranchOption.fromJson(Map<String, dynamic> json) => BranchOption(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
      );
}

// ---------------------------------------------------------------------------
// Repository
// ---------------------------------------------------------------------------

class PosTerminalRepository extends ChangeNotifier {
  final ApiClient? _apiClient;

  PosTerminalRepository(this._apiClient) {
    _load();
  }

  final List<PosTerminalModel> _terminals = [];
  final List<BranchOption> _branches = [];
  bool _isLoading = false;
  String? _error;

  List<PosTerminalModel> get terminals => List.unmodifiable(_terminals);
  List<BranchOption> get branches => List.unmodifiable(_branches);
  bool get isLoading => _isLoading;
  String? get error => _error;

  Future<void> _load() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    await Future.wait([
      _fetchTerminals(),
      _fetchBranches(),
    ]);

    _isLoading = false;
    notifyListeners();
  }

  Future<void> refresh() => _load();

  Future<void> _fetchTerminals() async {
    if (_apiClient == null) return;
    try {
      final res = await _apiClient.get<List<PosTerminalModel>>(
        ApiEndpoints.posTerminals,
        fromJson: (json) {
          final list = json is List ? json : (json['items'] as List? ?? []);
          return list
              .whereType<Map<String, dynamic>>()
              .map(PosTerminalModel.fromJson)
              .toList();
        },
      );
      if (res.isSuccess) {
        _terminals
          ..clear()
          ..addAll(res.value);
      } else {
        _error = res.error.message;
      }
    } catch (e) {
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

  Future<void> addTerminal(PosTerminalModel terminal) async {
    if (_apiClient == null) return;
    try {
      final res = await _apiClient.post<PosTerminalModel>(
        ApiEndpoints.posTerminals,
        data: terminal.toJson(),
        fromJson: (json) =>
            PosTerminalModel.fromJson(json as Map<String, dynamic>),
      );
      if (res.isSuccess) {
        _terminals.insert(0, res.value);
      } else {
        _terminals.insert(
            0, terminal.copyWith(id: 'local-${DateTime.now().millisecondsSinceEpoch}'));
      }
      notifyListeners();
    } catch (_) {}
  }

  Future<void> updateTerminal(PosTerminalModel updated) async {
    final index = _terminals.indexWhere((t) => t.id == updated.id);
    if (index == -1) return;
    _terminals[index] = updated;
    notifyListeners();

    if (_apiClient == null) return;
    try {
      await _apiClient.put<bool>(
        ApiEndpoints.posTerminalDetail(updated.id),
        data: updated.toJson(),
        fromJson: (_) => true,
      );
    } catch (_) {}
  }

  Future<void> deleteTerminal(String id) async {
    _terminals.removeWhere((t) => t.id == id);
    notifyListeners();

    if (_apiClient == null) return;
    try {
      await _apiClient.delete<bool>(
        ApiEndpoints.posTerminalDetail(id),
        fromJson: (_) => true,
      );
    } catch (_) {}
  }

  Future<void> toggleStatus(String id) async {
    final index = _terminals.indexWhere((t) => t.id == id);
    if (index == -1) return;
    _terminals[index] =
        _terminals[index].copyWith(isActive: !_terminals[index].isActive);
    notifyListeners();

    if (_apiClient == null) return;
    try {
      await _apiClient.put<bool>(
        ApiEndpoints.togglePosTerminalActive(id),
        fromJson: (_) => true,
      );
    } catch (_) {}
  }
}

// ---------------------------------------------------------------------------
// Providers
// ---------------------------------------------------------------------------

final posTerminalRepositoryProvider =
    ChangeNotifierProvider<PosTerminalRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return PosTerminalRepository(apiClient);
});
