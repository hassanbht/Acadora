import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/features/branding/presentation/academy_branding_screen.dart';
import 'package:acadora_mobile/features/branding/presentation/widgets/color_palette_picker.dart';
import 'package:acadora_mobile/features/branding/application/branding_controller.dart';
import 'package:acadora_mobile/features/branding/data/branding_repository.dart';
import 'package:acadora_mobile/core/network/api_client.dart';

void main() {
  group('App Phase 17 — Whitelabel Branding & Custom Domain Tests', () {
    testWidgets('AcademyBrandingScreen renders live preview and color presets',
        (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: AcademyBrandingScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('تنظیمات وایت‌لیبل، هویت بصری و دامنه اختصاصی'),
          findsOneWidget);
      expect(find.text('انتخاب پالت رنگ سازمانی آموزشگاه (Theme Presets)'),
          findsOneWidget);
      expect(find.text('فیروزه‌ای '), findsOneWidget);
      expect(find.text('لاجوردی سلطنتی'), findsOneWidget);
      expect(find.text('ذخیره و اعمال تنظیمات برندینگ'), findsOneWidget);
    });

    testWidgets('ColorPalettePicker triggers preset selection callback',
        (tester) async {
      tester.view.physicalSize = const Size(1200, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);

      String? selectedHex;

      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              body: ColorPalettePicker(
                selectedHex: '#0D9488',
                onSelectPreset: (preset) {
                  selectedHex = preset.primaryHex;
                },
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('سبز زمردی'), findsOneWidget);

      await tester.ensureVisible(find.text('سبز زمردی'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('سبز زمردی'));
      await tester.pumpAndSettle();

      expect(selectedHex, '#059669');
    });

    test('BrandingController updates academy brand and verifies domain',
        () async {
      final client = ApiClient();
      final repository = BrandingRepository(client);
      final controller = BrandingController(repository);

      await controller.loadBranding();

      expect(controller.state.branding!.customSubdomain, isNotEmpty);

      final saveResult = await controller.saveBranding(
        academyNamePersian: 'آموزشگاه هنرهای معاصر کمال‌الملک',
        academyNameEnglish: 'Kamalolmolk Art Academy',
        customDomain: 'portal.kamalolmolk.ir',
        receiptWatermarkText: 'آموزشگاه آزاد هنری کمال‌الملک',
      );

      expect(saveResult.isSuccess, true);
      expect(controller.state.branding!.academyNamePersian,
          'آموزشگاه هنرهای معاصر کمال‌الملک');
      expect(controller.state.branding!.customDomain, 'portal.kamalolmolk.ir');

      final domainCheck =
          await controller.verifyCustomDomain('portal.kamalolmolk.ir');
      expect(domainCheck.isSuccess, true);
      expect(controller.state.isDomainVerified, true);
    });
  });
}
