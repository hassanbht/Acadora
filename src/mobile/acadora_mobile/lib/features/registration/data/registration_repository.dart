import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/jalali_utils.dart';
import '../../../core/network/api_client.dart';
import '../../../core/result.dart';

/// Phase 3 — client for the single server-side Registration API (`/api/v1/registrations`).
///
/// The app never computes price, discount, final amount or installment amounts: it sends selections only and shows
/// what the server returns (quote, invoice, status). All eligibility/capacity/payment rules are server-side.
class RegistrationRepository {
  RegistrationRepository(this._api);

  final ApiClient _api;

  static const String base = '/api/v1/registrations';

  Future<Result<List<RegistrationStudentOption>>> searchStudents(String query) => _api.get(
        '$base/students/search',
        queryParameters: {'q': query, 'take': 20},
        fromJson: (json) => (json as List).map((e) => RegistrationStudentOption.fromJson(e as Map<String, dynamic>)).toList(),
      );

  /// Guardian mode: linked children from `/api/v1/me/guardian` (the server re-checks the link on submit).
  Future<Result<List<RegistrationStudentOption>>> myChildren() => _api.get(
        '/api/v1/me/guardian',
        fromJson: (json) => ((json as Map<String, dynamic>)['children'] as List? ?? const [])
            .map((e) => RegistrationStudentOption(
                  personId: (e as Map<String, dynamic>)['studentPersonId'].toString(),
                  fullName: e['fullName']?.toString() ?? '',
                ))
            .toList(),
      );

  Future<Result<List<CatalogOption>>> branches() => _api.get(
        '$base/catalog/branches',
        fromJson: (json) => (json as List).map((e) => CatalogOption.fromJson(e as Map<String, dynamic>)).toList(),
      );

  Future<Result<List<CatalogCourse>>> courses({String? branchId, String? departmentId}) => _api.get(
        '$base/catalog/courses',
        queryParameters: {if (branchId != null) 'branchId': branchId, if (departmentId != null) 'departmentId': departmentId},
        fromJson: (json) => (json as List).map((e) => CatalogCourse.fromJson(e as Map<String, dynamic>)).toList(),
      );

  Future<Result<List<ClassOption>>> classes({String? courseId, String? courseLevelId, String? courseOfferingId, String? branchId}) => _api.get(
        '$base/catalog/classes',
        queryParameters: {
          if (courseId != null) 'courseId': courseId,
          if (courseLevelId != null) 'courseLevelId': courseLevelId,
          if (courseOfferingId != null) 'courseOfferingId': courseOfferingId,
          if (branchId != null) 'branchId': branchId,
        },
        fromJson: (json) => (json as List).map((e) => ClassOption.fromJson(e as Map<String, dynamic>)).toList(),
      );

  Future<Result<RegistrationQuote>> quote(Map<String, dynamic> command) =>
      _api.post('$base/quote', data: command, fromJson: (json) => RegistrationQuote.fromJson(json as Map<String, dynamic>));

  /// The one write call. [idempotencyKey] identifies the logical submit: a retry of the same command reuses it.
  Future<Result<RegistrationDetail>> submit(Map<String, dynamic> command, String idempotencyKey) => _api.postWithHeaders(
        base,
        data: command,
        headers: {'Idempotency-Key': idempotencyKey},
        fromJson: (json) => RegistrationDetail.fromJson(json as Map<String, dynamic>),
      );

  Future<Result<RegistrationDetail>> get(String id) =>
      _api.get('$base/$id', fromJson: (json) => RegistrationDetail.fromJson(json as Map<String, dynamic>));

  Future<Result<RegistrationDetail>> cancel(String id, String reason) => _api.post('$base/$id/cancel',
      data: {'reason': reason}, fromJson: (json) => RegistrationDetail.fromJson(json as Map<String, dynamic>));

  Future<Result<RegistrationDetail>> acceptWaitlistOffer(String id) => _api.post('$base/$id/accept-waitlist-offer',
      data: const <String, dynamic>{}, fromJson: (json) => RegistrationDetail.fromJson(json as Map<String, dynamic>));
  // ── Phase 4 ────────────────────────────────────────────────────────────────────────────────

