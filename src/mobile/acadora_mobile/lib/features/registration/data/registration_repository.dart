import 'package:flutter_riverpod/flutter_riverpod.dart';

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
}

final registrationRepositoryProvider = Provider<RegistrationRepository>((ref) => RegistrationRepository(ref.watch(apiClientProvider)));

int _int(dynamic v) => v is int ? v : int.tryParse(v?.toString() ?? '') ?? 0;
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
  const CatalogOption({required this.id, required this.name});
  final String id;
  final String name;

  factory CatalogOption.fromJson(Map<String, dynamic> j) =>
      CatalogOption(id: j['id'].toString(), name: (j['name'] ?? j['title'] ?? '').toString());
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

  factory CatalogCourse.fromJson(Map<String, dynamic> j) => CatalogCourse(
        id: j['id'].toString(),
        title: j['title']?.toString() ?? '',
        departmentName: (j['department'] as Map<String, dynamic>?)?['name']?.toString(),
        levels: (j['levels'] as List? ?? const []).map((e) => CatalogOption.fromJson(e as Map<String, dynamic>)).toList(),
        offerings: (j['offerings'] as List? ?? const []).map((e) => CatalogOffering.fromJson(e as Map<String, dynamic>)).toList(),
        requirePlacement: j['requirePlacement'] == true,
        requireApproval: j['requireApproval'] == true,
        allowInstallment: j['allowInstallment'] != false,
        allowDiscount: j['allowDiscount'] != false,
      );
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

  factory ClassOption.fromJson(Map<String, dynamic> j) => ClassOption(
        id: j['id'].toString(),
        title: j['title']?.toString() ?? '',
        status: j['status']?.toString() ?? '',
        courseTitle: (j['course'] as Map<String, dynamic>?)?['title']?.toString() ?? '',
        levelTitle: (j['level'] as Map<String, dynamic>?)?['title']?.toString() ?? '',
        branchName: (j['branch'] as Map<String, dynamic>?)?['name']?.toString() ?? '',
        teacherName: _str(j['teacherName']),
        roomName: _str(j['roomName']),
        schedule: (j['schedule'] as List? ?? const [])
            .map((s) => '${(s as Map<String, dynamic>)['dayOfWeek']} ${s['startTime']}–${s['endTime']}')
            .toList(),
        startDateUtc: _str(j['startDateUtc']),
        endDateUtc: _str(j['endDateUtc']),
        capacity: _int(j['capacity']),
        availableSeats: _int(j['availableSeats']),
        isFull: j['isFull'] == true,
        priceRials: _int(j['priceRials']),
      );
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

/// Registration as returned by the server (status, snapshot price, invoice, enrollment, waitlist, history).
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

  bool get isPendingPayment => status == 'PendingPayment';
  bool get isWaitlisted => status == 'Waitlisted';
  bool get isApproved => status == 'Approved';

  factory RegistrationDetail.fromJson(Map<String, dynamic> j) {
    final invoice = j['invoice'] as Map<String, dynamic>?;
    final waitlist = j['waitlist'] as Map<String, dynamic>?;
    return RegistrationDetail(
      id: j['id'].toString(),
      registrationNumber: j['registrationNumber']?.toString() ?? '',
      status: j['status']?.toString() ?? '',
      studentName: (j['student'] as Map<String, dynamic>?)?['fullName']?.toString() ?? '',
      classTitle: (j['class'] as Map<String, dynamic>?)?['title']?.toString() ?? '',
      courseTitle: (j['course'] as Map<String, dynamic>?)?['title']?.toString() ?? '',
      branchName: (j['branch'] as Map<String, dynamic>?)?['name']?.toString() ?? '',
      teacherName: (j['teacher'] as Map<String, dynamic>?)?['fullName']?.toString(),
      finalAmountRials: _int((j['pricing'] as Map<String, dynamic>?)?['finalAmountRials']),
      discountRials: _int((j['pricing'] as Map<String, dynamic>?)?['discountRials']),
      paymentState: j['paymentState']?.toString() ?? '',
      invoiceId: _str(invoice?['id']),
      invoiceNumber: _str(invoice?['invoiceNumber']),
      invoiceRemainingRials: _int(invoice?['remainingRials']),
      installments: (invoice?['installments'] as List? ?? const []).map((e) => InstallmentLine.fromJson(e as Map<String, dynamic>)).toList(),
      enrollmentId: _str((j['enrollment'] as Map<String, dynamic>?)?['id']),
      waitlistStatus: _str(waitlist?['status']),
      waitlistOfferExpiresAtUtc: _str(waitlist?['offerExpiresAtUtc']),
    );
  }
}
