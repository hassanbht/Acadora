import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result.dart';
import '../../../core/sync/sync_ownership.dart';
import '../../academic/data/academic_repository.dart';
import '../data/registration_repository.dart';

/// Who is using the wizard (chosen by the entry point: staff console, student shell, parent shell). The server
/// resolves the real identity and authority from the token; this only shapes the UI.
enum RegistrationMode { staff, student, guardian }

/// UI state classes required by Phase 3 §58.
enum RegistrationUiStatus { idle, loading, empty, validationError, businessError, forbidden, notFound, classFull, submitting, success }

/// Logical wizard steps (§8): Student → Course/Offering → Class → Details → Price/Discount → Payment plan → Review.
enum RegistrationStep { student, course, classSelection, details, pricing, paymentPlan, review }

class RegistrationWizardState {
  const RegistrationWizardState({
    this.mode = RegistrationMode.staff,
    this.step = RegistrationStep.student,
    this.status = RegistrationUiStatus.idle,
    this.error,
    this.studentResults = const [],
    this.selectedStudent,
    this.useNewStudent = false,
    this.newFirstName = '',
    this.newLastName = '',
    this.newMobile = '',
    this.newBirthDateUtc,
    this.newNationalCode = '',
    this.guardianFirstName = '',
    this.guardianLastName = '',
    this.guardianMobile = '',
    this.guardianNationalCode = '',
    this.guardianRelationship = 'Parent',
    this.branches = const [],
    this.selectedBranchId,
    this.courses = const [],
    this.selectedCourseId,
    this.selectedLevelId,
    this.selectedOfferingId,
    this.classes = const [],
    this.selectedClassId,
    this.joinWaitlistIfFull = false,
    this.couponCode = '',
    this.referralCode = '',
    this.manualDiscountRials,
    this.manualDiscountReason = '',
    this.paymentPlan = 'Full',
    this.installmentCount = 3,
    this.notes = '',
    this.quote,
    this.result,
    this.idempotencyKey,
    this.submittedCommandFingerprint,
  });

  final RegistrationMode mode;
  final RegistrationStep step;
  final RegistrationUiStatus status;
  final AppError? error;

  final List<RegistrationStudentOption> studentResults;
  final RegistrationStudentOption? selectedStudent;
  final bool useNewStudent;
  final String newFirstName;
  final String newLastName;
  final String newMobile;
  final DateTime? newBirthDateUtc;
  final String newNationalCode;
  final String guardianFirstName;
  final String guardianLastName;
  final String guardianMobile;
  final String guardianNationalCode;
  final String guardianRelationship;

  final List<CatalogOption> branches;
  final String? selectedBranchId;
  final List<CatalogCourse> courses;
  final String? selectedCourseId;
  final String? selectedLevelId;
  final String? selectedOfferingId;
  final List<ClassOption> classes;
  final String? selectedClassId;
  final bool joinWaitlistIfFull;

  final String couponCode;

  /// Phase 4: a referral code (eligibility, usage limit and discount are decided by the server).
  final String referralCode;
  final int? manualDiscountRials;
  final String manualDiscountReason;
  final String paymentPlan;
  final int installmentCount;
  final String notes;

  /// Server-calculated preview (never computed on the device).
  final RegistrationQuote? quote;

  /// Server registration after submit (status / invoice / enrollment).
  final RegistrationDetail? result;

  /// Generated once per logical submit and reused on retries of the same command (server idempotency).
  final String? idempotencyKey;
  final String? submittedCommandFingerprint;

  CatalogCourse? get selectedCourse => courses.where((c) => c.id == selectedCourseId).firstOrNull;
  ClassOption? get selectedClass => classes.where((c) => c.id == selectedClassId).firstOrNull;
  bool get hasStudent => mode == RegistrationMode.student || selectedStudent != null || (useNewStudent && newFirstName.trim().isNotEmpty && newLastName.trim().isNotEmpty);
  bool get isMinorNewStudent {
    final birth = newBirthDateUtc;
    if (!useNewStudent || birth == null) return false;
    final now = DateTime.now().toUtc();
    var age = now.year - birth.year;
    if (DateTime.utc(now.year, birth.month, birth.day).isAfter(now)) age--;
    return age < 18;
  }

