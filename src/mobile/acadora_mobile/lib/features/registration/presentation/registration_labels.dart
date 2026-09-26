import '../../../core/jalali_utils.dart';
import '../../../l10n/app_localizations.dart';

/// Shared presentation helpers for the registration screens (formatting only — no business rules).
String regToman(AppLocalizations l, int rials) => l.reg_amount_toman(JalaliUtils.formatNumber(rials ~/ 10));

String regDate(String? iso) {
  final d = iso == null ? null : DateTime.tryParse(iso);
  return d == null ? '' : JalaliUtils.formatJalali(d.toLocal());
}

String regStatusLabel(AppLocalizations l, String status) => switch (status) {
      'PendingPayment' => l.reg_status_PendingPayment,
      'PendingApproval' => l.reg_status_PendingApproval,
      'Waitlisted' => l.reg_status_Waitlisted,
      'Approved' => l.reg_status_Approved,
      'Cancelled' => l.reg_status_Cancelled,
      'Rejected' => l.reg_status_Rejected,
      _ => l.reg_status_Draft,
    };

String regPaymentStateLabel(AppLocalizations l, String state) => switch (state) {
      'NotRequired' => l.reg_payment_state_NotRequired,
      'NotIssued' => l.reg_payment_state_NotIssued,
      'Draft' => l.reg_payment_state_Draft,
      'Issued' => l.reg_payment_state_Issued,
      'PartiallyPaid' => l.reg_payment_state_PartiallyPaid,
      'Paid' => l.reg_payment_state_Paid,
      'Overdue' => l.reg_payment_state_Overdue,
      'Cancelled' => l.reg_payment_state_Cancelled,
      'Refunded' => l.reg_payment_state_Refunded,
      _ => state,
    };

String regDiscountKindLabel(AppLocalizations l, String kind) => switch (kind) {
      'Coupon' => l.reg_discount_kind_Coupon,
      'Manual' => l.reg_discount_kind_Manual,
      'Sibling' => l.reg_discount_kind_Sibling,
      'Referral' => l.reg_discount_kind_Referral,
      _ => l.reg_discount_kind_None,
    };

String regContractStatusLabel(AppLocalizations l, String status) => switch (status) {
      'PendingSignature' => l.reg_contract_status_PendingSignature,
      'Signed' => l.reg_contract_status_Signed,
      'Declined' => l.reg_contract_status_Declined,
      'Cancelled' => l.reg_contract_status_Cancelled,
      _ => status,
    };

String enrollmentStatusLabel(AppLocalizations l, String status) => switch (status) {
      'PendingPayment' => l.enr_status_PendingPayment,
      'Confirmed' => l.enr_status_Confirmed,
      'Waitlisted' => l.enr_status_Waitlisted,
      'Cancelled' => l.enr_status_Cancelled,
      'Transferred' => l.enr_status_Transferred,
      'Dropped' => l.enr_status_Dropped,
      'Completed' => l.enr_status_Completed,
      _ => status,
    };
