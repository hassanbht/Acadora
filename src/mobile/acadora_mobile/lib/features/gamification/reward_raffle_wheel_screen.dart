import 'package:flutter/material.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class RewardRaffleWheelScreen extends StatefulWidget {
  final int initialCoins;
  final Function(String prize, int remainingCoins)? onWinPrize;

  const RewardRaffleWheelScreen({
    super.key,
    this.initialCoins = 120,
    this.onWinPrize,
  });

  @override
  State<RewardRaffleWheelScreen> createState() => _RewardRaffleWheelScreenState();
}

class _RewardRaffleWheelScreenState extends State<RewardRaffleWheelScreen> with SingleTickerProviderStateMixin {
  late int _coins;
  bool _isSpinning = false;
  late AnimationController _controller;
  final List<String> _prizes = [
    'ست ماژیک حرفه‌ای تاچ ۲۴ رنگ',
    'بن تخفیف ۲۰۰ هزار تومانی ورکشاپ',
    'دفتر طراحی و مداد فابرکاستل',
    'کتاب کمیک و داستان‌نویسی تصویری',
  ];

  @override
  void initState() {
    super.initState();
    _coins = widget.initialCoins;
    _controller = AnimationController(vsync: this, duration: const Duration(seconds: 2));
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _spinWheel() {
    if (_coins < 50 || _isSpinning) return;

    setState(() {
      _isSpinning = true;
      _coins -= 50;
    });

    _controller.forward(from: 0.0).then((_) {
      setState(() => _isSpinning = false);
      final won = _prizes[0];
      widget.onWinPrize?.call(won, _coins);

      showDialog(
        context: context,
        builder: (ctx) => AlertDialog(
          title: const Text('🎉 تبریک! جایزه برنده شدید!'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.card_giftcard, color: AcadoraTheme.accent, size: 48),
              const SizedBox(height: 10),
              Text(won, textAlign: TextAlign.center, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              const SizedBox(height: 8),
              const Text('کد هدیه برای دریافت از دبیرخانه برای شما پیامک شد.', style: TextStyle(fontSize: 11, color: Colors.grey)),
            ],
          ),
          actions: [
            ElevatedButton(onPressed: () => Navigator.pop(ctx), child: const Text('عالیه! دریافت جایزه')),
          ],
        ),
      );
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('گردونه شانس و جوایز پایان ترم'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // Coin Balance Card
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
              decoration: BoxDecoration(
                color: AcadoraTheme.primaryDark,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.monetization_on, color: Colors.amber, size: 24),
                  const SizedBox(width: 8),
                  Text(
                    'موجودی سکه‌ها: ${JalaliUtils.toPersianDigits(_coins.toString())} سکه طلایی',
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),

            // Wheel Visual Animation
            RotationTransition(
              turns: Tween(begin: 0.0, end: 5.0).animate(CurvedAnimation(parent: _controller, curve: Curves.easeOutQuart)),
              child: Container(
                width: 220,
                height: 220,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: const SweepGradient(
                    colors: [Colors.amber, Colors.deepOrange, Colors.purple, Colors.teal, Colors.amber],
                  ),
                  boxShadow: [
                    BoxShadow(color: Colors.black.withAlpha(40), blurRadius: 16, spreadRadius: 4),
                  ],
                ),
                child: const Center(
                  child: CircleAvatar(
                    radius: 36,
                    backgroundColor: Colors.white,
                    child: Icon(Icons.star, color: Colors.amber, size: 36),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 30),

            // Prizes List
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('جوایز ارزنده این فصل:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                    const SizedBox(height: 8),
                    ..._prizes.map((p) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4),
                          child: Row(
                            children: [
                              const Icon(Icons.card_giftcard, size: 16, color: AcadoraTheme.primary),
                              const SizedBox(width: 8),
                              Expanded(child: Text(p, style: const TextStyle(fontSize: 12))),
                            ],
                          ),
                        )),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),

            ElevatedButton.icon(
              onPressed: _coins >= 50 && !_isSpinning ? _spinWheel : null,
              icon: const Icon(Icons.play_arrow),
              label: const Text('چرخاندن گردونه (کسر ۵۰ سکه)'),
              style: ElevatedButton.styleFrom(
                minimumSize: const Size.fromHeight(48),
                backgroundColor: AcadoraTheme.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
