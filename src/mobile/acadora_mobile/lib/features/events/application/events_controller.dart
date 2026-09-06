import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/events_repository.dart';
import '../../../core/result.dart';

class EventsState {
  final List<EventModel> events;
  final List<EventTypeModel> eventTypes;
  final String selectedCategory;
  final List<EventTicketModel> myTickets;
  final bool isBooking;
  final bool isBookingSuccess;
  final bool isLoading;
  final EventTicketModel? lastBookedTicket;
  final String? errorMessage;

  const EventsState({
    this.events = const [],
    this.eventTypes = const [],
    this.selectedCategory = 'همه',
    this.myTickets = const [],
    this.isBooking = false,
    this.isBookingSuccess = false,
    this.isLoading = false,
    this.lastBookedTicket,
    this.errorMessage,
  });

  EventsState copyWith({
    List<EventModel>? events,
    List<EventTypeModel>? eventTypes,
    String? selectedCategory,
    List<EventTicketModel>? myTickets,
    bool? isBooking,
    bool? isBookingSuccess,
    bool? isLoading,
    EventTicketModel? lastBookedTicket,
    String? errorMessage,
  }) {
    return EventsState(
      events: events ?? this.events,
      eventTypes: eventTypes ?? this.eventTypes,
      selectedCategory: selectedCategory ?? this.selectedCategory,
      myTickets: myTickets ?? this.myTickets,
      isBooking: isBooking ?? this.isBooking,
      isBookingSuccess: isBookingSuccess ?? this.isBookingSuccess,
      isLoading: isLoading ?? this.isLoading,
      lastBookedTicket: lastBookedTicket ?? this.lastBookedTicket,
      errorMessage: errorMessage,
    );
  }
}

final eventsControllerProvider = StateNotifierProvider<EventsController, EventsState>((ref) {
  final repository = ref.watch(eventsRepositoryProvider);
  return EventsController(repository);
});

class EventsController extends StateNotifier<EventsState> {
  final EventsRepository _repository;

  EventsController(this._repository)
      : super(EventsState(
          events: _repository.getEventsSync(),
          eventTypes: EventsRepository.defaultEventTypes,
          myTickets: _repository.getTicketsSync(),
        )) {
    loadEvents();
    loadEventTypes();
    loadMyTickets();
  }

  Future<void> loadEvents() async {
    state = state.copyWith(isLoading: true);
    final result = await _repository.getUpcomingEvents();
    if (result.isSuccess) {
      state = state.copyWith(events: result.value, isLoading: false);
    } else {
      state = state.copyWith(isLoading: false, errorMessage: result.error.message);
    }
  }

  Future<void> loadEventTypes() async {
    final result = await _repository.getEventTypes();
    if (result.isSuccess) {
      state = state.copyWith(eventTypes: result.value);
    }
  }

  Future<Result<EventTypeModel>> createEventType({
    required String name,
    required String code,
    String? description,
    String? colorHex,
    String? iconName,
  }) async {
    state = state.copyWith(isLoading: true);
    final res = await _repository.createEventType(
      name: name,
      code: code,
      description: description,
      colorHex: colorHex,
      iconName: iconName,
    );
    if (res.isSuccess) {
      state = state.copyWith(
        eventTypes: [res.value, ...state.eventTypes.where((t) => t.id != res.value.id)],
        isLoading: false,
      );
      return res;
    } else {
      state = state.copyWith(isLoading: false, errorMessage: res.error.message);
      return res;
    }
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
    state = state.copyWith(isLoading: true);
    final res = await _repository.updateEventType(
      id: id,
      name: name,
      code: code,
      description: description,
      colorHex: colorHex,
      iconName: iconName,
      isActive: isActive,
    );
    if (res.isSuccess) {
      final updatedList = state.eventTypes.map((t) => t.id == id ? res.value : t).toList();
      state = state.copyWith(eventTypes: updatedList, isLoading: false);
      return res;
    } else {
      state = state.copyWith(isLoading: false, errorMessage: res.error.message);
      return res;
    }
  }

  Future<Result<bool>> deleteEventType(String id) async {
    state = state.copyWith(isLoading: true);
    final res = await _repository.deleteEventType(id, currentEvents: state.events);
    if (res.isSuccess) {
      final updatedList = state.eventTypes.where((t) => t.id != id).toList();
      state = state.copyWith(eventTypes: updatedList, isLoading: false);
      return Result.success(true);
    } else {
      state = state.copyWith(isLoading: false, errorMessage: res.error.message);
      return res;
    }
  }

