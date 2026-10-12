import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/jalali_utils.dart';
import '../../../l10n/app_localizations.dart';
import '../application/registration_detail_controller.dart';
import '../data/registration_repository.dart';
import '../../people/presentation/person_edit_dialog.dart';
import 'enrollment_detail_screen.dart';
import 'online_checkout_sheet.dart';
import 'registration_labels.dart';
import 'registration_wizard_screen.dart' show registrationErrorText;
import 'signature_pad.dart';

/// Phase 4 (P2) — Registration Detail. Every value is the server's (`GET /api/v1/registrations/{id}`) and only the
/// actions the server lists in `allowedActions` for the current user are offered.
class RegistrationDetailScreen extends ConsumerWidget {
  const RegistrationDetailScreen({super.key, required this.registrationId});

  final String registrationId;

  static Future<void> open(BuildContext context, String registrationId) =>
      Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => RegistrationDetailScreen(registrationId: registrationId)));

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final s = ref.watch(registrationDetailControllerProvider(registrationId));
    final c = ref.read(registrationDetailControllerProvider(registrationId).notifier);
    final d = s.detail;
    return Scaffold(
      appBar: AppBar(title: Text(l.reg_detail_title), actions: [IconButton(tooltip: l.reg_refresh, onPressed: c.load, icon: const Icon(Icons.refresh))]),
      body: d == null
          ? Center(
              child: s.loading
                  ? const CircularProgressIndicator()
                  : Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(s.error == null ? l.reg_empty : registrationErrorText(l, s.error!), textAlign: TextAlign.center),
                      TextButton(onPressed: c.load, child: Text(l.reg_retry)),
                    ]))
          : RefreshIndicator(
              onRefresh: c.load,
              child: ListView(padding: const EdgeInsets.all(16), children: [
                if (s.error != null)
                  MaterialBanner(content: Text(registrationErrorText(l, s.error!), key: const Key('reg-detail-error')), actions: const [SizedBox.shrink()]),
                _Header(detail: d),
                _Section(title: l.reg_summary_student, children: [
                  ListTile(
                    title: Text(d.studentName),
                    subtitle: d.studentNumber == null ? null : Text(l.reg_student_number(d.studentNumber!)),
                    trailing: d.studentId != null
                        ? OutlinedButton.icon(
                            key: const Key('reg-edit-student-person'),
                            icon: const Icon(Icons.edit, size: 16),
                            label: const Text('ویرایش هنرجو'),
                            onPressed: () async {
                              final edited = await PersonEditDialog.show(context, d.studentId!);
                              if (edited == true) c.load();
                            },
                          )
                        : null,
                  ),
                ]),
                _Section(title: l.reg_section_catalog, children: [
                  _Row(l.reg_branch, d.branchName),
                  if (d.departmentName != null) _Row(l.reg_department, d.departmentName!),
                  _Row(l.reg_course, d.courseTitle),
                  if (d.levelTitle != null) _Row(l.reg_level, d.levelTitle!),
                  if (d.offeringStartUtc != null) _Row(l.reg_offering, '${regDate(d.offeringStartUtc)} – ${regDate(d.offeringEndUtc)}'),
                  _Row(l.reg_step_class, d.classTitle),
                  if (d.teacherName != null) _Row(l.reg_teacher(d.teacherName!), ''),
                  if (d.schedule.isNotEmpty)
                    _Row(l.reg_summary_schedule, d.schedule.map((sch) => JalaliUtils.formatScheduleString(sch)).join('، ')),
                ]),
                _Section(title: l.reg_section_pricing, children: [
                  _Row(l.reg_base_price, regToman(l, d.basePriceRials)),
                  if (d.registrationFeeRials > 0) _Row(l.reg_registration_fee, regToman(l, d.registrationFeeRials)),
                  if (d.materialFeeRials > 0) _Row(l.reg_material_fee, regToman(l, d.materialFeeRials)),
                  if (d.discountRials > 0)
                    _Row(
                        '${l.reg_discount} — ${regDiscountKindLabel(l, d.discountKind)}'
                        '${d.discountPercent == null ? '' : ' (${l.reg_discount_percent(JalaliUtils.formatNumber(d.discountPercent!.round()))})'}',
                        regToman(l, d.discountRials)),
                  _Row(l.reg_final_amount, regToman(l, d.finalAmountRials), bold: true),
                ]),
                _Section(title: l.reg_section_payment, children: [
                  _Row(l.reg_step_plan, _planLabel(l, d)),
                  _Row(regPaymentStateLabel(l, d.paymentState), '', key: const Key('reg-payment-state')),
                  if (d.invoiceNumber != null) ...[
                    _Row(l.reg_invoice_number(d.invoiceNumber!), regToman(l, d.invoiceTotalRials)),
                    _Row(l.reg_paid, regToman(l, d.invoicePaidRials)),
                    if (d.invoiceRefundedRials > 0) _Row(l.reg_refunded, regToman(l, d.invoiceRefundedRials)),
                    _Row(l.reg_remaining, regToman(l, d.invoiceRemainingRials), bold: true),
                    _Row(d.billedToOwnerType == 'Family' ? l.reg_billed_to_family(d.payerName ?? '') : l.reg_billed_to_student, ''),
                  ],
                  for (final i in d.installments) ListTile(dense: true, title: Text(l.reg_installment_line(i.number, regToman(l, i.amountRials), regDate(i.dueDateUtc))), trailing: Text(regPaymentStateLabel(l, i.status ?? ''))),
                ]),
                if (d.contractStatus != null)
                  _Section(title: l.reg_section_contract, children: [
                    _Row(regContractStatusLabel(l, d.contractStatus!), d.contractTemplateVersion == null ? '' : l.reg_contract_version(d.contractTemplateVersion!)),
                  ]),
                _Section(title: l.reg_section_enrollment, children: [
                  if (d.enrollmentId == null)
                    ListTile(title: Text(l.reg_no_enrollment_yet))
                  else
                    ListTile(
                      title: Text(enrollmentStatusLabel(l, d.enrollmentStatus ?? '')),
                      trailing: d.can('view_enrollment') ? const Icon(Icons.chevron_left) : null,
                      onTap: d.can('view_enrollment') ? () => EnrollmentDetailScreen.open(context, d.enrollmentId!) : null,
                    ),
                  if (d.isWaitlisted && d.waitlistOfferExpiresAtUtc != null) ListTile(title: Text(l.reg_waitlist_offer_until(regDate(d.waitlistOfferExpiresAtUtc)))),
                ]),
                if (d.notes != null && d.notes!.isNotEmpty) _Section(title: l.reg_edit_notes, children: [ListTile(title: Text(d.notes!))]),
                _Actions(detail: d, registrationId: registrationId, busy: s.busy),
                _Section(title: l.reg_section_history, children: [
                  for (final h in d.history.reversed) ListTile(dense: true, title: Text(l.reg_history_line(h.note, regDate(h.atUtc))), subtitle: Text(regStatusLabel(l, h.to))),
                ]),
              ]),
            ),
    );
  }

  String _planLabel(AppLocalizations l, RegistrationDetail d) => switch (d.paymentPlan) {
        'Installments' => '${l.reg_plan_installments} (${JalaliUtils.formatNumber(d.installmentCount)})',
        'PayLater' => l.reg_plan_pay_later,
        _ => l.reg_plan_full,
      };
}

