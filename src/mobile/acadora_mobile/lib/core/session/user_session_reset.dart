import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../database/local_database.dart';
import '../logging/app_logger.dart';
import '../sync/sync_ownership.dart';
import '../../features/academic/data/academic_repository.dart';
import '../../features/finance/data/payment_repository.dart';
import '../../features/parent/data/parent_repository.dart';
import '../../features/staff/data/staff_repository.dart';
import '../../features/staff/application/staff_controller.dart';
import '../../features/staff/application/enrollment_form_controller.dart';
import '../../features/finance/application/payment_controller.dart';
import '../../features/registration/application/checkout_controller.dart';
import '../../features/registration/application/registration_detail_controller.dart';
import '../../features/registration/application/registration_list_controller.dart';

/// Phase 1 (§52 — logout / user switch): clears every in-memory, user-specific cache so the next account
/// never sees the previous account's data (children, invoices, classes, registration forms, debug logs).
///
/// Called by [AuthController] on logout, on session expiry (401) and before every sign-in (password, OTP,
/// register). Phase 2: also clears the per-user Drift caches (today's sessions, attendance drafts, sync cursor).
/// The offline-attendance outbox is intentionally kept: each command is owner-tagged and only replayed while its
/// owner is signed in, so nothing is sent under another user's token.
void resetUserScopedState(Ref ref) {
  SyncOwnership.currentUserId = null;
  try {
    ref.read(localDatabaseProvider).clearUserScopedCache().catchError((_) {});
  } catch (_) {
    // No local database available (e.g. widget tests without SQLite) — nothing cached to clear.
  }
  ParentRepository.resetForTesting();
  PaymentRepository.resetForTesting();
  StaffRepository.resetForTesting();
  AcademicRepository.instance.resetForNewSession();
  AppLogger.clear();
  // نکته معماری Riverpod: پرووایدرهایی که مستقیماً authControllerProvider را watch می‌کنند
  // (مانند parentControllerProvider و myStudentEnrollmentsProvider) یا پرووایدرهایی که از طریق
  // یک وابستگی میانی آن را watch می‌کنند (مانند registrationWizardControllerProvider که academicRepositoryProvider را watch می‌کند)،
  // نباید به صورت دستی توسط ref.invalidate از داخل authControllerProvider باطل شوند.
  // در غیر این صورت ریورپاد خطای وابستگی چرخه‌ای (CircularDependencyError) پرتاب می‌کند.
  // این پرووایدرها با تغییر وضعیت AuthState (ورود/خروج) یا متد resetForNewSession به‌طور خودکار بازسازی می‌شوند.
  ref.invalidate(enrollmentFormControllerProvider);
  ref.invalidate(staffControllerProvider);
  // Phase 4 (§58): registration detail, enrollment views, checkout/payment and the staff registrations list never keep
  // another user's child, invoice, registration or payment after logout / 401 / user switch.
  ref.invalidate(registrationDetailControllerProvider);
  ref.invalidate(enrollmentViewProvider);
  ref.invalidate(studentEnrollmentsProvider);
  ref.invalidate(checkoutControllerProvider);
  ref.invalidate(registrationListControllerProvider);
  ref.invalidate(paymentControllerProvider);
}
