import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result.dart';
import '../data/registration_repository.dart';

class RegistrationListState {
  const RegistrationListState({this.items = const [], this.status, this.loading = false, this.error, this.nextBefore, this.nextBeforeId});

  final List<RegistrationListItem> items;
  final String? status;
  final bool loading;
  final AppError? error;
  final String? nextBefore;
  final String? nextBeforeId;
  bool get hasMore => nextBefore != null;
}

/// Phase 4 (P9) — staff registrations list straight from the server (scope, filters and cursor are server-side). It
/// replaces the legacy in-memory "registered forms" list whose edit saved only on the device.
class RegistrationListController extends StateNotifier<RegistrationListState> {
  RegistrationListController(this._repo) : super(const RegistrationListState(loading: true));

  final RegistrationRepository _repo;

  Future<void> load({String? status}) async {
    state = RegistrationListState(status: status, loading: true);
    final res = await _repo.list(status: status);
    if (!mounted) return;
    state = res.isSuccess
        ? RegistrationListState(items: res.value.items, status: status, nextBefore: res.value.nextBefore, nextBeforeId: res.value.nextBeforeId)
        : RegistrationListState(status: status, error: res.error);
  }

  Future<void> loadMore() async {
    if (!state.hasMore || state.loading) return;
    final current = state;
    state = RegistrationListState(items: current.items, status: current.status, loading: true, nextBefore: current.nextBefore, nextBeforeId: current.nextBeforeId);
    final res = await _repo.list(status: current.status, before: current.nextBefore, beforeId: current.nextBeforeId);
    if (!mounted) return;
    state = res.isSuccess
        ? RegistrationListState(items: [...current.items, ...res.value.items], status: current.status, nextBefore: res.value.nextBefore, nextBeforeId: res.value.nextBeforeId)
        : RegistrationListState(items: current.items, status: current.status, error: res.error, nextBefore: current.nextBefore, nextBeforeId: current.nextBeforeId);
  }
}

/// No side effect on creation (the screen starts the first load), so invalidating it on logout never fires a request.
final registrationListControllerProvider = StateNotifierProvider.autoDispose<RegistrationListController, RegistrationListState>(
    (ref) => RegistrationListController(ref.watch(registrationRepositoryProvider)));
