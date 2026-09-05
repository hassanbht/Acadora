import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';
import '../../../core/jalali_utils.dart';

final eventsRepositoryProvider = Provider<EventsRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return EventsRepository(apiClient);
});

class EventTypeModel {
  final String id;
  final String name; // e.g. 'ورکشاپ آموزشی', 'سمینار تخصصی'
  final String code; // e.g. 'workshop', 'seminar'
  final String? description;
  final String colorHex;
  final String iconName;
  final bool isActive;
  final bool isSystemDefault;
  final int eventsCount;

  EventTypeModel({
    required this.id,
    required this.name,
    required this.code,
    this.description,
    this.colorHex = '#0D9488',
    this.iconName = 'school',
    this.isActive = true,
    this.isSystemDefault = false,
    this.eventsCount = 0,
  });

  factory EventTypeModel.fromJson(Map<String, dynamic> json) {
    return EventTypeModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      code: json['code']?.toString() ?? '',
      description: json['description']?.toString(),
      colorHex: json['colorHex']?.toString() ?? '#0D9488',
      iconName: json['iconName']?.toString() ?? 'school',
      isActive: json['isActive'] == null ? true : json['isActive'] == true,
      isSystemDefault: json['isSystemDefault'] == true,
      eventsCount: (json['eventsCount'] is num) ? (json['eventsCount'] as num).toInt() : 0,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'code': code,
      'description': description,
      'colorHex': colorHex,
      'iconName': iconName,
      'isActive': isActive,
      'isSystemDefault': isSystemDefault,
      'eventsCount': eventsCount,
    };
  }

  EventTypeModel copyWith({
    String? name,
    String? code,
    String? description,
    String? colorHex,
    String? iconName,
    bool? isActive,
    bool? isSystemDefault,
    int? eventsCount,
  }) {
    return EventTypeModel(
      id: id,
      name: name ?? this.name,
      code: code ?? this.code,
      description: description ?? this.description,
      colorHex: colorHex ?? this.colorHex,
      iconName: iconName ?? this.iconName,
      isActive: isActive ?? this.isActive,
      isSystemDefault: isSystemDefault ?? this.isSystemDefault,
      eventsCount: eventsCount ?? this.eventsCount,
    );
  }
}

class EventModel {
  final String id;
  final String title;
  final String description;
  final String type; // 'Workshop', 'Seminar', 'Exhibition', 'Competition', 'Other' or custom slug
  final DateTime startDateTimeUtc;
  final DateTime endDateTimeUtc;
  final double durationHours;
  final int capacity;
  final int registeredCount;
  final int remainingCapacity;
  final int ticketPriceTomans;
  final String instructorNames;
  final String locationDetails;
  final String? branchId;
  final String status; // 'Published', 'Draft', 'RegistrationClosed', 'Completed', 'Cancelled'

  EventModel({
    required this.id,
    required this.title,
    required this.description,
    required this.type,
    required this.startDateTimeUtc,
    required this.endDateTimeUtc,
    required this.durationHours,
    required this.capacity,
    required this.registeredCount,
    required this.remainingCapacity,
    required this.ticketPriceTomans,
    required this.instructorNames,
    required this.locationDetails,
    this.branchId,
    required this.status,
  });

  String get eventId => id;
  String get instructorName => instructorNames;
  String get category => typePersian;
  String get location => locationDetails;
  int get priceTomans => ticketPriceTomans;
  int get capacityTotal => capacity;
  int get capacityRemaining => remainingCapacity;
  bool get isPast => DateTime.now().isAfter(endDateTimeUtc);
  String get jalaliDate => '${JalaliUtils.toPersianDigits(JalaliUtils.formatJalali(startDateTimeUtc))} • ${JalaliUtils.toPersianDigits(durationHours.toStringAsFixed(1))} ساعت';

  String get typePersian {
    switch (type.toLowerCase()) {
      case 'workshop':
      case '1':
      case 'ورکشاپ آموزشی':
        return 'ورکشاپ آموزشی';
      case 'seminar':
      case '2':
      case 'سمینار تخصصی':
        return 'سمینار تخصصی';
      case 'exhibition':
      case '3':
      case 'نمایشگاه اثر':
        return 'نمایشگاه اثر';
      case 'competition':
      case '4':
      case 'مسابقه و رقابت':
        return 'مسابقه و رقابت';
      case 'masterclass':
      case 'مسترکلاس':
      case 'مسترکلاس پیشرفته':
        return 'مسترکلاس پیشرفته';
      case 'parent_child':
      case 'کارگاه تعاملی والد و کودک':
        return 'کارگاه تعاملی والد و کودک';
      default:
        return type.isNotEmpty ? type : 'رویداد عمومی';
    }
  }

