import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../l10n/app_localizations.dart';
import '../../../people/presentation/person_directory_screen.dart';
import '../../../registration/application/registration_list_controller.dart';
import '../../../registration/application/registration_wizard_controller.dart';
import '../../../registration/presentation/registration_detail_screen.dart';
import '../../../registration/presentation/registration_labels.dart';
import '../../../registration/presentation/registration_wizard_screen.dart';

/// Phase 4 (P9) — staff registrations, server-backed. Viewing and editing happen in [RegistrationDetailScreen]
/// through the Registration API (authorization, validation, immutable financial fields and audit on the server).
/// The legacy version listed in-memory "registered forms" and its edit/delete only changed the device copy while
/// reporting success; that path is removed.
class RegisteredEnrollmentsScreen extends ConsumerStatefulWidget {
  const RegisteredEnrollmentsScreen({super.key});

  @override
  ConsumerState<RegisteredEnrollmentsScreen> createState() => _RegisteredEnrollmentsScreenState();
}

class _RegisteredEnrollmentsScreenState extends ConsumerState<RegisteredEnrollmentsScreen> {
  static const _filters = <String?>[null, 'PendingApproval', 'PendingPayment', 'Waitlisted', 'Approved', 'Cancelled', 'Rejected'];

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(registrationListControllerProvider.notifier).load());
  }

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    final s = ref.watch(registrationListControllerProvider);
    final c = ref.read(registrationListControllerProvider.notifier);
    return Scaffold(
      appBar: AppBar(
        title: Text(l.reglist_title),
        actions: [
          IconButton(
            tooltip: 'بانک اشخاص و هنرجویان (Person)',
            icon: const Icon(Icons.people_alt_outlined),
            onPressed: () => PersonDirectoryScreen.open(context, registeredOnly: true),
          ),
          IconButton(tooltip: l.reg_refresh, onPressed: () => c.load(status: s.status), icon: const Icon(Icons.refresh)),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () async {
          await Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const RegistrationWizardScreen(mode: RegistrationMode.staff)));
          await c.load(status: s.status);
        },
        icon: const Icon(Icons.add),
        label: Text(l.reg_new_registration),
      ),
      body: Column(children: [
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(children: [
            for (final f in _filters)
              Padding(
                padding: const EdgeInsetsDirectional.only(end: 6),
                child: ChoiceChip(
                  label: Text(f == null ? l.reglist_all : regStatusLabel(l, f)),
                  selected: s.status == f,
                  onSelected: (_) => c.load(status: f),
                ),
              ),
          ]),
        ),
        if (s.error != null) MaterialBanner(content: Text(registrationErrorText(l, s.error!)), actions: [TextButton(onPressed: () => c.load(status: s.status), child: Text(l.reg_retry))]),
        Expanded(
          child: s.loading && s.items.isEmpty
              ? const Center(child: CircularProgressIndicator())
              : s.items.isEmpty
                  ? Center(child: Text(l.reglist_empty, key: const Key('reglist-empty')))
                  : RefreshIndicator(
                      onRefresh: () => c.load(status: s.status),
                      child: ListView.builder(
                        itemCount: s.items.length + (s.hasMore ? 1 : 0),
                        itemBuilder: (context, i) {
                          if (i == s.items.length) {
                            return Center(child: TextButton(onPressed: s.loading ? null : c.loadMore, child: Text(l.reglist_load_more)));
                          }
                          final r = s.items[i];
                          final hasStudentName = r.studentFullName != null && r.studentFullName!.isNotEmpty;
                          return Card(
                            margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                            child: ListTile(
                              title: Text(
                                hasStudentName
                                    ? '${r.studentFullName} — ${r.courseTitle}'
                                    : '${r.courseTitle} — ${r.classTitle}',
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              subtitle: Text(
                                '${hasStudentName ? '${r.classTitle} | ' : ''}${l.reg_number(r.registrationNumber)}\n${regDate(r.createdAtUtc)}',
                              ),
                              isThreeLine: true,
                              trailing: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.end, children: [
                                Text(regStatusLabel(l, r.status)),
                                Text(regToman(l, r.finalAmountRials), style: Theme.of(context).textTheme.bodySmall),
                              ]),
                              onTap: () async {
                                await RegistrationDetailScreen.open(context, r.id);
                                await c.load(status: s.status);
                              },
                            ),
                          );
                        },
                      ),
                    ),
        ),
      ]),
    );
  }
}
