import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/manager_repository.dart';
import '../../../core/result.dart';

class ManagerState {
  final OperationalSummaryModel? summary;
  final List<ExpenseItemModel> expenses;
  final PosReconciliationModel? reconciliation;
  final bool isLoading;
  final bool isExpenseSaved;
  final bool isSettledSuccess;
  final String? errorMessage;

  const ManagerState({
    this.summary,
    this.expenses = const [],
    this.reconciliation,
    this.isLoading = false,
    this.isExpenseSaved = false,
    this.isSettledSuccess = false,
    this.errorMessage,
  });

  ManagerState copyWith({
    OperationalSummaryModel? summary,
    List<ExpenseItemModel>? expenses,
    PosReconciliationModel? reconciliation,
    bool? isLoading,
    bool? isExpenseSaved,
    bool? isSettledSuccess,
    String? errorMessage,
  }) {
    return ManagerState(
      summary: summary ?? this.summary,
      expenses: expenses ?? this.expenses,
      reconciliation: reconciliation ?? this.reconciliation,
      isLoading: isLoading ?? this.isLoading,
      isExpenseSaved: isExpenseSaved ?? this.isExpenseSaved,
      isSettledSuccess: isSettledSuccess ?? this.isSettledSuccess,
      errorMessage: errorMessage,
    );
  }
}

final managerControllerProvider = StateNotifierProvider<ManagerController, ManagerState>((ref) {
  final repository = ref.watch(managerRepositoryProvider);
  return ManagerController(repository);
});

class ManagerController extends StateNotifier<ManagerState> {
  final ManagerRepository _repository;

  ManagerController(this._repository) : super(const ManagerState()) {
    loadAllData();
  }

  Future<void> loadAllData() async {
    state = state.copyWith(isLoading: true);

    final summaryRes = await _repository.getOperationalSummary();
    final expensesRes = await _repository.getExpenses();
    final posRes = await _repository.getPosReconciliation();

    state = state.copyWith(
      isLoading: false,
      summary: summaryRes.isSuccess ? summaryRes.value : null,
      expenses: expensesRes.isSuccess ? expensesRes.value : [],
      reconciliation: posRes.isSuccess ? posRes.value : null,
    );
  }

  Future<Result<ExpenseItemModel>> logExpense({
    required String category,
    required int amountTomans,
    required String description,
    String? receiptAttachmentPath,
  }) async {
    final result = await _repository.logExpense(
      category: category,
      amountTomans: amountTomans,
      description: description,
      receiptAttachmentPath: receiptAttachmentPath,
    );

    if (result.isSuccess) {
      final newExp = result.value;
      state = state.copyWith(
        isExpenseSaved: true,
        expenses: [newExp, ...state.expenses],
      );
      return Result.success(newExp);
    } else {
      state = state.copyWith(errorMessage: result.error.message);
      return result;
    }
  }

  Future<Result<bool>> settleDailyShift({
    int? actualPosSlipAmountTomans,
    int? actualCashCountTomans,
    String? notes,
    String? supervisorName,
  }) async {
    final terminalId = state.reconciliation?.terminalId ?? 'POS-01';
    final actualPos = actualPosSlipAmountTomans ?? state.reconciliation?.totalPosAmountTomans ?? 0;
    final actualCash = actualCashCountTomans ?? state.reconciliation?.totalCashAmountTomans ?? 0;
    final expectedPos = state.reconciliation?.totalPosAmountTomans ?? 0;
    final expectedCash = state.reconciliation?.totalCashAmountTomans ?? 0;

    final result = await _repository.settleDailyPos(
      terminalId: terminalId,
      actualPosSlipAmountTomans: actualPos,
      actualCashCountTomans: actualCash,
      expectedPosAmountTomans: expectedPos,
      expectedCashAmountTomans: expectedCash,
      notes: notes,
      supervisorName: supervisorName,
    );

    if (result.isSuccess) {
      final nowStr = 'تسویه شده در تاریخ ${DateTime.now().hour}:${DateTime.now().minute.toString().padLeft(2, "0")}';
      final updatedRecon = state.reconciliation?.copyWith(
        isSettled: true,
        settlementStatusJalali: 'شیفت کاری با موفقیت بسته و تسویه شد',
        actualPosSlipAmountTomans: actualPos,
        actualCashCountTomans: actualCash,
        notes: notes,
        supervisorName: supervisorName ?? 'مدیریت کشیک',
        settledAtJalali: nowStr,
      );

      state = state.copyWith(
        isSettledSuccess: true,
        reconciliation: updatedRecon,
      );
    }
    return result;
  }
}
