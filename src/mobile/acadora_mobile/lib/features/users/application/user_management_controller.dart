import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/users_repository.dart';
import '../../../core/result.dart';
import '../../auth/application/auth_controller.dart';

class UserManagementState {
  final bool isLoading;
  final bool isSubmitting;
  final String? errorMessage;
  final String? successMessage;
  final List<UserModel> users;
  final String selectedRoleFilter;
  final String searchQuery;

  const UserManagementState({
    this.isLoading = false,
    this.isSubmitting = false,
    this.errorMessage,
    this.successMessage,
    this.users = const [],
    this.selectedRoleFilter = 'all',
    this.searchQuery = '',
  });

  List<UserModel> get filteredUsers {
    return users.where((u) {
      final filter = selectedRoleFilter.toLowerCase();
      final role = u.role.toLowerCase();
      final matchesRole = filter == 'all' ||
          (filter == 'parent' ? (role == 'parent' || role == 'guardian') : role == filter);
      final q = searchQuery.trim().toLowerCase();
      final matchesSearch = q.isEmpty ||
          u.fullName.toLowerCase().contains(q) ||
          u.username.toLowerCase().contains(q) ||
          u.phoneNumber.contains(q);
      return matchesRole && matchesSearch;
    }).toList();
  }

  UserManagementState copyWith({
    bool? isLoading,
    bool? isSubmitting,
    String? errorMessage,
    String? successMessage,
    List<UserModel>? users,
    String? selectedRoleFilter,
    String? searchQuery,
  }) {
    return UserManagementState(
      isLoading: isLoading ?? this.isLoading,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      errorMessage: errorMessage,
      successMessage: successMessage,
      users: users ?? this.users,
      selectedRoleFilter: selectedRoleFilter ?? this.selectedRoleFilter,
      searchQuery: searchQuery ?? this.searchQuery,
    );
  }
}

final userManagementControllerProvider =
    StateNotifierProvider<UserManagementController, UserManagementState>((ref) {
  final repository = ref.watch(usersRepositoryProvider);
  return UserManagementController(repository);
});

class UserManagementController extends StateNotifier<UserManagementState> {
  final UsersRepository _repository;

  UserManagementController(this._repository) : super(const UserManagementState()) {
    loadUsers();
  }

  Future<void> loadUsers() async {
    state = state.copyWith(isLoading: true, errorMessage: null);
    final result = await _repository.getUsers(role: state.selectedRoleFilter);

    if (!mounted) return;
    if (result.isSuccess) {
      state = state.copyWith(isLoading: false, users: result.value);
    } else {
      state = state.copyWith(isLoading: false, errorMessage: result.error.message);
    }
  }

  void filterByRole(String role) {
    state = state.copyWith(selectedRoleFilter: role);
    loadUsers();
  }

  void setSearchQuery(String query) {
    state = state.copyWith(searchQuery: query);
  }

  Future<Result<UserModel>> createUser({
    required String username,
    required String fullName,
    required String phoneNumber,
    required String role,
    required String initialPassword,
  }) async {
    state = state.copyWith(isSubmitting: true, errorMessage: null, successMessage: null);

    final result = await _repository.createUser(
      username: username,
      fullName: fullName,
      phoneNumber: phoneNumber,
      role: role,
      initialPassword: initialPassword,
    );

    if (result.isSuccess) {
      final updatedList = [result.value, ...state.users];
      state = state.copyWith(
        isSubmitting: false,
        users: updatedList,
        successMessage: 'کاربر «$fullName» با موفقیت تعریف شد.',
      );
      return Result.success(result.value);
    } else {
      state = state.copyWith(isSubmitting: false, errorMessage: result.error.message);
      return Result.failure(result.error);
    }
  }

  Future<Result<bool>> resetPassword(String userId, String newInitialPassword) async {
    state = state.copyWith(isSubmitting: true, errorMessage: null, successMessage: null);

    final result = await _repository.resetPassword(userId, newInitialPassword);

    if (result.isSuccess) {
      // update local user state
      final updatedList = state.users.map((u) {
        if (u.userId == userId) {
          return UserModel(
            userId: u.userId,
            username: u.username,
            fullName: u.fullName,
            phoneNumber: u.phoneNumber,
            role: u.role,
            capabilities: u.capabilities,
            isInitialPassword: true,
            createdAtUtc: u.createdAtUtc,
            updatedAtUtc: DateTime.now().toUtc(),
          );
        }
        return u;
      }).toList();

      state = state.copyWith(
        isSubmitting: false,
        users: updatedList,
        successMessage: 'رمز عبور کاربر به رمز اولیه بازنشانی شد.',
      );
      return Result.success(true);
    } else {
      state = state.copyWith(isSubmitting: false, errorMessage: result.error.message);
      return Result.failure(result.error);
    }
  }

  Future<Result<UserModel>> updateUser({
    required String userId,
    required String username,
    required String fullName,
    required String phoneNumber,
    required String role,
  }) async {
    state = state.copyWith(isSubmitting: true, errorMessage: null, successMessage: null);

    final result = await _repository.updateUser(
      userId: userId,
      username: username,
      fullName: fullName,
      phoneNumber: phoneNumber,
      role: role,
    );

    if (result.isSuccess) {
      final updatedList = state.users.map((u) {
        if (u.userId == userId) {
          return result.value;
        }
        return u;
      }).toList();

      state = state.copyWith(
        isSubmitting: false,
        users: updatedList,
        successMessage: 'اطلاعات کاربر «$fullName» با موفقیت بروزرسانی شد.',
      );
      return Result.success(result.value);
    } else {
      state = state.copyWith(isSubmitting: false, errorMessage: result.error.message);
      return Result.failure(result.error);
    }
  }

  Future<Result<bool>> deleteUser(String userId) async {
    final cleanId = userId.trim().toLowerCase();
    final targetUser = state.users.firstWhere(
      (u) => u.userId == userId || u.username.toLowerCase() == cleanId,
      orElse: () => UserModel(
        userId: '',
        username: '',
        fullName: '',
        phoneNumber: '',
        role: '',
        capabilities: [],
        createdAtUtc: DateTime.now().toUtc(),
        updatedAtUtc: DateTime.now().toUtc(),
      ),
    );

    if (cleanId == 'admin' ||
        cleanId == 'usr-admin-01' ||
        targetUser.username.toLowerCase() == 'admin' ||
        targetUser.role.toLowerCase() == 'admin') {
      const error = AppError(
        code: 'users.admin_protected',
        message: 'حساب کاربری مدیر ارشد سیستم (admin) غیرقابل حذف است.',
      );
      state = state.copyWith(isSubmitting: false, errorMessage: error.message);
      return Result.failure(error);
    }

    state = state.copyWith(isSubmitting: true, errorMessage: null, successMessage: null);

    final result = await _repository.deleteUser(userId);

    if (result.isSuccess) {
      final updatedList = state.users.where((u) => u.userId != userId).toList();
      state = state.copyWith(
        isSubmitting: false,
        users: updatedList,
        successMessage: 'کاربر «${targetUser.fullName}» با موفقیت حذف شد.',
      );
      await loadUsers();
      return Result.success(true);
    } else {
      state = state.copyWith(isSubmitting: false, errorMessage: result.error.message);
      return Result.failure(result.error);
    }
  }
}
