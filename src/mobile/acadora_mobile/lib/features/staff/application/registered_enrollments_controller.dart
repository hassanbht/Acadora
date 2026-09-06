import 'package:flutter_riverpod/flutter_riverpod.dart';

class RegisteredEnrollmentsState {
  final String searchQuery;
  final String selectedFilter; // 'all', 'pos', 'other', 'discounted'

  const RegisteredEnrollmentsState({
    this.searchQuery = '',
    this.selectedFilter = 'all',
  });

  RegisteredEnrollmentsState copyWith({
    String? searchQuery,
    String? selectedFilter,
  }) {
    return RegisteredEnrollmentsState(
      searchQuery: searchQuery ?? this.searchQuery,
      selectedFilter: selectedFilter ?? this.selectedFilter,
    );
  }
}

class RegisteredEnrollmentsController
    extends StateNotifier<RegisteredEnrollmentsState> {
  RegisteredEnrollmentsController() : super(const RegisteredEnrollmentsState());

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  void setSelectedFilter(String filter) {
    state = state.copyWith(selectedFilter: filter);
  }

  void clearSearch() {
    state = state.copyWith(searchQuery: '');
  }
}

final registeredEnrollmentsControllerProvider = StateNotifierProvider.autoDispose<
    RegisteredEnrollmentsController, RegisteredEnrollmentsState>((ref) {
  return RegisteredEnrollmentsController();
});