  factory EventModel.fromJson(Map<String, dynamic> json) {
    final start = json['startDateTimeUtc'] != null
        ? DateTime.tryParse(json['startDateTimeUtc'].toString()) ?? DateTime.now().add(const Duration(days: 3))
        : DateTime.now().add(const Duration(days: 3));
    final end = json['endDateTimeUtc'] != null
        ? DateTime.tryParse(json['endDateTimeUtc'].toString()) ?? start.add(const Duration(hours: 4))
        : start.add(const Duration(hours: 4));

    return EventModel(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      type: json['type']?.toString() ?? 'Workshop',
      startDateTimeUtc: start,
      endDateTimeUtc: end,
      durationHours: (json['durationHours'] is num)
          ? (json['durationHours'] as num).toDouble()
          : (end.difference(start).inMinutes / 60.0),
      capacity: (json['capacity'] is num) ? (json['capacity'] as num).toInt() : 20,
      registeredCount: (json['registeredCount'] is num) ? (json['registeredCount'] as num).toInt() : 0,
      remainingCapacity: (json['remainingCapacity'] is num) ? (json['remainingCapacity'] as num).toInt() : 20,
      ticketPriceTomans: (json['ticketPriceTomans'] is num) ? (json['ticketPriceTomans'] as num).toInt() : 0,
      instructorNames: json['instructorNames']?.toString() ?? 'مدرس آکادمی',
      locationDetails: json['locationDetails']?.toString() ?? 'آتلیه آکادمی',
      branchId: json['branchId']?.toString(),
      status: json['status']?.toString() ?? 'Published',
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'description': description,
      'type': type,
      'startDateTimeUtc': startDateTimeUtc.toIso8601String(),
      'endDateTimeUtc': endDateTimeUtc.toIso8601String(),
      'durationHours': durationHours,
      'capacity': capacity,
      'registeredCount': registeredCount,
      'remainingCapacity': remainingCapacity,
      'ticketPriceTomans': ticketPriceTomans,
      'instructorNames': instructorNames,
      'locationDetails': locationDetails,
      'branchId': branchId,
      'status': status,
    };
  }

  EventModel copyWith({
    String? title,
    String? description,
    String? type,
    DateTime? startDateTimeUtc,
    DateTime? endDateTimeUtc,
    double? durationHours,
    int? capacity,
    int? registeredCount,
    int? remainingCapacity,
    int? ticketPriceTomans,
    String? instructorNames,
    String? locationDetails,
    String? branchId,
    String? status,
  }) {
    return EventModel(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      type: type ?? this.type,
      startDateTimeUtc: startDateTimeUtc ?? this.startDateTimeUtc,
      endDateTimeUtc: endDateTimeUtc ?? this.endDateTimeUtc,
      durationHours: durationHours ?? this.durationHours,
      capacity: capacity ?? this.capacity,
      registeredCount: registeredCount ?? this.registeredCount,
      remainingCapacity: remainingCapacity ?? this.remainingCapacity,
      ticketPriceTomans: ticketPriceTomans ?? this.ticketPriceTomans,
      instructorNames: instructorNames ?? this.instructorNames,
      locationDetails: locationDetails ?? this.locationDetails,
      branchId: branchId ?? this.branchId,
      status: status ?? this.status,
    );
  }
}

class EventTicketModel {
  final String ticketId;
  final String eventId;
  final String eventTitle;
  final String attendeeName;
  final String phoneNumber;
  final int seatsCount;
  final int paidAmountTomans;
  final String ticketQrCode;
  final String status; // 'valid', 'checked_in', 'cancelled'
  final String jalaliDate;
  final String venue;
  final String bookedAtJalali;

  EventTicketModel({
    required this.ticketId,
    required this.eventId,
    required this.eventTitle,
    required this.attendeeName,
    this.phoneNumber = '۰۹۱۲۱۱۱۰۰۰۱',
    required this.seatsCount,
    this.paidAmountTomans = 0,
    required this.ticketQrCode,
    required this.status,
    required this.jalaliDate,
    required this.venue,
    this.bookedAtJalali = '۱۴۰۵/۰۲/۱۰',
  });

