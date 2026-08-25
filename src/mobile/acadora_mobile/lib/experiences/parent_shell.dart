import 'package:flutter/material.dart';
import '../core/theme.dart';

class ParentShell extends StatefulWidget {
  const ParentShell({super.key});

  @override
  State<ParentShell> createState() => _ParentShellState();
}

class _ParentShellState extends State<ParentShell> {
  int _selectedChildIndex = 0;
  final List<String> _children = ['امیرحسین (۱۰ ساله)', 'نازنین (۷ ساله)'];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('پرتال اولیا — آکادورا'),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_active_outlined, color: AcadoraTheme.accent),
            onPressed: () {},
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Children Selector Bar
            Row(
              children: List.generate(_children.length, (index) {
                final isSelected = _selectedChildIndex == index;
                return Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: ChoiceChip(
                    label: Text(_children[index]),
                    selected: isSelected,
                    selectedColor: AcadoraTheme.primary.withValues(alpha: 0.2),
                    labelStyle: TextStyle(
                      color: isSelected ? AcadoraTheme.primary : Colors.grey[700],
                      fontWeight: FontWeight.bold,
                    ),
                    onSelected: (_) => setState(() => _selectedChildIndex = index),
                  ),
                );
              }),
            ),
            const SizedBox(height: 16),

            // Safety Alert / Status Card
            Card(
              color: AcadoraTheme.surfaceDark,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: const BoxDecoration(
                        color: AcadoraTheme.successColor,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.shield_outlined, color: Colors.white, size: 28),
                    ),
                    const SizedBox(width: 14),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'وضعیت حضور امروز: در آموزشگاه',
                            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'ورود به کلاس ساعت ۱۶:۰۲ ثبت گردید.',
                            style: TextStyle(color: Colors.white70, fontSize: 12),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Financial & Installments Section
            const Text('وضعیت شهریه و اقساط', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: const [
                        Text('قسط دوم ترم بهار ۱۴۰۵', style: TextStyle(fontWeight: FontWeight.bold)),
                        Text('۱,۵۰۰,۰۰۰ تومان', style: TextStyle(fontWeight: FontWeight.bold, color: AcadoraTheme.primary)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    const Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('سررسید: ۱۵ اردیبهشت', style: TextStyle(color: Colors.grey, fontSize: 13)),
                        Text('وضعیت: در انتظار پرداخت', style: TextStyle(color: AcadoraTheme.accent, fontSize: 13, fontWeight: FontWeight.w600)),
                      ],
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton.icon(
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('در حال انتقال به درگاه امن PayPing...')),
                          );
                        },
                        icon: const Icon(Icons.payment),
                        label: const Text('پرداخت آنلاین با درگاه PayPing'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            // Child Artwork Gallery (ICP Feature)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text('گالری آثار و پیشرفت هنرجو', style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
                TextButton(onPressed: () {}, child: const Text('مشاهده همه')),
              ],
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 140,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  _buildArtworkCard('نقاشی آبرنگ بهاره', 'جلسه سوم'),
                  _buildArtworkCard('طراحی پرتره با مداد', 'جلسه دوم'),
                  _buildArtworkCard('ترکیب رنگ اکریلیک', 'جلسه اول'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildArtworkCard(String title, String session) {
    return Container(
      width: 150,
      margin: const EdgeInsets.only(left: 12),
      decoration: BoxDecoration(
        color: Colors.grey[200],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[300]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: const BorderRadius.vertical(top: Radius.circular(12)),
              ),
              child: const Center(child: Icon(Icons.image, size: 36, color: Colors.grey)),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12), maxLines: 1),
                Text(session, style: const TextStyle(color: Colors.grey, fontSize: 11)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
