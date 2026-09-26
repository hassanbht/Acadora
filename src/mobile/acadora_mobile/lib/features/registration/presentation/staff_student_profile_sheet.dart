import 'package:flutter/material.dart';

import '../../../l10n/app_localizations.dart';
import '../application/registration_wizard_controller.dart';
import 'enrollment_detail_screen.dart';
import 'registration_wizard_screen.dart';

/// Phase 4 (P3) — staff view of a student found by the server search: identity line + the student's current
/// enrollments from the scoped read model (branch staff see their branches' enrollments; the financial summary only with
/// finance permission). Nothing here is kept in memory between users.
class StaffStudentProfileSheet extends StatelessWidget {
  const StaffStudentProfileSheet({super.key, required this.studentId, required this.fullName, this.subtitle});

  final String studentId;
  final String fullName;
  final String? subtitle;

  static Future<void> show(BuildContext context, {required String studentId, required String fullName, String? subtitle}) => showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (_) => StaffStudentProfileSheet(studentId: studentId, fullName: fullName, subtitle: subtitle),
      );

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: 0.8,
      builder: (context, scroll) => ListView(controller: scroll, padding: const EdgeInsets.all(16), children: [
        ListTile(leading: const CircleAvatar(child: Icon(Icons.person)), title: Text(fullName), subtitle: subtitle == null ? null : Text(subtitle!)),
        StudentEnrollmentsSection(studentId: studentId),
        const SizedBox(height: 12),
        FilledButton.icon(
          onPressed: () {
            Navigator.pop(context);
            Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const RegistrationWizardScreen(mode: RegistrationMode.staff)));
          },
          icon: const Icon(Icons.app_registration),
          label: Text(l.reg_new_registration),
        ),
      ]),
    );
  }
}