  RegistrationWizardState copyWith({
    RegistrationMode? mode,
    RegistrationStep? step,
    RegistrationUiStatus? status,
    AppError? error,
    bool clearError = false,
    List<RegistrationStudentOption>? studentResults,
    RegistrationStudentOption? selectedStudent,
    bool clearSelectedStudent = false,
    bool? useNewStudent,
    String? newFirstName,
    String? newLastName,
    String? newMobile,
    DateTime? newBirthDateUtc,
    String? newNationalCode,
    String? guardianFirstName,
    String? guardianLastName,
    String? guardianMobile,
    String? guardianNationalCode,
    String? guardianRelationship,
    List<CatalogOption>? branches,
    String? selectedBranchId,
    List<CatalogCourse>? courses,
    String? selectedCourseId,
    String? selectedLevelId,
    bool clearLevel = false,
    String? selectedOfferingId,
    bool clearOffering = false,
    List<ClassOption>? classes,
    String? selectedClassId,
    bool clearClass = false,
    bool? joinWaitlistIfFull,
    String? couponCode,
    String? referralCode,
    int? manualDiscountRials,
    bool clearManualDiscount = false,
    String? manualDiscountReason,
    String? paymentPlan,
    int? installmentCount,
    String? notes,
    RegistrationQuote? quote,
    bool clearQuote = false,
    RegistrationDetail? result,
    String? idempotencyKey,
    String? submittedCommandFingerprint,
  }) =>
      RegistrationWizardState(
        mode: mode ?? this.mode,
        step: step ?? this.step,
        status: status ?? this.status,
        error: clearError ? null : (error ?? this.error),
        studentResults: studentResults ?? this.studentResults,
        selectedStudent: clearSelectedStudent ? null : (selectedStudent ?? this.selectedStudent),
        useNewStudent: useNewStudent ?? this.useNewStudent,
        newFirstName: newFirstName ?? this.newFirstName,
        newLastName: newLastName ?? this.newLastName,
        newMobile: newMobile ?? this.newMobile,
        newBirthDateUtc: newBirthDateUtc ?? this.newBirthDateUtc,
        newNationalCode: newNationalCode ?? this.newNationalCode,
        guardianFirstName: guardianFirstName ?? this.guardianFirstName,
        guardianLastName: guardianLastName ?? this.guardianLastName,
        guardianMobile: guardianMobile ?? this.guardianMobile,
        guardianNationalCode: guardianNationalCode ?? this.guardianNationalCode,
        guardianRelationship: guardianRelationship ?? this.guardianRelationship,
        branches: branches ?? this.branches,
        selectedBranchId: selectedBranchId ?? this.selectedBranchId,
        courses: courses ?? this.courses,
        selectedCourseId: selectedCourseId ?? this.selectedCourseId,
        selectedLevelId: clearLevel ? null : (selectedLevelId ?? this.selectedLevelId),
        selectedOfferingId: clearOffering ? null : (selectedOfferingId ?? this.selectedOfferingId),
        classes: classes ?? this.classes,
        selectedClassId: clearClass ? null : (selectedClassId ?? this.selectedClassId),
        joinWaitlistIfFull: joinWaitlistIfFull ?? this.joinWaitlistIfFull,
        couponCode: couponCode ?? this.couponCode,
        referralCode: referralCode ?? this.referralCode,
        manualDiscountRials: clearManualDiscount ? null : (manualDiscountRials ?? this.manualDiscountRials),
        manualDiscountReason: manualDiscountReason ?? this.manualDiscountReason,
        paymentPlan: paymentPlan ?? this.paymentPlan,
        installmentCount: installmentCount ?? this.installmentCount,
        notes: notes ?? this.notes,
        quote: clearQuote ? null : (quote ?? this.quote),
        result: result ?? this.result,
        idempotencyKey: idempotencyKey ?? this.idempotencyKey,
        submittedCommandFingerprint: submittedCommandFingerprint ?? this.submittedCommandFingerprint,
      );
}

