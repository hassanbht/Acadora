import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class SmsTemplateModel {
  final String id;
  final String title;
  final String pattern;

  SmsTemplateModel({
    required this.id,
    required this.title,
    required this.pattern,
  });

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SmsTemplateModel &&
          runtimeType == other.runtimeType &&
          id == other.id;

  @override
  int get hashCode => id.hashCode;
}

final smsCampaignAudienceProvider =
    StateProvider.autoDispose<String>((ref) => 'هنرجویان دارای بدهی شهریه');
final smsCampaignRecipientsCountProvider =
    StateProvider.autoDispose<int>((ref) => 38);
final smsCampaignTemplateProvider =
    StateProvider.autoDispose<SmsTemplateModel?>((ref) => null);

class SmsCampaignManagerScreen extends ConsumerStatefulWidget {
  final Function(String title, String audience, int recipients, int costTomans)?
      onSendCampaign;

  const SmsCampaignManagerScreen({
    super.key,
    this.onSendCampaign,
  });

  @override
  ConsumerState<SmsCampaignManagerScreen> createState() =>
      _SmsCampaignManagerScreenState();
}

class _SmsCampaignManagerScreenState
    extends ConsumerState<SmsCampaignManagerScreen> {
  late List<SmsTemplateModel> _templates;
  final int _costPerSmsTomans = 180;

  final List<String> _audiences = [
    'هنرجویان دارای بدهی شهریه',
    'اولیا و والدین کل هنرجویان',
    'هنرجویان غایب جلسه امروز',
    'تمامی هنرجویان فعال آکادمی',
  ];

  @override
  void initState() {
    super.initState();
    _templates = [
      SmsTemplateModel(
        id: 'tpl-1',
        title: 'یادآوری تسویه مانده شهریه',
        pattern:
            'سلام %name% عزیز، با توجه به پایان دوره، لطفاً جهت تسویه مانده شهریه (%amount% تومان) به پنل کاربری مراجعه فرمایید.\nآکادمی ',
      ),
      SmsTemplateModel(
        id: 'tpl-2',
        title: 'تبریک سالروز تولد با هدیه تخفیف',
        pattern:
            'هنرجوی عزیز %name%، زادروزت فرخنده باد! 🎉 هدیه  به شما، کد تخفیف ۱۵ درصدی BDAY جهت ثبت‌نام ترم آینده است.',
      ),
      SmsTemplateModel(
        id: 'tpl-3',
        title: 'اطلاع‌رسانی تغییر ساعت کلاسی',
        pattern:
            'اولیاء گرامی، کلاس %course% امروز به دلیل جلسه اساتید با ۳۰ دقیقه تاخیر در ساعت %time% برگزار می‌گردد.',
      ),
    ];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        ref.read(smsCampaignTemplateProvider.notifier).state = _templates.first;
      }
    });
  }

  void _updateRecipients(String audience) {
    ref.read(smsCampaignAudienceProvider.notifier).state = audience;
    int count = 185;
    if (audience.contains('بدهی')) {
      count = 38;
    } else if (audience.contains('غایب')) {
      count = 6;
    } else if (audience.contains('اولیا')) {
      count = 142;
    }
    ref.read(smsCampaignRecipientsCountProvider.notifier).state = count;
  }

  @override
  Widget build(BuildContext context) {
    final selectedAudience = ref.watch(smsCampaignAudienceProvider);
    final recipientsCount = ref.watch(smsCampaignRecipientsCountProvider);
    final selectedTemplate =
        ref.watch(smsCampaignTemplateProvider) ?? _templates.first;
    final totalCostTomans = recipientsCount * _costPerSmsTomans;

    return Scaffold(
      appBar: AppBar(
        title: const Text('مدیریت کمپین‌های پیامک هوشمند'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Audience Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.groups, color: AcadoraTheme.primary),
                        SizedBox(width: 8),
                        Text('انتخاب گروه هدف پیامک:',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 14)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<String>(
                      value: _audiences.contains(selectedAudience)
                          ? selectedAudience
                          : _audiences.first,
                      decoration:
                          const InputDecoration(border: OutlineInputBorder()),
                      items: _audiences
                          .map((a) => DropdownMenuItem(
                              value: a,
                              child: Text(a,
                                  style: const TextStyle(fontSize: 13))))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) _updateRecipients(val);
                      },
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'تعداد مخاطبان شناسایی‌شده: ${JalaliUtils.toPersianDigits(recipientsCount.toString())} گیرنده فعال',
                      style: const TextStyle(
                          fontSize: 12,
                          color: AcadoraTheme.accent,
                          fontWeight: FontWeight.bold),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Template Selector Card
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Row(
                      children: [
                        Icon(Icons.pattern, color: AcadoraTheme.secondary),
                        SizedBox(width: 8),
                        Text('انتخاب الگوی مصوب خدماتی:',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 14)),
                      ],
                    ),
                    const SizedBox(height: 12),
                    DropdownButtonFormField<SmsTemplateModel>(
                      value: _templates.any((t) => t.id == selectedTemplate.id)
                          ? _templates
                              .firstWhere((t) => t.id == selectedTemplate.id)
                          : _templates.first,
                      decoration:
                          const InputDecoration(border: OutlineInputBorder()),
                      items: _templates
                          .map((t) => DropdownMenuItem(
                              value: t,
                              child: Text(t.title,
                                  style: const TextStyle(fontSize: 13))))
                          .toList(),
                      onChanged: (val) {
                        if (val != null) {
                          ref.read(smsCampaignTemplateProvider.notifier).state =
                              val;
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    const Text('پیش‌نمایش متن پیامک ارسالی به گوشی والدین:',
                        style: TextStyle(fontSize: 12, color: Colors.grey)),
                    const SizedBox(height: 6),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.grey[300]!),
                      ),
                      child: Text(
                        selectedTemplate.pattern,
                        style: const TextStyle(
                            fontSize: 13, height: 1.4, fontFamily: 'monospace'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Cost Summary Card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AcadoraTheme.surfaceLight,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: Colors.grey.withAlpha(50)),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('تعداد کل گیرندگان:',
                          style: TextStyle(fontSize: 13)),
                      Text(
                          '${JalaliUtils.toPersianDigits(recipientsCount.toString())} پیامک',
                          style: const TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 13)),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('تعرفه هر پیامک خدماتی:',
                          style: TextStyle(fontSize: 13)),
                      Text(
                          JalaliUtils.formatPrice(_costPerSmsTomans,
                              unit: 'تومان'),
                          style: const TextStyle(fontSize: 13)),
                    ],
                  ),
                  const Divider(height: 20),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('مجموع هزینه ارسال کمپین:',
                          style: TextStyle(
                              fontWeight: FontWeight.bold, fontSize: 14)),
                      Text(
                        JalaliUtils.formatPrice(totalCostTomans, unit: 'تومان'),
                        style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            fontSize: 16,
                            color: AcadoraTheme.primaryDark),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),

            // Send Button
            ElevatedButton.icon(
              onPressed: () {
                widget.onSendCampaign?.call(selectedTemplate.title,
                    selectedAudience, recipientsCount, totalCostTomans);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                        'کمپین «${selectedTemplate.title}» با موفقیت برای ${JalaliUtils.toPersianDigits(recipientsCount.toString())} نفر ارسال شد.'),
                    backgroundColor: AcadoraTheme.successColor,
                  ),
                );
              },
              icon: const Icon(Icons.send_rounded),
              label: const Text('ارسال آنی کمپین پیامکی'),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
