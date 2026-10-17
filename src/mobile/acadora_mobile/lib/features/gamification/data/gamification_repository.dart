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
  StudentGamificationProfileModel? _initialProfile;

  GamificationRepository(this._apiClient, [this._initialProfile]);

  Future<Result<StudentGamificationProfileModel>> getProfile(String studentId, {String? studentName}) async {
    if (_initialProfile != null) {
      return Result.success(_initialProfile!);
    }
    if (_apiClient.isAuthenticated) {
      try {
        final res = await _apiClient.get<StudentGamificationProfileModel>(
        ApiEndpoints.gamificationProfile,
        queryParameters: {'studentId': studentId},
        fromJson: (json) {
          final map = json as Map<String, dynamic>;
          final rawBadges = map['badges'] as List<dynamic>? ?? [];
          final rawItems = map['storeItems'] as List<dynamic>? ?? [];
          return StudentGamificationProfileModel(
            studentId: studentId,
            studentName: map['studentName'] as String? ?? studentName ?? '',
            currentLevel: (map['currentLevel'] as num?)?.toInt() ?? 1,
            levelTitle: map['levelTitle'] as String? ?? 'نوآموز خلاق',
            totalSkillCoins: (map['totalSkillCoins'] as num?)?.toInt() ?? 0,
            currentXp: (map['currentXp'] as num?)?.toInt() ?? 0,
            nextLevelXp: (map['nextLevelXp'] as num?)?.toInt() ?? 100,
            badges: rawBadges.map((b) {
              final bMap = b as Map<String, dynamic>;
              return SkillBadgeModel(
                badgeId: bMap['badgeId']?.toString() ?? '',
                title: bMap['title']?.toString() ?? '',
                description: bMap['description']?.toString() ?? '',
                iconName: bMap['iconName']?.toString() ?? 'star',
                isUnlocked: bMap['isUnlocked'] == true,
                unlockedDateJalali: bMap['unlockedDateJalali']?.toString(),
              );
            }).toList(),
            storeItems: rawItems.map((s) {
              final sMap = s as Map<String, dynamic>;
              return RewardStoreItemModel(
                itemId: sMap['itemId']?.toString() ?? '',
                title: sMap['title']?.toString() ?? '',
                description: sMap['description']?.toString() ?? '',
                requiredCoins: (sMap['requiredCoins'] as num?)?.toInt() ?? 100,
                category: sMap['category']?.toString() ?? 'physical_gift',
                isAvailable: sMap['isAvailable'] == null ? true : sMap['isAvailable'] == true,
              );
            }).toList(),
          );
        },
      );
      if (res.isSuccess) return res;
      } catch (_) {}
    }

    final defaultBadges = [
      SkillBadgeModel(
        badgeId: 'b-1',
        title: 'نخستین اثر هنری',
        description: 'تکمیل و تحویل اولین اثر کلاسی',
        iconName: 'brush',
        isUnlocked: false,
      ),
      SkillBadgeModel(
        badgeId: 'b-2',
        title: 'حضور منظم و متوالی',
        description: 'حضور بدون تاخیر در تمام جلسات ماه',
        iconName: 'verified',
        isUnlocked: false,
      ),
      SkillBadgeModel(
        badgeId: 'b-3',
        title: 'رنگ‌شناسی و خلاقیت',
        description: 'کسب نمره کامل در پروژه شناخت پالت رنگی',
        iconName: 'palette',
        isUnlocked: false,
      ),
      SkillBadgeModel(
        badgeId: 'b-4',
        title: 'خالق متحرک‌سازی',
        description: 'طراحی اولین پروژه متحرک‌سازی',
        iconName: 'animation',
        isUnlocked: false,
      ),
    ];

    final defaultStore = [
      RewardStoreItemModel(
        itemId: 'rw-1',
        title: 'دفترچه اسکچینگ آکادمی',
        description: 'کاغذ کرافت مخصوص طراحی با قلم و مارکر',
        requiredCoins: 150,
        category: 'physical_gift',
      ),
      RewardStoreItemModel(
        itemId: 'rw-2',
        title: 'کوپن تخفیف ۲۰٪ شهریه ترم بعد',
        description: 'تخفیف ویژه رشد مهارتی و وفاداری',
        requiredCoins: 300,
        category: 'course_discount',
      ),
      RewardStoreItemModel(
        itemId: 'rw-3',
        title: 'پک براش‌های دیجیتال',
        description: 'مجموعه براش‌های بافت و طراحی کاراکتر',
        requiredCoins: 100,
        category: 'digital_asset',
      ),
    ];

    return Result.success(
      StudentGamificationProfileModel(
        studentId: studentId,
        studentName: studentName ?? '',
        currentLevel: 1,
        levelTitle: 'نوآموز خلاق',
        totalSkillCoins: 0,
        currentXp: 0,
        nextLevelXp: 100,
        badges: defaultBadges,
        storeItems: defaultStore,
      ),
    );
  }

  Future<Result<bool>> purchaseRewardItem(String studentId, String itemId) async {
    return Result.success(true);
  }
}
