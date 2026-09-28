// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appName => 'Acadora';

  @override
  String get loading => 'Loading...';

  @override
  String get error_network_timeout =>
      'Connection lost. Please check your internet.';

  @override
  String get error_server => 'Server error';

  @override
  String get error_unknown => 'An unknown error occurred';

  @override
  String get error_forbidden =>
      'You do not have permission to access this information.';

  @override
  String get error_not_found =>
      'The requested information was not found or you do not have access to it.';

  @override
  String get error_session_expired =>
      'Your session has expired. Please sign in again.';

  @override
  String get retry => 'Retry';

  @override
  String get cancel => 'Cancel';

  @override
  String get confirm => 'Confirm';

  @override
  String get save => 'Save';

  @override
  String get logout => 'Sign Out';

  @override
  String get attendance_title => 'Attendance';

  @override
  String get attendance_no_session => 'No session scheduled for today';

  @override
  String get attendance_mark_present => 'Present';

  @override
  String get attendance_mark_absent => 'Absent';

  @override
  String get attendance_mark_late => 'Late';

  @override
  String get attendance_mark_all_present => 'Mark All Present';

  @override
  String get attendance_submit => 'Submit & Confirm Session';

  @override
  String get attendance_submit_success =>
      'Session submitted and confirmed successfully';

  @override
  String get attendance_error_submit => 'Error submitting attendance';

  @override
  String get teacher_shell_title => 'Teacher';

  @override
  String get parent_shell_title => 'Parent';

  @override
  String get student_shell_title => 'Student';

  @override
  String get kiosk_shell_title => 'Kiosk';

  @override
  String get switch_experience => 'Switch Role';

  @override
  String get login_title => 'Sign in to Acadora';

  @override
  String get login_phone_hint => 'Enter your mobile number';

  @override
  String get login_otp_hint => 'Enter the 6-digit code';

  @override
  String get login_send_otp => 'Send Code';

  @override
  String get login_verify => 'Sign In';

  @override
  String get finance_balance => 'Balance';

  @override
  String get finance_debt => 'Debt';

  @override
  String get finance_pay => 'Pay';

  @override
  String session_number(int number, int total) {
    return 'Session $number of $total';
  }

  @override
  String get topics_covered_hint => 'Enter topics covered in this session';

  @override
  String get homework_hint => 'Enter homework (optional)';

  @override
  String get reg_title => 'Class registration';

  @override
  String get reg_step_student => 'Student';

  @override
  String get reg_step_course => 'Course & offering';

  @override
  String get reg_step_class => 'Class';

  @override
  String get reg_step_details => 'Registration details';

  @override
  String get reg_step_pricing => 'Price & discount';

  @override
  String get reg_step_plan => 'Payment plan';

  @override
  String get reg_step_review => 'Review & confirm';

  @override
  String get reg_next => 'Next';

  @override
  String get reg_back => 'Back';

  @override
  String get reg_submit => 'Submit registration';

  @override
  String get reg_search_student_hint =>
      'Search by name, national code or mobile';

  @override
  String get reg_existing_student => 'Existing student';

  @override
  String get reg_new_student => 'New student';

  @override
  String get reg_select_child => 'Choose your child';

  @override
  String get reg_self_student => 'Registering myself';

  @override
  String get reg_first_name => 'First name *';

  @override
  String get reg_last_name => 'Last name *';

  @override
  String get reg_mobile_optional => 'Mobile (optional)';

  @override
  String get reg_birth_date_optional =>
      'Birth date (needed for age-restricted courses)';

  @override
  String get reg_national_code_optional => 'National code (optional)';

  @override
  String get reg_guardian_section => 'Guardian';

  @override
  String get reg_guardian_hint => 'Required for students under 18';

  @override
  String get reg_guardian_mobile => 'Guardian mobile *';

  @override
  String get reg_relationship => 'Relationship';

  @override
  String get reg_branch => 'Branch';

  @override
  String get reg_all_branches => 'All permitted branches';

  @override
  String get reg_course => 'Course';

  @override
  String get reg_level => 'Level';

  @override
  String get reg_offering => 'Offering (term / price)';

  @override
  String get reg_any => 'Any';

  @override
  String get reg_empty => 'Nothing found';

  @override
  String get reg_loading => 'Loading…';

  @override
  String reg_teacher(String name) {
    return 'Teacher: $name';
  }

  @override
  String reg_room(String name) {
    return 'Room: $name';
  }

  @override
  String reg_seats(int capacity, int available) {
    return 'Capacity $capacity — $available available';
  }

  @override
  String get reg_class_full => 'Class full';

  @override
  String get reg_join_waitlist => 'Join the waitlist if the class is full';

  @override
  String get reg_notes => 'Notes (optional)';

  @override
  String get reg_coupon_code => 'Coupon code';

  @override
  String get reg_manual_discount => 'Manual discount (rials)';

  @override
  String get reg_manual_discount_reason => 'Manual discount reason *';

  @override
  String get reg_plan_full => 'Full payment';

  @override
  String get reg_plan_installments => 'Installments';

  @override
  String get reg_plan_pay_later => 'Pay later (finance exception)';

  @override
  String get reg_installment_count => 'Number of installments';

  @override
  String get reg_get_quote => 'Get server price';

  @override
  String get reg_price_from_server => 'Amounts are calculated by the server';

  @override
  String get reg_base_price => 'Base price';

  @override
  String get reg_registration_fee => 'Registration fee';

  @override
  String get reg_material_fee => 'Material fee';

  @override
  String get reg_discount => 'Discount';

  @override
  String get reg_final_amount => 'Final amount';

  @override
  String get reg_due_now => 'Initial payment';

  @override
  String get reg_remaining => 'Remaining';

  @override
  String reg_installment_line(int number, String amount, String date) {
    return 'Installment $number: $amount — due $date';
  }

  @override
  String reg_amount_toman(String amount) {
    return '$amount toman';
  }

  @override
  String get reg_summary_student => 'Student';

  @override
  String get reg_summary_schedule => 'Schedule';

  @override
  String get reg_status_PendingPayment => 'Payment pending';

  @override
  String get reg_status_PendingApproval => 'Awaiting approval';

  @override
  String get reg_status_Waitlisted => 'Waitlisted';

  @override
  String get reg_status_Approved => 'Approved — enrolled';

  @override
  String get reg_status_Cancelled => 'Cancelled';

  @override
  String get reg_status_Rejected => 'Rejected';

  @override
  String get reg_status_Draft => 'Draft';

  @override
  String get reg_success_title => 'Registration submitted';

  @override
  String reg_number(String number) {
    return 'Registration number: $number';
  }

  @override
  String reg_invoice_number(String number) {
    return 'Invoice: $number';
  }

  @override
  String get reg_payment_pending_hint =>
      'The registration is confirmed after payment (or the first installment).';

  @override
  String get reg_waitlist_hint =>
      'You will be notified when a seat opens and can accept it before the deadline.';

  @override
  String get reg_approval_hint =>
      'This course needs approval; the invoice is issued after approval.';

  @override
  String get reg_new_registration => 'New registration';

  @override
  String get reg_cancel_registration => 'Cancel request';

  @override
  String get reg_cancel_reason => 'Cancellation reason';

  @override
  String get reg_retry => 'Try again';

  @override
  String get reg_err_forbidden =>
      'You are not allowed to make this registration.';

  @override
  String get reg_err_not_found =>
      'Student or class not found, or not accessible to you.';

  @override
  String get reg_err_class_full => 'Class is full.';

  @override
  String get reg_err_period_closed => 'Registration period is closed.';

  @override
  String get reg_err_not_eligible => 'Student is not eligible.';

  @override
  String get reg_err_age =>
      'The student\'s age is outside this course\'s range.';

  @override
  String get reg_err_birth_date_required =>
      'This course has an age limit; birth date is required.';

  @override
  String get reg_err_placement_required => 'Placement assessment is required.';

  @override
  String get reg_err_placement_mismatch =>
      'The class level does not match the placement result.';

  @override
  String get reg_err_prerequisite => 'Prerequisite is missing.';

  @override
  String get reg_err_already_enrolled => 'Student is already enrolled.';

  @override
  String get reg_err_already_submitted =>
      'Registration has already been submitted.';

  @override
  String get reg_err_idempotency =>
      'This request was already sent with different data; refresh and try again.';

  @override
  String get reg_err_guardian_required =>
      'A guardian is required for students under 18.';

  @override
  String get reg_err_inactive =>
      'This course, offering, class or branch is not active.';

  @override
  String get reg_err_online_not_allowed =>
      'Online registration is not available for this course; contact reception.';

  @override
  String get reg_err_discount => 'The discount cannot be applied.';

  @override
  String get reg_err_discount_reason =>
      'A reason is required for a manual discount.';

  @override
  String get reg_err_installments =>
      'Installments are not allowed for this course or count.';

  @override
  String get reg_err_pay_later => 'Pay later requires finance permission.';

  @override
  String get reg_err_student_required => 'Select or create a student.';

  @override
  String get reg_err_class_required => 'Select a class.';

  @override
  String get reg_err_student_exists =>
      'A student with these details exists; use search.';

  @override
  String get reg_err_payment_pending => 'Payment is pending.';

  @override
  String get reg_err_cancel_has_payment => 'A payment exists; refund it first.';

  @override
  String get reg_detail_title => 'Registration details';

  @override
  String reg_registered_at(String date) {
    return 'Registered: $date';
  }

  @override
  String reg_student_number(String number) {
    return 'Student number: $number';
  }

  @override
  String get reg_section_catalog => 'Course & class';

  @override
  String get reg_department => 'Department';

  @override
  String get reg_section_pricing => 'Amounts (calculated by the server)';

  @override
  String get reg_discount_kind_None => 'No discount';

  @override
  String get reg_discount_kind_Coupon => 'Coupon';

  @override
  String get reg_discount_kind_Manual => 'Manual discount';

  @override
  String get reg_discount_kind_Sibling => 'Sibling discount';

  @override
  String get reg_discount_kind_Referral => 'Referral discount';

  @override
  String reg_discount_percent(String percent) {
    return '$percent%';
  }

  @override
  String get reg_section_payment => 'Payment & invoice';

  @override
  String get reg_payment_state_NotRequired => 'No payment required';

  @override
  String get reg_payment_state_NotIssued => 'Invoice not issued yet';

  @override
  String get reg_payment_state_Draft => 'Draft';

  @override
  String get reg_payment_state_Issued => 'Awaiting payment';

  @override
  String get reg_payment_state_PartiallyPaid => 'Partially paid';

  @override
  String get reg_payment_state_Paid => 'Paid';

  @override
  String get reg_payment_state_Overdue => 'Overdue';

  @override
  String get reg_payment_state_Cancelled => 'Cancelled';

  @override
  String get reg_payment_state_Refunded => 'Refunded';

  @override
  String get reg_paid => 'Paid';

  @override
  String get reg_refunded => 'Refunded';

  @override
  String reg_billed_to_family(String name) {
    return 'Billed to guardian/family: $name';
  }

  @override
  String get reg_billed_to_student => 'Billed to the student';

  @override
  String get reg_section_enrollment => 'Enrollment';

  @override
  String get reg_no_enrollment_yet => 'No enrollment yet.';

  @override
  String get reg_view_enrollment => 'View enrollment';

  @override
  String get reg_view_invoice => 'View invoice';

  @override
  String get reg_section_contract => 'Contract';

  @override
  String get reg_contract_status_PendingSignature => 'Awaiting signature';

  @override
  String get reg_contract_status_Signed => 'Signed';

  @override
  String get reg_contract_status_Declined => 'Declined';

  @override
  String get reg_contract_status_Cancelled => 'Cancelled';

  @override
  String reg_contract_version(int version) {
    return 'Template version: $version';
  }

  @override
  String get reg_sign_contract => 'Read & sign the contract';

  @override
  String get reg_decline_contract => 'Decline contract';

  @override
  String get reg_contract_accept => 'I have read and accept the contract';

  @override
  String get reg_signature_hint => 'Sign in the box below';

  @override
  String get reg_signature_clear => 'Clear';

  @override
  String get reg_signature_confirm => 'Submit signature';

  @override
  String get reg_signature_required => 'A signature is required';

  @override
  String get reg_section_history => 'History';

  @override
  String reg_history_line(String note, String date) {
    return '$note — $date';
  }

  @override
  String get reg_action_pay => 'Pay online';

  @override
  String get reg_action_pay_remaining => 'Pay the remaining amount';

  @override
  String get reg_action_approve => 'Approve';

  @override
  String get reg_action_reject => 'Reject';

  @override
  String get reg_action_edit => 'Edit';

  @override
  String get reg_action_accept_offer => 'Accept the offered seat';

  @override
  String get reg_reject_reason => 'Rejection reason';

  @override
  String get reg_edit_title => 'Edit registration';

  @override
  String get reg_edit_notes => 'Administrative notes';

  @override
  String get reg_edit_saved => 'Changes saved on the server';

  @override
  String get reg_edit_plan_locked =>
      'After the invoice is issued, price, discount and payment plan cannot change.';

  @override
  String get reg_save => 'Save';

  @override
  String get reg_dialog_cancel => 'Cancel';

  @override
  String get reg_refresh => 'Refresh';

  @override
  String get reg_open_details => 'Open registration details';

  @override
  String reg_waitlist_offer_until(String date) {
    return 'Accept before $date';
  }

  @override
  String get reg_referral_code => 'Referral code';

  @override
  String get reg_err_referral_invalid =>
      'The referral code is invalid or used up.';

  @override
  String get reg_err_referral_used =>
      'This student has already used a referral code.';

  @override
  String get reg_err_referral_self =>
      'You cannot use your own family\'s referral code.';

  @override
  String get reg_err_referral_not_new =>
      'Referral codes are for new students only.';

  @override
  String get reg_err_not_editable => 'This cannot be edited.';

  @override
  String get reg_err_contract_required =>
      'Please sign the registration contract first.';

  @override
  String get reg_err_unauthorized_payer => 'The selected payer is not allowed.';

  @override
  String get reg_err_waitlist_expired => 'The seat offer has expired.';

  @override
  String get reg_err_invalid_transition =>
      'This action is not possible in the current status.';

  @override
  String get pay_title => 'Online payment';

  @override
  String get pay_amount_from_server => 'Amount due (set by the server)';

  @override
  String get pay_start => 'Go to the payment gateway';

  @override
  String get pay_initiating => 'Preparing the payment…';

  @override
  String get pay_pending =>
      'The payment is in progress at the gateway. Return to the app afterwards; the server confirms the result.';

  @override
  String get pay_check_status => 'Check payment result';

  @override
  String get pay_reopen => 'Reopen the gateway';

  @override
  String get pay_succeeded => 'The server confirmed the payment.';

  @override
  String get pay_enrolled => 'The enrollment is confirmed.';

  @override
  String get pay_failed => 'The payment failed or was not confirmed.';

  @override
  String get pay_expired => 'This payment attempt expired.';

  @override
  String get pay_already_paid => 'This invoice is already paid.';

  @override
  String get pay_retry => 'Pay again';

  @override
  String pay_tracking(String code) {
    return 'Tracking code: $code';
  }

  @override
  String get pay_close => 'Close';

  @override
  String pay_error(String message) {
    return 'The payment could not start: $message';
  }

  @override
  String get enr_title => 'Enrollment details';

  @override
  String enr_start(String date) {
    return 'Starts: $date';
  }

  @override
  String get enr_attendance => 'Attendance';

  @override
  String enr_attendance_summary(
      int present, int late, int absent, int recorded) {
    return 'Present $present • Late $late • Absent $absent (of $recorded recorded)';
  }

  @override
  String enr_sessions(int held, int planned) {
    return 'Sessions held: $held of $planned';
  }

  @override
  String get enr_financial => 'Financial status';

  @override
  String get enr_financial_hidden =>
      'Financial information is not available to you.';

  @override
  String enr_registration_ref(String number) {
    return 'Registration: $number';
  }

  @override
  String get enr_current => 'Current enrollments';

  @override
  String get enr_none => 'No active enrollments.';

  @override
  String get enr_status_PendingPayment => 'Payment pending';

  @override
  String get enr_status_Confirmed => 'Confirmed';

  @override
  String get enr_status_Waitlisted => 'Waitlisted';

  @override
  String get enr_status_Cancelled => 'Cancelled';

  @override
  String get enr_status_Transferred => 'Transferred';

  @override
  String get enr_status_Dropped => 'Dropped';

  @override
  String get enr_status_Completed => 'Completed';

  @override
  String get reglist_title => 'Registrations';

  @override
  String get reglist_all => 'All';

  @override
  String get reglist_load_more => 'Load more';

  @override
  String get reglist_empty => 'No registrations found.';

  @override
  String get reg_confirm_action => 'Confirm';

  @override
  String get common_not_saved_server =>
      'The change was not saved on the server. Please try again.';

  @override
  String get common_feature_unavailable =>
      'This action is not connected to the server yet and is disabled.';

  @override
  String get common_saved_server => 'Saved on the server.';

  @override
  String get attendance_queued_offline =>
      'Saved on this device; it will be sent when the connection returns.';

  @override
  String get attendance_sync_conflict =>
      'The server already has a different result for this session. Review it before correcting.';

  @override
  String get reg_guardian_national_code_optional =>
      'Guardian national code (optional)';

  @override
  String get reg_family_login_hint =>
      'The student and guardian sign in to the academy app with their mobile (or national code) and the initial password.';

  @override
  String get reg_family_logins_title => 'App sign-in (tell the family)';

  @override
  String get reg_family_login_student => 'Student';

  @override
  String get reg_family_login_guardian => 'Guardian';

  @override
  String reg_family_login_username(String username) {
    return 'Username: $username';
  }

  @override
  String reg_family_login_password(String password) {
    return 'Initial password: $password';
  }

  @override
  String get reg_family_login_existing =>
      'Account already exists; their current password applies';

  @override
  String get reg_family_login_change_hint =>
      'At first sign-in the app asks them to choose a personal password.';

  @override
  String get auth_username_label => 'Mobile or national code (username)';

  @override
  String get auth_username_hint => '09123456789';

  @override
  String get auth_set_personal_password_title => 'Choose a personal password';

  @override
  String get auth_logout => 'Sign out';
}
