import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result.dart';
import '../data/registration_repository.dart';

class RegistrationDetailState {
  const RegistrationDetailState({this.detail, this.loading = false, this.busy = false, this.error, this.contract});

  /// Server registration (the only source of every value on the screen).
  final RegistrationDetail? detail;
  final bool loading;
  final bool busy;
  final AppError? error;
  final RegistrationContract? contract;

  RegistrationDetailState copyWith({RegistrationDetail? detail, bool? loading, bool? busy, AppError? error, bool clearError = false, RegistrationContract? contract}) =>
      RegistrationDetailState(
        detail: detail ?? this.detail,
        loading: loading ?? this.loading,
        busy: busy ?? this.busy,
        error: clearError ? null : (error ?? this.error),
        contract: contract ?? this.contract,
      );
}

/// Phase 4 — one registration: load from the server and run the actions the server offers (`allowedActions`).
/// Every action returns the server's new state; nothing is changed locally first.
class RegistrationDetailController extends StateNotifier<RegistrationDetailState> {
  RegistrationDetailController(this._repo, this.registrationId) : super(const RegistrationDetailState(loading: true));

  final RegistrationRepository _repo;
  final String registrationId;

  Future<void> load() async {
    state = state.copyWith(loading: true, clearError: true);
    final res = await _repo.get(registrationId);
    if (!mounted) return;
    state = res.isSuccess ? state.copyWith(detail: res.value, loading: false) : state.copyWith(loading: false, error: res.error);
  }

  Future<bool> cancel(String reason) => _run(() => _repo.cancel(registrationId, reason));
  Future<bool> approve() => _run(() => _repo.approve(registrationId));
  Future<bool> reject(String reason) => _run(() => _repo.reject(registrationId, reason));
  Future<bool> acceptWaitlistOffer() => _run(() => _repo.acceptWaitlistOffer(registrationId));
  Future<bool> editNotes(String notes) => _run(() => _repo.edit(registrationId, notes: notes));
  Future<bool> editPlan(String plan, int? installments) => _run(() => _repo.edit(registrationId, paymentPlan: plan, installmentCount: installments));
  Future<bool> signContract(String signatureBase64) => _run(() => _repo.signContract(registrationId, signatureBase64));
  Future<bool> declineContract(String reason) => _run(() => _repo.declineContract(registrationId, reason));

  Future<void> loadContract() async {
    final res = await _repo.contract(registrationId);
    if (!mounted) return;
    state = res.isSuccess ? state.copyWith(contract: res.value) : state.copyWith(error: res.error);
  }

  Future<bool> _run(Future<Result<RegistrationDetail>> Function() action) async {
    if (state.busy) return false;
    state = state.copyWith(busy: true, clearError: true);
    final res = await action();
    if (!mounted) return false;
    if (res.isFailure) {
      state = state.copyWith(busy: false, error: res.error);
      return false;
    }
    // Action responses carry no caller-specific actions; reload the full view from the server.
    state = state.copyWith(detail: res.value, busy: false);
    await load();
    return true;
  }
}

/// Per registration; disposed with the screen and invalidated on logout / user switch.
final registrationDetailControllerProvider = StateNotifierProvider.autoDispose.family<RegistrationDetailController, RegistrationDetailState, String>(
    (ref, id) => RegistrationDetailController(ref.watch(registrationRepositoryProvider), id)..load());

final enrollmentViewProvider = FutureProvider.autoDispose.family<EnrollmentView, String>((ref, enrollmentId) async {
  final res = await ref.watch(registrationRepositoryProvider).enrollment(enrollmentId);
  if (res.isFailure) throw res.error;
  return res.value;
});

final studentEnrollmentsProvider = FutureProvider.autoDispose.family<List<EnrollmentView>, String>((ref, studentId) async {
  final res = await ref.watch(registrationRepositoryProvider).studentEnrollments(studentId);
  if (res.isFailure) throw res.error;
  return res.value;
});