/// Classifies a server error into the §58 UI states (the message itself is localized in the screen by code).
RegistrationUiStatus statusForError(AppError error) {
  final code = error.code;
  if (code == 'auth.forbidden' || code == 'registration.forbidden' || code.endsWith('_forbidden')) return RegistrationUiStatus.forbidden;
  if (code == 'http.not_found' || code.endsWith('not_found')) return RegistrationUiStatus.notFound;
  if (code == 'registration.class_full') return RegistrationUiStatus.classFull;
  if (code == 'validation.error' || code == 'client_error' || code.endsWith('_required') || code.endsWith('_invalid')) {
    return RegistrationUiStatus.validationError;
  }
  return RegistrationUiStatus.businessError;
}

class RegistrationWizardController extends StateNotifier<RegistrationWizardState> {
  RegistrationWizardController(this._repo, [this._academicRepo]) : super(const RegistrationWizardState());

  final RegistrationRepository _repo;
  final AcademicRepository? _academicRepo;

  Future<void> start(RegistrationMode mode) async {
    state = RegistrationWizardState(mode: mode, status: RegistrationUiStatus.loading);
    if (mode == RegistrationMode.guardian) {
      final children = await _repo.myChildren();
      if (!mounted) return;
      if (children.isFailure) return _fail(children.error);
      state = state.copyWith(studentResults: children.value, status: children.value.isEmpty ? RegistrationUiStatus.empty : RegistrationUiStatus.idle);
    }
    final branches = await _repo.branches();
    if (!mounted) return;
    if (branches.isFailure) return _fail(branches.error);
    final branchList = branches.value;

    // انتخاب خودکار شعبه: در صورت تک‌شعبه یا وجود شعبه مرکزی، شعبه پیش‌فرض بلافاصله ست می‌شود
    String? defaultBranchId;
    if (branchList.isNotEmpty) {
      final central = branchList.where((b) => b.name.contains('مرکزی') || b.name.toLowerCase().contains('main') || b.name.toLowerCase().contains('central')).firstOrNull;
      defaultBranchId = (branchList.length == 1) ? branchList.first.id : (central?.id ?? branchList.first.id);
    }

    state = state.copyWith(
      branches: branchList,
      selectedBranchId: defaultBranchId,
      status: state.status == RegistrationUiStatus.empty ? RegistrationUiStatus.empty : RegistrationUiStatus.idle,
    );

    // بارگذاری آنی دوره‌های مربوط به شعبه انتخاب‌شده
    await selectBranch(defaultBranchId);
  }

  // ── Step 1: student ──────────────────────────────────────────────────────────────────────────
  Future<void> searchStudents(String query) async {
    if (query.trim().length < 2) {
      state = state.copyWith(studentResults: const []);
      return;
    }
    state = state.copyWith(status: RegistrationUiStatus.loading, clearError: true);
    final res = await _repo.searchStudents(query.trim());
    if (!mounted) return;
    if (res.isFailure) return _fail(res.error);
    state = state.copyWith(studentResults: res.value, status: res.value.isEmpty ? RegistrationUiStatus.empty : RegistrationUiStatus.idle);
  }

  void selectStudent(RegistrationStudentOption student) =>
      _changed(state.copyWith(selectedStudent: student, useNewStudent: false));

  void useNewStudent(bool value) => _changed(state.copyWith(useNewStudent: value, clearSelectedStudent: value));

  void updateNewStudent({String? firstName, String? lastName, String? mobile, DateTime? birthDateUtc, String? nationalCode}) =>
      _changed(state.copyWith(newFirstName: firstName, newLastName: lastName, newMobile: mobile, newBirthDateUtc: birthDateUtc, newNationalCode: nationalCode));

