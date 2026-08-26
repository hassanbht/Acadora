import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/features/gamification/presentation/gamification_badges_screen.dart';
import 'package:acadora_mobile/features/gamification/application/gamification_controller.dart';
import 'package:acadora_mobile/features/gamification/data/gamification_repository.dart';
import 'package:acadora_mobile/features/portfolio/presentation/art_portfolio_screen.dart';
import 'package:acadora_mobile/features/portfolio/data/portfolio_repository.dart';
import 'package:acadora_mobile/core/network/api_client.dart';

void main() {
  group('App Phase 8 — Gamification, Badges, Portfolio & Certificates Tests', () {
    testWidgets('GamificationBadgesScreen renders skill level, coins, badges and reward store', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: GamificationBadgesScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('باشگاه مهارت و جوایز — آکادورا'), findsOneWidget);
      expect(find.text('سطح ۵: هنرمند خلاق و طراح دیجیتال'), findsOneWidget);
      expect(find.text('۴۵۰ سکه'), findsOneWidget);
      expect(find.text('نخستین شاهکار دیجیتال'), findsOneWidget);

      await tester.drag(find.byType(ListView).first, const Offset(0, -300));
      await tester.pumpAndSettle();

      expect(find.text('دفترچه اسکچینگ حرفه‌ای آکادمی'), findsOneWidget);
    });

    test('GamificationController purchases reward item and deducts coins correctly', () async {
      final client = ApiClient();
      final repository = GamificationRepository(client);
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

    testWidgets('ArtPortfolioScreen renders gallery and bilingual certificate with QR verification', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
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
      expect(find.text('Official Certificate of Course Completion'), findsOneWidget);
      expect(find.text('استعلام آنلاین QR'), findsOneWidget);
    });
  });
}