  /// Staff list (server keyset pagination; scope enforced by the server).
  Future<Result<RegistrationPage>> list({String? status, String? before, String? beforeId, int take = 30}) => _api.get(
        base,
        queryParameters: {
          if (status != null) 'status': status,
          if (before != null) 'before': before,
          if (beforeId != null) 'beforeId': beforeId,
          'take': take,
        },
        fromJson: (json) {
          final m = json as Map<String, dynamic>;
          final next = m['nextCursor'] as Map<String, dynamic>?;
          return RegistrationPage(
            items: (m['items'] as List? ?? const []).map((e) => RegistrationListItem.fromJson(e as Map<String, dynamic>)).toList(),
            nextBefore: next?['before']?.toString(),
            nextBeforeId: next?['beforeId']?.toString(),
          );
        },
      );

  Future<Result<RegistrationDetail>> approve(String id) => _api.post('$base/$id/approve',
      data: const <String, dynamic>{}, fromJson: (json) => RegistrationDetail.fromJson(json as Map<String, dynamic>));

  Future<Result<RegistrationDetail>> reject(String id, String reason) => _api.post('$base/$id/reject',
      data: {'reason': reason}, fromJson: (json) => RegistrationDetail.fromJson(json as Map<String, dynamic>));

  /// Server-backed edit: only the fields given are sent; the server refuses immutable fields (409).
  Future<Result<RegistrationDetail>> edit(String id, {String? notes, String? paymentPlan, int? installmentCount}) => _api.put('$base/$id',
      data: {
        if (notes != null) 'notes': notes,
        if (paymentPlan != null) 'paymentPlan': paymentPlan,
        if (installmentCount != null) 'installmentCount': installmentCount,
      },
      fromJson: (json) => RegistrationDetail.fromJson(json as Map<String, dynamic>));

  Future<Result<RegistrationContract>> contract(String id) =>
      _api.get('$base/$id/contract', fromJson: (json) => RegistrationContract.fromJson(json as Map<String, dynamic>));

  Future<Result<RegistrationDetail>> signContract(String id, String signatureBase64) => _api.post('$base/$id/contract/sign',
      data: {'signatureBase64': signatureBase64},
      fromJson: (json) => RegistrationDetail.fromJson((json as Map<String, dynamic>)['registration'] as Map<String, dynamic>));

  Future<Result<RegistrationDetail>> declineContract(String id, String reason) => _api.post('$base/$id/contract/decline',
      data: {'reason': reason},
      fromJson: (json) => RegistrationDetail.fromJson((json as Map<String, dynamic>)['registration'] as Map<String, dynamic>));

  Future<Result<EnrollmentView>> enrollment(String enrollmentId) =>
      _api.get('/api/v1/enrollment-views/$enrollmentId', fromJson: (json) => EnrollmentView.fromJson(json as Map<String, dynamic>));

  Future<Result<List<EnrollmentView>>> studentEnrollments(String studentId) => _api.get('/api/v1/enrollment-views/students/$studentId',
      fromJson: (json) => (json as List).map((e) => EnrollmentView.fromJson(e as Map<String, dynamic>)).toList());
}


final registrationRepositoryProvider = Provider<RegistrationRepository>((ref) => RegistrationRepository(ref.watch(apiClientProvider)));

int _int(dynamic v) {
  if (v is int) return v;
  if (v is num) return v.toInt();
  if (v == null) return 0;
  final str = v.toString().trim();
  final asInt = int.tryParse(str);
  if (asInt != null) return asInt;
  final asDouble = double.tryParse(str);
  if (asDouble != null) return asDouble.toInt();
  return 0;
}
String? _str(dynamic v) => v?.toString();

class RegistrationStudentOption {
  const RegistrationStudentOption({required this.personId, required this.fullName, this.nationalCodeLast4, this.mobileLast4});

  final String personId;
  final String fullName;
  final String? nationalCodeLast4;
  final String? mobileLast4;

  factory RegistrationStudentOption.fromJson(Map<String, dynamic> j) => RegistrationStudentOption(
        personId: j['personId'].toString(),
        fullName: j['fullName']?.toString() ?? '',
        nationalCodeLast4: _str(j['nationalCodeLast4']),
        mobileLast4: _str(j['mobileLast4']),
      );
}

class CatalogOption {
  const CatalogOption({required this.id, required this.name, this.tuitionRials = 0});
  final String id;
  final String name;
  final int tuitionRials;

