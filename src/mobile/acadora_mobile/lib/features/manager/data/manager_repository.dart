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
  final String? receiptAttachmentPath;

  ExpenseItemModel({
    required this.expenseId,
    required this.category,
    required this.amountTomans,
    required this.jalaliDate,
    required this.description,
    required this.status,
    this.receiptAttachmentPath,
  });

  factory ExpenseItemModel.fromJson(Map<String, dynamic> json) {
    String jalali = '';
    if (json['expenseDateUtc'] != null) {
      final dt = DateTime.tryParse(json['expenseDateUtc'].toString());
      if (dt != null) {
        jalali = JalaliUtils.formatJalali(dt);
      }
    } else if (json['jalaliDate'] != null) {
      jalali = json['jalaliDate'].toString();
    }

    return ExpenseItemModel(
      expenseId: json['id']?.toString() ?? json['expenseId']?.toString() ?? '',
      category: mapCategoryFromBackend(json['category']?.toString()),
      amountTomans: (json['amountTomans'] as num?)?.toInt() ??
          (((json['amountRials'] as num?)?.toInt() ?? 0) ~/ 10),
      jalaliDate:
          jalali.isNotEmpty ? jalali : JalaliUtils.formatJalali(DateTime.now()),
      description:
          json['description']?.toString() ?? json['title']?.toString() ?? '',
      status: json['status']?.toString() ?? 'approved',
      receiptAttachmentPath: json['receiptAttachmentPath']?.toString(),
    );
  }

  static int mapCategoryToBackendId(String category) {
    switch (category) {
      case 'اجاره اتاق':
      case 'اجاره و مکان':
        return 1; // Rent
      case 'حقوق و دستمزد':
      case 'دستمزد و تنخواه':
        return 2; // Salary
      case 'قبوض و نگهداری':
      case 'قبوض و انرژی':
        return 3; // Utilities
      case 'ملزومات هنری':
      case 'ملزومات و ابزار':
        return 4; // Materials
      case 'تجهیزات و ابزار':
        return 5; // Equipment
      case 'بازاریابی و تبلیغات':
      case 'تبلیغات و مارکتینگ':
        return 7; // Marketing
      default:
        return 8; // Other
    }
  }

  static String mapCategoryFromBackend(String? cat) {
    if (cat == null) return 'سایر';
    final lower = cat.toLowerCase();
    if (lower == 'rent' || lower == '1') return 'اجاره اتاق';
    if (lower == 'salary' || lower == '2') return 'حقوق و دستمزد';
    if (lower == 'utilities' || lower == '3') return 'قبوض و نگهداری';
    if (lower == 'materials' || lower == 'artsupplies' || lower == '4') return 'ملزومات هنری';
    if (lower == 'equipment' || lower == '5') return 'تجهیزات و ابزار';
    if (lower == 'maintenance' || lower == '6') return 'تعمیر و نگهداری';
    if (lower == 'marketing' || lower == '7') return 'بازاریابی و تبلیغات';
    return cat;
  }
}

class ShiftTransactionItem {
  final String id;
  final String invoiceNumber;
  final String? studentName;
  final int amountTomans;
  final String paymentMethod; // 'pos' or 'cash'
  final DateTime? dateTimeUtc;
  final String timeJalali;

  const ShiftTransactionItem({
    required this.id,
    required this.invoiceNumber,
    this.studentName,
    required this.amountTomans,
    required this.paymentMethod,
    this.dateTimeUtc,
    required this.timeJalali,
  });
}

class PosReconciliationModel {
  final String terminalId;
  final String? terminalTitle;
  final String? bankName;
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

  // اطلاعات آخرین تسویه ثبت‌شده قبلی (مبنای شروع شیفت فعال جاری)
  final DateTime? lastSettlementTimeUtc;
  final String? lastSettlementJalali;
  final String? lastSettlementCashier;
  final int lastSettlementAmountTomans;
  final int lastSettlementDiscrepancyTomans;
  final List<ShiftTransactionItem> shiftItems;