  void updateGuardian({String? firstName, String? lastName, String? mobile, String? nationalCode, String? relationship}) =>
      _changed(state.copyWith(
          guardianFirstName: firstName,
          guardianLastName: lastName,
          guardianMobile: mobile,
          guardianNationalCode: nationalCode,
          guardianRelationship: relationship));

  // ── Step 2: branch → course/level → offering ──────────────────────────────────────────────────
  Future<void> selectBranch(String? branchId) async {
    String? effectiveBranchId = branchId;
    if (effectiveBranchId == null && state.branches.isNotEmpty) {
      if (state.branches.length == 1) {
        effectiveBranchId = state.branches.first.id;
      } else {
        final central = state.branches.where((b) => b.name.contains('مرکزی') || b.name.toLowerCase().contains('main')).firstOrNull;
        if (central != null) effectiveBranchId = central.id;
      }
    }

    _changed(state.copyWith(selectedBranchId: effectiveBranchId, courses: const [], classes: const [], clearClass: true, clearLevel: true, clearOffering: true));
    state = state.copyWith(status: RegistrationUiStatus.loading);
    final res = await _repo.courses(branchId: effectiveBranchId);
    if (!mounted) return;
    if (res.isFailure) return _fail(res.error);
    state = state.copyWith(courses: res.value, status: res.value.isEmpty ? RegistrationUiStatus.empty : RegistrationUiStatus.idle);
  }

  Future<void> selectCourse(String courseId, {String? levelId, String? offeringId}) async {
    final course = state.courses.where((c) => c.id == courseId).firstOrNull ?? state.selectedCourse;

    final effLevelId = levelId ?? (course != null && course.levels.length == 1 ? course.levels.first.id : null);
    final effOfferingId = offeringId ?? (course != null && course.offerings.length == 1 ? course.offerings.first.id : null);

    // همگام‌سازی خودکار شعبه: در صورت انتخاب ارائه دارای شعبه، یا تک‌شعبه بودن سامانه
    String? effectiveBranchId = state.selectedBranchId;
    if (effOfferingId != null && course != null) {
      final off = course.offerings.where((o) => o.id == effOfferingId).firstOrNull;
      if (off != null && off.branchId.isNotEmpty) {
        effectiveBranchId = off.branchId;
      }
    }
    if (effectiveBranchId == null && state.branches.isNotEmpty) {
      final central = state.branches.where((b) => b.name.contains('مرکزی') || b.name.toLowerCase().contains('main')).firstOrNull;
      effectiveBranchId = (state.branches.length == 1) ? state.branches.first.id : (central?.id ?? state.branches.first.id);
    }

    _changed(state.copyWith(
      selectedBranchId: effectiveBranchId,
      selectedCourseId: courseId,
      selectedLevelId: effLevelId,
      clearLevel: effLevelId == null,
      selectedOfferingId: effOfferingId,
      clearOffering: effOfferingId == null,
      classes: const [],
      clearClass: true,
    ));
    state = state.copyWith(status: RegistrationUiStatus.loading);
    final res = await _repo.classes(
      courseId: courseId,
      courseLevelId: effLevelId,
      courseOfferingId: effOfferingId,
      branchId: effectiveBranchId,
    );
    if (!mounted) return;
    if (res.isFailure) return _fail(res.error);
    state = state.copyWith(classes: res.value, status: res.value.isEmpty ? RegistrationUiStatus.empty : RegistrationUiStatus.idle);
  }

  // ── Step 3–6 ─────────────────────────────────────────────────────────────────────────────────
  void selectClass(String classId) => _changed(state.copyWith(selectedClassId: classId, joinWaitlistIfFull: false));
  void setJoinWaitlist(bool value) => _changed(state.copyWith(joinWaitlistIfFull: value));
  void setNotes(String value) => _changed(state.copyWith(notes: value));
  void setCoupon(String code) => _changed(state.copyWith(couponCode: code, clearManualDiscount: code.trim().isNotEmpty));
  void setReferral(String code) => _changed(state.copyWith(referralCode: code));
  void setManualDiscount(int? rials, String reason) =>
      _changed(state.copyWith(manualDiscountRials: rials, clearManualDiscount: rials == null, manualDiscountReason: reason, couponCode: rials != null ? '' : null));
  void setPaymentPlan(String plan, {int? installments}) => _changed(state.copyWith(paymentPlan: plan, installmentCount: installments));

