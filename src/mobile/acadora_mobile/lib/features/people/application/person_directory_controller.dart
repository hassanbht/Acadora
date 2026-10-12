import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/result.dart';
import '../data/person_repository.dart';

class PersonDirectoryState {
  const PersonDirectoryState({
    this.items = const [],
    this.type,
    this.searchQuery = '',
    this.registeredOnly = false,
    this.page = 1,
    this.pageSize = 30,
    this.total = 0,
    this.loading = false,
    this.error,
  });

  final List<PersonListItem> items;
  final String? type;
  final String searchQuery;
  final bool registeredOnly;
  final int page;
  final int pageSize;
  final int total;
  final bool loading;
  final AppError? error;

  bool get hasMore => page * pageSize < total;

  PersonDirectoryState copyWith({
    List<PersonListItem>? items,
    String? type,
    bool clearType = false,
    String? searchQuery,
    bool? registeredOnly,
    int? page,
    int? pageSize,
    int? total,
    bool? loading,
    AppError? error,
    bool clearError = false,
  }) {
    return PersonDirectoryState(
      items: items ?? this.items,
      type: clearType ? null : (type ?? this.type),
      searchQuery: searchQuery ?? this.searchQuery,
      registeredOnly: registeredOnly ?? this.registeredOnly,
      page: page ?? this.page,
      pageSize: pageSize ?? this.pageSize,
      total: total ?? this.total,
      loading: loading ?? this.loading,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class PersonDirectoryController extends StateNotifier<PersonDirectoryState> {
  PersonDirectoryController(this._repo) : super(const PersonDirectoryState(loading: true));

  final PersonRepository _repo;

  Future<void> load({
    String? type,
    bool clearType = false,
    String? query,
    bool? registeredOnly,
  }) async {
    final newType = clearType ? null : (type ?? state.type);
    final newQuery = query ?? state.searchQuery;
    final newRegOnly = registeredOnly ?? state.registeredOnly;

    state = state.copyWith(
      loading: true,
      clearError: true,
      type: newType,
      clearType: clearType,
      searchQuery: newQuery,
      registeredOnly: newRegOnly,
      page: 1,
    );

    final res = await _repo.list(
      type: newType,
      q: newQuery,
      registeredOnly: newRegOnly,
      page: 1,
      pageSize: state.pageSize,
    );

    if (!mounted) return;

    if (res.isSuccess) {
      final p = res.value;
      state = state.copyWith(
        items: p.items,
        page: p.page,
        total: p.total,
        loading: false,
        clearError: true,
      );
    } else {
      state = state.copyWith(
        loading: false,
        error: res.error,
      );
    }
  }

  Future<void> loadMore() async {
    if (!state.hasMore || state.loading) return;

    final nextPage = state.page + 1;
    state = state.copyWith(loading: true);

    final res = await _repo.list(
      type: state.type,
      q: state.searchQuery,
      registeredOnly: state.registeredOnly,
      page: nextPage,
      pageSize: state.pageSize,
    );

    if (!mounted) return;

    if (res.isSuccess) {
      final p = res.value;
      state = state.copyWith(
        items: [...state.items, ...p.items],
        page: p.page,
        total: p.total,
        loading: false,
      );
    } else {
      state = state.copyWith(
        loading: false,
        error: res.error,
      );
    }
  }

  Future<void> refresh() => load();
}

final personDirectoryControllerProvider =
    StateNotifierProvider.autoDispose<PersonDirectoryController, PersonDirectoryState>((ref) {
  return PersonDirectoryController(ref.watch(personRepositoryProvider));
});

class PersonDetailState {
  const PersonDetailState({
    this.detail,
    this.loading = false,
    this.saving = false,
    this.error,
    this.saveError,
  });

  final PersonDetail? detail;
  final bool loading;
  final bool saving;
  final AppError? error;
  final AppError? saveError;

  PersonDetailState copyWith({
    PersonDetail? detail,
    bool? loading,
    bool? saving,
    AppError? error,
    bool clearError = false,
    AppError? saveError,
    bool clearSaveError = false,
  }) {
    return PersonDetailState(
      detail: detail ?? this.detail,
      loading: loading ?? this.loading,
      saving: saving ?? this.saving,
      error: clearError ? null : (error ?? this.error),
      saveError: clearSaveError ? null : (saveError ?? this.saveError),
    );
  }
}

class PersonDetailController extends StateNotifier<PersonDetailState> {
  PersonDetailController(this._repo, this._id) : super(const PersonDetailState(loading: true)) {
    load();
  }

  final PersonRepository _repo;
  final String _id;

  Future<void> load() async {
    state = state.copyWith(loading: true, clearError: true);
    final res = await _repo.get(_id);
    if (!mounted) return;
    if (res.isSuccess) {
      state = state.copyWith(detail: res.value, loading: false, clearError: true);
    } else {
      state = state.copyWith(loading: false, error: res.error);
    }
  }

  Future<bool> update(UpdatePersonCommand command) async {
    state = state.copyWith(saving: true, clearSaveError: true);
    final res = await _repo.update(_id, command);
    if (!mounted) return false;
    if (res.isSuccess) {
      state = state.copyWith(detail: res.value, saving: false, clearSaveError: true);
      return true;
    } else {
      state = state.copyWith(saving: false, saveError: res.error);
      return false;
    }
  }
}

final personDetailControllerProvider = StateNotifierProvider.autoDispose
    .family<PersonDetailController, PersonDetailState, String>((ref, id) {
  return PersonDetailController(ref.watch(personRepositoryProvider), id);
});
