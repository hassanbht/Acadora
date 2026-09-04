class ApiEndpoints {
  static const String baseUrl = 'http://10.128.172.76:8512';

  // Auth
  static const String loginWithPassword = '/api/v1/auth/login';
  static const String changePassword = '/api/v1/auth/change-password';
  static const String sendOtp = '/api/v1/auth/send-otp';
  static const String verifyOtp = '/api/v1/auth/verify-otp';
  static const String refreshToken = '/api/v1/auth/refresh-token';
  static const String webAuthnChallenge = '/api/v1/auth/webauthn/challenge';
  static const String webAuthnRegister = '/api/v1/auth/webauthn/register-credential';

  // Users
  static const String users = '/api/v1/users';
  static String resetPassword(String userId) => '/api/v1/users/$userId/reset-password';

  // Academic & Attendance
  static const String todaySessions = '/api/v1/academic/attendance/sessions/today';
  static String sessionAttendance(String id) => '/api/v1/academic/sessions/$id/attendance';
  static String finalizeSession(String id) => '/api/v1/academic/sessions/$id/finalize';
  static String confirmSession(String id) => '/api/v1/academic/sessions/$id/confirm';
  static String quickMarkAllAttendance(String id) => '/api/v1/academic/attendance/sessions/$id/quick-mark-all';
  static const String courses = '/api/v1/academic/courses';
  static const String classes = '/api/v1/academic/classes';

  // Holidays
  static const String holidays = '/api/v1/academic/holidays';
  static String deleteHoliday(String id) => '/api/v1/academic/holidays/$id';

  // Safety Alerts
  static const String safetyAlerts = '/api/v1/academic/safety-alerts';
  static String acknowledgeSafetyAlert(String id) => '/api/v1/academic/safety-alerts/$id/acknowledge';
  static String resolveSafetyAlert(String id) => '/api/v1/academic/safety-alerts/$id/resolve';

  // Finance
  static const String invoices = '/api/v1/finance/invoices';
  static const String initiatePayment = '/api/v1/finance/payments/initiate';
  static const String verifyPayment = '/api/v1/finance/payments/verify';
  static const String wallet = '/api/v1/finance/wallet';
  static String accountStatement(String ownerPersonId) => '/api/v1/finance/accounts/$ownerPersonId/statement';

  // Parent Portal & B2C
  static String parentDashboard(String guardianId) => '/api/v1/b2c/parents/$guardianId/dashboard';
  static const String parentInstallments = '/api/v1/parent/installments';

  // Teacher Payroll
  static const String teacherContracts = '/api/v1/finance/teacher-contracts';
  static String teacherContractDetail(String id) => '/api/v1/finance/teacher-contracts/$id';
  static const String payrollPeriods = '/api/v1/finance/payroll/periods';
  static const String payrollContracts = '/api/v1/finance/payroll/contracts';
  static const String generatePayslip = '/api/v1/finance/payroll/generate';
  static String approvePayslip(String id) => '/api/v1/finance/payroll/payslips/$id/approve';
  static String payPayslip(String id) => '/api/v1/finance/payroll/payslips/$id/pay';
  static String teacherCurrentPayslip(String teacherId) => '/api/v1/finance/payroll/teacher/$teacherId/current';

  // Messaging & Notifications
  static const String sendMessage = '/api/v1/messaging/send';
  static const String registerDeviceToken = '/api/v1/notifications/device-token';
  static const String sendPushNotification = '/api/v1/notifications/send';

  // Online Classrooms
  static const String onlineSessions = '/api/v1/online-classrooms/sessions';
  static const String onlineRecordings = '/api/v1/online-classrooms/recordings';

  // Gamification & Certificates
  static const String gamificationProfile = '/api/v1/gamification/profile';
  static const String redeemReward = '/api/v1/gamification/redeem-reward';
  static String verifyCertificate(String code) => '/api/v1/certificates/verify/$code';

  // Events
  static const String events = '/api/v1/academic/events';
  static String eventDetail(String id) => '/api/v1/academic/events/$id';
  static String registerEvent(String id) => '/api/v1/academic/events/$id/register';
  static const String eventTypes = '/api/v1/academic/event-types';
  static String eventTypeDetail(String id) => '/api/v1/academic/event-types/$id';

  // Equipment
  static const String equipment = '/api/v1/equipment';
  static String equipmentItem(String id) => '/api/v1/equipment/$id';

  // AI Management Copilot
  static const String aiCopilotQuery = '/api/v1/ai/management-copilot/query';

  // Smart Schedule Optimizer
  static const String suggestScheduleSlots = '/api/v1/academic/scheduling/suggest-slots';

  // Corporate / B2B2C Enrollment
  static const String calculateB2BShares = '/api/v1/b2b/contracts/calculate-shares';
  static const String corporateAccounts = '/api/v1/academic/b2b/corporate-accounts';
  static const String bulkCorporateEnroll = '/api/v1/academic/b2b/bulk-enroll';
  static String corporateAccountReport(String organizationId) => '/api/v1/academic/b2b/corporate-accounts/$organizationId/report';
}
