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
    setUp(() {
      BranchesRepository.seedForTesting(
        branches: [
          BranchModel(
            branchId: 'br-01',
            name: 'شعبه مرکزی ',
            address: 'تهران، میدان ونک، خیابان ملاصدرا، پلاک ۴۲',
            phone: '۰۲۱-۸۸۸۸۱۰۰۰',
            roomsCount: 6,
            activeClassesCount: 14,
            isCurrent: true,
          ),
          BranchModel(
            branchId: 'br-02',
            name: 'شعبه سعادت‌آباد',
            address: 'تهران، سعادت‌آباد، میدان کاج، نبش خیابان نهم',
            phone: '۰۲۱-۲۲۰۰۵۵۰۰',
            roomsCount: 4,
            activeClassesCount: 9,
            isCurrent: false,
          ),
          BranchModel(
            branchId: 'br-03',
            name: 'شعبه نیاوران',
            address: 'تهران، نیاوران، خیابان باهنر، مجتمع آموزشی آکادورا',
            phone: '۰۲۱-۲۶۱۱۸۸۰۰',
            roomsCount: 5,
            activeClassesCount: 11,
            isCurrent: false,
          ),
          BranchModel(
            branchId: 'br-04',
            name: 'شعبه آموزش آنلاین و مجازی',
            address: 'پلتفرم آموزش آنلاین اختصاصی آکادورا (WebRTC)',
            phone: '۰۲۱-۸۸۸۸۱۰۹۹',
            roomsCount: 10,
            activeClassesCount: 22,
            isCurrent: false,
            isOnline: true,
          ),
        ],
        rooms: [
          RoomScheduleModel(
            roomId: 'rm-01',
            roomName: 'اتاق طراحی و نقاشی ۱',
            capacity: 12,
            currentClassTitle: 'طراحی پایه و آناتومی نوجوانان',
            instructorName: 'استاد سحر علیزاده',
            timeSlotJalali: '۱۵:۰۰ الی ۱۷:۰۰',
            status: 'in_session',
          ),
          RoomScheduleModel(
            roomId: 'rm-02',
            roomName: 'سایت انیمیشن و کامپیوتر (Wacom)',
            capacity: 15,
            currentClassTitle: 'متحرک‌سازی ۲D و کانسپت آرت دیجیتال',
            instructorName: 'استاد علیرضا کاظمی',
            timeSlotJalali: '۱۷:۳۰ الی ۱۹:۳۰',
            status: 'in_session',
          ),
        ],
        dispatches: [
          TeacherDispatchModel(
            teacherId: 'tch-01',
            teacherName: 'استاد علیرضا کاظمی',
            specialty: 'انیمیشن و کانسپت آرت',
            assignedBranches: ['شعبه مرکزی', 'شعبه سعادت‌آباد'],
            weeklyScheduleSummary:
                'شنبه و دوشنبه: مرکزی • چهارشنبه: سعادت‌آباد',
          ),
        ],
      );
    });

    tearDown(() {
      BranchesRepository.resetForTesting();
    });

    testWidgets(
        'BranchManagementScreen renders rooms schedule and current branch details',
        (tester) async {
      await tester.pumpWidget(
        const ProviderScope(
          child: MaterialApp(
            home: BranchManagementScreen(),
          ),
        ),
      );

      await tester.pumpAndSettle();

      expect(find.text('مدیریت شعب، اتاق‌ها و استقرار اساتید'), findsOneWidget);
      expect(find.text('شعبه مرکزی'), findsWidgets);
      expect(find.text('اتاق طراحی و نقاشی ۱'), findsOneWidget);
      expect(find.text('سایت انیمیشن و کامپیوتر (Wacom)'), findsOneWidget);
      expect(find.text('وضعیت اتاق‌ها و سانس‌ها'), findsOneWidget);
      expect(find.text('استقرار و اعزام اساتید'), findsOneWidget);
    });

    testWidgets('BranchSwitcherDropdown renders and switches active branch',
        (tester) async {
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

      expect(find.textContaining('شعبه مرکزی'), findsOneWidget);

      await tester.tap(find.textContaining('شعبه مرکزی'));
      await tester.pumpAndSettle();

      expect(find.text('شعبه سعادت‌آباد'), findsWidgets);
    });

    test('BranchesController switches active branch and loads room schedules',
        () async {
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

    test('BranchesController can create and update branches and rooms',
        () async {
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
      final updatedRoom =
          createdRoom.copyWith(roomName: 'کارگاه تصویرسازی پیشرفته');
      await controller.updateRoom(updatedRoom);
      expect(controller.state.roomSchedules.last.roomName,
          'کارگاه تصویرسازی پیشرفته');

      // Delete branch immediately updates state and purges rooms
      final branchIdToDelete = createdBranch.branchId;
      final deleteRes = await controller.deleteBranch(branchIdToDelete);
      expect(deleteRes.isSuccess, true);
      expect(
          controller.state.branches.any((b) => b.branchId == branchIdToDelete),
          false);
    });
  });
}
