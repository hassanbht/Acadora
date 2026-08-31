class ApiEndpoints {
  static const String baseUrl = 'http://10.128.172.76:8512';

  // Auth & Passwords & OTP
  static const String loginWithPassword = '/api/v1/auth/login';
  static const String changePassword = '/api/v1/auth/change-password';
  static const String sendOtp = '/api/v1/auth/send-otp';
  static const String verifyOtp = '/api/v1/auth/verify-otp';
  static const String refreshToken = '/api/v1/auth/refresh-token';
  static const String webAuthnChallenge = '/api/v1/auth/webauthn/challenge';
  static const String webAuthnRegister =
      '/api/v1/auth/webauthn/register-credential';

  // User Management (Admin Console)
  static const String users = '/api/v1/users';
  static String resetPassword(String userId) => '/api/v1/users/$userId/reset-password';

  // Academic & Attendance
  static const String todaySessions = '/api/v1/academic/sessions/today';
  static String sessionAttendance(String sessionId) =>
      '/api/v1/academic/sessions/$sessionId/attendance';
  static String finalizeSession(String sessionId) =>
      '/api/v1/academic/sessions/$sessionId/finalize';
  static String confirmSession(String sessionId) =>
      '/api/v1/academic/sessions/$sessionId/confirm';
  static const String courses = '/api/v1/academic/courses';

  // Finance & Invoices
  static const String invoices = '/api/v1/finance/invoices';
  static const String initiatePayment = '/api/v1/finance/payments/initiate';
  static const String verifyPayment = '/api/v1/finance/payments/verify';
  static const String wallet = '/api/v1/finance/wallet';

  // Messaging & Safety & Push Notifications
  static const String sendMessage = '/api/v1/messaging/send';
  static const String registerDeviceToken = '/api/v1/notifications/device-token';
  static const String sendPushNotification = '/api/v1/notifications/send';

  // Online Classrooms
  static const String onlineSessions = '/api/v1/online-classrooms/sessions';
  static const String onlineRecordings = '/api/v1/online-classrooms/recordings';

  // Gamification & Certificates
  static const String gamificationProfile = '/api/v1/gamification/profile';
  static const String redeemReward = '/api/v1/gamification/redeem-reward';
  static String verifyCertificate(String code) =>
      '/api/v1/certificates/verify/$code';

  // Events & Workshops
  static const String events = '/api/v1/academic/events';
  static String eventDetail(String id) => '/api/v1/academic/events/$id';
  static String registerEvent(String id) => '/api/v1/academic/events/$id/register';
  static const String eventTypes = '/api/v1/academic/event-types';
  static String eventTypeDetail(String id) => '/api/v1/academic/event-types/$id';

  // Equipment & Inventory Assets
  static const String equipment = '/api/v1/equipment';
  static String equipmentItem(String id) => '/api/v1/equipment/$id';
}

