import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:acadora_mobile/features/branches/presentation/branch_management_screen.dart';
import 'package:acadora_mobile/features/branches/presentation/widgets/branch_switcher_dropdown.dart';
import 'package:acadora_mobile/features/branches/application/branches_controller.dart';
import 'package:acadora_mobile/features/branches/data/branches_repository.dart';
import 'package:acadora_mobile/core/network/api_client.dart';

void main() {
  group('App Phase 16 — Multi-Branch & Room Schedule Tests', () {
    testWidgets('BranchManagementScreen renders rooms schedule and current branch details', (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: BranchManagementScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('مدیریت شعب، آتلیه‌ها و استقرار اساتید'), findsOneWidget);
      expect(find.text('شعبه مرکزی ونک'), findsWidgets);
      expect(find.text('آتلیه طراحی و نقاشی ۱'), findsOneWidget);
      expect(find.text('سایت انیمیشن و کامپیوتر (Wacom)'), findsOneWidget);
      expect(find.text('وضعیت آتلیه‌ها و سانس‌ها'), findsOneWidget);
      expect(find.text('استقرار و اعزام اساتید'), findsOneWidget);
    });

    testWidgets('BranchSwitcherDropdown renders and switches active branch', (tester) async {
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            home: Scaffold(
              appBar: AppBar(
                actions: const [
                  BranchSwitcherDropdown(width: 180),
                ],
              ),
            ),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('شعبه مرکزی ونک'), findsOneWidget);

      await tester.tap(find.text('شعبه مرکزی ونک'));
      await tester.pumpAndSettle();

      expect(find.text('شعبه سعادت‌آباد'), findsWidgets);
    });

    test('BranchesController switches active branch and loads room schedules', () async {
      final client = ApiClient();
      final repository = BranchesRepository(client);
      final controller = BranchesController(repository);

      await controller.loadInitialData();

      expect(controller.state.branches.length, 4);
      expect(controller.state.currentBranch!.name, 'شعبه مرکزی ونک');
      expect(controller.state.roomSchedules.isNotEmpty, true);
      expect(controller.state.teacherDispatches.isNotEmpty, true);

      // Switch to branch 2
      await controller.switchBranch('br-02');

      expect(controller.state.currentBranch!.name, 'شعبه سعادت‌آباد');
      expect(controller.state.isSuccess, true);
    });

    test('BranchesController can create and update branches and rooms', () async {
      final client = ApiClient();
      final repository = BranchesRepository(client);
      final controller = BranchesController(repository);

      await controller.loadInitialData();
      final initialBranchCount = controller.state.branches.length;
      final initialRoomCount = controller.state.roomSchedules.length;

      // Create branch
      await controller.createBranch(
        name: 'شعبه رسالت',
        address: 'تهران، بزرگراه رسالت',
        phone: '۰۲۱-۷۷۸۸۹۹۰۰',
        isOnline: false,
      );
      expect(controller.state.branches.length, initialBranchCount + 1);
      final createdBranch = controller.state.branches.last;
      expect(createdBranch.name, 'شعبه رسالت');
      expect(createdBranch.isOnline, false);

      // Update branch
      final updatedBranch = createdBranch.copyWith(name: 'شعبه شرق (رسالت)');
      await controller.updateBranch(updatedBranch);
      expect(controller.state.branches.last.name, 'شعبه شرق (رسالت)');

      // Create room
      await controller.createRoom(
        branchId: createdBranch.branchId,
        roomName: 'کارگاه تصویرسازی',
        capacity: 14,
        roomType: 'art_studio',
        timeSlotJalali: '۱۴:۰۰ الی ۱۶:۰۰',
      );
      expect(controller.state.roomSchedules.length, initialRoomCount + 1);
      final createdRoom = controller.state.roomSchedules.last;
      expect(createdRoom.roomName, 'کارگاه تصویرسازی');
      expect(createdRoom.branchId, createdBranch.branchId);

      // Update room
      final updatedRoom = createdRoom.copyWith(roomName: 'کارگاه تصویرسازی پیشرفته');
      await controller.updateRoom(updatedRoom);
      expect(controller.state.roomSchedules.last.roomName, 'کارگاه تصویرسازی پیشرفته');
    });
  });
}
