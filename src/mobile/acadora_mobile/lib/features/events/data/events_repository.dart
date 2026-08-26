import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';

final eventsRepositoryProvider = Provider<EventsRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return EventsRepository(apiClient);
});

class EventModel {
  final String eventId;
  final String title;
  final String instructorName;
  final String category; // 'مسترکلاس', 'ورکشاپ یک‌روزه', 'کودک و خلاقیت', 'همایش'
  final String jalaliDate;
  final String location;
  final int priceTomans;
  final int capacityTotal;
  final int capacityRemaining;
  final String description;

  EventModel({
    required this.eventId,
    required this.title,
    required this.instructorName,
    required this.category,
    required this.jalaliDate,
    required this.location,
    required this.priceTomans,
    required this.capacityTotal,
    required this.capacityRemaining,
    required this.description,
  });

  EventModel copyWith({
    int? capacityRemaining,
  }) {
    return EventModel(
      eventId: eventId,
      title: title,
      instructorName: instructorName,
      category: category,
      jalaliDate: jalaliDate,
      location: location,
      priceTomans: priceTomans,
      capacityTotal: capacityTotal,
      capacityRemaining: capacityRemaining ?? this.capacityRemaining,
      description: description,
    );
  }
}

class EventTicketModel {
  final String ticketId;
  final String eventId;
  final String eventTitle;
  final String attendeeName;
  final int seatsCount;
  final String ticketQrCode;
  final String status; // 'valid', 'checked_in', 'cancelled'
  final String jalaliDate;
  final String venue;

  EventTicketModel({
    required this.ticketId,
    required this.eventId,
    required this.eventTitle,
    required this.attendeeName,
    required this.seatsCount,
    required this.ticketQrCode,
    required this.status,
    required this.jalaliDate,
    required this.venue,
  });

  EventTicketModel copyWith({
    String? status,
  }) {
    return EventTicketModel(
      ticketId: ticketId,
      eventId: eventId,
      eventTitle: eventTitle,
      attendeeName: attendeeName,
      seatsCount: seatsCount,
      ticketQrCode: ticketQrCode,
      status: status ?? this.status,
      jalaliDate: jalaliDate,
      venue: venue,
    );
  }
}

class EventsRepository {
  final ApiClient _apiClient;

  EventsRepository(this._apiClient);

  Future<Result<List<EventModel>>> getUpcomingEvents() async {
    return Result.success([
      EventModel(
        eventId: 'evt-01',
        title: 'مسترکلاس بین‌المللی کانسپت آرت و طراحی فضا',
        instructorName: 'استاد علیرضا کاظمی (آرت‌دایرکتور انیمیشن)',
        category: 'مسترکلاس',
        jalaliDate: 'جمعه ۲۳ شهریور • ساعت ۱۵:۰۰ الی ۱۹:۰۰',
        location: 'سالن همایش‌های آکادمی آکادورا (شعبه مرکزی)',
        priceTomans: 650000,
        capacityTotal: 40,
        capacityRemaining: 8,
        description: 'بررسی تکنیک‌های نورپردازی دیجیتال، مت پینتینگ و فوتوبشینگ در فتوشاپ و بلندر.',
      ),
      EventModel(
        eventId: 'evt-02',
        title: 'ورکشاپ عملی ساخت استاپ‌موشن خمیری برای کودکان',
        instructorName: 'استاد نیلوفر حسینی',
        category: 'کودک و خلاقیت',
        jalaliDate: 'پنج‌شنبه ۲۹ شهریور • ساعت ۱۰:۰۰ الی ۱۳:۰۰',
        location: 'کارگاه خلاقیت و تجسمی (آتلیه ۳)',
        priceTomans: 400000,
        capacityTotal: 15,
        capacityRemaining: 3,
        description: 'کارگاه تعاملی والد و کودک جهت ساخت کاراکتر خمیری و تصویربرداری فریم‌به‌فریم.',
      ),
      EventModel(
        eventId: 'evt-03',
        title: 'کارگاه تخصصی آبرنگ و تکنیک‌های خیس در خیس',
        instructorName: 'استاد رضا فرهمند',
        category: 'ورکشاپ یک‌روزه',
        jalaliDate: 'جمعه ۶ مهر • ساعت ۱۰:۰۰ الی ۱۶:۰۰',
        location: 'آتلیه نقاشی و طراحی (شعبه ونک)',
        priceTomans: 550000,
        capacityTotal: 20,
        capacityRemaining: 12,
        description: 'آموزش اجرای منظره و پرتره سرعتی با آبرنگ سنتی و مقوای کتان.',
      ),
    ]);
  }

  Future<Result<List<EventTicketModel>>> getMyTickets() async {
    return Result.success([
      EventTicketModel(
        ticketId: 'tkt-901',
        eventId: 'evt-01',
        eventTitle: 'مسترکلاس بین‌المللی کانسپت آرت و طراحی فضا',
        attendeeName: 'آوا کاظمی',
        seatsCount: 1,
        ticketQrCode: 'ACAD-EVT-01-AVA-KAZEMI-901',
        status: 'valid',
        jalaliDate: 'جمعه ۲۳ شهریور • ساعت ۱۵:۰۰',
        venue: 'سالن همایش‌های مرکزی — صندلی B-12',
      ),
    ]);
  }

  Future<Result<EventTicketModel>> bookTicket({
    required String eventId,
    required String eventTitle,
    required String attendeeName,
    required int seatsCount,
    required String jalaliDate,
    required String venue,
  }) async {
    final ticketId = 'tkt-${DateTime.now().millisecondsSinceEpoch}';
    final newTicket = EventTicketModel(
      ticketId: ticketId,
      eventId: eventId,
      eventTitle: eventTitle,
      attendeeName: attendeeName,
      seatsCount: seatsCount,
      ticketQrCode: 'ACAD-$eventId-$ticketId',
      status: 'valid',
      jalaliDate: jalaliDate,
      venue: venue,
    );

    return Result.success(newTicket);
  }

  Future<Result<bool>> checkinTicketByQr(String qrCode) async {
    return Result.success(true);
  }
}
