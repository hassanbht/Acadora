import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/features/events/presentation/event_types_management_screen.dart';
import 'package:acadora_mobile/features/events/presentation/events_management_screen.dart';
import 'package:acadora_mobile/features/events/application/events_controller.dart';
import 'package:acadora_mobile/features/events/data/events_repository.dart';
import 'package:acadora_mobile/core/network/api_client.dart';
import 'package:acadora_mobile/features/auth/application/auth_controller.dart';
import 'package:acadora_mobile/features/auth/data/auth_repository.dart';
import 'package:acadora_mobile/core/database/local_database.dart';
import 'package:acadora_mobile/core/result.dart';

class _MockStaffAuthController extends AuthController {
  _MockStaffAuthController() : super(AuthRepository(ApiClient(), LocalAppDatabase())) {
    state = const AuthState(activeExperience: 'staff');
  }
}

class _MockEventsRepository extends EventsRepository {
  _MockEventsRepository() : super(ApiClient());

  final List<EventTypeModel> _mockTypes = [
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
  ];

  @override
  Future<Result<List<EventTypeModel>>> getEventTypes() async {
    return Result.success(List.from(_mockTypes));
  }

  @override
  Future<Result<List<EventModel>>> getUpcomingEvents() async {
    return Result.success(EventsRepository.defaultSampleEvents);
  }

  @override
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
    if (_mockTypes.any((t) => t.code == cleanCode || t.name == cleanName)) {
      return Result.failure(const AppError(code: 'event_type.duplicate', message: 'نوع رویدادی با این نام یا کد قبلاً تعریف شده است'));
    }

    final newType = EventTypeModel(
      id: 'evt-typ-${DateTime.now().millisecondsSinceEpoch}',
      name: cleanName,
      code: cleanCode,
      description: description?.trim(),
      colorHex: colorHex ?? '#0D9488',
      iconName: iconName ?? 'school',
    );
    _mockTypes.insert(0, newType);
    return Result.success(newType);
  }

  @override
  Future<Result<EventTypeModel>> updateEventType({
    required String id,
    required String name,
    required String code,
    String? description,
    String? colorHex,
    String? iconName,
    bool? isActive,
  }) async {
    final idx = _mockTypes.indexWhere((t) => t.id == id);
    if (idx == -1) return Result.failure(const AppError(code: 'event_type.not_found', message: 'یافت نشد'));
    final updated = _mockTypes[idx].copyWith(
      name: name.trim(),
      code: code.trim(),
      description: description?.trim(),
      colorHex: colorHex ?? _mockTypes[idx].colorHex,
      iconName: iconName ?? _mockTypes[idx].iconName,
      isActive: isActive ?? _mockTypes[idx].isActive,
    );
    _mockTypes[idx] = updated;
    return Result.success(updated);
  }

  @override
  Future<Result<bool>> deleteEventType(String id, {List<EventModel>? currentEvents}) async {
    final idx = _mockTypes.indexWhere((t) => t.id == id);
    if (idx == -1) return Result.failure(const AppError(code: 'event_type.not_found', message: 'یافت نشد'));
    if (id == 'evt-typ-01') {
      return Result.failure(const AppError(code: 'event_type.in_use', message: 'رویداد فعال دارد'));
    }
    _mockTypes.removeAt(idx);
    return Result.success(true);
  }
}

