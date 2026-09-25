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
}