  PosReconciliationModel({
    required this.terminalId,
    this.terminalTitle,
    this.bankName,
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
    this.lastSettlementTimeUtc,
    this.lastSettlementJalali,
    this.lastSettlementCashier,
    this.lastSettlementAmountTomans = 0,
    this.lastSettlementDiscrepancyTomans = 0,
    this.shiftItems = const [],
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
    String? terminalId,
    String? terminalTitle,
    String? bankName,
    int? totalPosTransactionsCount,
    int? totalPosAmountTomans,
    int? totalCashAmountTomans,
    bool? isSettled,
    String? settlementStatusJalali,
    int? actualPosSlipAmountTomans,
    int? actualCashCountTomans,
    int? discrepancyTomans,
    String? notes,
    String? supervisorName,
    String? settledAtJalali,
    DateTime? lastSettlementTimeUtc,
    String? lastSettlementJalali,
    String? lastSettlementCashier,
    int? lastSettlementAmountTomans,
    int? lastSettlementDiscrepancyTomans,
    List<ShiftTransactionItem>? shiftItems,
  }) {
    final newActualPos =
        actualPosSlipAmountTomans ?? this.actualPosSlipAmountTomans;
    final newActualCash = actualCashCountTomans ?? this.actualCashCountTomans;
    final newDiscrepancy = discrepancyTomans ??
        ((newActualPos + newActualCash) -
            ((totalPosAmountTomans ?? this.totalPosAmountTomans) +
                (totalCashAmountTomans ?? this.totalCashAmountTomans)));

    return PosReconciliationModel(
      terminalId: terminalId ?? this.terminalId,
      terminalTitle: terminalTitle ?? this.terminalTitle,
      bankName: bankName ?? this.bankName,
      totalPosTransactionsCount:
          totalPosTransactionsCount ?? this.totalPosTransactionsCount,
      totalPosAmountTomans: totalPosAmountTomans ?? this.totalPosAmountTomans,
      totalCashAmountTomans:
          totalCashAmountTomans ?? this.totalCashAmountTomans,
      actualPosSlipAmountTomans: newActualPos,
      actualCashCountTomans: newActualCash,
      discrepancyTomans: newDiscrepancy,
      notes: notes ?? this.notes,
      supervisorName: supervisorName ?? this.supervisorName,
      settledAtJalali: settledAtJalali ?? this.settledAtJalali,
      settlementStatusJalali:
          settlementStatusJalali ?? this.settlementStatusJalali,
      isSettled: isSettled ?? this.isSettled,
      lastSettlementTimeUtc:
          lastSettlementTimeUtc ?? this.lastSettlementTimeUtc,
      lastSettlementJalali:
          lastSettlementJalali ?? this.lastSettlementJalali,
      lastSettlementCashier:
          lastSettlementCashier ?? this.lastSettlementCashier,
      lastSettlementAmountTomans:
          lastSettlementAmountTomans ?? this.lastSettlementAmountTomans,
      lastSettlementDiscrepancyTomans:
          lastSettlementDiscrepancyTomans ?? this.lastSettlementDiscrepancyTomans,
      shiftItems: shiftItems ?? this.shiftItems,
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
    if (!_apiClient.isAuthenticated) {
      return Result.success(List.from(_expenses));
    }
    try {
      final res = await _apiClient.get<List<ExpenseItemModel>>(
        ApiEndpoints.expenses,
        fromJson: (json) {
          final list = (json as List<dynamic>?) ?? [];
          return list
              .map((item) =>
                  ExpenseItemModel.fromJson(item as Map<String, dynamic>))
              .toList();
        },
      );
      if (res.isSuccess && res.value.isNotEmpty) {
        _expenses.clear();
        _expenses.addAll(res.value);
        return res;
      }
    } catch (_) {}
    return Result.success(List.from(_expenses));
  }

  Future<Result<ExpenseItemModel>> logExpense({
    required String category,
    required int amountTomans,
    required String description,
    String? receiptAttachmentPath,
  }) async {
    final nowJalali = Jalali.now();
    final jalaliDate =
        '${JalaliUtils.toPersianDigits(nowJalali.year.toString())}/${JalaliUtils.toPersianDigits(nowJalali.month.toString().padLeft(2, '0'))}/${JalaliUtils.toPersianDigits(nowJalali.day.toString().padLeft(2, '0'))}';

    // ۱. ارسال به سرور از طریق API
    try {
      final postData = {
        'title': description.isNotEmpty ? description : category,
        'category': ExpenseItemModel.mapCategoryToBackendId(category),
        'amountRials': amountTomans * 10,
        'expenseDateUtc': DateTime.now().toUtc().toIso8601String(),
        'createdByPersonId': '00000000-0000-0000-0000-000000000000',
        'description': description,
        'receiptAttachmentPath': receiptAttachmentPath,
      };

      final apiRes = await _apiClient.post<ExpenseItemModel>(
        ApiEndpoints.expenses,
        data: postData,
        fromJson: (json) =>
            ExpenseItemModel.fromJson(json as Map<String, dynamic>),
      );

      if (apiRes.isSuccess) {
        _expenses.insert(0, apiRes.value);
        return apiRes;
      }
    } catch (_) {}

    final newExpense = ExpenseItemModel(
      expenseId: 'exp-${DateTime.now().millisecondsSinceEpoch}',
      category: category,
      amountTomans: amountTomans,
      jalaliDate: jalaliDate,
      description: description,
      status: 'approved',
      receiptAttachmentPath: receiptAttachmentPath,
    );

    _expenses.insert(0, newExpense);
    return Result.success(newExpense);
  }

  Future<Result<PosReconciliationModel>> getPosReconciliation() async {
    String terminalId = 'POS-01';
    String? terminalTitle;
    String? bankName;

    if (!_apiClient.isAuthenticated) {
      return Result.success(
        PosReconciliationModel(
          terminalId: terminalId,
          totalPosTransactionsCount: 0,
          totalPosAmountTomans: 0,
          totalCashAmountTomans: 0,
          actualPosSlipAmountTomans: 0,
          actualCashCountTomans: 0,
          settlementStatusJalali:
              'شیفت فعال — در انتظار ثبت تراکنش‌های کارتخوان و صندوق',
          isSettled: false,
          shiftItems: const [],
        ),
      );
    }

    // ۱. استعلام پایانه فعال کارت‌خوان از API رسمی
    try {
      final terminalsRes = await _apiClient.get<List<dynamic>>(
        ApiEndpoints.posTerminals,
        fromJson: (json) => json is List ? json : [],
      );
      if (terminalsRes.isSuccess && terminalsRes.value.isNotEmpty) {
        final activeTerm = terminalsRes.value.firstWhere(
          (t) => (t as Map<String, dynamic>)['isActive'] == true,
          orElse: () => terminalsRes.value.first,
        ) as Map<String, dynamic>;
        terminalId = activeTerm['terminalId']?.toString() ??
            activeTerm['terminal']?.toString() ??
            'POS-01';
        terminalTitle = activeTerm['title']?.toString() ??
            activeTerm['name']?.toString();
        bankName = activeTerm['bankName']?.toString() ??
            activeTerm['bank']?.toString();
      }
    } catch (_) {}

    // ۲. دریافت سوابق تسویه و شیفت‌های ثبت‌شده صندوق از API رسمی
    List<dynamic> settlements = [];
    try {
      final settlementsRes = await _apiClient.get<List<dynamic>>(
        ApiEndpoints.cashierSettlements,
        fromJson: (json) => json is List ? json : [],
      );
      if (settlementsRes.isSuccess && settlementsRes.value.isNotEmpty) {
        settlements = settlementsRes.value;
      }
    } catch (_) {}

    // استخراج اطلاعات آخرین تسویه ثبت‌شده (مبنای شروع شیفت فعال جاری)
    DateTime? lastSettlementTimeUtc;
    String? lastSettlementJalali;
    String? lastSettlementCashier;
    int lastSettlementAmountTomans = 0;
    int lastSettlementDiscrepancyTomans = 0;

    if (settlements.isNotEmpty) {
      final latest = settlements.first as Map<String, dynamic>;
      final rawCreated = latest['createdAtUtc'] ?? latest['createdAt'];
      if (rawCreated != null) {
        lastSettlementTimeUtc = DateTime.tryParse(rawCreated.toString());
      }
      lastSettlementJalali = latest['jalaliDate']?.toString();
      if ((lastSettlementJalali == null || lastSettlementJalali.isEmpty) && lastSettlementTimeUtc != null) {
        final local = lastSettlementTimeUtc.toLocal();
        lastSettlementJalali = '${JalaliUtils.formatJalali(local)} ساعت ${local.hour.toString().padLeft(2, "0")}:${local.minute.toString().padLeft(2, "0")}';
      }
      lastSettlementCashier = latest['cashierName']?.toString() ?? latest['staffName']?.toString();
      final expRials = (latest['expectedTotalRials'] as num?)?.toInt() ??
          (((latest['posAmountRials'] as num?)?.toInt() ?? 0) + ((latest['cashAmountRials'] as num?)?.toInt() ?? 0));
      lastSettlementAmountTomans = expRials ~/ 10;
      final discRials = (latest['discrepancyRials'] as num?)?.toInt() ?? 0;
      lastSettlementDiscrepancyTomans = discRials ~/ 10;

      if (latest['branchId'] != null && latest['branchId'].toString().isNotEmpty) {
        terminalId = latest['branchId'].toString();
      }
    }

    // ۳. دریافت فاکتورها و تراکنش‌های واقعی ثبت‌شده در سیستم
    int currentShiftPosTotalTomans = 0;
    int currentShiftCashTotalTomans = 0;
    final List<ShiftTransactionItem> shiftItems = [];

    try {
      final invoicesRes = await _apiClient.get<List<dynamic>>(
        ApiEndpoints.invoices,
        fromJson: (json) => json is List ? json : [],
      );
      if (invoicesRes.isSuccess && invoicesRes.value.isNotEmpty) {
        for (final item in invoicesRes.value) {
          if (item is Map<String, dynamic>) {
            final paidTomans = (item['paidAmountTomans'] as num?)?.toInt() ??
                (((item['paidAmountRials'] as num?)?.toInt() ?? 0) ~/ 10);
            if (paidTomans <= 0) continue;

            // تشخیص زمان فاکتور
            DateTime? invTime;
            final rawDate = item['paidAtUtc'] ?? item['updatedAtUtc'] ?? item['createdAtUtc'];
            if (rawDate != null) {
              invTime = DateTime.tryParse(rawDate.toString());
            }

            // فیلتر زمانی: فقط فاکتورهایی که پس از تاریخ آخرین تسویه ثبت شده‌اند در شیفت جاری محاسبه می‌شوند!
            if (lastSettlementTimeUtc != null && invTime != null) {
              if (!invTime.isAfter(lastSettlementTimeUtc)) {
                continue; // تراکنش قبل از آخرین تسویه است، بنابراین قبلاً تسویه شده و نادیده گرفته می‌شود.
              }
            }

            final method = item['paymentMethod']?.toString().toLowerCase() ?? '';
            final isCash = method.contains('cash') || method.contains('نقد');
            if (isCash) {
              currentShiftCashTotalTomans += paidTomans;
            } else {
              currentShiftPosTotalTomans += paidTomans;
            }

            String timeJalali = '';
            if (invTime != null) {
              final local = invTime.toLocal();
              timeJalali = '${JalaliUtils.formatJalali(local)} ساعت ${local.hour.toString().padLeft(2, "0")}:${local.minute.toString().padLeft(2, "0")}';
            }

            shiftItems.add(ShiftTransactionItem(
              id: item['id']?.toString() ?? '',
              invoiceNumber: item['invoiceNumber']?.toString() ?? 'فاکتور #${(item["id"]?.toString() ?? "").padRight(8).substring(0, 8)}',
              studentName: item['studentFullName']?.toString() ?? item['studentName']?.toString(),
              amountTomans: paidTomans,
              paymentMethod: isCash ? 'cash' : 'pos',
              dateTimeUtc: invTime,
              timeJalali: timeJalali,
            ));
          }
        }
      }
    } catch (_) {}

    final currentShiftTxCount = shiftItems.length;
    final String settlementStatus;
    if (currentShiftTxCount > 0) {
      settlementStatus = 'شیفت فعال در حال کار (${JalaliUtils.toPersianDigits(currentShiftTxCount.toString())} تراکنش جدید پس از آخرین تسویه)';
    } else if (lastSettlementJalali != null) {
      settlementStatus = 'شیفت جاری فعال (بدون تراکنش جدید پس از تسویه در $lastSettlementJalali)';
    } else {
      settlementStatus = 'شیفت فعال — در انتظار ثبت تراکنش‌های کارتخوان و صندوق';
    }

    return Result.success(
      PosReconciliationModel(
        terminalId: terminalId,
        terminalTitle: terminalTitle,
        bankName: bankName,
        totalPosTransactionsCount: currentShiftTxCount,
        totalPosAmountTomans: currentShiftPosTotalTomans,
        totalCashAmountTomans: currentShiftCashTotalTomans,
        actualPosSlipAmountTomans: currentShiftPosTotalTomans,
        actualCashCountTomans: currentShiftCashTotalTomans,
        discrepancyTomans: 0,
        settlementStatusJalali: settlementStatus,
        isSettled: false,
        lastSettlementTimeUtc: lastSettlementTimeUtc,
        lastSettlementJalali: lastSettlementJalali,
        lastSettlementCashier: lastSettlementCashier,
        lastSettlementAmountTomans: lastSettlementAmountTomans,
        lastSettlementDiscrepancyTomans: lastSettlementDiscrepancyTomans,
        shiftItems: shiftItems,
      ),
    );
  }

  Future<Result<bool>> settleDailyPos({
    String terminalId = 'POS-01',
    int actualPosSlipAmountTomans = 0,
    int actualCashCountTomans = 0,
    int expectedPosAmountTomans = 0,
    int expectedCashAmountTomans = 0,
    String? notes,
    String? supervisorName,
  }) async {
    final now = DateTime.now();
    final nowJalali = '${JalaliUtils.formatJalali(now)} ساعت ${now.hour.toString().padLeft(2, "0")}:${now.minute.toString().padLeft(2, "0")}';
    final totalExpected = expectedPosAmountTomans + expectedCashAmountTomans;
    final totalActual = actualPosSlipAmountTomans + actualCashCountTomans;
    final discrepancyTomans = totalActual - totalExpected;

    // ۱. ثبت تسویه در API رسمی تسویه‌های صندوقداران (/api/v1/finance/cashier-settlements)
    try {
      await _apiClient.post<dynamic>(
        ApiEndpoints.cashierSettlements,
        data: {
          'cashierName': supervisorName ?? 'مدیر شیفت',
          'branchId': terminalId,
          'branchName': 'پایانه $terminalId',
          'jalaliDate': nowJalali,
          'cashAmountRials': expectedCashAmountTomans * 10,
          'posAmountRials': expectedPosAmountTomans * 10,
          'cardToCardAmountRials': 0,
          'expectedTotalRials': totalExpected * 10,
          'actualSubmittedRials': totalActual * 10,
          'discrepancyRials': discrepancyTomans * 10,
          'status': 'approved',
          'managerNote': notes,
        },
        fromJson: (_) => true,
      );
    } catch (_) {}

    // ۲. ارسال به اندپوینت تسویه پایانه پوز (/api/v1/finance/reconciliation/settle)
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
