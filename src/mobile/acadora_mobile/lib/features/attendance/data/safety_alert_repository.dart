import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';

// ─── Models ─────────────────────────────────────────────────────────────────

enum SafetyAlertType {
  absentWithoutNotice,
  inBuildingNotInClass,
  notPickedUpOnTime,
  unauthorizedPickup;

  static SafetyAlertType fromString(String? value) {
    return switch (value) {
      'AbsentWithoutNotice' => SafetyAlertType.absentWithoutNotice,
      'InBuildingNotInClass' => SafetyAlertType.inBuildingNotInClass,
      'NotPickedUpOnTime' => SafetyAlertType.notPickedUpOnTime,
      'UnauthorizedPickup' => SafetyAlertType.unauthorizedPickup,
      _ => SafetyAlertType.absentWithoutNotice,
    };
  }

  String get displayLabel => switch (this) {
        SafetyAlertType.absentWithoutNotice => 'غیبت بدون اطلاع',
        SafetyAlertType.inBuildingNotInClass => 'در ساختمان، خارج از کلاس',
        SafetyAlertType.notPickedUpOnTime => 'عدم ترخیص در موعد',
        SafetyAlertType.unauthorizedPickup => 'ترخیص توسط شخص غیرمجاز',
      };
}

enum SafetyAlertStatus {
  active,
  acknowledged,
  resolved;

  static SafetyAlertStatus fromString(String? value) {
    return switch (value) {
      'Acknowledged' => SafetyAlertStatus.acknowledged,
      'Resolved' => SafetyAlertStatus.resolved,
      _ => SafetyAlertStatus.active,
    };
  }
}

class SafetyAlertModel {
  final String id;
  final String studentPersonId;
  final String? studentName;
  final SafetyAlertType type;
  final SafetyAlertStatus status;
  final String? sessionId;
  final String? notes;
  final String? resolutionNotes;
  final DateTime raisedAtUtc;
  final DateTime? acknowledgedAtUtc;
  final DateTime? resolvedAtUtc;

  const SafetyAlertModel({
    required this.id,
    required this.studentPersonId,
    this.studentName,
    required this.type,
    required this.status,
    this.sessionId,
    this.notes,
    this.resolutionNotes,
    required this.raisedAtUtc,
    this.acknowledgedAtUtc,
    this.resolvedAtUtc,
  });

  factory SafetyAlertModel.fromJson(Map<String, dynamic> json) {
    return SafetyAlertModel(
      id: json['id'] as String? ?? '',
      studentPersonId: json['studentPersonId'] as String? ?? '',
      studentName: json['studentName'] as String?,
      type: SafetyAlertType.fromString(json['type'] as String?),
      status: SafetyAlertStatus.fromString(json['status'] as String?),
      sessionId: json['sessionId'] as String?,
      notes: json['notes'] as String?,
      resolutionNotes: json['resolutionNotes'] as String?,
      raisedAtUtc: DateTime.tryParse(json['raisedAtUtc'] as String? ?? '') ??
          DateTime.now().toUtc(),
      acknowledgedAtUtc: json['acknowledgedAtUtc'] != null
          ? DateTime.tryParse(json['acknowledgedAtUtc'] as String)
          : null,
      resolvedAtUtc: json['resolvedAtUtc'] != null
          ? DateTime.tryParse(json['resolvedAtUtc'] as String)
          : null,
    );
  }
}

// ─── Repository ─────────────────────────────────────────────────────────────

final safetyAlertRepositoryProvider = Provider<SafetyAlertRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return SafetyAlertRepository(apiClient);
});

class SafetyAlertRepository {
  final ApiClient _apiClient;

  SafetyAlertRepository(this._apiClient);

  Future<Result<List<SafetyAlertModel>>> getActiveAlerts({
    String? studentPersonId,
  }) async {
    final path = studentPersonId != null
        ? '${ApiEndpoints.safetyAlerts}?studentPersonId=$studentPersonId&status=Active'
        : '${ApiEndpoints.safetyAlerts}?status=Active';

    return await _apiClient.get<List<SafetyAlertModel>>(
      path,
      fromJson: (json) {
        if (json is List) {
          return json
              .map((e) =>
                  SafetyAlertModel.fromJson(e as Map<String, dynamic>))
              .toList();
        }
        return [];
      },
    );
  }

  Future<Result<bool>> acknowledgeAlert(String alertId,
      {String notes = ''}) async {
    return await _apiClient.post<bool>(
      ApiEndpoints.acknowledgeSafetyAlert(alertId),
      data: {'notes': notes},
      fromJson: (_) => true,
    );
  }

  Future<Result<bool>> resolveAlert(String alertId,
      {required String resolutionNotes}) async {
    return await _apiClient.post<bool>(
      ApiEndpoints.resolveSafetyAlert(alertId),
      data: {'resolutionNotes': resolutionNotes},
      fromJson: (_) => true,
    );
  }
}

// ─── State & Controller ──────────────────────────────────────────────────────

class SafetyAlertState {
  final bool isLoading;
  final List<SafetyAlertModel> alerts;
  final String? errorMessage;
  final String? resolveError;

  const SafetyAlertState({
    this.isLoading = false,
    this.alerts = const [],
    this.errorMessage,
    this.resolveError,
  });

  SafetyAlertState copyWith({
    bool? isLoading,
    List<SafetyAlertModel>? alerts,
    String? errorMessage,
    String? resolveError,
    bool clearErrors = false,
  }) {
    return SafetyAlertState(
      isLoading: isLoading ?? this.isLoading,
      alerts: alerts ?? this.alerts,
      errorMessage: clearErrors ? null : (errorMessage ?? this.errorMessage),
      resolveError: clearErrors ? null : (resolveError ?? this.resolveError),
    );
  }

  int get activeCount =>
      alerts.where((a) => a.status == SafetyAlertStatus.active).length;
}

final safetyAlertControllerProvider =
    StateNotifierProvider<SafetyAlertController, SafetyAlertState>((ref) {
  final repository = ref.watch(safetyAlertRepositoryProvider);
  return SafetyAlertController(repository);
});

class SafetyAlertController extends StateNotifier<SafetyAlertState> {
  final SafetyAlertRepository _repository;

  SafetyAlertController(this._repository) : super(const SafetyAlertState());

  Future<void> loadActiveAlerts() async {
    state = state.copyWith(isLoading: true, clearErrors: true);
    final result = await _repository.getActiveAlerts();
    if (result.isSuccess) {
      state = state.copyWith(isLoading: false, alerts: result.value);
    } else {
      state = state.copyWith(
        isLoading: false,
        errorMessage: result.error.message,
      );
    }
  }

  Future<bool> acknowledgeAlert(String alertId, {String notes = ''}) async {
    final result =
        await _repository.acknowledgeAlert(alertId, notes: notes);
    if (result.isSuccess) {
      await loadActiveAlerts();
      return true;
    }
    state = state.copyWith(resolveError: result.error.message);
    return false;
  }

  Future<bool> resolveAlert(String alertId,
      {required String resolutionNotes}) async {
    if (resolutionNotes.trim().length < 10) {
      state = state.copyWith(
          resolveError: 'یادداشت حل‌وفصل باید حداقل ۱۰ کاراکتر داشته باشد');
      return false;
    }
    final result = await _repository.resolveAlert(alertId,
        resolutionNotes: resolutionNotes);
    if (result.isSuccess) {
      await loadActiveAlerts();
      return true;
    }
    state = state.copyWith(resolveError: result.error.message);
    return false;
  }
}