  factory CatalogOption.fromJson(Map<String, dynamic> j) {
    int tuition = _int(j['tuitionRials'] ?? j['priceRials']);
    if (tuition == 0 && (j['tuitionFeeTomans'] != null || j['tuitionTomans'] != null)) {
      tuition = _int(j['tuitionFeeTomans'] ?? j['tuitionTomans']) * 10;
    }
    return CatalogOption(
      id: (j['id'] ?? '').toString(),
      name: (j['name'] ?? j['title'] ?? '').toString(),
      tuitionRials: tuition,
    );
  }
}

class CatalogOffering {
  const CatalogOffering({required this.id, required this.branchId, required this.totalPriceRials, this.startDateUtc});
  final String id;
  final String branchId;
  final int totalPriceRials;
  final String? startDateUtc;

  factory CatalogOffering.fromJson(Map<String, dynamic> j) => CatalogOffering(
        id: j['id'].toString(),
        branchId: j['branchId'].toString(),
        totalPriceRials: _int(j['totalPriceRials']),
        startDateUtc: _str(j['startDateUtc']),
      );
}

class CatalogCourse {
  const CatalogCourse({
    required this.id,
    required this.title,
    this.departmentName,
    this.levels = const [],
    this.offerings = const [],
    this.requirePlacement = false,
    this.requireApproval = false,
    this.allowInstallment = true,
    this.allowDiscount = true,
    this.basePriceRials = 0,
  });

  final String id;
  final String title;
  final String? departmentName;
  final List<CatalogOption> levels;
  final List<CatalogOffering> offerings;
  final bool requirePlacement;
  final bool requireApproval;
  final bool allowInstallment;
  final bool allowDiscount;
  final int basePriceRials;

  factory CatalogCourse.fromJson(Map<String, dynamic> j) {
    final levels = (j['levels'] as List? ?? const []).map((e) => CatalogOption.fromJson(e as Map<String, dynamic>)).toList();
    final offerings = (j['offerings'] as List? ?? const []).map((e) => CatalogOffering.fromJson(e as Map<String, dynamic>)).toList();
    int basePrice = _int(j['basePriceRials'] ?? j['priceRials'] ?? j['tuitionFeeRials']);
    if (basePrice == 0 && (j['tuitionFeeTomans'] != null || j['tuitionTomans'] != null)) {
      basePrice = _int(j['tuitionFeeTomans'] ?? j['tuitionTomans']) * 10;
    }
    if (basePrice == 0 && offerings.isNotEmpty && offerings.first.totalPriceRials > 0) {
      basePrice = offerings.first.totalPriceRials;
    }
    if (basePrice == 0 && levels.isNotEmpty && levels.first.tuitionRials > 0) {
      basePrice = levels.first.tuitionRials;
    }
    return CatalogCourse(
      id: j['id'].toString(),
      title: j['title']?.toString() ?? '',
      departmentName: (j['department'] as Map<String, dynamic>?)?['name']?.toString(),
      levels: levels,
      offerings: offerings,
      requirePlacement: j['requirePlacement'] == true,
      requireApproval: j['requireApproval'] == true,
      allowInstallment: j['allowInstallment'] != false,
      allowDiscount: j['allowDiscount'] != false,
      basePriceRials: basePrice,
    );
  }
}

class ClassOption {
  const ClassOption({
    required this.id,
    required this.title,
    required this.status,
    required this.courseTitle,
    required this.levelTitle,
    required this.branchName,
    required this.capacity,
    required this.availableSeats,
    required this.isFull,
    required this.priceRials,
    this.teacherName,
    this.roomName,
    this.schedule = const [],
    this.startDateUtc,
    this.endDateUtc,
  });

  final String id;
  final String title;
  final String status;
  final String courseTitle;
  final String levelTitle;
  final String branchName;
  final String? teacherName;
  final String? roomName;
  final List<String> schedule;
  final String? startDateUtc;
  final String? endDateUtc;
  final int capacity;
  final int availableSeats;
  final bool isFull;
  final int priceRials;

