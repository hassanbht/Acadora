import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/features/gamification/presentation/gamification_badges_screen.dart';
import 'package:acadora_mobile/features/gamification/application/gamification_controller.dart';
import 'package:acadora_mobile/features/gamification/data/gamification_repository.dart';
import 'package:acadora_mobile/features/portfolio/presentation/art_portfolio_screen.dart';
import 'package:acadora_mobile/features/portfolio/data/portfolio_repository.dart';
import 'package:acadora_mobile/core/network/api_client.dart';

StudentGamificationProfileModel _createTestGamificationProfile() {
  return StudentGamificationProfileModel(
    studentId: 'std-101',
    studentName: 'سارا محمدی',
    currentLevel: 5,
    levelTitle: 'هنرمند خلاق و طراح دیجیتال',
    totalSkillCoins: 450,
    currentXp: 1250,
    nextLevelXp: 2000,
    badges: [
      SkillBadgeModel(
        badgeId: 'b-1',
        title: 'نخستین شاهکار دیجیتال',
        description: 'تکمیل اولین اثر با نرم‌افزار فتوشاپ',
        iconName: 'brush',
        isUnlocked: true,
        unlockedDateJalali: '۱۴۰۵/۰۲/۱۵',
      ),
    ],
    storeItems: [
      RewardStoreItemModel(
        itemId: 'rw-1',
        title: 'دفترچه اسکچینگ حرفه‌ای آکادمی',
        description: 'دفترچه A4 جلد سخت ۱۰۰ برگ کاغذ مخصوص طراحی',
        requiredCoins: 150,
        category: 'physical_gift',
      ),
    ],
  );
}

PortfolioRepository _createTestPortfolioRepo() {
  final artworks = [
    ArtPieceModel(
      artId: 'art-01',
      title: 'نگهبان جنگل جادویی',
      medium: 'دیجیتال پینتینگ',
      createdAtJalali: '۱۴۰۵/۰۵/۱۰',
      likesCount: 24,
      isPublic: true,
    ),
  ];
  final certificates = [
    BilingualCertificateModel(
      certificateId: 'cert-01',
      certificateNumber: 'ACAD-2026-8891',
      titleFa: 'گواهی‌نامه رسمی پایان دوره آموزشی',
      titleEn: 'Official Certificate of Course Completion',
      studentNameFa: 'سارا محمدی',
      studentNameEn: 'Sara Mohammadi',
      courseFa: 'دوره جامع تصویرسازی دیجیتال',
      courseEn: 'Digital Illustration Comprehensive Course',
      gradeFa: 'خیلی خوب (ممتاز)',
      gradeEn: 'Distinction (A+)',
      issueDateJalali: '۱۴۰۵/۰۶/۲۰',
      issueDateGregorian: '2026-09-10',
      qrValidationUrl: 'https://acadora.ir/verify/ACAD-2026-8891',
    ),
  ];
  return PortfolioRepository(ApiClient(), artworks, certificates);
}

void main() {
  group('App Phase 8 — Gamification, Badges, Portfolio & Certificates Tests',
      () {
    testWidgets(
        'GamificationBadgesScreen renders skill level, coins, badges and reward store',
        (tester) async {
      final repo =
          GamificationRepository(ApiClient(), _createTestGamificationProfile());

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            gamificationRepositoryProvider.overrideWithValue(repo),
          ],
          child: const MaterialApp(
            home: GamificationBadgesScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('باشگاه مهارت و جوایز '), findsOneWidget);
      expect(find.text('سطح ۵: هنرمند خلاق و طراح دیجیتال'), findsOneWidget);
      expect(find.text('۴۵۰ سکه'), findsOneWidget);
      expect(find.text('نخستین شاهکار دیجیتال'), findsOneWidget);

      await tester.drag(find.byType(ListView).first, const Offset(0, -300));
      await tester.pumpAndSettle();

      expect(find.text('دفترچه اسکچینگ حرفه‌ای آکادمی'), findsOneWidget);
    });

    test(
        'GamificationController purchases reward item and deducts coins correctly',
        () async {
      final repository =
          GamificationRepository(ApiClient(), _createTestGamificationProfile());
      final controller = GamificationController(repository);

      await controller.loadProfile();

      expect(controller.state.profile, isNotNull);
      expect(controller.state.profile!.totalSkillCoins, 450);

      // Purchase physical sketchbook (150 coins)
      final purchaseResult = await controller.purchaseItem('rw-1');

      expect(purchaseResult.isSuccess, true);
      expect(controller.state.isPurchaseSuccess, true);
      expect(controller.state.profile!.totalSkillCoins, 300);
    });

    testWidgets(
        'ArtPortfolioScreen renders gallery and bilingual certificate with QR verification',
        (tester) async {
      final repo = _createTestPortfolioRepo();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            portfolioRepositoryProvider.overrideWithValue(repo),
          ],
          child: const MaterialApp(
            home: ArtPortfolioScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('پورتفولیو و مدارک رسمی'), findsOneWidget);
      expect(find.text('گالری آثار هنرجو'), findsOneWidget);
      expect(find.text('گواهینامه‌های دوزبانه'), findsOneWidget);
      expect(find.text('نگهبان جنگل جادویی'), findsOneWidget);

      // Switch to Certificates Tab
      await tester.tap(find.text('گواهینامه‌های دوزبانه'));
      await tester.pumpAndSettle();

      expect(find.text('گواهی‌نامه رسمی پایان دوره آموزشی'), findsOneWidget);
      expect(find.text('Official Certificate of Course Completion'),
          findsOneWidget);
      expect(find.text('استعلام آنلاین QR'), findsOneWidget);
    });
  });
}
