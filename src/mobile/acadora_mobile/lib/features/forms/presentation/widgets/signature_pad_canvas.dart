import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final signatureCanvasPointsProvider =
    StateProvider.autoDispose<List<Offset?>>((ref) => []);

class SignaturePadCanvas extends ConsumerStatefulWidget {
  final ValueChanged<List<Offset?>> onSignatureChanged;
  final VoidCallback onClear;

  const SignaturePadCanvas({
    super.key,
    required this.onSignatureChanged,
    required this.onClear,
  });

  @override
  ConsumerState<SignaturePadCanvas> createState() => _SignaturePadCanvasState();
}

class _SignaturePadCanvasState extends ConsumerState<SignaturePadCanvas> {


  @override
  Widget build(BuildContext context) {
    final points = ref.watch(signatureCanvasPointsProvider);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          height: 160,
          width: double.infinity,
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: const Color(0xFF0D9488), width: 1.5),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Stack(
              children: [
                if (points.isEmpty)
                  const Center(
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.draw, color: Colors.grey, size: 20),
                        SizedBox(width: 8),
                        Text(
                          'انگشت یا قلم نوری خود را در این کادر جهت امضا حرکت دهید',
                          style: TextStyle(color: Colors.grey, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                GestureDetector(
                  onPanStart: (details) {
                    final current = ref.read(signatureCanvasPointsProvider);
                    final updated = [...current, details.localPosition];
                    ref.read(signatureCanvasPointsProvider.notifier).state = updated;
                    widget.onSignatureChanged(updated);
                  },
                  onPanUpdate: (details) {
                    final current = ref.read(signatureCanvasPointsProvider);
                    final updated = [...current, details.localPosition];
                    ref.read(signatureCanvasPointsProvider.notifier).state = updated;
                    widget.onSignatureChanged(updated);
                  },
                  onPanEnd: (details) {
                    final current = ref.read(signatureCanvasPointsProvider);
                    final updated = [...current, null];
                    ref.read(signatureCanvasPointsProvider.notifier).state = updated;
                    widget.onSignatureChanged(updated);
                  },
                  child: CustomPaint(
                    painter: _SignaturePainter(points: points),
                    size: Size.infinite,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              points.isNotEmpty ? 'امضای ثبت شده (${points.where((p) => p != null).length} نقطه)' : 'بدون امضا',
              style: TextStyle(fontSize: 11, color: points.isNotEmpty ? Colors.green.shade800 : Colors.grey),
            ),
            TextButton.icon(
              onPressed: () {
                ref.read(signatureCanvasPointsProvider.notifier).state = [];
                widget.onClear();
              },
              icon: const Icon(Icons.refresh, size: 16, color: Colors.red),
              label: const Text('پاک کردن و امضای مجدد', style: TextStyle(fontSize: 12, color: Colors.red)),
            ),
          ],
        ),
      ],
    );
  }
}

class _SignaturePainter extends CustomPainter {
  final List<Offset?> points;

  _SignaturePainter({required this.points});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = const Color(0xFF0F172A)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3.0;

    for (int i = 0; i < points.length - 1; i++) {
      if (points[i] != null && points[i + 1] != null) {
        canvas.drawLine(points[i]!, points[i + 1]!, paint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SignaturePainter oldDelegate) => true;
}
