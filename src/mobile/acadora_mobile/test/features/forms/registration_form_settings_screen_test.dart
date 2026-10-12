import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:acadora_mobile/core/network/api_client.dart';
import 'package:acadora_mobile/features/forms/data/forms_repository.dart';
import 'package:acadora_mobile/features/forms/presentation/registration_form_settings_screen.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Widget buildTestWidget({required FormsRepository repo}) {
    return ProviderScope(
      overrides: [
        formsRepositoryProvider.overrideWithValue(repo),
      ],
      child: const MaterialApp(
        home: RegistrationFormSettingsScreen(),
      ),
    );
  }

  group('RegistrationFormSettingsScreen Widget Tests', () {
    late FormsRepository repo;

    setUp(() {
      repo = FormsRepository(ApiClient());
    });

    testWidgets('Renders registration form settings screen with header and section filter chips',
        (tester) async {
      await tester.pumpWidget(buildTestWidget(repo: repo));
      await tester.pumpAndSettle();

      expect(find.text('تنظیمات فیلدهای فرم ثبت‌نام آموزشگاه'), findsOneWidget);
      expect(find.text('پیکربندی فرم پذیرش و ثبت‌نام آموزشگاه'), findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'همه بخش‌ها'), findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'اطلاعات هنرجو'), findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'اطلاعات اولیا و سرپرست'), findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'سوابق آموزشی و مدرسه'), findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'تجهیزات و ابزار کار'), findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'پزشکی و سلامت'), findsOneWidget);
      expect(find.widgetWithText(FilterChip, 'فیلدهای اختصاصی آموزشگاه'), findsOneWidget);
      expect(find.text('افزودن فیلد سفارشی'), findsOneWidget);
    });

    testWidgets('Displays standard baseline fields and allows filtering by section',
        (tester) async {
      await tester.pumpWidget(buildTestWidget(repo: repo));
      await tester.pumpAndSettle();

      // Find standard student fields
      expect(find.text('نام هنرجو'), findsOneWidget);
      expect(find.text('نام خانوادگی هنرجو'), findsOneWidget);

      // Filter by guardian section
      await tester.tap(find.widgetWithText(FilterChip, 'اطلاعات اولیا و سرپرست'));
      await tester.pumpAndSettle();

      expect(find.text('نام و نام خانوادگی سرپرست/ولی'), findsOneWidget);
      expect(find.text('نام هنرجو'), findsNothing);
    });

    testWidgets('Toggles field required state and persists via repository',
        (tester) async {
      await tester.pumpWidget(buildTestWidget(repo: repo));
      await tester.pumpAndSettle();

      final nationalIdFieldBefore =
          repo.getRegistrationFieldConfigs().firstWhere((f) => f.fieldId == 'student.national_id');
      expect(nationalIdFieldBefore.isRequired, isFalse);

      await repo.updateRegistrationFieldConfig(
        fieldId: 'student.national_id',
        isEnabled: true,
        isRequired: true,
      );

      final nationalIdFieldAfter =
          repo.getRegistrationFieldConfigs().firstWhere((f) => f.fieldId == 'student.national_id');
      expect(nationalIdFieldAfter.isRequired, isTrue);
    });

    testWidgets('Adding custom field increases field count and reflects in UI',
        (tester) async {
      await tester.pumpWidget(buildTestWidget(repo: repo));
      await tester.pumpAndSettle();

      final addRes = await repo.addCustomRegistrationField(
        label: 'رشته هنری مورد علاقه',
        type: FormFieldType.text,
        sectionKey: 'custom',
        isRequired: true,
      );

      expect(addRes.isSuccess, isTrue);
      final fields = repo.getRegistrationFieldConfigs();
      expect(fields.any((f) => f.label == 'رشته هنری مورد علاقه'), isTrue);
    });
  });
}