void main() {
  group('Event Types Definition, Editing, Deletion & Integration Tests', () {
    test('EventsRepository CRUD on Event Types with Invariant & Validation', () async {
      final repo = _MockEventsRepository();

      // 1. Get initial types
      final initialRes = await repo.getEventTypes();
      expect(initialRes.isSuccess, true);
      final initialCount = initialRes.value.length;
      expect(initialCount, greaterThan(0));

      // 2. Create new event type
      final createRes = await repo.createEventType(
        name: 'اردوی عکاسی و طبیعت',
        code: 'photo_nature_tour',
        description: 'کارگاه عکاسی پرتره و لندسکیپ در فضای باز',
        colorHex: '#059669',
        iconName: 'camera_alt',
      );
      expect(createRes.isSuccess, true);
      expect(createRes.value.name, 'اردوی عکاسی و طبیعت');
      expect(createRes.value.code, 'photo_nature_tour');

      // 3. Duplicate name/code rejection
      final duplicateRes = await repo.createEventType(
        name: 'اردوی عکاسی و طبیعت',
        code: 'photo_nature_tour',
      );
      expect(duplicateRes.isSuccess, false);
      expect(duplicateRes.error.code, 'event_type.duplicate');

      // 4. Update event type
      final updateRes = await repo.updateEventType(
        id: createRes.value.id,
        name: 'اردوی تخصصی عکاسی شب و نجوم',
        code: 'astrophoto_tour',
        description: 'کارگاه عکاسی آسمان شب با تلسکوپ',
        colorHex: '#4F46E5',
        iconName: 'camera_alt',
      );
      expect(updateRes.isSuccess, true);
      expect(updateRes.value.name, 'اردوی تخصصی عکاسی شب و نجوم');
      expect(updateRes.value.code, 'astrophoto_tour');

      // 5. Delete newly created type (no events using it)
      final deleteRes = await repo.deleteEventType(createRes.value.id);
      expect(deleteRes.isSuccess, true);

      // 6. Attempt deleting in-use type should fail
      final deleteInUse = await repo.deleteEventType('evt-typ-01');
      expect(deleteInUse.isSuccess, false);
      expect(deleteInUse.error.code, 'event_type.in_use');
    });

    test('EventsController state updates reactively when event types are mutated', () async {
      final repo = _MockEventsRepository();
      final controller = EventsController(repo);

      await controller.loadEventTypes();
      final beforeCount = controller.state.eventTypes.length;

      final addRes = await controller.createEventType(
        name: 'ماراتن انیمیشن ۴۸ ساعته',
        code: 'anim_hackathon',
        colorHex: '#D97706',
        iconName: 'emoji_events',
      );
      expect(addRes.isSuccess, true);
      expect(controller.state.eventTypes.length, beforeCount + 1);
      expect(controller.state.eventTypes.any((t) => t.code == 'anim_hackathon'), true);

      final editRes = await controller.updateEventType(
        id: addRes.value.id,
        name: 'ماراتن انیمیشن ۴۸ ساعته (بین‌المللی)',
        code: 'anim_hackathon_intl',
      );
      expect(editRes.isSuccess, true);
      expect(controller.state.eventTypes.any((t) => t.name == 'ماراتن انیمیشن ۴۸ ساعته (بین‌المللی)'), true);

      final delRes = await controller.deleteEventType(addRes.value.id);
      expect(delRes.isSuccess, true);
      expect(controller.state.eventTypes.any((t) => t.id == addRes.value.id), false);
    });

    testWidgets('EventTypesManagementScreen renders types list and creates new type via dialog', (tester) async {
      final mockRepo = _MockEventsRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            eventsRepositoryProvider.overrideWithValue(mockRepo),
            authControllerProvider.overrideWith(
              (ref) => _MockStaffAuthController(),
            ),
          ],
          child: const MaterialApp(
            home: EventTypesManagementScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      // Screen Header & Stats
      expect(find.text('تعریف و مدیریت انواع رویداد'), findsOneWidget);
      expect(find.textContaining('مجموع انواع رویداد:'), findsOneWidget);
      expect(find.text('ورکشاپ آموزشی'), findsWidgets);

      // Open Create Dialog
      await tester.tap(find.byType(FloatingActionButton));
      await tester.pumpAndSettle();

      expect(find.text('تعریف نوع رویداد جدید'), findsWidgets);
      expect(find.text('نام نوع رویداد (فارسی) *'), findsOneWidget);
      expect(find.text('شناسه لاتین / کد یکتا *'), findsOneWidget);

      // Fill in dialog form
      await tester.enterText(find.widgetWithText(TextField, 'نام نوع رویداد (فارسی) *'), 'کارگاه ویژه سفالگری');
      await tester.enterText(find.widgetWithText(TextField, 'شناسه لاتین / کد یکتا *'), 'pottery_workshop');
      await tester.pumpAndSettle();

      // Tap Submit
      await tester.tap(find.text('ایجاد نوع رویداد'));
      await tester.pumpAndSettle();

      expect(find.text('کارگاه ویژه سفالگری'), findsWidgets);
    });

    testWidgets('EventsManagementScreen displays dynamic category chips and navigates to EventTypesManagementScreen', (tester) async {
      final mockRepo = _MockEventsRepository();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            eventsRepositoryProvider.overrideWithValue(mockRepo),
            authControllerProvider.overrideWith(
              (ref) => _MockStaffAuthController(),
            ),
          ],
          child: const MaterialApp(
            home: EventsManagementScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('مدیریت رویدادها و کارگاه‌ها'), findsOneWidget);
      expect(find.byTooltip('تعریف و مدیریت انواع رویداد'), findsOneWidget);
      expect(find.text('همه'), findsOneWidget);
      expect(find.text('ورکشاپ آموزشی'), findsWidgets);

      // Tap on Event Types button
      await tester.tap(find.byTooltip('تعریف و مدیریت انواع رویداد'));
      await tester.pumpAndSettle();

      expect(find.text('تعریف و مدیریت انواع رویداد'), findsOneWidget);
    });
  });
}