class _Header extends StatelessWidget {
  const _Header({required this.detail});
  final RegistrationDetail detail;

  @override
  Widget build(BuildContext context) {
    final l = AppLocalizations.of(context);
    return Card(
      child: ListTile(
        leading: Icon(detail.isApproved ? Icons.check_circle : Icons.hourglass_top, color: detail.isApproved ? Colors.green : Colors.orange),
        title: Text(l.reg_number(detail.registrationNumber)),
        subtitle: Text(l.reg_registered_at(regDate(detail.registeredAtUtc))),
        trailing: Chip(key: const Key('reg-status'), label: Text(regStatusLabel(l, detail.status))),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Card(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(title, style: Theme.of(context).textTheme.titleSmall)),
            ...children,
          ]),
        ),
      );
}

class _Row extends StatelessWidget {
  const _Row(this.label, this.value, {super.key, this.bold = false});
  final String label;
  final String value;
  final bool bold;

  @override
  Widget build(BuildContext context) => ListTile(
        dense: true,
        title: Text(label),
        trailing: value.isEmpty ? null : Text(value, style: bold ? const TextStyle(fontWeight: FontWeight.bold) : null),
      );
}

/// Buttons only for the actions the server offers to this user now.
class _Actions extends ConsumerWidget {
  const _Actions({required this.detail, required this.registrationId, required this.busy});
  final RegistrationDetail detail;
  final String registrationId;
  final bool busy;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l = AppLocalizations.of(context);
    final c = ref.read(registrationDetailControllerProvider(registrationId).notifier);
    final d = detail;
    final buttons = <Widget>[
      if (d.canPay && d.invoiceId != null)
        FilledButton.icon(
          key: const Key('reg-action-pay'),
          onPressed: busy ? null : () => OnlineCheckoutSheet.show(context, invoiceId: d.invoiceId!, onFinished: c.load).then((_) => c.load()),
          icon: const Icon(Icons.payment),
          label: Text(d.can('pay_remaining') ? l.reg_action_pay_remaining : l.reg_action_pay),
        ),
      if (d.can('sign_contract'))
        FilledButton.icon(key: const Key('reg-action-sign'), onPressed: busy ? null : () => _sign(context, ref), icon: const Icon(Icons.draw), label: Text(l.reg_sign_contract)),
      if (d.can('accept_waitlist_offer'))
        FilledButton(onPressed: busy ? null : c.acceptWaitlistOffer, child: Text(l.reg_action_accept_offer)),
      if (d.can('approve')) FilledButton(key: const Key('reg-action-approve'), onPressed: busy ? null : c.approve, child: Text(l.reg_action_approve)),
      if (d.can('reject'))
        OutlinedButton(onPressed: busy ? null : () => _reason(context, l.reg_reject_reason, (r) => c.reject(r)), child: Text(l.reg_action_reject)),
      if (d.can('edit')) OutlinedButton.icon(key: const Key('reg-action-edit'), onPressed: busy ? null : () => _edit(context, ref), icon: const Icon(Icons.edit), label: Text(l.reg_action_edit)),
      if (d.can('decline_contract'))
        OutlinedButton(onPressed: busy ? null : () => _reason(context, l.reg_cancel_reason, (r) => c.declineContract(r)), child: Text(l.reg_decline_contract)),
      if (d.can('cancel'))
        OutlinedButton(
            key: const Key('reg-action-cancel'),
            onPressed: busy ? null : () => _reason(context, l.reg_cancel_reason, (r) => c.cancel(r)),
            child: Text(l.reg_cancel_registration)),
    ];
    if (buttons.isEmpty) return const SizedBox.shrink();
    return Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: Wrap(spacing: 8, runSpacing: 8, children: buttons));
  }

  Future<void> _reason(BuildContext context, String label, Future<bool> Function(String) action) async {
    final l = AppLocalizations.of(context);
    final ctrl = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        content: TextField(controller: ctrl, decoration: InputDecoration(labelText: label), autofocus: true),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.reg_dialog_cancel)),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(l.reg_confirm_action)),
        ],
      ),
    );
    if (ok == true && ctrl.text.trim().isNotEmpty) await action(ctrl.text.trim());
  }

  Future<void> _edit(BuildContext context, WidgetRef ref) async {
    final l = AppLocalizations.of(context);
    final c = ref.read(registrationDetailControllerProvider(registrationId).notifier);
    final ctrl = TextEditingController(text: detail.notes ?? '');
    final planEditable = detail.invoiceId == null && (detail.status == 'PendingApproval' || detail.status == 'Waitlisted');
    var plan = detail.paymentPlan;
    var count = detail.installmentCount < 2 ? 3 : detail.installmentCount;
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(l.reg_edit_title),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(key: const Key('reg-edit-notes'), controller: ctrl, maxLines: 3, decoration: InputDecoration(labelText: l.reg_edit_notes)),
              const SizedBox(height: 12),
              if (planEditable) ...[
                DropdownButtonFormField<String>(
                  value: plan,
                  decoration: InputDecoration(labelText: l.reg_step_plan),
                  items: [
                    DropdownMenuItem(value: 'Full', child: Text(l.reg_plan_full)),
                    DropdownMenuItem(value: 'Installments', child: Text(l.reg_plan_installments)),
                  ],
                  onChanged: (v) => setState(() => plan = v ?? plan),
                ),
                if (plan == 'Installments')
                  DropdownButtonFormField<int>(
                    value: count,
                    decoration: InputDecoration(labelText: l.reg_installment_count),
                    items: [for (var i = 2; i <= 12; i++) DropdownMenuItem(value: i, child: Text(JalaliUtils.formatNumber(i)))],
                    onChanged: (v) => setState(() => count = v ?? count),
                  ),
              ] else
                Text(l.reg_edit_plan_locked, style: Theme.of(ctx).textTheme.bodySmall),
            ]),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: Text(l.reg_dialog_cancel)),
            FilledButton(key: const Key('reg-edit-save'), onPressed: () => Navigator.pop(ctx, true), child: Text(l.reg_save)),
          ],
        ),
      ),
    );
    if (saved != true) return;
    var ok = true;
    if (ctrl.text.trim() != (detail.notes ?? '')) ok = await c.editNotes(ctrl.text.trim());
    if (ok && planEditable && (plan != detail.paymentPlan || (plan == 'Installments' && count != detail.installmentCount))) {
      ok = await c.editPlan(plan, plan == 'Installments' ? count : null);
    }
    if (ok && context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l.reg_edit_saved)));
  }

  Future<void> _sign(BuildContext context, WidgetRef ref) async {
    final l = AppLocalizations.of(context);
    final c = ref.read(registrationDetailControllerProvider(registrationId).notifier);
    await c.loadContract();
    if (!context.mounted) return;
    final contract = ref.read(registrationDetailControllerProvider(registrationId)).contract;
    final pad = SignaturePadController();
    var accepted = false;
    final signature = await showDialog<String>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setState) => AlertDialog(
          title: Text(l.reg_section_contract),
          content: SizedBox(
            width: 480,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                if (contract?.templateVersion != null) Text(l.reg_contract_version(contract!.templateVersion!), style: Theme.of(ctx).textTheme.bodySmall),
                Text(contract?.terms ?? ''),
                CheckboxListTile(value: accepted, onChanged: (v) => setState(() => accepted = v ?? false), title: Text(l.reg_contract_accept)),
                Text(l.reg_signature_hint),
                SignaturePad(controller: pad),
                Align(alignment: AlignmentDirectional.centerEnd, child: TextButton(onPressed: pad.clear, child: Text(l.reg_signature_clear))),
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: Text(l.reg_dialog_cancel)),
            FilledButton(
              onPressed: !accepted
                  ? null
                  : () async {
                      final png = await pad.exportPngBase64();
                      if (png == null) {
                        if (ctx.mounted) ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(content: Text(l.reg_signature_required)));
                        return;
                      }
                      if (ctx.mounted) Navigator.pop(ctx, png);
                    },
              child: Text(l.reg_signature_confirm),
            ),
          ],
        ),
      ),
    );
    pad.dispose();
    if (signature != null) await c.signContract(signature);
  }
}