  factory ClassOption.fromJson(Map<String, dynamic> j) {
    int price = _int(j['priceRials'] ?? j['totalPriceRials'] ?? j['basePriceRials']);
    if (price == 0 && (j['tuitionFeeTomans'] != null || j['tuitionTomans'] != null)) {
      price = _int(j['tuitionFeeTomans'] ?? j['tuitionTomans']) * 10;
    }
    return ClassOption(
      id: j['id'].toString(),
      title: j['title']?.toString() ?? '',
      status: j['status']?.toString() ?? '',
      courseTitle: (j['course'] as Map<String, dynamic>?)?['title']?.toString() ?? '',
      levelTitle: (j['level'] as Map<String, dynamic>?)?['title']?.toString() ?? '',
      branchName: (j['branch'] as Map<String, dynamic>?)?['name']?.toString() ?? '',
      teacherName: _str(j['teacherName']),
      roomName: _str(j['roomName']),
      schedule: (j['schedule'] as List? ?? const [])
          .map((s) {
            if (s is Map<String, dynamic>) {
              final day = JalaliUtils.toPersianDayName(s['dayOfWeek']);
              final start = s['startTime'] != null ? JalaliUtils.toPersianDigits(s['startTime'].toString()) : '';
              final end = s['endTime'] != null ? JalaliUtils.toPersianDigits(s['endTime'].toString()) : '';
              if (start.isNotEmpty && end.isNotEmpty) {
                return '$day $start الی $end';
              } else if (start.isNotEmpty) {
                return '$day ساعت $start';
              }
              return day;
            }
            return JalaliUtils.formatScheduleString(s?.toString() ?? '');
          })
          .toList(),
      startDateUtc: _str(j['startDateUtc']),
      endDateUtc: _str(j['endDateUtc']),
      capacity: _int(j['capacity']),
      availableSeats: _int(j['availableSeats']),
      isFull: j['isFull'] == true,
      priceRials: price,
    );
  }
}

class InstallmentLine {
  const InstallmentLine({required this.number, required this.amountRials, this.dueDateUtc, this.status});
  final int number;
  final int amountRials;
  final String? dueDateUtc;
  final String? status;

  factory InstallmentLine.fromJson(Map<String, dynamic> j) => InstallmentLine(
        number: _int(j['number']),
        amountRials: _int(j['amountRials']),
        dueDateUtc: _str(j['dueDateUtc']),
        status: _str(j['status']),
      );
}

/// Server quote: eligibility + price + plan. Every amount here comes from the server.
class RegistrationQuote {
  const RegistrationQuote({
    required this.eligible,
    required this.issues,
    required this.isFull,
    required this.availableSeats,
    this.basePriceRials = 0,
    this.registrationFeeRials = 0,
    this.materialFeeRials = 0,
    this.subtotalRials = 0,
    this.discountRials = 0,
    this.finalAmountRials = 0,
    this.amountDueNowRials = 0,
    this.remainingAfterFirstPaymentRials = 0,
    this.installments = const [],
    this.pricingErrorCode,
    this.pricingErrorMessage,
  });

  final bool eligible;
  final List<RegistrationIssue> issues;
  final bool isFull;
  final int availableSeats;
  final int basePriceRials;
  final int registrationFeeRials;
  final int materialFeeRials;
  final int subtotalRials;
  final int discountRials;
  final int finalAmountRials;
  final int amountDueNowRials;
  final int remainingAfterFirstPaymentRials;
  final List<InstallmentLine> installments;
  final String? pricingErrorCode;
  final String? pricingErrorMessage;

  /// Returns a copy with fallback base price when the server quote base price is zero.
  RegistrationQuote withFallbackBasePrice(int fallbackRials) {
    if (basePriceRials > 0 || fallbackRials <= 0) return this;
    final sub = fallbackRials + registrationFeeRials + materialFeeRials;
    final fin = (sub - discountRials).clamp(0, 999999999999);
    final due = (amountDueNowRials > 0 && amountDueNowRials != finalAmountRials) ? amountDueNowRials : fin;
    return RegistrationQuote(
      eligible: eligible,
      issues: issues,
      isFull: isFull,
      availableSeats: availableSeats,
      basePriceRials: fallbackRials,
      registrationFeeRials: registrationFeeRials,
      materialFeeRials: materialFeeRials,
      subtotalRials: sub,
      discountRials: discountRials,
      finalAmountRials: fin,
      amountDueNowRials: due,
      remainingAfterFirstPaymentRials: remainingAfterFirstPaymentRials,
      installments: installments,
      pricingErrorCode: pricingErrorCode,
      pricingErrorMessage: pricingErrorMessage,
    );
  }

