import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/jalali_utils.dart';
import '../../../core/result.dart';
import '../../../l10n/app_localizations.dart';
import '../application/registration_detail_controller.dart';
import '../data/registration_repository.dart';
import 'registration_detail_screen.dart';
import 'registration_labels.dart';
import 'registration_wizard_screen.dart' show registrationErrorText;

/// Phase 4 (P2) — Enrollment Detail from the scoped read model (`/api/v1/enrollment-views/{id}`). The financial summary
/// is shown only when the server includes it (financial access); it is never computed here.
class EnrollmentDetailScreen extends ConsumerWidget {
  const EnrollmentDetailScreen({super.key, required this.enrollmentId});

  final String enrollmentId;

  static Future<void> open(BuildContext context, String enrollmentId) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => EnrollmentDetailScreen(enrollmentId: enrollmentId)));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final view = ref.watch(enrollmentViewProvider(enrollmentId));
    return Scaffold(
      appBar: AppBar(title: Text(l.enr_title)),
      body: view.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(e is AppError ? registrationErrorText(l, e) : l.reg_err_not_found, textAlign: TextAlign.center),
            TextButton(onPressed: () => ref.invalidate(enrollmentViewProvider(enrollmentId)), child: Text(l.reg_retry)),
          ]),
        ),
        data: (v) => ListView(padding: const EdgeInsets.all(16), children: [
          EnrollmentCard(view: v, expanded: true),
          if (v.registrationId != null)
            Card(
              child: ListTile(
                leading: const Icon(Icons.receipt_long),
                title: Text(l.enr_registration_ref(v.registrationNumber ?? '')),
                trailing: const Icon(Icons.chevron_left),
                onTap: () => RegistrationDetailScreen.open(context, v.registrationId!),
              ),
            ),
        ]),
      ),
    );
  }
}

/// One enrollment (used by Enrollment Detail and the student profile section).
class EnrollmentCard extends StatelessWidget {
  const EnrollmentCard({super.key, required this.view, this.expanded = false, this.onTap});

  final EnrollmentView view;
  final bool expanded;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final v = view;
    return Card(
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(child: Text('${v.courseTitle ?? ''} — ${v.levelTitle ?? ''}', style: Theme.of(context).textTheme.titleMedium)),
              Chip(label: Text(enrollmentStatusLabel(l, v.status))),
            ]),
            if (expanded && v.studentName != null)
              Text(v.studentNumber == null ? v.studentName! : '${v.studentName!} • ${l.reg_student_number(v.studentNumber!)}'),
            Text(v.classTitle ?? ''),
            if (v.teacherName != null) Text(l.reg_teacher(v.teacherName!)),
            if (v.branchName != null) Text('${l.reg_branch}: ${v.branchName}'),
            if (v.schedule.isNotEmpty)
              Text('${l.reg_summary_schedule}: ${v.schedule.map((sch) => JalaliUtils.formatScheduleString(sch)).join('، ')}'),
            if (v.startDateUtc != null) Text(l.enr_start(regDate(v.startDateUtc))),
            const Divider(),
            Text(l.enr_attendance, style: Theme.of(context).textTheme.titleSmall),
            Text(l.enr_attendance_summary(v.attendancePresent, v.attendanceLate, v.attendanceAbsent, v.attendanceRecorded)),
            Text(l.enr_sessions(v.heldSessions, v.plannedSessions)),
            const Divider(),
            Text(l.enr_financial, style: Theme.of(context).textTheme.titleSmall),
            if (!v.financialVisible)
              Text(l.enr_financial_hidden, key: const Key('enr-financial-hidden'))
            else ...[
              if (v.financialStatus != null) Text(regPaymentStateLabel(l, v.financialStatus!)),
              if (v.invoiceNumber != null) Text(l.reg_invoice_number(v.invoiceNumber!)),
              Text('${l.reg_final_amount}: ${regToman(l, v.totalRials)} • ${l.reg_paid}: ${regToman(l, v.paidRials)} • ${l.reg_remaining}: ${regToman(l, v.remainingRials)}'),
            ],
          ]),
        ),
      ),
    );
  }
}

/// Phase 4 (P3) — "current enrollments" block of a student profile (staff 360, student home, parent home). Derived from
/// the server read model; nothing is copied onto the student record.
class StudentEnrollmentsSection extends ConsumerWidget {
  const StudentEnrollmentsSection({super.key, required this.studentId});

  final String studentId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final list = ref.watch(studentEnrollmentsProvider(studentId));
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Text(l.enr_current, style: Theme.of(context).textTheme.titleMedium)),
      list.when(
        loading: () => const Padding(padding: EdgeInsets.all(16), child: Center(child: CircularProgressIndicator())),
        error: (e, _) => ListTile(
          title: Text(e is AppError ? registrationErrorText(l, e) : l.reg_err_not_found),
          trailing: IconButton(icon: const Icon(Icons.refresh), onPressed: () => ref.invalidate(studentEnrollmentsProvider(studentId))),
        ),
        data: (items) => items.isEmpty
            ? ListTile(key: const Key('student-enrollments-empty'), title: Text(l.enr_none))
            : Column(children: [
                for (final v in items) EnrollmentCard(view: v, onTap: () => EnrollmentDetailScreen.open(context, v.id)),
              ]),
      ),
    ]);
  }
}
