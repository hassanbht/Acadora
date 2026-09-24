class TenantContextModel {
  final String tenantId;
  final String brandName;
  final String? primaryColorHex;

  TenantContextModel({
    required this.tenantId,
    required this.brandName,
    this.primaryColorHex,
  });

  factory TenantContextModel.fromJson(Map<String, dynamic> json) {
    return TenantContextModel(
      tenantId: json['tenantId'] as String? ?? '',
      brandName: json['brandName'] as String? ?? '',
      primaryColorHex: json['primaryColorHex'] as String?,
    );
  }
}

class SessionUserModel {
  final String userId;
  final String personId;
  final String username;
  final String fullName;
  final String phoneNumber;
  final String role;
  final List<String> capabilities;
  final bool isInitialPassword;

  SessionUserModel({
    required this.userId,
    this.personId = '',
    this.username = '',
    required this.fullName,
    required this.phoneNumber,
    this.role = 'student',
    required this.capabilities,
    this.isInitialPassword = false,
  });

  factory SessionUserModel.fromJson(Map<String, dynamic> json) {
    return SessionUserModel(
      userId: json['userId'] as String? ?? '',
      personId: json['personId'] as String? ?? '',
      username: json['username'] as String? ?? json['userId'] as String? ?? '',
      fullName: json['fullName'] as String? ?? '',
      phoneNumber: json['phoneNumber'] as String? ?? '',
      role: json['role'] as String? ?? 'student',
      capabilities: (json['capabilities'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
      isInitialPassword: json['isInitialPassword'] as bool? ?? false,
    );
  }
}
