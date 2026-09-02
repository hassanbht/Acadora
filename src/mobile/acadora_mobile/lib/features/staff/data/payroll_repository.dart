import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';

// ─── Models ─────────────────────────────────────────────────────────────────

class PayrollPeriodModel {
  final String id;
  final int jalaliYear;
  final int jalaliMonth;
  final String title;
  final bool isClosed;

  const PayrollPeriodModel({
    required this.id,
    required this.jalaliYear,
    required this.jalaliMonth,
    required this.title,
    this.isClosed = false,
  });

  factory PayrollPeriodModel.fromJson(Map<String, dynamic> json) {
    return PayrollPeriodModel(
      id: json['id'] as String? ?? '',
      jalaliYear: json['jalaliYear'] as int? ?? 1405,
      jalaliMonth: json['jalaliMonth'] as int? ?? 1,
      title: json['title'] as String? ?? '',
      isClosed: json['isClosed'] as bool? ?? false,
    );
  }
}

class PayslipLineItemModel {
  final String? sessionId;
  final String courseTitle;
  final String? sessionDateUtc;
  final int studentCount;
  final int minutes;
  final int calculatedAmountTomans;
  final String? description;

  const PayslipLineItemModel({
    this.sessionId,
    required this.courseTitle,
    this.sessionDateUtc,
    this.studentCount = 0,
    this.minutes = 0,
    this.calculatedAmountTomans = 0,
    this.description,
  });

  factory PayslipLineItemModel.fromJson(Map<String, dynamic> json) {
    return PayslipLineItemModel(
      sessionId: json['SessionId'] as String?,
      courseTitle: json['CourseTitle'] as String? ?? '',
      sessionDateUtc: json['SessionDateUtc'] as String?,
      studentCount: json['StudentCount'] as int? ?? 0,
      minutes: json['Minutes'] as int? ?? 0,
      calculatedAmountTomans: json['calculatedAmountTomans'] as int? ?? 0,
      description: json['Description'] as String?,
    );
  }
}

class TeacherPayslipData {
  final String id;
  final String periodTitle;
  final String payrollModel;
  final int confirmedSessions;
  final int pendingUnconfirmedSessions;
  final int grossAmountTomans;
  final int netAmountTomans;
  final String status;
  final bool isApproved;
  final List<PayslipLineItemModel> lineItems;

  const TeacherPayslipData({
    required this.id,
    required this.periodTitle,
    required this.payrollModel,
    this.confirmedSessions = 0,
    this.pendingUnconfirmedSessions = 0,
    this.grossAmountTomans = 0,
    this.netAmountTomans = 0,
    required this.status,
    this.isApproved = false,
    this.lineItems = const [],
  });

  factory TeacherPayslipData.fromJson(
      Map<String, dynamic> json, String periodTitle) {
    return TeacherPayslipData(
      id: json['id'] as String? ?? '',
      periodTitle: periodTitle,
      payrollModel: json['payrollModel'] as String? ?? 'PerSession',
      confirmedSessions: json['confirmedSessions'] as int? ?? 0,
      pendingUnconfirmedSessions:
          json['pendingUnconfirmedSessions'] as int? ?? 0,
      grossAmountTomans: json['grossAmountTomans'] as int? ?? 0,
      netAmountTomans: json['netAmountTomans'] as int? ?? 0,
      status: json['status'] as String? ?? 'Draft',
      isApproved: json['status'] == 'Approved' || json['status'] == 'Paid',
      lineItems: (json['lineItems'] as List<dynamic>?)
              ?.map((e) =>
                  PayslipLineItemModel.fromJson(e as Map<String, dynamic>))
              .toList() ??
          [],
    );
  }
}

// ─── Repository ─────────────────────────────────────────────────────────────

final payrollRepositoryProvider = Provider<PayrollRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return PayrollRepository(apiClient);
});

class PayrollRepository {
  final ApiClient _apiClient;

  PayrollRepository(this._apiClient);