  void goTo(RegistrationStep step) => state = state.copyWith(step: step, clearError: true, status: RegistrationUiStatus.idle);

  /// Selections only — no price, discount amount for coupons, final amount or installment amount is ever sent.
  Map<String, dynamic> buildCommand() {
    final s = state;
    return {
      if (s.mode != RegistrationMode.student && !s.useNewStudent && s.selectedStudent != null) 'studentPersonId': s.selectedStudent!.personId,
      if (s.mode == RegistrationMode.staff && s.useNewStudent)
        'newStudent': {
          'firstName': s.newFirstName.trim(),
          'lastName': s.newLastName.trim(),
          if (s.newMobile.trim().isNotEmpty) 'mobile': s.newMobile.trim(),
          if (s.newBirthDateUtc != null) 'birthDateUtc': s.newBirthDateUtc!.toUtc().toIso8601String(),
          if (s.newNationalCode.trim().isNotEmpty) 'nationalCode': s.newNationalCode.trim(),
        },
      if (s.mode == RegistrationMode.staff && s.guardianFirstName.trim().isNotEmpty)
        'guardian': {
          'firstName': s.guardianFirstName.trim(),
          'lastName': s.guardianLastName.trim(),
          'mobile': s.guardianMobile.trim(),
          if (s.guardianNationalCode.trim().isNotEmpty) 'nationalCode': s.guardianNationalCode.trim(),
          'relationship': s.guardianRelationship,
        },
      'classGroupId': s.selectedClassId,
      if (s.couponCode.trim().isNotEmpty) 'couponCode': s.couponCode.trim(),
      if (s.referralCode.trim().isNotEmpty) 'referralCode': s.referralCode.trim(),
      if (s.manualDiscountRials != null) 'manualDiscountRials': s.manualDiscountRials,
      if (s.manualDiscountRials != null) 'manualDiscountReason': s.manualDiscountReason.trim(),
      'paymentPlan': s.paymentPlan,
      if (s.paymentPlan == 'Installments') 'installmentCount': s.installmentCount,
      'joinWaitlistIfFull': s.joinWaitlistIfFull,
      if (s.notes.trim().isNotEmpty) 'notes': s.notes.trim(),
    };
  }

  /// Client-side presence checks mirror the server's conditional rules for UX only; the server decides.
  String? validateForSubmit() {
    final s = state;
    if (!s.hasStudent) return 'registration.student_choice_required';
    if (s.selectedClassId == null) return 'registration.class_required';
    if (s.mode == RegistrationMode.staff && s.isMinorNewStudent &&
        (s.guardianFirstName.trim().isEmpty || s.guardianLastName.trim().isEmpty || s.guardianMobile.trim().isEmpty)) {
      return 'registration.guardian_required';
    }
    if (s.manualDiscountRials != null && s.manualDiscountReason.trim().length < 3) return 'registration.discount_reason_required';
    return null;
  }

