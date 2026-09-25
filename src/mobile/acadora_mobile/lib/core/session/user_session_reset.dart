import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../logging/app_logger.dart';
import '../../features/academic/data/academic_repository.dart';
import '../../features/finance/data/payment_repository.dart';
import '../../features/me/data/me_repository.dart';
import '../../features/parent/application/parent_controller.dart';
import '../../features/parent/data/parent_repository.dart';
import '../../features/staff/data/staff_repository.dart';

/// Phase 1 (§52 — logout / user switch): clears every in-memory, user-specific cache so the next account
/// never sees the previous account's data (children, invoices, classes, registration forms, debug logs).
///
/// Called by [AuthController] on logout and before every new sign-in. The Drift offline-attendance outbox is
/// intentionally NOT wiped here: it holds a teacher's unsynced attendance (the only allowed offline data) and
/// is replayed to the server under the server's own session/scope checks (Phase 4 hardens its ownership).
void resetUserScopedState(Ref ref) {
  ParentRepository.resetForTesting();
  PaymentRepository.resetForTesting();
  StaffRepository.resetForTesting();
  AcademicRepository.instance.resetForNewSession();
  AppLogger.clear();

  ref.invalidate(parentControllerProvider);
  ref.invalidate(myStudentEnrollmentsProvider);
}