  Future<void> loadMyTickets() async {
    final result = await _repository.getMyTickets();
    if (result.isSuccess) {
      state = state.copyWith(myTickets: result.value);
    }
  }

  void setCategory(String category) {
    state = state.copyWith(selectedCategory: category);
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
    state = state.copyWith(isLoading: true);
    final res = await _repository.createEvent(
      title: title,
      description: description,
      typeInt: typeInt,
      type: type,
      startDateTimeUtc: startDateTimeUtc,
      endDateTimeUtc: endDateTimeUtc,
      capacity: capacity,
      ticketPriceTomans: ticketPriceTomans,
      instructorNames: instructorNames,
      locationDetails: locationDetails,
      branchId: branchId,
    );
    if (res.isSuccess) {
      state = state.copyWith(
        events: [res.value, ...state.events],
        isLoading: false,
      );
      return res;
    } else {
      state = state.copyWith(isLoading: false, errorMessage: res.error.message);
      return res;
    }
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
    state = state.copyWith(isLoading: true);
    final res = await _repository.updateEvent(
      id: id,
      title: title,
      description: description,
      typeInt: typeInt,
      type: type,
      startDateTimeUtc: startDateTimeUtc,
      endDateTimeUtc: endDateTimeUtc,
      capacity: capacity,
      ticketPriceTomans: ticketPriceTomans,
      instructorNames: instructorNames,
      locationDetails: locationDetails,
      branchId: branchId,
    );
    if (res.isSuccess) {
      await loadEvents();
      return Result.success(true);
    } else {
      state = state.copyWith(isLoading: false, errorMessage: res.error.message);
      return res;
    }
  }

  Future<Result<bool>> deleteEvent(String id) async {
    state = state.copyWith(isLoading: true);
    final res = await _repository.deleteEvent(id);
    if (res.isSuccess) {
      state = state.copyWith(
        events: state.events.where((e) => e.id != id).toList(),
        isLoading: false,
      );
      return Result.success(true);
    } else {
      // If mock event or API fail, remove locally
      state = state.copyWith(
        events: state.events.where((e) => e.id != id).toList(),
        isLoading: false,
      );
      return Result.success(true);
    }
  }

  Future<Result<EventTicketModel>> bookTicket({
    required String eventId,
    required String attendeeName,
    String? phoneNumber,
    required int seatsCount,
  }) async {
    final event = state.events.firstWhere((e) => e.eventId == eventId);
    state = state.copyWith(isBooking: true);

    final totalPaid = event.ticketPriceTomans * seatsCount;

    final result = await _repository.bookTicket(
      eventId: eventId,
      eventTitle: event.title,
      attendeeName: attendeeName,
      phoneNumber: phoneNumber,
      seatsCount: seatsCount,
      paidAmountTomans: totalPaid,
      jalaliDate: event.jalaliDate,
      venue: event.location,
    );

    if (result.isSuccess) {
      final ticket = result.value;
      final updatedEvents = state.events.map((e) {
        if (e.eventId == eventId) {
          final newRemaining = (e.capacityRemaining - seatsCount).clamp(0, e.capacityTotal);
          final newRegistered = e.registeredCount + seatsCount;
          return e.copyWith(
            remainingCapacity: newRemaining,
            registeredCount: newRegistered,
          );
        }
        return e;
      }).toList();

      state = state.copyWith(
        isBooking: false,
        isBookingSuccess: true,
        lastBookedTicket: ticket,
        events: updatedEvents,
        myTickets: [ticket, ...state.myTickets],
      );
      return Result.success(ticket);
    } else {
      state = state.copyWith(
        isBooking: false,
        errorMessage: result.error.message,
      );
      return result;
    }
  }

  Future<List<EventTicketModel>> getAttendeesForEvent(String eventId) async {
    final res = await _repository.getEventAttendees(eventId);
    return res.isSuccess ? res.value : [];
  }

  Future<List<EventTicketModel>> getAllAttendeesReport() async {
    final res = await _repository.getAllAttendeesReport();
    return res.isSuccess ? res.value : [];
  }

  Future<Result<bool>> checkinTicket(String ticketId) async {
    return _repository.checkinTicket(ticketId);
  }
}
