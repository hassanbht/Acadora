import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';

final corporateRepositoryProvider = Provider<CorporateRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return CorporateRepository(apiClient);
});

class CorporateOrganizationModel {
  final String id;
  final String orgName;

  CorporateOrganizationModel({required this.id, required this.orgName});

  factory CorporateOrganizationModel.fromJson(Map<String, dynamic> json) {
    return CorporateOrganizationModel(
      id: json['id']?.toString() ?? '',
      orgName: json['orgName']?.toString() ?? '',
    );
  }
}

class CorporateContractModel {
  final String contractId;

  CorporateContractModel({required this.contractId});

  factory CorporateContractModel.fromJson(Map<String, dynamic> json) {
    return CorporateContractModel(contractId: json['contractId']?.toString() ?? '');
  }
}

class BulkEnrollResultModel {
  final String corporateContractId;
  final String classGroupId;
  final int enrolledCount;
  final int totalSponsorshipTomans;
  final String status;
  final String message;

  BulkEnrollResultModel({
    required this.corporateContractId,
    required this.classGroupId,
    required this.enrolledCount,
    required this.totalSponsorshipTomans,
    required this.status,
    required this.message,
  });

  factory BulkEnrollResultModel.fromJson(Map<String, dynamic> json) {
    return BulkEnrollResultModel(
      corporateContractId: json['corporateContractId']?.toString() ?? '',
      classGroupId: json['classGroupId']?.toString() ?? '',
      enrolledCount: (json['enrolledCount'] is num) ? (json['enrolledCount'] as num).toInt() : 0,
      totalSponsorshipTomans: (json['totalSponsorshipTomans'] is num) ? (json['totalSponsorshipTomans'] as num).toInt() : 0,
      status: json['status']?.toString() ?? '',
      message: json['message']?.toString() ?? '',
    );
  }
}

class CorporateAccountReportModel {
  final String organizationId;
  final String orgName;
  final int sponsoredEmployeeCount;
  final int totalSponsoredCostTomans;

  CorporateAccountReportModel({
    required this.organizationId,
    required this.orgName,
    required this.sponsoredEmployeeCount,
    required this.totalSponsoredCostTomans,
  });

  factory CorporateAccountReportModel.fromJson(Map<String, dynamic> json) {
    return CorporateAccountReportModel(
      organizationId: json['organizationId']?.toString() ?? '',
      orgName: json['orgName']?.toString() ?? '',
      sponsoredEmployeeCount: (json['sponsoredEmployeeCount'] is num) ? (json['sponsoredEmployeeCount'] as num).toInt() : 0,
      totalSponsoredCostTomans: (json['totalSponsoredCostTomans'] is num) ? (json['totalSponsoredCostTomans'] as num).toInt() : 0,
    );
  }
}

class CorporateRepository {
  final ApiClient _apiClient;

  CorporateRepository(this._apiClient);

  Future<Result<CorporateOrganizationModel>> createOrganization({
    required String orgName,
    required String registrationNumber,
    required String contactPhone,
    String? email,
  }) async {
    return await _apiClient.post<CorporateOrganizationModel>(
      ApiEndpoints.corporateAccounts,
      data: {
        'orgName': orgName,
        'registrationNumber': registrationNumber,
        'contactPhone': contactPhone,
        'email': email,
      },
      fromJson: (json) => CorporateOrganizationModel.fromJson(json as Map<String, dynamic>),
    );
  }

  /// ایجاد قرارداد سازمانی و محاسبه سهم کارفرما/کارمند (مبلغ به ریال است)
  Future<Result<CorporateContractModel>> calculateShares({
    required String organizationId,
    required String contractTitle,
    required double employerSharePercentage,
    required double employeeSharePercentage,
    required int maxStudentsQuota,
    required int totalTuitionTomans,
  }) async {
    return await _apiClient.post<CorporateContractModel>(
      ApiEndpoints.calculateB2BShares,
      data: {
        'organizationId': organizationId,
        'contractTitle': contractTitle,
        'employerSharePercentage': employerSharePercentage,
        'employeeSharePercentage': employeeSharePercentage,
        'maxStudentsQuota': maxStudentsQuota,
        'totalTuitionRials': totalTuitionTomans * 10,
      },
      fromJson: (json) => CorporateContractModel.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<Result<BulkEnrollResultModel>> bulkEnroll({
    required String corporateContractId,
    required String classGroupId,
    required List<String> employeeNames,
    required int totalAmountTomans,
  }) async {
    return await _apiClient.post<BulkEnrollResultModel>(
      ApiEndpoints.bulkCorporateEnroll,
      data: {
        'corporateContractId': corporateContractId,
        'classGroupId': classGroupId,
        'employeeNames': employeeNames,
        'totalAmountTomans': totalAmountTomans,
      },
      fromJson: (json) => BulkEnrollResultModel.fromJson(json as Map<String, dynamic>),
    );
  }

  Future<Result<CorporateAccountReportModel>> getReport(String organizationId) async {
    return await _apiClient.get<CorporateAccountReportModel>(
      ApiEndpoints.corporateAccountReport(organizationId),
      fromJson: (json) => CorporateAccountReportModel.fromJson(json as Map<String, dynamic>),
    );
  }
}