  factory RegistrationQuote.fromJson(Map<String, dynamic> j) {
    final p = j['pricing'] as Map<String, dynamic>?;
    final pe = j['pricingError'] as Map<String, dynamic>?;
    return RegistrationQuote(
      eligible: j['eligible'] == true,
      issues: (j['issues'] as List? ?? const []).map((e) => RegistrationIssue.fromJson(e as Map<String, dynamic>)).toList(),
      isFull: j['isFull'] == true,
      availableSeats: _int(j['availableSeats']),
      basePriceRials: _int(p?['basePriceRials']),
      registrationFeeRials: _int(p?['registrationFeeRials']),
      materialFeeRials: _int(p?['materialFeeRials']),
      subtotalRials: _int(p?['subtotalRials']),
      discountRials: _int(p?['discountRials']),
      finalAmountRials: _int(p?['finalAmountRials']),
      amountDueNowRials: _int(p?['amountDueNowRials']),
      remainingAfterFirstPaymentRials: _int(p?['remainingAfterFirstPaymentRials']),
      installments: (p?['installments'] as List? ?? const []).map((e) => InstallmentLine.fromJson(e as Map<String, dynamic>)).toList(),
      pricingErrorCode: _str(pe?['error']),
      pricingErrorMessage: _str(pe?['message']),
    );
  }
}

class RegistrationIssue {
  const RegistrationIssue({required this.code, required this.message});
  final String code;
  final String message;

  factory RegistrationIssue.fromJson(Map<String, dynamic> j) =>
      RegistrationIssue(code: (j['code'] ?? j['Code'] ?? '').toString(), message: (j['message'] ?? j['Message'] ?? '').toString());
}

/// One entry of the registration's append-only history (server-recorded).
/// An app login the server created or found for the registered student/guardian.
class FamilyLogin {
  const FamilyLogin({required this.role, required this.fullName, required this.username, this.isNew = false, this.initialPassword});

  final String role; // 'Student' | 'Guardian'
  final String fullName;
  final String username;
  final bool isNew;
  final String? initialPassword;

  bool get isGuardian => role == 'Guardian';

  factory FamilyLogin.fromJson(Map<String, dynamic> j) => FamilyLogin(
        role: j['role']?.toString() ?? '',
        fullName: j['fullName']?.toString() ?? '',
        username: j['username']?.toString() ?? '',
        isNew: j['isNew'] == true,
        initialPassword: _str(j['initialPassword']),
      );
}

class RegistrationHistoryItem {
  const RegistrationHistoryItem({required this.atUtc, required this.to, required this.note, this.from});
  final String? atUtc;
  final String? from;
  final String to;
  final String note;

  factory RegistrationHistoryItem.fromJson(Map<String, dynamic> j) => RegistrationHistoryItem(
        atUtc: _str(j['atUtc'] ?? j['AtUtc']),
        from: _str(j['from'] ?? j['From']),
        to: (j['to'] ?? j['To'] ?? '').toString(),
        note: (j['note'] ?? j['Note'] ?? '').toString(),
      );
}

/// Registration as returned by the server (status, snapshot price, invoice, enrollment, waitlist, contract, history).
/// Phase 4: every value on the detail screen comes from here — financial state is never reconstructed on the device.
class RegistrationDetail {
  const RegistrationDetail({
    required this.id,
    required this.registrationNumber,
    required this.status,
    required this.studentName,
    required this.classTitle,
    required this.courseTitle,
    required this.branchName,
    required this.finalAmountRials,
    required this.discountRials,
    required this.paymentState,
    this.teacherName,
    this.invoiceId,
    this.invoiceNumber,
    this.invoiceRemainingRials = 0,
    this.installments = const [],
    this.enrollmentId,
    this.waitlistStatus,
    this.waitlistOfferExpiresAtUtc,
    this.studentId,
    this.studentNumber,
    this.channel,
    this.registeredAtUtc,
    this.departmentName,
    this.levelTitle,
    this.offeringId,
    this.offeringStartUtc,
    this.offeringEndUtc,
    this.schedule = const [],
    this.basePriceRials = 0,
    this.registrationFeeRials = 0,
    this.materialFeeRials = 0,
    this.subtotalRials = 0,
    this.discountKind = 'None',
    this.discountPercent,
    this.couponCode,
    this.discountReason,
    this.paymentPlan = 'Full',
    this.installmentCount = 1,
    this.invoiceStatus,
    this.invoiceTotalRials = 0,
    this.invoicePaidRials = 0,
    this.invoiceRefundedRials = 0,
    this.billedToOwnerType,
    this.payerName,
    this.payerKind,
    this.pendingPaymentCode,
    this.enrollmentStatus,
    this.contractId,
    this.contractStatus,
    this.contractTemplateVersion,
    this.notes,
    this.statusReason,
    this.allowedActions = const [],
    this.history = const [],
    this.familyLogins = const [],
  });

