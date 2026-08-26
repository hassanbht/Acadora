import 'package:flutter/material.dart';

class SignaturePadCanvas extends StatefulWidget {
  final ValueChanged<List<Offset?>> onSignatureChanged;
  final VoidCallback onClear;

  const SignaturePadCanvas({
    super.key,
    required this.onSignatureChanged,
    required this.onClear,
  });

  @override
  State<SignaturePadCanvas> createState() => _SignaturePadCanvasState();
}

class _SignaturePadCanvasState extends State<SignaturePadCanvas> {
  final List<Offset?> _points = [];

  @override
  Widget build(BuildContext context) {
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
                if (_points.isEmpty)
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
                    setState(() {
                      _points.add(details.localPosition);
                    });
                    widget.onSignatureChanged(List.from(_points));
                  },
                  onPanUpdate: (details) {
                    setState(() {
                      _points.add(details.localPosition);
                    });
                    widget.onSignatureChanged(List.from(_points));
                  },
                  onPanEnd: (details) {
                    setState(() {
                      _points.add(null);
                    });
                    widget.onSignatureChanged(List.from(_points));
                  },
                  child: CustomPaint(
                    painter: _SignaturePainter(points: _points),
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
              _points.isNotEmpty ? 'امضای ثبت شده (${_points.where((p) => p != null).length} نقطه)' : 'بدون امضا',
              style: TextStyle(fontSize: 11, color: _points.isNotEmpty ? Colors.green.shade800 : Colors.grey),
            ),
            TextButton.icon(
              onPressed: () {
                setState(() {
                  _points.clear();
                });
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
