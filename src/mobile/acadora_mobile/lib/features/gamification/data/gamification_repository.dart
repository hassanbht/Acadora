import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_client.dart';
import '../../../core/network/api_endpoints.dart';
import '../../../core/result.dart';

final gamificationRepositoryProvider = Provider<GamificationRepository>((ref) {
  final apiClient = ref.watch(apiClientProvider);
  return GamificationRepository(apiClient);
});

class SkillBadgeModel {
  final String badgeId;
  final String title;
  final String description;
  final String iconName;
  final bool isUnlocked;
  final String? unlockedDateJalali;

  SkillBadgeModel({
    required this.badgeId,
    required this.title,
    required this.description,
    required this.iconName,
    required this.isUnlocked,
    this.unlockedDateJalali,
  });
}

class RewardStoreItemModel {
  final String itemId;
  final String title;
  final String description;
  final int requiredCoins;
  final String category; // 'physical_gift', 'course_discount', 'digital_asset'
  final bool isAvailable;

  RewardStoreItemModel({
    required this.itemId,
    required this.title,
    required this.description,
    required this.requiredCoins,
    required this.category,
    this.isAvailable = true,
  });
}

class StudentGamificationProfileModel {
  final String studentId;
  final String studentName;
  final int currentLevel;
  final String levelTitle;
  final int totalSkillCoins;
  final int currentXp;
  final int nextLevelXp;
  final List<SkillBadgeModel> badges;
  final List<RewardStoreItemModel> storeItems;

  StudentGamificationProfileModel({
    required this.studentId,
    required this.studentName,
    required this.currentLevel,
    required this.levelTitle,
    required this.totalSkillCoins,
    required this.currentXp,
    required this.nextLevelXp,
    required this.badges,
    required this.storeItems,
  });
}

class GamificationRepository {
  final ApiClient _apiClient;

  GamificationRepository(this._apiClient);

  Future<Result<StudentGamificationProfileModel>> getProfile(String studentId) async {
    final sampleBadges = [
      SkillBadgeModel(
        badgeId: 'b-1',
        title: 'نخستین شاهکار دیجیتال',
        description: 'تکمیل و تحویل اولین اثر در کارگاه تصویرسازی',
        iconName: 'brush',
        isUnlocked: true,
        unlockedDateJalali: '۱۴۰۵/۰۴/۲۰',
      ),
      SkillBadgeModel(
        badgeId: 'b-2',
        title: 'حضور طلایی و منظم',
        description: 'حضور ۱۰۰٪ بدون تاخیر در تمام جلسات ماه',
        iconName: 'verified',
        isUnlocked: true,
        unlockedDateJalali: '۱۴۰۵/۰۵/۰۱',
      ),
      SkillBadgeModel(
        badgeId: 'b-3',
        title: 'استاد رنگ‌شناسی و سایه',
        description: 'کسب نمره کامل در پروژه شناخت پالت رنگی',
        iconName: 'palette',
        isUnlocked: true,
        unlockedDateJalali: '۱۴۰۵/۰۵/۱۵',
      ),
      SkillBadgeModel(
        badgeId: 'b-4',
        title: 'خالق انیمیشن متحرک',
        description: 'طراحی اولین سکانس انیمیشن ۲ بعدی ۱۲ فریمی',
        iconName: 'animation',
        isUnlocked: false,
      ),
    ];

    final sampleStore = [
      RewardStoreItemModel(
        itemId: 'rw-1',
        title: 'دفترچه اسکچینگ حرفه‌ای آکادمی',
        description: 'کاغذ کرافت مخصوص طراحی با قلم و مارکر',
        requiredCoins: 150,
        category: 'physical_gift',
      ),
      RewardStoreItemModel(
        itemId: 'rw-2',
        title: 'کوپن تخفیف ۲۰٪ شهریه ترم بعد',
        description: 'تخفیف ویژه وفاداری و رشد مهارتی',
        requiredCoins: 300,
        category: 'course_discount',
      ),
      RewardStoreItemModel(
        itemId: 'rw-3',
        title: 'پک براش‌های اختصاصی دیجیتال پینتینگ',
        description: 'مجموعه براش‌های بافت و طراحی کاراکتر استاد کاظمی',
        requiredCoins: 100,
        category: 'digital_asset',
      ),
    ];

    return Result.success(
      StudentGamificationProfileModel(
        studentId: studentId,
        studentName: 'آوا کاظمی',
        currentLevel: 5,
        levelTitle: 'هنرمند خلاق و طراح دیجیتال',
        totalSkillCoins: 450,
        currentXp: 780,
        nextLevelXp: 1000,
        badges: sampleBadges,
        storeItems: sampleStore,
      ),
    );
  }

  Future<Result<bool>> purchaseRewardItem(String studentId, String itemId) async {
    return Result.success(true);
  }
}
