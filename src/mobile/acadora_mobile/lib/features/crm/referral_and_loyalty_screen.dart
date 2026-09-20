import 'package:flutter/material.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class LoyaltyRewardModel {
  final String id;
  final String title;
  final int costPoints;
  final IconData icon;

  LoyaltyRewardModel({
    required this.id,
    required this.title,
    required this.costPoints,
    required this.icon,
  });
}

class ReferralAndLoyaltyScreen extends StatefulWidget {
  final String referralCode;
  final int availablePoints;
  final int invitedFriendsCount;
  final Function(LoyaltyRewardModel reward)? onRedeem;

  const ReferralAndLoyaltyScreen({
    super.key,
    this.referralCode = 'ARTIN-2026',
    this.availablePoints = 450,
    this.invitedFriendsCount = 3,
    this.onRedeem,
  });

  @override
  State<ReferralAndLoyaltyScreen> createState() =>
      _ReferralAndLoyaltyScreenState();
}

class _ReferralAndLoyaltyScreenState extends State<ReferralAndLoyaltyScreen> {
  late List<LoyaltyRewardModel> _rewards;

  @override
  void initState() {
    super.initState();
    _rewards = [
      LoyaltyRewardModel(
        id: 'rew-1',
        title: 'کد تخفیف ۵۰ هزار تومانی ثبت‌نام',
        costPoints: 300,
        icon: Icons.discount,
      ),
      LoyaltyRewardModel(
        id: 'rew-2',
        title: 'فلش مموری اختصاصی پروژه‌های ',
        costPoints: 600,
        icon: Icons.usb,
      ),
      LoyaltyRewardModel(
        id: 'rew-3',
        title: 'یک جلسه کارگاه حضوری رایگان',
        costPoints: 900,
        icon: Icons.card_giftcard,
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('دعوت از دوستان و باشگاه وفاداری'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Referral Code Card
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(16),
                gradient: const LinearGradient(
                  colors: [AcadoraTheme.secondary, Color(0xFF4338CA)],
                  begin: Alignment.topRight,
                  end: Alignment.bottomLeft,
                ),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withAlpha(20),
                      blurRadius: 10,
                      offset: const Offset(0, 4)),
                ],
              ),
              child: Column(
                children: [
                  const Row(
                    children: [
                      Icon(Icons.share, color: Colors.white),
                      SizedBox(width: 8),
                      Text(
                        'دعوت از دوستان و هدیه دوطرفه',
                        style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.bold,
                            fontSize: 15),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'دوستان شما با این کد ۱۰٪ تخفیف ثبت‌نام می‌گیرند و به ازای هر ثبت‌نام، ۲۰۰ هزار تومان اعتبار به کیف پول شما واریز می‌شود.',
                    style: TextStyle(
                        color: Colors.white70, fontSize: 12, height: 1.4),
                  ),
                  const SizedBox(height: 16),
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white.withAlpha(30),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: Colors.white38),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          widget.referralCode,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            letterSpacing: 2,
                          ),
                        ),
                        ElevatedButton.icon(
                          onPressed: () {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text(
                                    'کد معرف در حافظه کپی شد و آماده اشتراک‌گذاری است.'),
                                backgroundColor: AcadoraTheme.successColor,
                              ),
                            );
                          },
                          icon: const Icon(Icons.copy, size: 16),
                          label: const Text('کپی کد'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: AcadoraTheme.secondary,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 12, vertical: 6),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Loyalty Points Status
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _buildStatColumn(
                        'امتیاز وفاداری شما',
                        '${JalaliUtils.toPersianDigits(widget.availablePoints.toString())} امتیاز',
                        AcadoraTheme.primary),
                    Container(height: 36, width: 1, color: Colors.grey[300]),
                    _buildStatColumn(
                        'دوستان دعوت‌شده',
                        '${JalaliUtils.toPersianDigits(widget.invitedFriendsCount.toString())} نفر',
                        AcadoraTheme.secondary),
                    Container(height: 36, width: 1, color: Colors.grey[300]),
                    _buildStatColumn(
                        'سطح باشگاه', 'طلایی 🌟', AcadoraTheme.accent),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            const Text(
              'صندوق جوایز و بن‌های تخفیف باشگاه:',
              style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),
            const SizedBox(height: 10),

            // Rewards List
            ..._rewards.map((reward) {
              final canAfford = widget.availablePoints >= reward.costPoints;

              return Card(
                margin: const EdgeInsets.only(bottom: 10),
                child: ListTile(
                  leading: CircleAvatar(
                    backgroundColor: canAfford
                        ? AcadoraTheme.primary.withAlpha(30)
                        : Colors.grey.withAlpha(30),
                    child: Icon(reward.icon,
                        color: canAfford ? AcadoraTheme.primary : Colors.grey),
                  ),
                  title: Text(reward.title,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 13)),
                  subtitle: Text(
                      'هزینه: ${JalaliUtils.toPersianDigits(reward.costPoints.toString())} امتیاز باشگاه',
                      style: const TextStyle(fontSize: 11)),
                  trailing: ElevatedButton(
                    onPressed: canAfford
                        ? () {
                            widget.onRedeem?.call(reward);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text(
                                    'جایزه «${reward.title}» با موفقیت فعال شد.'),
                                backgroundColor: AcadoraTheme.successColor,
                              ),
                            );
                          }
                        : null,
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 6),
                    ),
                    child: Text(canAfford ? 'دریافت' : 'امتیاز ناکافی'),
                  ),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }

  Widget _buildStatColumn(String label, String value, Color color) {
    return Column(
      children: [
        Text(value,
            style: TextStyle(
                fontWeight: FontWeight.bold, fontSize: 14, color: color)),
        const SizedBox(height: 4),
        Text(label, style: TextStyle(fontSize: 11, color: Colors.grey[700])),
      ],
    );
  }
}
