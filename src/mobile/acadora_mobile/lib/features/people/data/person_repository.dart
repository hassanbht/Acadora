import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/api_client.dart';
import '../../../core/result.dart';

final personRepositoryProvider = Provider<PersonRepository>((ref) {
  final api = ref.watch(apiClientProvider);
  return PersonRepository(api);
});

class PersonListItem {
  const PersonListItem({
    required this.id,
    required this.type,
    required this.firstName,
    required this.lastName,
    required this.fullName,
    this.nationalCodeLast4,
    this.mobile,
    this.studentNumber,
    this.registrationCount = 0,
    this.lastRegisteredAtUtc,
    this.createdAtUtc,
  });

  final String id;
  final String type; // Student, Guardian, Teacher, Staff
  final String firstName;
  final String lastName;
  final String fullName;
  final String? nationalCodeLast4;
  final String? mobile;
  final String? studentNumber;
  final int registrationCount;
  final String? lastRegisteredAtUtc;
  final String? createdAtUtc;

  factory PersonListItem.fromJson(Map<String, dynamic> j) => PersonListItem(
        id: j['id']?.toString() ?? '',
        type: j['type']?.toString() ?? 'Student',
        firstName: j['firstName']?.toString() ?? '',
        lastName: j['lastName']?.toString() ?? '',
        fullName: j['fullName']?.toString() ?? '',
        nationalCodeLast4: j['nationalCodeLast4']?.toString(),
        mobile: j['mobile']?.toString(),
        studentNumber: j['studentNumber']?.toString(),
        registrationCount: (j['registrationCount'] as num?)?.toInt() ?? 0,
        lastRegisteredAtUtc: j['lastRegisteredAtUtc']?.toString(),
        createdAtUtc: j['createdAtUtc']?.toString(),
      );
}

class PersonPage {
  const PersonPage({
    required this.items,
    required this.page,
    required this.pageSize,
    required this.total,
  });

  final List<PersonListItem> items;
  final int page;
  final int pageSize;
  final int total;

  bool get hasMore => page * pageSize < total;
}

class PersonRelative {
  const PersonRelative({
    required this.id,
    required this.fullName,
    required this.type,
    required this.relationship,
  });

  final String id;
  final String fullName;
  final String type;
  final String relationship;

  factory PersonRelative.fromJson(Map<String, dynamic> j) => PersonRelative(
        id: j['id']?.toString() ?? '',
        fullName: j['fullName']?.toString() ?? '',
        type: j['type']?.toString() ?? '',
        relationship: j['relationship']?.toString() ?? '',
      );
}

class PersonRegistrationSummary {
  const PersonRegistrationSummary({
    required this.id,
    required this.registrationNumber,
    required this.status,
    required this.courseTitle,
    required this.classTitle,
    this.createdAtUtc,
  });

  final String id;
  final String registrationNumber;
  final String status;
  final String courseTitle;
  final String classTitle;
  final String? createdAtUtc;

  factory PersonRegistrationSummary.fromJson(Map<String, dynamic> j) => PersonRegistrationSummary(
        id: j['id']?.toString() ?? '',
        registrationNumber: j['registrationNumber']?.toString() ?? '',
        status: j['status']?.toString() ?? '',
        courseTitle: j['courseTitle']?.toString() ?? '',
        classTitle: j['classTitle']?.toString() ?? '',
        createdAtUtc: j['createdAtUtc']?.toString(),
      );
}

class PersonDetail {
  const PersonDetail({
    required this.id,
    required this.type,
    required this.firstName,
    required this.lastName,
    required this.fullName,
    this.nationalCode,
    this.mobile,
    this.email,
    this.birthDateUtc,
    this.address,
    this.emergencyContact,
    this.photoUrl,
    this.studentNumber,
    this.studentStatus,
    this.loginUsername,
    this.createdAtUtc,
    this.updatedAtUtc,
    this.canEdit = false,
    this.registrations = const [],
    this.relatives = const [],
  });

  final String id;
  final String type;
  final String firstName;
  final String lastName;
  final String fullName;
  final String? nationalCode;
  final String? mobile;
  final String? email;
  final String? birthDateUtc;
  final String? address;
  final String? emergencyContact;
  final String? photoUrl;
  final String? studentNumber;
  final String? studentStatus;
  final String? loginUsername;
  final String? createdAtUtc;
  final String? updatedAtUtc;
  final bool canEdit;
  final List<PersonRegistrationSummary> registrations;
  final List<PersonRelative> relatives;

