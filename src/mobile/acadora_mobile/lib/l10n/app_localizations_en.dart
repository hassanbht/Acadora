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
}
