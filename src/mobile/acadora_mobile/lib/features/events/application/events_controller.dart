import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../data/events_repository.dart';
import '../../../core/result.dart';

class EventsState {
  final List<EventModel> events;
  final String selectedCategory;
  final List<EventTicketModel> myTickets;
  final bool isBooking;
  final bool isBookingSuccess;
  final EventTicketModel? lastBookedTicket;
  final String? errorMessage;

  const EventsState({
    this.events = const [],
    this.selectedCategory = 'همه',
    this.myTickets = const [],
    this.isBooking = false,
    this.isBookingSuccess = false,
    this.lastBookedTicket,
    this.errorMessage,
  });

  EventsState copyWith({
    List<EventModel>? events,
    String? selectedCategory,
    List<EventTicketModel>? myTickets,
    bool? isBooking,
    bool? isBookingSuccess,
    EventTicketModel? lastBookedTicket,
    String? errorMessage,
  }) {
    return EventsState(
      events: events ?? this.events,
      selectedCategory: selectedCategory ?? this.selectedCategory,
      myTickets: myTickets ?? this.myTickets,
      isBooking: isBooking ?? this.isBooking,
      isBookingSuccess: isBookingSuccess ?? this.isBookingSuccess,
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

  EventsController(this._repository) : super(const EventsState()) {
    loadEvents();
    loadMyTickets();
  }

  Future<void> loadEvents() async {
    final result = await _repository.getUpcomingEvents();
    if (result.isSuccess) {
      state = state.copyWith(events: result.value);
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

  Future<Result<EventTicketModel>> bookTicket({
    required String eventId,
    required String attendeeName,
    required int seatsCount,
  }) async {
    final event = state.events.firstWhere((e) => e.eventId == eventId);
    state = state.copyWith(isBooking: true);

    final result = await _repository.bookTicket(
      eventId: eventId,
      eventTitle: event.title,
      attendeeName: attendeeName,
      seatsCount: seatsCount,
      jalaliDate: event.jalaliDate,
      venue: event.location,
    );

    if (result.isSuccess) {
      final ticket = result.value;
      final updatedEvents = state.events.map((e) {
        if (e.eventId == eventId) {
          return e.copyWith(capacityRemaining: e.capacityRemaining - seatsCount);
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
}