  factory PersonDetail.fromJson(Map<String, dynamic> j) => PersonDetail(
        id: j['id']?.toString() ?? '',
        type: j['type']?.toString() ?? '',
        firstName: j['firstName']?.toString() ?? '',
        lastName: j['lastName']?.toString() ?? '',
        fullName: j['fullName']?.toString() ?? '',
        nationalCode: j['nationalCode']?.toString(),
        mobile: j['mobile']?.toString(),
        email: j['email']?.toString(),
        birthDateUtc: j['birthDateUtc']?.toString(),
        address: j['address']?.toString(),
        emergencyContact: j['emergencyContact']?.toString(),
        photoUrl: j['photoUrl']?.toString(),
        studentNumber: j['studentNumber']?.toString(),
        studentStatus: j['studentStatus']?.toString(),
        loginUsername: j['loginUsername']?.toString(),
        createdAtUtc: j['createdAtUtc']?.toString(),
        updatedAtUtc: j['updatedAtUtc']?.toString(),
        canEdit: j['canEdit'] as bool? ?? false,
        registrations: (j['registrations'] as List? ?? const [])
            .map((e) => PersonRegistrationSummary.fromJson(e as Map<String, dynamic>))
            .toList(),
        relatives: (j['relatives'] as List? ?? const [])
            .map((e) => PersonRelative.fromJson(e as Map<String, dynamic>))
            .toList(),
      );
}

class UpdatePersonCommand {
  const UpdatePersonCommand({
    required this.firstName,
    required this.lastName,
    this.mobile,
    this.nationalCode,
    this.birthDateUtc,
    this.email,
    this.address,
    this.emergencyContact,
  });

  final String firstName;
  final String lastName;
  final String? mobile;
  final String? nationalCode;
  final DateTime? birthDateUtc;
  final String? email;
  final String? address;
  final String? emergencyContact;

  Map<String, dynamic> toJson() => {
        'firstName': firstName.trim(),
        'lastName': lastName.trim(),
        if (mobile != null && mobile!.trim().isNotEmpty) 'mobile': mobile!.trim(),
        if (nationalCode != null && nationalCode!.trim().isNotEmpty) 'nationalCode': nationalCode!.trim(),
        if (birthDateUtc != null) 'birthDateUtc': birthDateUtc!.toUtc().toIso8601String(),
        if (email != null && email!.trim().isNotEmpty) 'email': email!.trim(),
        if (address != null && address!.trim().isNotEmpty) 'address': address!.trim(),
        if (emergencyContact != null && emergencyContact!.trim().isNotEmpty) 'emergencyContact': emergencyContact!.trim(),
      };
}

class PersonRepository {
  PersonRepository(this._api);

  final ApiClient _api;
  static const String base = '/api/v1/persons';

  Future<Result<PersonPage>> list({
    String? type,
    String? q,
    bool? registeredOnly,
    int page = 1,
    int pageSize = 30,
  }) =>
      _api.get(
        base,
        queryParameters: {
          if (type != null && type.isNotEmpty && type != 'All') 'type': type,
          if (q != null && q.trim().isNotEmpty) 'q': q.trim(),
          if (registeredOnly == true) 'registeredOnly': true,
          'page': page,
          'pageSize': pageSize,
        },
        fromJson: (json) {
          final m = json as Map<String, dynamic>;
          final items = (m['items'] as List? ?? const [])
              .map((e) => PersonListItem.fromJson(e as Map<String, dynamic>))
              .toList();
          return PersonPage(
            items: items,
            page: (m['page'] as num?)?.toInt() ?? page,
            pageSize: (m['pageSize'] as num?)?.toInt() ?? pageSize,
            total: (m['total'] as num?)?.toInt() ?? items.length,
          );
        },
      );

  Future<Result<PersonDetail>> get(String id) =>
      _api.get('$base/$id', fromJson: (json) => PersonDetail.fromJson(json as Map<String, dynamic>));

  Future<Result<PersonDetail>> update(String id, UpdatePersonCommand command) =>
      _api.put('$base/$id', data: command.toJson(), fromJson: (json) => PersonDetail.fromJson(json as Map<String, dynamic>));
}
