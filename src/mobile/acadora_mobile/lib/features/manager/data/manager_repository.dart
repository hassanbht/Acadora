import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shamsi_date/shamsi_date.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';
import '../../../core/jalali_utils.dart';
import '../../academic/data/academic_repository.dart';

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
  final int activeTeachersTodayCount;
  final int totalTeachersCount;
  final int totalCapacity;
  final int totalEnrolledStudentsCount;
  final String todayDayName;
  final String todayJalaliFormatted;
  final List<ClassGroupItem> todayClassesList;

  OperationalSummaryModel({
    required this.todayClassesCount,
    required this.todayActiveStudentsCount,
    required this.todayAbsencesCount,
    required this.overdueInstallmentsCount,
    required this.todayRevenueTomans,
    required this.monthlyRevenueTomans,
    required this.roomUtilizationRatePercent,
    required this.churnRiskCount,
    this.activeTeachersTodayCount = 0,
    this.totalTeachersCount = 0,
    this.totalCapacity = 0,
    this.totalEnrolledStudentsCount = 0,
    this.todayDayName = 'امروز',
    this.todayJalaliFormatted = '',
    this.todayClassesList = const [],
  });
}

class ExpenseItemModel {
  final String expenseId;
  final String
      category; // 'اجاره اتاق', 'حقوق و دستمزد', 'ملزومات هنری', 'تجهیزات و ابزار', 'قبوض و نگهداری', 'بازاریابی و تبلیغات'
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
  final int actualPosSlipAmountTomans;
  final int actualCashCountTomans;
  final int discrepancyTomans;
  final String? notes;
  final String? supervisorName;
  final String? settledAtJalali;
  final String settlementStatusJalali;
  final bool isSettled;

  PosReconciliationModel({
    required this.terminalId,
    required this.totalPosTransactionsCount,
    required this.totalPosAmountTomans,
    required this.totalCashAmountTomans,
    int? actualPosSlipAmountTomans,
    int? actualCashCountTomans,
    int? discrepancyTomans,
    this.notes,
    this.supervisorName,
    this.settledAtJalali,
    required this.settlementStatusJalali,
    required this.isSettled,
  })  : actualPosSlipAmountTomans =
            actualPosSlipAmountTomans ?? totalPosAmountTomans,
        actualCashCountTomans = actualCashCountTomans ?? totalCashAmountTomans,
        discrepancyTomans = discrepancyTomans ??
            ((actualPosSlipAmountTomans ?? totalPosAmountTomans) +
                (actualCashCountTomans ?? totalCashAmountTomans) -
                (totalPosAmountTomans + totalCashAmountTomans));

  int get systemTotalAmountTomans =>
      totalPosAmountTomans + totalCashAmountTomans;
  int get actualTotalAmountTomans =>
      actualPosSlipAmountTomans + actualCashCountTomans;

  PosReconciliationModel copyWith({
    bool? isSettled,
    String? settlementStatusJalali,
    int? actualPosSlipAmountTomans,
    int? actualCashCountTomans,
    int? discrepancyTomans,
    String? notes,
    String? supervisorName,
    String? settledAtJalali,
  }) {
    final newActualPos =
        actualPosSlipAmountTomans ?? this.actualPosSlipAmountTomans;
    final newActualCash = actualCashCountTomans ?? this.actualCashCountTomans;
    final newDiscrepancy = discrepancyTomans ??
        ((newActualPos + newActualCash) -
            (totalPosAmountTomans + totalCashAmountTomans));

    return PosReconciliationModel(
      terminalId: terminalId,
      totalPosTransactionsCount: totalPosTransactionsCount,
      totalPosAmountTomans: totalPosAmountTomans,
      totalCashAmountTomans: totalCashAmountTomans,
      actualPosSlipAmountTomans: newActualPos,
      actualCashCountTomans: newActualCash,
      discrepancyTomans: newDiscrepancy,
      notes: notes ?? this.notes,
      supervisorName: supervisorName ?? this.supervisorName,
      settledAtJalali: settledAtJalali ?? this.settledAtJalali,
      settlementStatusJalali:
          settlementStatusJalali ?? this.settlementStatusJalali,
      isSettled: isSettled ?? this.isSettled,
    );
  }
}

class ManagerRepository {
  final ApiClient _apiClient;

  ManagerRepository(this._apiClient);

  final List<ExpenseItemModel> _expenses = [];

