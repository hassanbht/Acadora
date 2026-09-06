import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/staff_repository.dart';

class EnrollmentFormState {
  final int currentTabIndex;
  final String birthDate;
  final Set<String> selectedReferralSources;
  final String livingSituation;
  final bool rulesAccepted;
  final bool conductAccepted;
  final AvailableClassModel? selectedClass;
  final String? parentSignatureData;
  final String? studentSignatureData;
  final String discountType;
  final int discountTomans;
  final String? appliedDiscountLabel;
  final String paymentMethod;
  final bool isSubmitting;
  final String? errorMessage;

  const EnrollmentFormState({
    this.currentTabIndex = 0,
    this.birthDate = '',
    this.selectedReferralSources = const {},
    this.livingSituation = 'پدر و مادر',
    this.rulesAccepted = false,
    this.conductAccepted = true,
    this.selectedClass,
    this.parentSignatureData,
    this.studentSignatureData,
    this.discountType = 'none',
    this.discountTomans = 0,
    this.appliedDiscountLabel,
    this.paymentMethod = 'pos',
    this.isSubmitting = false,
    this.errorMessage,
  });

  EnrollmentFormState copyWith({
    int? currentTabIndex,
    String? birthDate,
    Set<String>? selectedReferralSources,
    String? livingSituation,
    bool? rulesAccepted,
    bool? conductAccepted,
    AvailableClassModel? selectedClass,
    bool clearSelectedClass = false,
    String? parentSignatureData,
    bool clearParentSignature = false,
    String? studentSignatureData,
    bool clearStudentSignature = false,
    String? discountType,
    int? discountTomans,
    String? appliedDiscountLabel,
    bool clearAppliedDiscount = false,
    String? paymentMethod,
    bool? isSubmitting,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    return EnrollmentFormState(
      currentTabIndex: currentTabIndex ?? this.currentTabIndex,
      birthDate: birthDate ?? this.birthDate,
      selectedReferralSources:
          selectedReferralSources ?? this.selectedReferralSources,
      livingSituation: livingSituation ?? this.livingSituation,
      rulesAccepted: rulesAccepted ?? this.rulesAccepted,
      conductAccepted: conductAccepted ?? this.conductAccepted,
      selectedClass:
          clearSelectedClass ? null : (selectedClass ?? this.selectedClass),
      parentSignatureData: clearParentSignature
          ? null
          : (parentSignatureData ?? this.parentSignatureData),
      studentSignatureData: clearStudentSignature
          ? null
          : (studentSignatureData ?? this.studentSignatureData),
      discountType: discountType ?? this.discountType,
      discountTomans: discountTomans ?? this.discountTomans,
      appliedDiscountLabel: clearAppliedDiscount
          ? null
          : (appliedDiscountLabel ?? this.appliedDiscountLabel),
      paymentMethod: paymentMethod ?? this.paymentMethod,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage:
          clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class EnrollmentFormController extends StateNotifier<EnrollmentFormState> {
  EnrollmentFormController() : super(const EnrollmentFormState());

  void initialize({
    ComprehensiveRegistrationModel? existing,
    AvailableClassModel? defaultClass,
  }) {
    if (existing != null) {
      state = state.copyWith(
        birthDate: existing.studentBirthDateJalali,
        selectedReferralSources: Set<String>.from(existing.referralSources),
        livingSituation: existing.livingSituation.isNotEmpty
            ? existing.livingSituation
            : 'پدر و مادر',
        rulesAccepted: existing.rulesAccepted,
        conductAccepted: existing.conductAccepted,
        selectedClass: AvailableClassModel(
          classId: existing.classId,
          courseTitle: existing.courseTitle,
          teacherName: existing.teacherName,
          tuitionFeeTomans: existing.tuitionFeeTomans,
          remainingCapacity: 10,
          scheduleTime: '${existing.scheduleDays} • ${existing.scheduleHours}',
          scheduleDays: existing.scheduleDays,
          scheduleHours: existing.scheduleHours,
        ),
        parentSignatureData: existing.parentSignatureBase64,
        studentSignatureData: existing.studentSignatureBase64,
        discountTomans: existing.discountTomans,
        paymentMethod: existing.paymentMethod,
      );
    } else if (defaultClass != null && state.selectedClass == null) {
      state = state.copyWith(selectedClass: defaultClass);
    }
  }

  void setTabIndex(int index) {
    state = state.copyWith(currentTabIndex: index);
  }

  void setBirthDate(String date) {
    state = state.copyWith(birthDate: date);
  }

  void toggleReferralSource(String source, bool isSelected) {
    final updated = Set<String>.from(state.selectedReferralSources);
    if (isSelected) {
      updated.add(source);
    } else {
      updated.remove(source);
    }
    state = state.copyWith(selectedReferralSources: updated);
  }

  void setLivingSituation(String situation) {
    state = state.copyWith(livingSituation: situation);
  }

  void setRulesAccepted(bool accepted) {
    state = state.copyWith(rulesAccepted: accepted);
  }

  void setConductAccepted(bool accepted) {
    state = state.copyWith(conductAccepted: accepted);
  }

  void setSelectedClass(AvailableClassModel classModel) {
    state = state.copyWith(selectedClass: classModel);
  }

  void setParentSignature(String? data) {
    if (data == null) {
      state = state.copyWith(clearParentSignature: true);
    } else {
      state = state.copyWith(parentSignatureData: data);
    }
  }

  void setStudentSignature(String? data) {
    if (data == null) {
      state = state.copyWith(clearStudentSignature: true);
    } else {
      state = state.copyWith(studentSignatureData: data);
    }
  }

  void setDiscountType(String type) {
    state = state.copyWith(discountType: type);
  }

  void applyDiscount({required int amount, required String label}) {
    state = state.copyWith(
      discountTomans: amount,
      appliedDiscountLabel: label,
    );
  }

  void clearDiscount() {
    state = state.copyWith(
      discountTomans: 0,
      clearAppliedDiscount: true,
      discountType: 'none',
    );
  }

  void setPaymentMethod(String method) {
    state = state.copyWith(paymentMethod: method);
  }

  void setSubmitting(bool submitting) {
    state = state.copyWith(isSubmitting: submitting);
  }

  void setErrorMessage(String? message) {
    if (message == null) {
      state = state.copyWith(clearErrorMessage: true);
    } else {
      state = state.copyWith(errorMessage: message);
    }
  }
}

final enrollmentFormControllerProvider = StateNotifierProvider.autoDispose<
    EnrollmentFormController, EnrollmentFormState>((ref) {
  return EnrollmentFormController();
});