  EventTicketModel copyWith({
    String? status,
    String? attendeeName,
    String? phoneNumber,
    int? seatsCount,
  }) {
    return EventTicketModel(
      ticketId: ticketId,
      eventId: eventId,
      eventTitle: eventTitle,
      attendeeName: attendeeName ?? this.attendeeName,
      phoneNumber: phoneNumber ?? this.phoneNumber,
      seatsCount: seatsCount ?? this.seatsCount,
      paidAmountTomans: paidAmountTomans,
      ticketQrCode: ticketQrCode,
      status: status ?? this.status,
      jalaliDate: jalaliDate,
      venue: venue,
      bookedAtJalali: bookedAtJalali,
    );
  }
}

class EventsRepository {
  final ApiClient _apiClient;

  EventsRepository(this._apiClient);

  static final List<EventTypeModel> _defaultEventTypes = [
    EventTypeModel(
      id: 'evt-typ-01',
      name: 'ورکشاپ آموزشی',
      code: 'workshop',
      description: 'کارگاه‌های عملی و تعاملی یک‌روزه یا کوتاه‌مدت مهارت‌محور',
      colorHex: '#0D9488',
      iconName: 'school',
      isSystemDefault: true,
      eventsCount: 3,
    ),
    EventTypeModel(
      id: 'evt-typ-02',
      name: 'سمینار تخصصی',
      code: 'seminar',
      description: 'نشست‌ها و همایش‌های تئوری و تجربی با حضور اساتید برجسته',
      colorHex: '#2563EB',
      iconName: 'groups',
      isSystemDefault: true,
      eventsCount: 0,
    ),
    EventTypeModel(
      id: 'evt-typ-03',
      name: 'نمایشگاه اثر',
      code: 'exhibition',
      description: 'نمایشگاه‌ها و گالری‌های نمایش آثار هنرجویان و فروش آثار',
      colorHex: '#7C3AED',
      iconName: 'palette',
      isSystemDefault: true,
      eventsCount: 0,
    ),
    EventTypeModel(
      id: 'evt-typ-04',
      name: 'مسابقه و رقابت',
      code: 'competition',
      description: 'چالش‌ها، ماراتن‌های هنری، رویدادهای رقابتی و اهدای جوایز',
      colorHex: '#D97706',
      iconName: 'emoji_events',
      isSystemDefault: true,
      eventsCount: 0,
    ),
    EventTypeModel(
      id: 'evt-typ-05',
      name: 'مسترکلاس پیشرفته',
      code: 'masterclass',
      description: 'دوره‌های فشرده تخصصی سطح پیشرفته با اساتید بین‌المللی',
      colorHex: '#DC2626',
      iconName: 'workspace_premium',
      isSystemDefault: false,
      eventsCount: 1,
    ),
    EventTypeModel(
      id: 'evt-typ-06',
      name: 'کارگاه تعاملی والد و کودک',
      code: 'parent_child',
      description: 'فعالیت‌های خلاقانه مشترک جهت تقویت پیوند عاطفی و مهارت‌های حرکتی',
      colorHex: '#059669',
      iconName: 'family_restroom',
      isSystemDefault: false,
      eventsCount: 1,
    ),
  ];

  static List<EventTypeModel> get defaultEventTypes => List.unmodifiable(_defaultEventTypes);

  Future<Result<List<EventTypeModel>>> getEventTypes() async {
    try {
      final res = await _apiClient.get<List<EventTypeModel>>(
        ApiEndpoints.eventTypes,
        fromJson: (json) {
          final rawList = json as List<dynamic>;
          return rawList.map((e) => EventTypeModel.fromJson(e as Map<String, dynamic>)).toList();
        },
      );
      if (res.isSuccess) {
        return res;
      }
    } catch (_) {}

    return Result.success(List.from(_defaultEventTypes));
  }

  Future<Result<EventTypeModel>> createEventType({
    required String name,
    required String code,
    String? description,
    String? colorHex,
    String? iconName,
  }) async {
    final cleanName = name.trim();
    final cleanCode = code.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '_');