  Future<Result<List<PayrollPeriodModel>>> getPayrollPeriods() async {
    return await _apiClient.get<List<PayrollPeriodModel>>(
      ApiEndpoints.payrollPeriods,
      fromJson: (json) {
        if (json is List) {
          return json
              .map((e) =>
                  PayrollPeriodModel.fromJson(e as Map<String, dynamic>))
              .toList();
        }
        return [];
      },
    );
  }

  Future<Result<TeacherPayslipData>> generatePayslip({
    required String teacherPersonId,
    required String payrollPeriodId,
    required String periodTitle,
  }) async {
    return await _apiClient.post<TeacherPayslipData>(
      ApiEndpoints.generatePayslip,
      data: {
        'teacherPersonId': teacherPersonId,
        'payrollPeriodId': payrollPeriodId,
      },
      fromJson: (json) =>
          TeacherPayslipData.fromJson(json as Map<String, dynamic>, periodTitle),
    );
  }
}

// ─── State & Controller ──────────────────────────────────────────────────────

class PayrollState {
  final bool isLoadingPeriods;
  final bool isGenerating;
  final List<PayrollPeriodModel> periods;
  final PayrollPeriodModel? selectedPeriod;
  final TeacherPayslipData? generatedPayslip;
  final String? errorMessage;

  const PayrollState({
    this.isLoadingPeriods = false,
    this.isGenerating = false,
    this.periods = const [],
    this.selectedPeriod,
    this.generatedPayslip,
    this.errorMessage,
  });

  PayrollState copyWith({
    bool? isLoadingPeriods,
    bool? isGenerating,
    List<PayrollPeriodModel>? periods,
    PayrollPeriodModel? selectedPeriod,
    TeacherPayslipData? generatedPayslip,
    String? errorMessage,
    bool clearError = false,
  }) {
    return PayrollState(
      isLoadingPeriods: isLoadingPeriods ?? this.isLoadingPeriods,
      isGenerating: isGenerating ?? this.isGenerating,
      periods: periods ?? this.periods,
      selectedPeriod: selectedPeriod ?? this.selectedPeriod,
      generatedPayslip: generatedPayslip ?? this.generatedPayslip,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

final payrollControllerProvider =
    StateNotifierProvider<PayrollController, PayrollState>((ref) {
  final repository = ref.watch(payrollRepositoryProvider);
  return PayrollController(repository);
});

class PayrollController extends StateNotifier<PayrollState> {
  final PayrollRepository _repository;

  PayrollController(this._repository) : super(const PayrollState());

  Future<void> loadPeriods() async {
    state = state.copyWith(isLoadingPeriods: true, clearError: true);
    final result = await _repository.getPayrollPeriods();
    if (result.isSuccess) {
      final periods = result.value;
      state = state.copyWith(
        isLoadingPeriods: false,
        periods: periods,
        selectedPeriod: periods.isNotEmpty ? periods.first : null,
      );
    } else {
      state = state.copyWith(
        isLoadingPeriods: false,
        errorMessage: result.error.message,
      );
    }
  }

  void selectPeriod(PayrollPeriodModel period) {
    state = state.copyWith(selectedPeriod: period, generatedPayslip: null);
  }

  Future<void> generatePayslip(String teacherPersonId) async {
    if (state.selectedPeriod == null) {
      state = state.copyWith(errorMessage: 'لطفاً یک دوره محاسبه را انتخاب کنید');
      return;
    }
    state = state.copyWith(isGenerating: true, clearError: true);
    final result = await _repository.generatePayslip(
      teacherPersonId: teacherPersonId,
      payrollPeriodId: state.selectedPeriod!.id,
      periodTitle: state.selectedPeriod!.title,
    );
    if (result.isSuccess) {
      state = state.copyWith(
          isGenerating: false, generatedPayslip: result.value);
    } else {
      state = state.copyWith(
        isGenerating: false,
        errorMessage: result.error.message,
      );
    }
  }
}