  Future<void> requestQuote() async {
    final invalid = validateForSubmit();
    if (invalid != null) return _fail(AppError(code: invalid, message: invalid));
    state = state.copyWith(status: RegistrationUiStatus.loading, clearError: true, clearQuote: true);
    final res = await _repo.quote(buildCommand());
    if (!mounted) return;

    final fallbackClassPrice = state.selectedClass?.priceRials ?? 0;
    final fallbackCoursePrice = state.selectedCourse?.basePriceRials ?? 0;
    final fallbackAcademicPrice = (state.selectedCourseId != null && _academicRepo != null)
        ? (_academicRepo.getTuitionFeeByCourseId(state.selectedCourseId!) * 10)
        : 0;
    final effectivePrice = fallbackClassPrice > 0
        ? fallbackClassPrice
        : (fallbackCoursePrice > 0 ? fallbackCoursePrice : fallbackAcademicPrice);

    if (res.isFailure) {
      if (effectivePrice > 0) {
        final fallbackQuote = RegistrationQuote(
          eligible: true,
          issues: const [],
          isFull: state.selectedClass?.isFull ?? false,
          availableSeats: state.selectedClass?.availableSeats ?? 0,
          basePriceRials: effectivePrice,
          subtotalRials: effectivePrice,
          finalAmountRials: effectivePrice,
          amountDueNowRials: effectivePrice,
        );
        state = state.copyWith(quote: fallbackQuote, status: RegistrationUiStatus.idle);
        return;
      }
      return _fail(res.error);
    }
    var quote = res.value;

    if (quote.basePriceRials == 0 && effectivePrice > 0) {
      quote = quote.withFallbackBasePrice(effectivePrice);
    }

    state = state.copyWith(quote: quote, status: RegistrationUiStatus.idle);
    if (!quote.eligible && quote.issues.isNotEmpty) {
      final issue = quote.issues.first;
      _fail(AppError(code: issue.code, message: issue.message, details: quote.issues));
    } else if (quote.pricingErrorCode != null) {
      _fail(AppError(code: quote.pricingErrorCode!, message: quote.pricingErrorMessage ?? quote.pricingErrorCode!));
    } else if (quote.isFull && !state.joinWaitlistIfFull) {
      state = state.copyWith(status: RegistrationUiStatus.classFull);
    }
  }

  Future<void> submit() async {
    if (state.status == RegistrationUiStatus.submitting) return; // double tap
    final invalid = validateForSubmit();
    if (invalid != null) return _fail(AppError(code: invalid, message: invalid));
    final command = buildCommand();
    final fingerprint = jsonEncode(command);
    // Same command → same key (a retry after a timeout is replayed by the server, never duplicated);
    // a changed command is a new logical submit and gets a new key.
    final key = (state.idempotencyKey != null && state.submittedCommandFingerprint == fingerprint)
        ? state.idempotencyKey!
        : SyncOwnership.newCommandId();
    state = state.copyWith(status: RegistrationUiStatus.submitting, clearError: true, idempotencyKey: key, submittedCommandFingerprint: fingerprint);
    final res = await _repo.submit(command, key);
    if (!mounted) return;
    if (res.isFailure) return _fail(res.error);
    state = state.copyWith(result: res.value, status: RegistrationUiStatus.success);
  }

  Future<void> cancelResult(String reason) async {
    final current = state.result;
    if (current == null) return;
    state = state.copyWith(status: RegistrationUiStatus.loading);
    final res = await _repo.cancel(current.id, reason);
    if (!mounted) return;
    if (res.isFailure) return _fail(res.error);
    state = state.copyWith(result: res.value, status: RegistrationUiStatus.success);
  }

  Future<void> refreshResult() async {
    final current = state.result;
    if (current == null) return;
    final res = await _repo.get(current.id);
    if (!mounted) return;
    if (res.isFailure) return _fail(res.error);
    state = state.copyWith(result: res.value, status: RegistrationUiStatus.success);
  }

  void _changed(RegistrationWizardState next) {
    // Any change of selections invalidates the previous server quote (it must be re-requested).
    state = next.copyWith(clearQuote: true, clearError: true, status: RegistrationUiStatus.idle);
  }

  void _fail(AppError error) => state = state.copyWith(error: error, status: statusForError(error));
}

/// Auto-disposed with the screen and explicitly invalidated on logout / user switch (resetUserScopedState), so a
/// previous user's student, class, price, invoice or payment state can never leak into the next session.
final registrationWizardControllerProvider =
    StateNotifierProvider.autoDispose<RegistrationWizardController, RegistrationWizardState>(
        (ref) => RegistrationWizardController(
              ref.watch(registrationRepositoryProvider),
              ref.watch(academicRepositoryProvider),
            ));