    if (cleanName.isEmpty) {
      return Result.failure(const AppError(code: 'event_type.name_empty', message: 'نام نوع رویداد الزامی است'));
    }
    if (cleanCode.isEmpty) {
      return Result.failure(const AppError(code: 'event_type.code_empty', message: 'کد سیستمی نوع رویداد الزامی است'));
    }

    final exists = _defaultEventTypes.any((t) => t.code.toLowerCase() == cleanCode || t.name == cleanName);
    if (exists) {
      return Result.failure(const AppError(code: 'event_type.duplicate', message: 'نوع رویدادی با این نام یا کد قبلاً تعریف شده است'));
    }

    final newType = EventTypeModel(
      id: 'evt-typ-${DateTime.now().millisecondsSinceEpoch}',
      name: cleanName,
      code: cleanCode,
      description: description?.trim(),
      colorHex: colorHex ?? '#0D9488',
      iconName: iconName ?? 'school',
      isActive: true,
      isSystemDefault: false,
      eventsCount: 0,
    );

    try {
      final res = await _apiClient.post<EventTypeModel>(
        ApiEndpoints.eventTypes,
        data: newType.toJson(),
        fromJson: (json) => EventTypeModel.fromJson(json as Map<String, dynamic>),
      );
      if (res.isSuccess) {
        _defaultEventTypes.insert(0, res.value);
        return res;
      }
    } catch (_) {}

