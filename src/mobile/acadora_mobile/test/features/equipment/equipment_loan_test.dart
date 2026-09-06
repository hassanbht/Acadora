import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:drift/drift.dart' hide isNull;
import 'package:drift/native.dart';
import 'package:acadora_mobile/core/database/app_database.dart';
import 'package:acadora_mobile/core/database/local_database.dart';
import 'package:acadora_mobile/core/result.dart';
import 'package:acadora_mobile/features/equipment/presentation/equipment_inventory_screen.dart';
import 'package:acadora_mobile/features/equipment/presentation/widgets/quick_loan_dialog.dart';
import 'package:acadora_mobile/features/equipment/application/equipment_controller.dart';
import 'package:acadora_mobile/features/equipment/data/equipment_repository.dart';
import 'package:acadora_mobile/core/network/api_client.dart';

class MockApiClientForEquipment extends ApiClient {
  @override
  Future<Result<T>> get<T>(
    String path, {
    Map<String, dynamic>? queryParameters,
    T Function(dynamic json)? fromJson,
  }) async {
    return Result.failure(
        const AppError(code: 'network_offline', message: 'آفلاین'));
  }
}

Future<void> _seedTestAssets(LocalAppDatabase db) async {
  final now = DateTime.now().toUtc();
  await db.upsertEquipment(
    LocalEquipmentAssetsCompanion.insert(
      assetId: 'ast-01',
      assetName: 'قلم نوری Wacom Intuos Pro M',
      category: 'ابزارهای دیجیتال',
      serialNumber: 'WCM-9942-881',
      condition: const Value('عالی'),
      location: 'اتاق انیمیشن و کامپیوتر (میز ۴)',
      status: const Value('available'),
      createdAtUtc: now,
      updatedAtUtc: now,
    ),
  );
  await db.upsertEquipment(
    LocalEquipmentAssetsCompanion.insert(
      assetId: 'ast-02',
      assetName: 'گیتار کلاسیک یاماها C40',
      category: 'سازهای موسیقی',
      serialNumber: 'YMH-C40-773',
      condition: const Value('سالم'),
      location: 'کلاس موسیقی ۱ (کمد سازها)',
      status: const Value('loaned'),
      currentBorrowerName: const Value('آوا کاظمی (هنرجو)'),
      borrowedJalaliDate: const Value('۱۴۰۳/۰۶/۰۱'),
      dueJalaliDate: const Value('۱۴۰۳/۰۶/۱۵'),
      createdAtUtc: now,
      updatedAtUtc: now,
    ),
  );
}

void main() {
  group('App Phase 14 — Equipment & Asset Loan Management Tests', () {
    testWidgets('EquipmentInventoryScreen renders assets and category filters',
        (tester) async {
      final db = LocalAppDatabase(AppDatabase(NativeDatabase.memory()));
      await _seedTestAssets(db);
      await db.getAllEquipment();

      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            apiClientProvider.overrideWithValue(MockApiClientForEquipment()),
            localDatabaseProvider.overrideWithValue(db),
          ],
          child: const MaterialApp(
            home: EquipmentInventoryScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('انبار اموال و تجهیزات کارگاهی'), findsOneWidget);
      expect(find.text('قلم نوری Wacom Intuos Pro M'), findsOneWidget);
      expect(find.text('موجود در انبار'), findsWidgets);
      expect(find.text('گیتار کلاسیک یاماها C40'), findsOneWidget);
      expect(find.text('به امانت رفته'), findsOneWidget);
    });

    testWidgets('QuickLoanDialog validates and issues asset loan',
        (tester) async {
      String? capturedBorrower;
      String? capturedDueDate;

      final testAsset = AssetModel(
        assetId: 'ast-01',
        assetName: 'قلم نوری Wacom Intuos Pro M',
        category: 'ابزارهای دیجیتال',
        serialNumber: 'WCM-9942-881',
        condition: 'عالی',
        location: 'اتاق انیمیشن',
        status: 'available',
      );

      await tester.pumpWidget(
        ProviderScope(
                child: MaterialApp(
          home: Scaffold(
            body: QuickLoanDialog(
              asset: testAsset,
              onSubmit: ({
                required borrowerName,
                required borrowerType,
                required dueDateJalali,
                depositNotes,
              }) {
                capturedBorrower = borrowerName;
                capturedDueDate = dueDateJalali;
              },
            ),
          ),
        ),
      
              ),
            );

      await tester.pumpAndSettle();

      expect(find.text('ثبت امانت کالا و تجهیزات'), findsOneWidget);

      await tester.enterText(find.byType(TextFormField).at(0), 'آرین رضایی');
      await tester.pumpAndSettle();

      await tester.tap(find.text('ثبت و صدور رسید امانت'));
      await tester.pumpAndSettle();

      expect(capturedBorrower, 'آرین رضایی');
      expect(capturedDueDate, '۱۴۰۳/۰۶/۲۵');
    });

    test(
        'EquipmentController returns asset and restores inventory availability',
        () async {
      final client = ApiClient();
      final database = LocalAppDatabase(AppDatabase(NativeDatabase.memory()));
      await _seedTestAssets(database);
      final repository = EquipmentRepository(client, database);
      final controller = EquipmentController(repository);

      await controller.loadAssets();

      final loanedAsset =
          controller.state.assets.firstWhere((a) => a.assetId == 'ast-02');
      expect(loanedAsset.status, 'loaned');

      final returnRes = await controller.returnAsset(
        assetId: 'ast-02',
        conditionOnReturn: 'سالم',
      );

      expect(returnRes.isSuccess, true);
      expect(controller.state.isReturnSuccess, true);

      final returnedAsset =
          controller.state.assets.firstWhere((a) => a.assetId == 'ast-02');
      expect(returnedAsset.status, 'available');
      expect(returnedAsset.currentBorrowerName, isNull);
    });
  });
}