  Future<Result<OperationalSummaryModel>> getOperationalSummary() async {
    final academicRepo = AcademicRepository.instance;
    final allClassGroups = academicRepo.classGroups;
    final allTeachers = academicRepo.teachers;

    final nowJalali = Jalali.now();
    // shamsi_date: weekDay 1 = شنبه (Saturday), ..., 7 = جمعه (Friday)
    final dayIndex = (nowJalali.weekDay - 1) % 7;
    const dayNames = [
      'شنبه',
      'یکشنبه',
      'دوشنبه',
      'سه‌شنبه',
      'چهارشنبه',
      'پنج‌شنبه',
      'جمعه'
    ];
    final currentDayName = dayNames[dayIndex];
    final jalaliFormatted =
        '${JalaliUtils.toPersianDigits(nowJalali.day.toString())} ${nowJalali.formatter.mN} ${JalaliUtils.toPersianDigits(nowJalali.year.toString())}';

    // Find classes running on current weekday
    final todayClasses = allClassGroups.where((cls) {
      return cls.schedulePatterns
          .any((p) => p.dayOfWeek == dayIndex || p.dayName == currentDayName);
    }).toList();

    final todayClassesCount = todayClasses.length;
    final activeTeachersTodayCount =
        todayClasses.map((c) => c.teacherId).toSet().length;
    final totalTeachersCount = allTeachers.length;

    final todayActiveStudents =
        todayClasses.fold<int>(0, (sum, c) => sum + c.enrolledCount);
    final totalEnrolledInAcademy =
        allClassGroups.fold<int>(0, (sum, c) => sum + c.enrolledCount);
    final totalAcademyCapacity =
        allClassGroups.fold<int>(0, (sum, c) => sum + c.capacity);

    final roomUtilization = totalAcademyCapacity > 0
        ? ((totalEnrolledInAcademy / totalAcademyCapacity) * 100)
            .round()
            .clamp(0, 100)
        : 0;

    const averageCourseTuitionTomans = 2850000;
    final estimatedMonthlyTuition =
        totalEnrolledInAcademy * averageCourseTuitionTomans;
    final monthlyRevenueTomans = estimatedMonthlyTuition;
    const todayRevenueTomans = 0;

    return Result.success(
      OperationalSummaryModel(
        todayClassesCount: todayClassesCount,
        todayActiveStudentsCount: todayActiveStudents,
        todayAbsencesCount: 0,
        overdueInstallmentsCount: 0,
        todayRevenueTomans: todayRevenueTomans,
        monthlyRevenueTomans: monthlyRevenueTomans,
        roomUtilizationRatePercent: roomUtilization,
        churnRiskCount: 0,
        activeTeachersTodayCount: activeTeachersTodayCount,
        totalTeachersCount: totalTeachersCount,
        totalCapacity: totalAcademyCapacity,
        totalEnrolledStudentsCount: totalEnrolledInAcademy,
        todayDayName: currentDayName,
        todayJalaliFormatted: jalaliFormatted,
        todayClassesList: todayClasses,
      ),
    );
  }

  Future<Result<List<ExpenseItemModel>>> getExpenses() async {
    return Result.success(List.from(_expenses));
  }

  Future<Result<ExpenseItemModel>> logExpense({
    required String category,
    required int amountTomans,
    required String description,
  }) async {
    final nowJalali = Jalali.now();
    final jalaliDate =
        '${JalaliUtils.toPersianDigits(nowJalali.year.toString())}/${JalaliUtils.toPersianDigits(nowJalali.month.toString().padLeft(2, '0'))}/${JalaliUtils.toPersianDigits(nowJalali.day.toString().padLeft(2, '0'))}';

    final newExpense = ExpenseItemModel(
      expenseId: 'exp-${DateTime.now().millisecondsSinceEpoch}',
      category: category,
      amountTomans: amountTomans,
      jalaliDate: jalaliDate,
      description: description,
      status: 'approved',
    );

    _expenses.insert(0, newExpense);
    return Result.success(newExpense);
  }

  Future<Result<PosReconciliationModel>> getPosReconciliation() async {
    try {
      final res = await _apiClient.get<PosReconciliationModel>(
        ApiEndpoints.posReconciliationDaily,
        fromJson: (json) {
          final m = json as Map<String, dynamic>;
          return PosReconciliationModel(
            terminalId: m['terminalId']?.toString() ?? 'POS-01',
            totalPosTransactionsCount:
                (m['totalPosTransactionsCount'] as num?)?.toInt() ?? 0,
            totalPosAmountTomans:
                (m['totalPosAmountTomans'] as num?)?.toInt() ?? 0,
            totalCashAmountTomans:
                (m['totalCashAmountTomans'] as num?)?.toInt() ?? 0,
            settlementStatusJalali: m['settlementStatusJalali']?.toString() ??
                'در انتظار بستن شیفت کاری منشی',
            isSettled: m['isSettled'] == true,
          );
        },
      );
      if (res.isSuccess) {
        return res;
      }
    } catch (_) {}

    return Result.success(
      PosReconciliationModel(
        terminalId: 'POS-01',
        totalPosTransactionsCount: 0,
        totalPosAmountTomans: 0,
        totalCashAmountTomans: 0,
        settlementStatusJalali: 'در انتظار بستن شیفت کاری منشی',
        isSettled: false,
      ),
    );
  }

  Future<Result<bool>> settleDailyPos({
    String terminalId = 'POS-01',
    int actualPosSlipAmountTomans = 0,
    int actualCashCountTomans = 0,
    String? notes,
    String? supervisorName,
  }) async {
    try {
      final res = await _apiClient.post<bool>(
        ApiEndpoints.posReconciliationSettle,
        data: {
          'terminalId': terminalId,
          'actualPosSlipAmountTomans': actualPosSlipAmountTomans,
          'actualCashCountTomans': actualCashCountTomans,
          'notes': notes,
          'supervisorName': supervisorName,
        },
        fromJson: (_) => true,
      );
      if (res.isSuccess) {
        return res;
      }
    } catch (_) {}

    return Result.success(true);
  }
}