    _defaultEventTypes.insert(0, newType);
    return Result.success(newType);
  }

  Future<Result<EventTypeModel>> updateEventType({
    required String id,
    required String name,
    required String code,
    String? description,
    String? colorHex,
    String? iconName,
    bool? isActive,
  }) async {
    final cleanName = name.trim();
    final cleanCode = code.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '_');

    if (cleanName.isEmpty) {
      return Result.failure(const AppError(code: 'event_type.name_empty', message: 'نام نوع رویداد الزامی است'));
    }

    final idx = _defaultEventTypes.indexWhere((t) => t.id == id);
    if (idx == -1) {
      return Result.failure(const AppError(code: 'event_type.not_found', message: 'نوع رویداد مورد نظر یافت نشد'));
    }

    final updated = _defaultEventTypes[idx].copyWith(
      name: cleanName,
      code: cleanCode,
      description: description?.trim(),
      colorHex: colorHex ?? _defaultEventTypes[idx].colorHex,
      iconName: iconName ?? _defaultEventTypes[idx].iconName,
      isActive: isActive ?? _defaultEventTypes[idx].isActive,
    );

    try {
      final res = await _apiClient.put<EventTypeModel>(
        ApiEndpoints.eventTypeDetail(id),
        data: updated.toJson(),
        fromJson: (json) => EventTypeModel.fromJson(json as Map<String, dynamic>),
      );
      if (res.isSuccess) {
        _defaultEventTypes[idx] = res.value;
        return res;
      }
    } catch (_) {}

    _defaultEventTypes[idx] = updated;
    return Result.success(updated);
  }

  Future<Result<bool>> deleteEventType(String id, {List<EventModel>? currentEvents}) async {
    final idx = _defaultEventTypes.indexWhere((t) => t.id == id);
    if (idx == -1) {
      return Result.failure(const AppError(code: 'event_type.not_found', message: 'نوع رویداد مورد نظر یافت نشد'));
    }

    final target = _defaultEventTypes[idx];

    // Check if any events are using this type
    final eventsToCheck = currentEvents ?? defaultSampleEvents;
    final inUse = eventsToCheck.any((e) =>
        e.type.toLowerCase() == target.code.toLowerCase() ||
        e.type == target.name ||
        e.typePersian == target.name);

    if (inUse) {
      return Result.failure(const AppError(
        code: 'event_type.in_use',
        message: 'امکان حذف این نوع رویداد وجود ندارد زیرا رویدادهای فعالی با این دسته‌بندی وجود دارند.',
      ));
    }

    try {
      final res = await _apiClient.delete<bool>(
        ApiEndpoints.eventTypeDetail(id),
        fromJson: (_) => true,
      );
      if (res.isSuccess) {
        _defaultEventTypes.removeAt(idx);
        return Result.success(true);
      }
    } catch (_) {}

    _defaultEventTypes.removeAt(idx);
    return Result.success(true);
  }

  Future<Result<List<EventModel>>> getUpcomingEvents() async {
    try {
      final res = await _apiClient.get<List<EventModel>>(
        ApiEndpoints.events,
        fromJson: (json) {
          final rawList = json as List<dynamic>;
          return rawList.map((e) => EventModel.fromJson(e as Map<String, dynamic>)).toList();
        },
      );
      if (res.isSuccess) {
        return res;
      }
    } catch (_) {}

    return Result.success(defaultSampleEvents);
  }

  static List<EventModel> get defaultSampleEvents {
    final now = DateTime.now();
    return [
      EventModel(
        id: 'evt-01',
        title: 'مسترکلاس بین‌المللی کانسپت آرت و طراحی فضا',
        description: 'بررسی تکنیک‌های نورپردازی دیجیتال، مت پینتینگ و فوتوبشینگ در فتوشاپ و بلندر.',
        type: 'Workshop',
        startDateTimeUtc: now.add(const Duration(days: 5)),
        endDateTimeUtc: now.add(const Duration(days: 5, hours: 4)),
        durationHours: 4.0,
        capacity: 40,
        registeredCount: 32,
        remainingCapacity: 8,
        ticketPriceTomans: 650000,
        instructorNames: 'استاد علیرضا کاظمی (آرت‌دایرکتور انیمیشن)',
        locationDetails: 'سالن همایش‌های آکادمی آکادورا (شعبه مرکزی)',
        status: 'Published',
      ),
      EventModel(
        id: 'evt-02',
        title: 'ورکشاپ عملی ساخت استاپ‌موشن خمیری برای کودکان',
        description: 'کارگاه تعاملی والد و کودک جهت ساخت کاراکتر خمیری و تصویربرداری فریم‌به‌فریم.',
        type: 'Workshop',
        startDateTimeUtc: now.add(const Duration(days: 10)),
        endDateTimeUtc: now.add(const Duration(days: 10, hours: 3)),
        durationHours: 3.0,
        capacity: 15,
        registeredCount: 12,
        remainingCapacity: 3,
        ticketPriceTomans: 400000,
        instructorNames: 'استاد نیلوفر حسینی',
        locationDetails: 'کارگاه خلاقیت و تجسمی (آتلیه ۳)',
        status: 'Published',
      ),
      EventModel(
        id: 'evt-03',
        title: 'کارگاه تخصصی آبرنگ و تکنیک‌های خیس در خیس',
        description: 'آموزش اجرای منظره و پرتره سرعتی با آبرنگ سنتی و مقوای کتان.',
        type: 'Workshop',
        startDateTimeUtc: now.add(const Duration(days: 14)),
        endDateTimeUtc: now.add(const Duration(days: 14, hours: 6)),
        durationHours: 6.0,
        capacity: 20,
        registeredCount: 8,
        remainingCapacity: 12,
        ticketPriceTomans: 550000,
        instructorNames: 'استاد رضا فرهمند',
        locationDetails: 'آتلیه نقاشی و طراحی (شعبه ونک)',
        status: 'Published',
      ),
    ];
  }

  Future<Result<EventModel>> createEvent({
    required String title,
    required String description,
    int? typeInt,
    String? type,
    required DateTime startDateTimeUtc,
    required DateTime endDateTimeUtc,
    required int capacity,
    required int ticketPriceTomans,
    String? instructorNames,
    String? locationDetails,
    String? branchId,
  }) async {
    final effectiveType = type ?? (typeInt == 2 ? 'Seminar' : typeInt == 3 ? 'Exhibition' : typeInt == 4 ? 'Competition' : 'Workshop');
    final payload = {
      'title': title,
      'description': description,
      'type': typeInt ?? effectiveType,
      'typeStr': effectiveType,
      'startDateTimeUtc': startDateTimeUtc.toIso8601String(),
      'endDateTimeUtc': endDateTimeUtc.toIso8601String(),
      'capacity': capacity,
      'ticketPriceTomans': ticketPriceTomans,
      'instructorNames': instructorNames,
      'locationDetails': locationDetails,
      'branchId': branchId,
    };

    final res = await _apiClient.post<EventModel>(
      ApiEndpoints.events,
      data: payload,
      fromJson: (json) {
        if (json is Map<String, dynamic>) {
          return EventModel(
            id: json['id']?.toString() ?? '',
            title: title,
            description: description,
            type: effectiveType,
            startDateTimeUtc: startDateTimeUtc,
            endDateTimeUtc: endDateTimeUtc,
            durationHours: endDateTimeUtc.difference(startDateTimeUtc).inMinutes / 60.0,
            capacity: capacity,
            registeredCount: 0,
            remainingCapacity: capacity,
            ticketPriceTomans: ticketPriceTomans,
            instructorNames: instructorNames ?? 'مدرس آکادمی',
            locationDetails: locationDetails ?? 'آتلیه آکادمی',
            branchId: branchId,
            status: 'Published',
          );
        }
        throw Exception('Invalid JSON response format');
      },
    );

    if (res.isSuccess) {
      return res;
    }

    return Result.failure(AppError(code: 'event.create_error', message: res.error.message));
  }

  Future<Result<bool>> updateEvent({
    required String id,
    required String title,
    required String description,
    int? typeInt,
    String? type,
    required DateTime startDateTimeUtc,
    required DateTime endDateTimeUtc,
    required int capacity,
    required int ticketPriceTomans,
    String? instructorNames,
    String? locationDetails,
    String? branchId,
  }) async {
    final effectiveType = type ?? (typeInt == 2 ? 'Seminar' : typeInt == 3 ? 'Exhibition' : typeInt == 4 ? 'Competition' : 'Workshop');
    final payload = {
      'title': title,
      'description': description,
      'type': typeInt ?? effectiveType,
      'typeStr': effectiveType,
      'startDateTimeUtc': startDateTimeUtc.toIso8601String(),
      'endDateTimeUtc': endDateTimeUtc.toIso8601String(),
      'capacity': capacity,
      'ticketPriceTomans': ticketPriceTomans,
      'instructorNames': instructorNames,
      'locationDetails': locationDetails,
      'branchId': branchId,
    };

    final res = await _apiClient.put<bool>(
      ApiEndpoints.eventDetail(id),
      data: payload,
      fromJson: (_) => true,
    );

    if (res.isSuccess) {
      return Result.success(true);
    }
    return Result.failure(AppError(code: 'event.update_error', message: res.error.message));
  }

  Future<Result<bool>> deleteEvent(String id) async {
    final res = await _apiClient.delete<bool>(
      ApiEndpoints.eventDetail(id),
      fromJson: (_) => true,
    );

    if (res.isSuccess) {
      return Result.success(true);
    }
    return Result.failure(AppError(code: 'event.delete_error', message: res.error.message));
  }

  static final List<EventTicketModel> _allTickets = [
    EventTicketModel(
      ticketId: 'tkt-901',
      eventId: 'evt-01',
      eventTitle: 'مسترکلاس بین‌المللی کانسپت آرت و طراحی فضا',
      attendeeName: 'آوا کاظمی',
      phoneNumber: '۰۹۱۲۱۱۱۰۰۰۱',
      seatsCount: 1,
      paidAmountTomans: 650000,
      ticketQrCode: 'ACAD-EVT-01-AVA-KAZEMI-901',
      status: 'valid',
      jalaliDate: 'جمعه ۲۳ شهریور • ساعت ۱۵:۰۰',
      venue: 'سالن همایش‌های مرکزی — صندلی B-12',
      bookedAtJalali: '۱۴۰۵/۰۲/۰۱',
    ),
    EventTicketModel(
      ticketId: 'tkt-902',
      eventId: 'evt-01',
      eventTitle: 'مسترکلاس بین‌المللی کانسپت آرت و طراحی فضا',
      attendeeName: 'سهراب مرادی',
      phoneNumber: '۰۹۱۹۴۴۴۵۵۶۶',
      seatsCount: 2,
      paidAmountTomans: 1300000,
      ticketQrCode: 'ACAD-EVT-01-SOHRAB-902',
      status: 'valid',
      jalaliDate: 'جمعه ۲۳ شهریور • ساعت ۱۵:۰۰',
      venue: 'سالن همایش‌های مرکزی — صندلی A-04, A-05',
      bookedAtJalali: '۱۴۰۵/۰۲/۰۲',
    ),
    EventTicketModel(
      ticketId: 'tkt-903',
      eventId: 'evt-01',
      eventTitle: 'مسترکلاس بین‌المللی کانسپت آرت و طراحی فضا',
      attendeeName: 'فاطمه احمدی',
      phoneNumber: '۰۹۳۵۱۲۳۴۵۶۷',
      seatsCount: 1,
      paidAmountTomans: 650000,
      ticketQrCode: 'ACAD-EVT-01-FATEME-903',
      status: 'checked_in',
      jalaliDate: 'جمعه ۲۳ شهریور • ساعت ۱۵:۰۰',
      venue: 'سالن همایش‌های مرکزی — صندلی C-10',
      bookedAtJalali: '۱۴۰۵/۰۲/۰۳',
    ),
    EventTicketModel(
      ticketId: 'tkt-904',
      eventId: 'evt-02',
      eventTitle: 'ورکشاپ عملی ساخت استاپ‌موشن خمیری برای کودکان',
      attendeeName: 'امیرعلی کاظمی',
      phoneNumber: '۰۹۱۲۱۱۱۰۰۰۱',
      seatsCount: 1,
      paidAmountTomans: 400000,
      ticketQrCode: 'ACAD-EVT-02-AMIR-904',
      status: 'valid',
      jalaliDate: 'سه‌شنبه ۱۵ مهر • ساعت ۱۶:۰۰',
      venue: 'کارگاه خلاقیت و تجسمی (آتلیه ۳)',
      bookedAtJalali: '۱۴۰۵/۰۲/۰۴',
    ),
    EventTicketModel(
      ticketId: 'tkt-905',
      eventId: 'evt-02',
      eventTitle: 'ورکشاپ عملی ساخت استاپ‌موشن خمیری برای کودکان',
      attendeeName: 'پارسا رضایی',
      phoneNumber: '۰۹۱۲۷۷۷۸۸۹۹',
      seatsCount: 1,
      paidAmountTomans: 400000,
      ticketQrCode: 'ACAD-EVT-02-PARSA-905',
      status: 'valid',
      jalaliDate: 'سه‌شنبه ۱۵ مهر • ساعت ۱۶:۰۰',
      venue: 'کارگاه خلاقیت و تجسمی (آتلیه ۳)',
      bookedAtJalali: '۱۴۰۵/۰۲/۰۵',
    ),
  ];

  Future<Result<List<EventTicketModel>>> getMyTickets() async {
    final myTickets = _allTickets.where((t) => t.ticketId == 'tkt-901' || t.attendeeName == 'آوا کاظمی').toList();
    return Result.success(List.unmodifiable(myTickets));
  }

  Future<Result<List<EventTicketModel>>> getEventAttendees(String eventId) async {
    final filtered = _allTickets.where((t) => t.eventId == eventId).toList();
    return Result.success(filtered);
  }

  Future<Result<List<EventTicketModel>>> getAllAttendeesReport() async {
    return Result.success(List.unmodifiable(_allTickets));
  }

  Future<Result<EventTicketModel>> bookTicket({
    required String eventId,
    required String eventTitle,
    required String attendeeName,
    String? phoneNumber,
    required int seatsCount,
    int? paidAmountTomans,
    required String jalaliDate,
    required String venue,
  }) async {
    final ticketId = 'tkt-${DateTime.now().millisecondsSinceEpoch}';
    final nowJalali = JalaliUtils.toPersianDigits(JalaliUtils.formatJalali(DateTime.now()));
    final newTicket = EventTicketModel(
      ticketId: ticketId,
      eventId: eventId,
      eventTitle: eventTitle,
      attendeeName: attendeeName,
      phoneNumber: phoneNumber ?? '۰۹۱۲۱۱۱۰۰۰۱',
      seatsCount: seatsCount,
      paidAmountTomans: paidAmountTomans ?? 0,
      ticketQrCode: 'ACAD-$eventId-$ticketId',
      status: 'valid',
      jalaliDate: jalaliDate,
      venue: venue,
      bookedAtJalali: nowJalali,
    );
    _allTickets.insert(0, newTicket);
    return Result.success(newTicket);
  }

  Future<Result<bool>> checkinTicket(String ticketId) async {
    final idx = _allTickets.indexWhere((t) => t.ticketId == ticketId);
    if (idx != -1) {
      _allTickets[idx] = _allTickets[idx].copyWith(status: 'checked_in');
    }
    return Result.success(true);
  }

  Future<Result<bool>> checkinTicketByQr(String qrCode) async {
    final idx = _allTickets.indexWhere((t) => t.ticketQrCode == qrCode);
    if (idx != -1) {
      _allTickets[idx] = _allTickets[idx].copyWith(status: 'checked_in');
    }
    return Result.success(true);
  }
}
