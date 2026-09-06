import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

final studioRentalSelectedStudioProvider =
    StateProvider.autoDispose<String>((ref) => 'استودیو ضبط انیمیشن و کروماکی');
final studioRentalHourlyRateProvider =
    StateProvider.autoDispose<int>((ref) => 250000);
final studioRentalHoursProvider =
    StateProvider.autoDispose<int>((ref) => 3);

class StudioRentalManagerScreen extends ConsumerStatefulWidget {
  final Function(String studioName, String renterName, int hours,
      int totalAmountTomans)? onBook;

  const StudioRentalManagerScreen({
    super.key,
    this.onBook,
  });

  @override
  ConsumerState<StudioRentalManagerScreen> createState() =>
      _StudioRentalManagerScreenState();
}

class _StudioRentalManagerScreenState extends ConsumerState<StudioRentalManagerScreen> {

  final _renterNameController =
      TextEditingController(text: 'استودیو انیمیشن‌سازی پایا');

  void _updateStudio(String studio, int rate) {
    ref.read(studioRentalSelectedStudioProvider.notifier).state = studio;
    ref.read(studioRentalHourlyRateProvider.notifier).state = rate;
  }

  @override
  Widget build(BuildContext context) {
    final selectedStudio = ref.watch(studioRentalSelectedStudioProvider);
    final hourlyRateTomans = ref.watch(studioRentalHourlyRateProvider);
    final hours = ref.watch(studioRentalHoursProvider);
    final totalAmount = hours * hourlyRateTomans;

    return Scaffold(
      appBar: AppBar(
        title: const Text('مدیریت رزرو و اجاره استودیو و اتاق'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Studio Options
            const Text('انتخاب فضا و تجهیزات تخصصی آکادمی:',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
            const SizedBox(height: 10),

            _buildStudioCard(
              title: 'استودیو ضبط انیمیشن و کروماکی',
              subtitle:
                  'دارای پرده کروماکی سبز، نورهای سافت‌باکس و سه پایه استاپ‌موشن',
              rateTomans: 250000,
              isSelected: selectedStudio == 'استودیو ضبط انیمیشن و کروماکی',
              onTap: () =>
                  _updateStudio('استودیو ضبط انیمیشن و کروماکی', 250000),
            ),
            const SizedBox(height: 8),

            _buildStudioCard(
              title: 'اتاق عکاسی و نورپردازی پرتره',
              subtitle:
                  'مجهز به فلاش‌های استودیویی، بک‌درآپ‌های چندرنگ و پنل‌های بازتاب‌دهنده',
              rateTomans: 200000,
              isSelected: selectedStudio == 'اتاق عکاسی و نورپردازی پرتره',
              onTap: () =>
                  _updateStudio('اتاق عکاسی و نورپردازی پرتره', 200000),
            ),
            const SizedBox(height: 16),

            // Form Inputs
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: _renterNameController,
                      decoration: const InputDecoration(
                        labelText: 'نام متقاضی / شرکت اجاره‌کننده',
                        prefixIcon: Icon(Icons.business),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text('مدت زمان رزرو (ساعت):',
                            style: TextStyle(fontSize: 13)),
                        Row(
                          children: [
                            IconButton(
                              icon: const Icon(Icons.remove_circle_outline),
                              onPressed: () {
                                if (hours > 1) ref.read(studioRentalHoursProvider.notifier).state--;
                              },
                            ),
                            Text(
                              '${JalaliUtils.toPersianDigits(hours.toString())} ساعت',
                              style: const TextStyle(
                                  fontWeight: FontWeight.bold, fontSize: 14),
                            ),
                            IconButton(
                              icon: const Icon(Icons.add_circle_outline),
                              onPressed: () {
                                if (hours < 12) ref.read(studioRentalHoursProvider.notifier).state++;
                              },
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Pricing Summary Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AcadoraTheme.surfaceLight,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.withAlpha(60)),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('نرخ ساعتی فضا:',
                          style: TextStyle(fontSize: 12)),
                      Text(
                          '${JalaliUtils.toPersianDigits(hourlyRateTomans.toString())} تومان/ساعت',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 12)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('مجموع ساعات رزرو:',
                          style: TextStyle(fontSize: 12)),
                      Text(
                          '${JalaliUtils.toPersianDigits(hours.toString())} ساعت',
                          style: const TextStyle(fontSize: 12)),
                    ],
                  ),
                  const Divider(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('مبلغ کل پیش‌فاکتور اجاره:',
                          style: TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 13)),
                      Text(
                        '${JalaliUtils.toPersianDigits(totalAmount.toString())} تومان',
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 15,
                            color: AcadoraTheme.primaryDark),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            ElevatedButton.icon(
              onPressed: () {
                widget.onBook?.call(selectedStudio,
                    _renterNameController.text.trim(), hours, totalAmount);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                        'رزرو $selectedStudio برای ${_renterNameController.text.trim()} با موفقیت ثبت شد.'),
                    backgroundColor: AcadoraTheme.successColor,
                  ),
                );
              },
              icon: const Icon(Icons.event_available),
              label: const Text('تأیید نهایی رزرو و صدور فاکتور اجاره'),
              style: ElevatedButton.styleFrom(
                  minimumSize: const Size.fromHeight(46)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStudioCard({
    required String title,
    required String subtitle,
    required int rateTomans,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isSelected ? AcadoraTheme.primary : Colors.grey[300]!,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Icon(
              isSelected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: isSelected ? AcadoraTheme.primary : Colors.grey,
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontWeight: FontWeight.bold, fontSize: 13)),
                  const SizedBox(height: 4),
                  Text(subtitle,
                      style: const TextStyle(fontSize: 11, color: Colors.grey)),
                  const SizedBox(height: 6),
                  Text(
                    '${JalaliUtils.toPersianDigits(rateTomans.toString())} تومان در ساعت',
                    style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        color: AcadoraTheme.primaryDark,
                        fontSize: 11),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