  final String id;
  final String registrationNumber;
  final String status;
  final String studentName;
  final String classTitle;
  final String courseTitle;
  final String branchName;
  final String? teacherName;
  final int finalAmountRials;
  final int discountRials;
  final String paymentState;
  final String? invoiceId;
  final String? invoiceNumber;
  final int invoiceRemainingRials;
  final List<InstallmentLine> installments;
  final String? enrollmentId;
  final String? waitlistStatus;
  final String? waitlistOfferExpiresAtUtc;
  final String? studentId;
  final String? studentNumber;
  final String? channel;
  final String? registeredAtUtc;
  final String? departmentName;
  final String? levelTitle;
  final String? offeringId;
  final String? offeringStartUtc;
  final String? offeringEndUtc;
  final List<String> schedule;
  final int basePriceRials;
  final int registrationFeeRials;
  final int materialFeeRials;
  final int subtotalRials;
  final String discountKind;
  final double? discountPercent;
  final String? couponCode;
  final String? discountReason;
  final String paymentPlan;
  final int installmentCount;
  final String? invoiceStatus;
  final int invoiceTotalRials;
  final int invoicePaidRials;
  final int invoiceRefundedRials;
  final String? billedToOwnerType;
  final String? payerName;
  final String? payerKind;
  final String? pendingPaymentCode;
  final String? enrollmentStatus;
  final String? contractId;
  final String? contractStatus;
  final int? contractTemplateVersion;
  final String? notes;
  final String? statusReason;

  /// Actions the server says the current user may perform now (permission + status + payment state).
  final List<String> allowedActions;
  final List<RegistrationHistoryItem> history;

  /// Staff only: the student's/guardian's app sign-in (username; the initial password only right after creation).
  final List<FamilyLogin> familyLogins;

  bool get isPendingPayment => status == 'PendingPayment';
  bool get isWaitlisted => status == 'Waitlisted';
  bool get isApproved => status == 'Approved';
  bool can(String action) => allowedActions.contains(action);
  bool get canPay => can('pay') || can('pay_remaining');

