import 'package:flutter/material.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class RenewalOfferModel {
  final String offerId;
  final String currentCourseTitle;
  final String targetCourseTitle;
  final double discountPercentage;
  final int specialPriceTomans;
  final DateTime expiresAt;
  final String? notes;

  RenewalOfferModel({
    required this.offerId,
    required this.currentCourseTitle,
    required this.targetCourseTitle,
    required this.discountPercentage,
    required this.specialPriceTomans,
    required this.expiresAt,
    this.notes,
  });
}

class RenewalOfferWidget extends StatelessWidget {
  final RenewalOfferModel offer;
  final VoidCallback? onAccept;
  final VoidCallback? onDecline;

  const RenewalOfferWidget({
    super.key,
    required this.offer,
    this.onAccept,
    this.onDecline,
  });

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 4,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AcadoraTheme.accent, width: 1.5),
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(
            colors: [
              AcadoraTheme.accent.withAlpha(25),
              Colors.white,
            ],
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
          ),
        ),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.stars, color: AcadoraTheme.accent, size: 24),
                const SizedBox(width: 8),
                const Text(
                  'پیشنهاد ویژه تمدید ترم آینده',
                  style: TextStyle(fontWeight: FontWeight.bold, fontSize: 15, color: AcadoraTheme.primaryDark),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                  decoration: BoxDecoration(
                    color: AcadoraTheme.accent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '${JalaliUtils.toPersianDigits(offer.discountPercentage.toInt().toString())}٪ تخفیف',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 12),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'هنرجوی گرامی، با توجه به پایان موفقیت‌آمیز «${offer.currentCourseTitle}»، ثبت‌نام ترم پیشرفته «${offer.targetCourseTitle}» با شهریه ترجیحی برای شما فعال گردید.',
              style: TextStyle(color: Colors.grey[800], fontSize: 13, height: 1.5),
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('شهریه با تخفیف وفاداری:', style: TextStyle(fontSize: 11, color: Colors.grey)),
                    Text(
                      '${JalaliUtils.toPersianDigits(offer.specialPriceTomans.toString())} تومان',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16, color: AcadoraTheme.primary),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    const Text('مهلت اعتبار پیشنهاد:', style: TextStyle(fontSize: 11, color: Colors.grey)),
                    Text(
                      JalaliUtils.toPersianDigits(JalaliUtils.formatJalali(offer.expiresAt)),
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13, color: AcadoraTheme.errorColor),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  flex: 2,
                  child: ElevatedButton(
                    onPressed: () {
                      onAccept?.call();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('پیشنهاد تمدید با موفقیت پذیرفته شد و ثبت‌نام انجام پذیرفت.'),
                          backgroundColor: AcadoraTheme.successColor,
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AcadoraTheme.primary,
                      minimumSize: const Size.fromHeight(40),
                    ),
                    child: const Text('پذیرش و ثبت‌نام زودهنگام'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: onDecline,
                    style: OutlinedButton.styleFrom(minimumSize: const Size.fromHeight(40)),
                    child: const Text('بعداً', style: TextStyle(color: Colors.grey)),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
