import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';

final managerRepositoryProvider = Provider<ManagerRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return ManagerRepository(apiClient);
});

class OperationalSummaryModel {
  final int todayClassesCount;
  final int todayActiveStudentsCount;
  final int todayAbsencesCount;
  final int overdueInstallmentsCount;
  final int todayRevenueTomans;
  final int monthlyRevenueTomans;
  final int roomUtilizationRatePercent;
  final int churnRiskCount;

  OperationalSummaryModel({
    required this.todayClassesCount,
    required this.todayActiveStudentsCount,
    required this.todayAbsencesCount,
    required this.overdueInstallmentsCount,
    required this.todayRevenueTomans,
    required this.monthlyRevenueTomans,
    required this.roomUtilizationRatePercent,
    required this.churnRiskCount,
  });
}

class ExpenseItemModel {
  final String expenseId;
  final String category; // 'اجاره آتلیه', 'حقوق و دستمزد', 'ملزومات هنری', 'تجهیزات و ابزار', 'قبوض و نگهداری', 'بازاریابی و تبلیغات'
  final int amountTomans;
  final String jalaliDate;
  final String description;
  final String status; // 'approved', 'pending'

  ExpenseItemModel({
    required this.expenseId,
    required this.category,
    required this.amountTomans,
    required this.jalaliDate,
    required this.description,
    required this.status,
  });
}

class PosReconciliationModel {
  final String terminalId;
  final int totalPosTransactionsCount;
  final int totalPosAmountTomans;
  final int totalCashAmountTomans;
  final String settlementStatusJalali;
  final bool isSettled;

  PosReconciliationModel({
    required this.terminalId,
    required this.totalPosTransactionsCount,
    required this.totalPosAmountTomans,
    required this.totalCashAmountTomans,
    required this.settlementStatusJalali,
    required this.isSettled,
  });

  PosReconciliationModel copyWith({
    bool? isSettled,
    String? settlementStatusJalali,
  }) {
    return PosReconciliationModel(
      terminalId: terminalId,
      totalPosTransactionsCount: totalPosTransactionsCount,
      totalPosAmountTomans: totalPosAmountTomans,
      totalCashAmountTomans: totalCashAmountTomans,
      settlementStatusJalali: settlementStatusJalali ?? this.settlementStatusJalali,
      isSettled: isSettled ?? this.isSettled,
    );
  }
}

class ManagerRepository {
  final ApiClient _apiClient;

  ManagerRepository(this._apiClient);

  Future<Result<OperationalSummaryModel>> getOperationalSummary() async {
    return Result.success(
      OperationalSummaryModel(
        todayClassesCount: 12,
        todayActiveStudentsCount: 142,
        todayAbsencesCount: 4,
        overdueInstallmentsCount: 2,
        todayRevenueTomans: 14800000,
        monthlyRevenueTomans: 185000000,
        roomUtilizationRatePercent: 88,
        churnRiskCount: 3,
      ),
    );
  }

  Future<Result<List<ExpenseItemModel>>> getExpenses() async {
    return Result.success([
      ExpenseItemModel(
        expenseId: 'exp-01',
        category: 'ملزومات هنری',
        amountTomans: 2800000,
        jalaliDate: '۱۴۰۳/۰۶/۰۲',
        description: 'خرید مقوای آبرنگ فابریانو و رنگ روغن وینزور برای آتلیه نقاشی',
        status: 'approved',
      ),
      ExpenseItemModel(
        expenseId: 'exp-02',
        category: 'قبوض و نگهداری',
        amountTomans: 1200000,
        jalaliDate: '۱۴۰۳/۰۶/۰۴',
        description: 'سرویس دوره‌ای پروژکتور سالن همایش و سیستم تهویه',
        status: 'approved',
      ),
    ]);
  }

  Future<Result<ExpenseItemModel>> logExpense({
    required String category,
    required int amountTomans,
    required String description,
  }) async {
    final newExpense = ExpenseItemModel(
      expenseId: 'exp-${DateTime.now().millisecondsSinceEpoch}',
      category: category,
      amountTomans: amountTomans,
      jalaliDate: 'امروز',
      description: description,
      status: 'approved',
    );

    return Result.success(newExpense);
  }

  Future<Result<PosReconciliationModel>> getPosReconciliation() async {
    return Result.success(
      PosReconciliationModel(
        terminalId: 'POS-TEP-8841',
        totalPosTransactionsCount: 18,
        totalPosAmountTomans: 12400000,
        totalCashAmountTomans: 2400000,
        settlementStatusJalali: 'در انتظار بستن شیفت کاری منشی',
        isSettled: false,
      ),
    );
  }

  Future<Result<bool>> settleDailyPos() async {
    return Result.success(true);
  }
}
