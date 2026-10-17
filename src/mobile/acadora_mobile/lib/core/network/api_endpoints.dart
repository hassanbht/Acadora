class ApiEndpoints {
  static const String baseUrl = 'http://10.128.172.76:8512';

  /// تبدیل آدرس نسبی فایل یا اندپوینت به آدرس کامل و معتبر سرور
  static String resolveUrl(String pathOrUrl) {
    if (pathOrUrl.startsWith('http://') || pathOrUrl.startsWith('https://')) {
      return pathOrUrl;
    }
    if (pathOrUrl.startsWith('/')) {
      return '$baseUrl$pathOrUrl';
    }
    return '$baseUrl/$pathOrUrl';
  }

  // Auth
  static const String loginWithPassword = '/api/v1/auth/login';
  static const String changePassword = '/api/v1/auth/change-password';
  static const String sendOtp = '/api/v1/auth/send-otp';
  static const String verifyOtp = '/api/v1/auth/verify-otp';
  static const String register = '/api/v1/auth/register';
  static const String refreshToken = '/api/v1/auth/refresh';

  // Phase 1 — Identity & Access Scope: سرور فراخواننده را از توکن می‌شناسد؛ هیچ userId/personId از کلاینت ارسال نمی‌شود.
  static const String me = '/api/v1/me';
  static const String meStudent = '/api/v1/me/student';
  static const String meStudentEnrollments = '/api/v1/me/student/enrollments';
  static const String meStudentSessions = '/api/v1/me/student/sessions';
  static const String meStudentInvoices = '/api/v1/me/student/invoices';
  static const String meGuardian = '/api/v1/me/guardian';
  static const String meGuardianInvoices = '/api/v1/me/guardian/invoices';
  static String meGuardianChildSessions(String studentId) =>
      '/api/v1/me/guardian/children/$studentId/sessions';
  static String meGuardianChildEnrollments(String studentId) =>
      '/api/v1/me/guardian/children/$studentId/enrollments';
  static const String meTeacher = '/api/v1/me/teacher';
  static const String meTeacherClasses = '/api/v1/me/teacher/classes';
  static const String parentFamilyOverview = '/api/v1/parent/family-overview';
  static const String webAuthnChallenge = '/api/v1/auth/webauthn/challenge';
  static const String webAuthnRegister =
      '/api/v1/auth/webauthn/register-credential';

  // Kiosk Access QR
  static const String myKioskQr = '/api/v1/access/my-qr';
  static const String kioskScanUser = '/api/v1/access/scan-user';

  // Users
  static const String users = '/api/v1/users';
  static String resetPassword(String userId) =>
      '/api/v1/users/$userId/reset-password';

  // Academic & Attendance
  static const String todaySessions =
      '/api/v1/academic/attendance/sessions/today';
  static String sessionAttendance(String id) =>
      '/api/v1/academic/sessions/$id/attendance';
  static String finalizeSession(String id) =>
      '/api/v1/academic/sessions/$id/finalize';
  static String confirmSession(String id) =>
      '/api/v1/academic/sessions/$id/confirm';
  static String quickMarkAllAttendance(String id) =>
      '/api/v1/academic/attendance/sessions/$id/quick-mark-all';
  static const String courses = '/api/v1/academic/courses';
  static const String classes = '/api/v1/academic/classes/';

  // Holidays
  static const String holidays = '/api/v1/academic/holidays';
  static String deleteHoliday(String id) => '/api/v1/academic/holidays/$id';

  // Safety Alerts
  static const String safetyAlerts = '/api/v1/academic/safety-alerts';
  static String acknowledgeSafetyAlert(String id) =>
      '/api/v1/academic/safety-alerts/$id/acknowledge';
  static String resolveSafetyAlert(String id) =>
      '/api/v1/academic/safety-alerts/$id/resolve';

  // Finance
  static const String invoices = '/api/v1/finance/invoices';
  static const String expenses = '/api/v1/finance/expenses';
  static String invoiceReceipt(String id) =>
      '/api/v1/finance/invoices/$id/receipt';
  static const String manualReceipts = '/api/v1/finance/payments/receipts';
  static const String initiatePayment = '/api/v1/finance/payments/initiate';
  static const String verifyPayment = '/api/v1/finance/payments/verify';
  // Phase 2 (P0): the old `wallet = '/api/v1/finance/wallet'` pointed at a route that does not exist on the server
  // (the real one is /api/v1/wallet/topup, a staff-only operation) and was referenced nowhere — dead wrong path.
  static String accountStatement(String ownerPersonId) =>
      '/api/v1/finance/accounts/$ownerPersonId/statement';
  static const String bankCardSettings = '/api/v1/finance/settings/bank-card';
  static const String coupons = '/api/v1/finance/coupons';
  static String couponDetail(String id) => '/api/v1/finance/coupons/$id';
  static String couponByCode(String code) =>
      '/api/v1/finance/coupons/by-code/$code';
  static String toggleCouponActive(String id) =>
      '/api/v1/finance/coupons/$id/toggle-active';
  static const String validateCoupon = '/api/v1/finance/coupons/validate';
  static const String posReconciliationDaily =
      '/api/v1/finance/reconciliation/daily';
  static const String posReconciliationSettle =
      '/api/v1/finance/reconciliation/settle';

  // POS Terminals
  static const String posTerminals = '/api/v1/finance/pos-terminals';
  static String posTerminalDetail(String id) =>
      '/api/v1/finance/pos-terminals/$id';
  static String togglePosTerminalActive(String id) =>
      '/api/v1/finance/pos-terminals/$id/toggle-active';

  // Cashier Settlements
  static const String cashierSettlements =
      '/api/v1/finance/cashier-settlements';
  static String cashierSettlementById(String id) =>
      '/api/v1/finance/cashier-settlements/$id';
  static String cashierSettlementDetail(String id) =>
      '/api/v1/finance/cashier-settlements/$id';
  static String approveCashierSettlement(String id) =>
      '/api/v1/finance/cashier-settlements/$id/approve';

  // Parent Portal & B2C
  static String parentDashboard(String guardianId) =>
      '/api/v1/b2c/parents/$guardianId/dashboard';
  static const String parentInstallments = '/api/v1/parent/installments';

  // Teacher Payroll
  static const String teacherContracts = '/api/v1/finance/teacher-contracts';
  static String teacherContractDetail(String id) =>
      '/api/v1/finance/teacher-contracts/$id';
  static const String payrollPeriods = '/api/v1/finance/payroll/periods';
  static const String payrollContracts = '/api/v1/finance/payroll/contracts';
  static const String generatePayslip = '/api/v1/finance/payroll/generate';
  static String approvePayslip(String id) =>
      '/api/v1/finance/payroll/payslips/$id/approve';
  static String payPayslip(String id) =>
      '/api/v1/finance/payroll/payslips/$id/pay';
  static String teacherCurrentPayslip(String teacherId) =>
      '/api/v1/finance/payroll/teacher/$teacherId/current';

  // Messaging & Notifications
  static const String registerDeviceToken =
      '/api/v1/notifications/device-token';
  static const String sendPushNotification = '/api/v1/notifications/send';

  // Online Classrooms
  static const String onlineSessions = '/api/v1/online-classrooms/sessions';
  static const String onlineRecordings = '/api/v1/online-classrooms/recordings';

  // Gamification & Certificates
  static const String gamificationProfile = '/api/v1/gamification/profile';
  static const String redeemReward = '/api/v1/gamification/redeem-reward';
  static String verifyCertificate(String code) =>
      '/api/v1/certificates/verify/$code';

  // Events
  static const String events = '/api/v1/academic/events';
  static String eventDetail(String id) => '/api/v1/academic/events/$id';
  static String registerEvent(String id) =>
      '/api/v1/academic/events/$id/register';
  static const String eventTypes = '/api/v1/academic/event-types';
  static String eventTypeDetail(String id) =>
      '/api/v1/academic/event-types/$id';

  // Equipment
  static const String equipment = '/api/v1/equipment';
  static String equipmentItem(String id) => '/api/v1/equipment/$id';

  // AI Management Copilot
  static const String aiCopilotQuery = '/api/v1/ai/management-copilot/query';

  // Smart Schedule Optimizer
  static const String suggestScheduleSlots =
      '/api/v1/academic/scheduling/suggest-slots';

  // Corporate / B2B2C Enrollment
  static const String calculateB2BShares =
      '/api/v1/b2b/contracts/calculate-shares';
  static const String corporateAccounts =
      '/api/v1/academic/b2b/corporate-accounts';
  static const String bulkCorporateEnroll = '/api/v1/academic/b2b/bulk-enroll';
  static String corporateAccountReport(String organizationId) =>
      '/api/v1/academic/b2b/corporate-accounts/$organizationId/report';

  // Assignments
  static const String assignments = '/api/v1/academic/assignments';
  static String assignmentDetail(String id) =>
      '/api/v1/academic/assignments/$id';
  static String assignmentSubmissions(String id) =>
      '/api/v1/academic/assignments/$id/submissions';
  static String submitHomework(String id) =>
      '/api/v1/academic/assignments/$id/submit';
  static String gradeSubmission(String assignmentId, String submissionId) =>
      '/api/v1/academic/assignments/$assignmentId/submissions/$submissionId/grade';

  // Certificates
  static const String certificates = '/api/v1/certificates';
  static String certificateDetail(String id) => '/api/v1/certificates/$id';

  // CRM Leads
  static const String crmLeads = '/api/v1/crm/leads';
  static String crmLeadDetail(String id) => '/api/v1/crm/leads/$id';
  static String crmLeadStage(String id) => '/api/v1/crm/leads/$id/stage';

  // Evaluations & Report Cards
  static const String evaluations = '/api/v1/academic/evaluations';
  static String evaluationDetail(String id) =>
      '/api/v1/academic/evaluations/$id';

  // Requests
  static const String leaveRequests = '/api/v1/requests/leaves';
  static String leaveRequestDetail(String id) => '/api/v1/requests/leaves/$id';
  static const String teacherLeaveRequests = '/api/v1/academic/leave-requests';
  static String teacherLeaveRequestDetail(String id) =>
      '/api/v1/academic/leave-requests/$id';
  static String teacherLeaveRequestReview(String id) =>
      '/api/v1/academic/leave-requests/$id/review';
  static const String makeupBookings = '/api/v1/requests/makeups';

  // Portfolio
  static const String portfolioArtworks = '/api/v1/portfolio/artworks';
  static String studentArtworks(String studentId) =>
      '/api/v1/portfolio/students/$studentId/artworks';

  // Storage & File Management
  static const String storageUpload = '/api/v1/storage/upload';
  static String storageDownload(String fileId) =>
      '/api/v1/storage/download/$fileId';
  static String storageMetadata(String fileId) =>
      '/api/v1/storage/files/$fileId/metadata';
  static const String storagePresignedUrl = '/api/v1/storage/presigned-url';

  // Branches & Rooms
  static const String branches = '/api/v1/branches/';
  static const String adminBranches = '/api/v1/admin/branches';
  static String branchDetail(String branchId) =>
      '/api/v1/admin/branches/$branchId';
  static String branchRooms(String branchId) =>
      '/api/v1/admin/branches/$branchId/rooms';
  static String branchRoomDetail(String branchId, String roomId) =>
      '/api/v1/admin/branches/$branchId/rooms/$roomId';

  // People — Students
  static String studentStatus(String id) =>
      '/api/v1/people/students/$id/status';
  static String studentMediaConsent(String id) =>
      '/api/v1/people/students/$id/media-consent';
  static String studentMedicalEmergency(String id) =>
      '/api/v1/people/students/$id/medical-emergency';

  // People — Teachers
  static String teacherContract(String id) =>
      '/api/v1/people/teachers/$id/contract';
  static String teacherStatus(String id) =>
      '/api/v1/people/teachers/$id/status';
  static String teacherSkills(String id) =>
      '/api/v1/people/teachers/$id/skills';
  static String teacherBranches(String id) =>
      '/api/v1/people/teachers/$id/branches';

  // People — Staff
  static String staffStatus(String id) => '/api/v1/people/staff/$id/status';
  static String staffBranches(String id) => '/api/v1/people/staff/$id/branches';

  // Academic — Classes
  static String classStatus(String id) => '/api/v1/academic/classes/$id/status';
  static String startSession(String id) =>
      '/api/v1/academic/classes/sessions/$id/start';
  static String completeSession(String id) =>
      '/api/v1/academic/classes/sessions/$id/complete';
  static String assignSubstitute(String id) =>
      '/api/v1/academic/classes/sessions/$id/substitute';
  static String sessionCheckOut(String sessionId, String studentId) =>
      '/api/v1/academic/classes/sessions/$sessionId/attendance/$studentId/checkout';

  // Academic — Enrollments
  static String dropEnrollment(String id) =>
      '/api/v1/academic/enrollments/$id/drop';
  static String promoteEnrollment(String id) =>
      '/api/v1/academic/enrollments/$id/promote';
  static String transferEnrollment(String id) =>
      '/api/v1/academic/enrollments/$id/transfer';

  // Academic — Catalog (category/term/level management)
  static String categoryDetail(String id) => '/api/v1/academic/categories/$id';
  static String categoryStatus(String id) =>
      '/api/v1/academic/categories/$id/status';
  static String termDetail(String id) => '/api/v1/academic/terms/$id';
  static String termStatus(String id) => '/api/v1/academic/terms/$id/status';
  static String courseLevels(String id) =>
      '/api/v1/academic/courses/$id/levels';
  static String coursePrerequisites(String id) =>
      '/api/v1/academic/courses/$id/prerequisites';
  static String coursePrerequisiteDetail(String id, String prerequisiteId) =>
      '/api/v1/academic/courses/$id/prerequisites/$prerequisiteId';
  static String courseLevelDetail(String id) =>
      '/api/v1/academic/course-levels/$id';
  static String courseLevelStatus(String id) =>
      '/api/v1/academic/course-levels/$id/status';

  // Finance
  static String cancelInvoice(String id) =>
      '/api/v1/finance/invoices/$id/cancel';
  static String expenseMarkPaid(String id) =>
      '/api/v1/finance/expenses/$id/mark-paid';
  static String expenseCancel(String id) =>
      '/api/v1/finance/expenses/$id/cancel';
  static String payrollContractDetail(String id) =>
      '/api/v1/finance/payroll/contracts/$id';
  static String payrollContractDeactivate(String id) =>
      '/api/v1/finance/payroll/contracts/$id/deactivate';
  static String closePayrollPeriod(String id) =>
      '/api/v1/finance/payroll/periods/$id/close';

  // CRM
  static String assignLeadStaff(String id) => '/api/v1/crm/leads/$id/assign';

  // B2C Self-Service
  static String approveSelfService(String id) =>
      '/api/v1/b2c/requests/$id/approve';
  static String rejectSelfService(String id) =>
      '/api/v1/b2c/requests/$id/reject';
}
