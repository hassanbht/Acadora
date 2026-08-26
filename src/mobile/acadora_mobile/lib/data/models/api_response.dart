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
      brandName: json['brandName'] as String? ?? 'آکادورا',
      primaryColorHex: json['primaryColorHex'] as String?,
    );
  }
}

class SessionUserModel {
  final String userId;
  final String fullName;
  final String phoneNumber;
  final List<String> capabilities;

  SessionUserModel({
    required this.userId,
    required this.fullName,
    required this.phoneNumber,
    required this.capabilities,
  });

  factory SessionUserModel.fromJson(Map<String, dynamic> json) {
    return SessionUserModel(
      userId: json['userId'] as String? ?? '',
      fullName: json['fullName'] as String? ?? '',
      phoneNumber: json['phoneNumber'] as String? ?? '',
      capabilities: (json['capabilities'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          [],
    );
  }
}