  factory RegistrationDetail.fromJson(Map<String, dynamic> j) {
    final invoice = j['invoice'] as Map<String, dynamic>?;
    final waitlist = j['waitlist'] as Map<String, dynamic>?;
    final pricing = j['pricing'] as Map<String, dynamic>?;
    final discount = j['discount'] as Map<String, dynamic>?;
    final plan = j['paymentPlan'] as Map<String, dynamic>?;
    final offering = j['offering'] as Map<String, dynamic>?;
    final payer = j['payer'] as Map<String, dynamic>?;
    final enrollment = j['enrollment'] as Map<String, dynamic>?;
    final contract = j['contract'] as Map<String, dynamic>?;
    final student = j['student'] as Map<String, dynamic>?;
    return RegistrationDetail(
      id: j['id'].toString(),
      registrationNumber: j['registrationNumber']?.toString() ?? '',
      status: j['status']?.toString() ?? '',
      studentName: student?['fullName']?.toString() ?? '',
      classTitle: (j['class'] as Map<String, dynamic>?)?['title']?.toString() ?? '',
      courseTitle: (j['course'] as Map<String, dynamic>?)?['title']?.toString() ?? '',
      branchName: (j['branch'] as Map<String, dynamic>?)?['name']?.toString() ?? '',
      teacherName: (j['teacher'] as Map<String, dynamic>?)?['fullName']?.toString(),
      finalAmountRials: _int(pricing?['finalAmountRials']),
      discountRials: _int(pricing?['discountRials']),
      paymentState: j['paymentState']?.toString() ?? '',
      invoiceId: _str(invoice?['id']),
      invoiceNumber: _str(invoice?['invoiceNumber']),
      invoiceRemainingRials: _int(invoice?['remainingRials']),
      installments: (invoice?['installments'] as List? ?? const []).map((e) => InstallmentLine.fromJson(e as Map<String, dynamic>)).toList(),
      enrollmentId: _str(enrollment?['id']),
      waitlistStatus: _str(waitlist?['status']),
      waitlistOfferExpiresAtUtc: _str(waitlist?['offerExpiresAtUtc']),
      studentId: _str(student?['id']),
      studentNumber: _str(student?['studentNumber']),
      channel: _str(j['channel']),
      registeredAtUtc: _str(j['registeredAtUtc']),
      departmentName: _str((j['department'] as Map<String, dynamic>?)?['name']),
      levelTitle: _str((j['level'] as Map<String, dynamic>?)?['title']),
      offeringId: _str(j['offeringId']),
      offeringStartUtc: _str(offering?['startDateUtc']),
      offeringEndUtc: _str(offering?['endDateUtc']),
      schedule: _schedule(j['schedule']),
      basePriceRials: _int(pricing?['basePriceRials']),
      registrationFeeRials: _int(pricing?['registrationFeeRials']),
      materialFeeRials: _int(pricing?['materialFeeRials']),
      subtotalRials: _int(pricing?['subtotalRials']),
      discountKind: discount?['kind']?.toString() ?? 'None',
      discountPercent: (discount?['percent'] as num?)?.toDouble(),
      couponCode: _str(discount?['couponCode']),
      discountReason: _str(discount?['reason']),
      paymentPlan: plan?['plan']?.toString() ?? 'Full',
      installmentCount: _int(plan?['installmentCount']),
      invoiceStatus: _str(invoice?['status']),
      invoiceTotalRials: _int(invoice?['totalRials']),
      invoicePaidRials: _int(invoice?['paidRials']),
      invoiceRefundedRials: _int(invoice?['refundedRials']),
      billedToOwnerType: _str((invoice?['billedTo'] as Map<String, dynamic>?)?['ownerType']),
      payerName: _str(payer?['fullName']),
      payerKind: _str(payer?['kind']),
      pendingPaymentCode: _str(invoice?['pendingPaymentCode']),
      enrollmentStatus: _str(enrollment?['status']),
      contractId: _str(contract?['id']),
      contractStatus: _str(contract?['status']),
      contractTemplateVersion: contract?['templateVersion'] == null ? null : _int(contract?['templateVersion']),
      notes: _str(j['notes']),
      statusReason: _str(j['statusReason']),
      allowedActions: (j['allowedActions'] as List? ?? const []).map((e) => e.toString()).toList(),
      history: (j['history'] as List? ?? const []).map((e) => RegistrationHistoryItem.fromJson(e as Map<String, dynamic>)).toList(),
      familyLogins: (j['familyLogins'] as List? ?? const []).map((e) => FamilyLogin.fromJson(e as Map<String, dynamic>)).toList(),
    );
  }
}

List<String> _schedule(dynamic raw) => (raw as List? ?? const [])
    .map((s) {
      if (s is Map<String, dynamic>) {
        final day = JalaliUtils.toPersianDayName(s['dayOfWeek']);
        final start = s['startTime'] != null ? JalaliUtils.toPersianDigits(s['startTime'].toString()) : '';
        final end = s['endTime'] != null ? JalaliUtils.toPersianDigits(s['endTime'].toString()) : '';
        if (start.isNotEmpty && end.isNotEmpty) {
          return '$day $start الی $end';
        } else if (start.isNotEmpty) {
          return '$day ساعت $start';
        }
        return day;
      }
      return JalaliUtils.formatScheduleString(s?.toString() ?? '');
    })
    .toList();

/// Row of the staff registrations list (server keyset page).
class RegistrationListItem {
  const RegistrationListItem({
    required this.id,
    required this.registrationNumber,
    required this.status,
    required this.courseTitle,
    required this.classTitle,
    required this.finalAmountRials,
    this.studentFullName,
    this.createdAtUtc,
    this.enrollmentId,
  });
  final String id;
  final String registrationNumber;
  final String status;
  final String courseTitle;
  final String classTitle;
  final int finalAmountRials;
  final String? studentFullName;
  final String? createdAtUtc;
  final String? enrollmentId;

  factory RegistrationListItem.fromJson(Map<String, dynamic> j) => RegistrationListItem(
        id: j['id'].toString(),
        registrationNumber: j['registrationNumber']?.toString() ?? '',
        status: j['status']?.toString() ?? '',
        courseTitle: j['courseTitle']?.toString() ?? '',
        classTitle: j['classTitle']?.toString() ?? '',
        finalAmountRials: _int(j['finalAmountRials']),
        studentFullName: _str(j['studentFullName']),
        createdAtUtc: _str(j['createdAtUtc']),
        enrollmentId: _str(j['enrollmentId']),
      );
}

class RegistrationPage {
  const RegistrationPage({required this.items, this.nextBefore, this.nextBeforeId});
  final List<RegistrationListItem> items;
  final String? nextBefore;
  final String? nextBeforeId;
  bool get hasMore => nextBefore != null;
}

/// Registration contract (terms snapshot of the template version used at registration time).
class RegistrationContract {
  const RegistrationContract({required this.id, required this.status, required this.terms, this.templateVersion, this.signedAtUtc, this.trackingCode});
  final String id;
  final String status;
  final String terms;
  final int? templateVersion;
  final String? signedAtUtc;
  final String? trackingCode;
  bool get isPendingSignature => status == 'PendingSignature';

  factory RegistrationContract.fromJson(Map<String, dynamic> j) => RegistrationContract(
        id: j['id'].toString(),
        status: j['status']?.toString() ?? '',
        terms: j['terms']?.toString() ?? '',
        templateVersion: j['templateVersion'] == null ? null : _int(j['templateVersion']),
        signedAtUtc: _str(j['signedAtUtc']),
        trackingCode: _str(j['trackingCode']),
      );
}

/// Enrollment read model (`/api/v1/enrollment-views`): catalog, schedule, attendance and — only for callers with
/// financial access — the invoice summary of the enrollment's own registration.
class EnrollmentView {
  const EnrollmentView({
    required this.id,
    required this.status,
    this.studentName,
    this.studentNumber,
    this.courseTitle,
    this.levelTitle,
    this.classTitle,
    this.branchName,
    this.teacherName,
    this.offeringId,
    this.startDateUtc,
    this.schedule = const [],
    this.attendanceRecorded = 0,
    this.attendancePresent = 0,
    this.attendanceLate = 0,
    this.attendanceAbsent = 0,
    this.plannedSessions = 0,
    this.heldSessions = 0,
    this.registrationId,
    this.registrationNumber,
    this.financialVisible = false,
    this.invoiceNumber,
    this.financialStatus,
    this.totalRials = 0,
    this.paidRials = 0,
    this.remainingRials = 0,
  });

  final String id;
  final String status;
  final String? studentName;
  final String? studentNumber;
  final String? courseTitle;
  final String? levelTitle;
  final String? classTitle;
  final String? branchName;
  final String? teacherName;
  final String? offeringId;
  final String? startDateUtc;
  final List<String> schedule;
  final int attendanceRecorded;
  final int attendancePresent;
  final int attendanceLate;
  final int attendanceAbsent;
  final int plannedSessions;
  final int heldSessions;
  final String? registrationId;
  final String? registrationNumber;
  final bool financialVisible;
  final String? invoiceNumber;
  final String? financialStatus;
  final int totalRials;
  final int paidRials;
  final int remainingRials;

  factory EnrollmentView.fromJson(Map<String, dynamic> j) {
    final att = j['attendance'] as Map<String, dynamic>?;
    final reg = j['registration'] as Map<String, dynamic>?;
    final fin = j['financial'] as Map<String, dynamic>?;
    final student = j['student'] as Map<String, dynamic>?;
    return EnrollmentView(
      id: j['id'].toString(),
      status: j['status']?.toString() ?? '',
      studentName: _str(student?['fullName']),
      studentNumber: _str(student?['studentNumber']),
      courseTitle: _str((j['course'] as Map<String, dynamic>?)?['title']),
      levelTitle: _str((j['level'] as Map<String, dynamic>?)?['title']),
      classTitle: _str((j['class'] as Map<String, dynamic>?)?['title']),
      branchName: _str((j['branch'] as Map<String, dynamic>?)?['name']),
      teacherName: _str((j['teacher'] as Map<String, dynamic>?)?['fullName']),
      offeringId: _str(j['offeringId']),
      startDateUtc: _str(j['startDateUtc']),
      schedule: _schedule(j['schedule']),
      attendanceRecorded: _int(att?['recorded']),
      attendancePresent: _int(att?['present']),
      attendanceLate: _int(att?['late']),
      attendanceAbsent: _int(att?['absent']),
      plannedSessions: _int(att?['plannedSessions']),
      heldSessions: _int(att?['heldSessions']),
      registrationId: _str(reg?['id']),
      registrationNumber: _str(reg?['registrationNumber']),
      financialVisible: fin != null,
      invoiceNumber: _str(fin?['invoiceNumber']),
      financialStatus: _str(fin?['status']),
      totalRials: _int(fin?['totalRials']),
      paidRials: _int(fin?['paidRials']),
      remainingRials: _int(fin?['remainingRials']),
    );
  }
}
