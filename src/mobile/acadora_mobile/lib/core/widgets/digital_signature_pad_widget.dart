import 'package:flutter/material.dart';
import '../jalali_utils.dart';

/// ویجت پد امضای دیجیتال برای فرم‌های رضایت‌نامه، ثبت‌نام و اسناد مالی
class DigitalSignaturePadWidget extends StatefulWidget {
  final String signerName;
  final String signerRole;
  final String? initialSignature;
  final bool readOnly;
  final ValueChanged<String>? onSignatureConfirmed;

  const DigitalSignaturePadWidget({
    super.key,
    required this.signerName,
    this.signerRole = 'ولی / سرپرست قانونی',
    this.initialSignature,
    this.readOnly = false,
    this.onSignatureConfirmed,
  });

  @override
  State<DigitalSignaturePadWidget> createState() => _DigitalSignaturePadWidgetState();
}

class _DigitalSignaturePadWidgetState extends State<DigitalSignaturePadWidget> {
  final List<Offset?> _points = [];
  bool _isSigned = false;
  String? _signatureTimestamp;

  @override
  void initState() {
    super.initState();
    if (widget.initialSignature != null && widget.initialSignature!.isNotEmpty) {
      _isSigned = true;
      _signatureTimestamp = JalaliUtils.formatJalali(DateTime.now());
    }
  }

  void _clear() {
    setState(() {
      _points.clear();
      _isSigned = false;
      _signatureTimestamp = null;
    });
  }

  void _confirmSignature() {
    if (_points.isEmpty && !_isSigned) return;
    final nowJalali = JalaliUtils.formatJalali(DateTime.now());
    final signatureToken = 'SIG-${DateTime.now().millisecondsSinceEpoch}-${widget.signerName.hashCode.abs()}';
    setState(() {
      _isSigned = true;
      _signatureTimestamp = '$nowJalali ساعت ${DateTime.now().hour}:${DateTime.now().minute.toString().padLeft(2, '0')}';
    });
    widget.onSignatureConfirmed?.call(signatureToken);
  }

  void _simulateUploadSignature() {
    final nowJalali = JalaliUtils.formatJalali(DateTime.now());
    final signatureToken = 'SIG-UPLOAD-${DateTime.now().millisecondsSinceEpoch}';
    setState(() {
      _isSigned = true;
      _signatureTimestamp = '$nowJalali ساعت ${DateTime.now().hour}:${DateTime.now().minute.toString().padLeft(2, '0')}';
    });
    widget.onSignatureConfirmed?.call(signatureToken);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('فایل تصویر امضای دیجیتال با موفقیت بارگذاری و ثبت گردید.'),
        backgroundColor: Color(0xFF0D9488),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.readOnly || (_isSigned && widget.onSignatureConfirmed == null)) {
      return _buildReadOnlyDisplay();
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: _isSigned ? const Color(0xFF10B981) : const Color(0xFF0D9488).withOpacity(0.3),
          width: 1.5,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Header Bar
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: _isSigned ? const Color(0xFF10B981).withOpacity(0.1) : const Color(0xFF0D9488).withOpacity(0.08),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(15)),
            ),
            child: Row(
              children: [
                Icon(
                  _isSigned ? Icons.verified : Icons.draw,
                  size: 18,
                  color: _isSigned ? const Color(0xFF10B981) : const Color(0xFF0D9488),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'محل امضای الکترونیک ${widget.signerName} (${widget.signerRole})',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: _isSigned ? const Color(0xFF065F46) : const Color(0xFF0F766E),
                    ),
                  ),
                ),
                if (_isSigned)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: const Text(
                      'امضا ثبت شد',
                      style: TextStyle(fontSize: 10, color: Color(0xFF10B981), fontWeight: FontWeight.bold),
                    ),
                  ),
              ],
            ),
          ),

          // Canvas Area
          Container(
            height: 150,
            color: Colors.grey.shade50,
            child: GestureDetector(
              onPanStart: (details) {
                if (_isSigned) return;
                final RenderBox box = context.findRenderBox();
                final localPos = box.globalToLocal(details.globalPosition);
                setState(() {
                  _points.add(localPos);
                });
              },
              onPanUpdate: (details) {
                if (_isSigned) return;
                final RenderBox box = context.findRenderBox();
                final localPos = box.globalToLocal(details.globalPosition);
                setState(() {
                  _points.add(localPos);
                });
              },
              onPanEnd: (details) {
                if (_isSigned) return;
                setState(() {
                  _points.add(null);
                });
              },
              child: CustomPaint(
                painter: _SignaturePainter(_points, _isSigned),
                size: Size.infinite,
              ),
            ),
          ),

          // Action Toolbar
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(15)),
              border: Border(top: BorderSide(color: Colors.grey.shade200)),
            ),
            child: Row(
              children: [
                if (!_isSigned) ...[
                  TextButton.icon(
                    onPressed: _points.isNotEmpty ? _clear : null,
                    icon: const Icon(Icons.clear, size: 16, color: Colors.red),
                    label: const Text('پاک کردن', style: TextStyle(fontSize: 11, color: Colors.red)),
                  ),
                  const Spacer(),
                  OutlinedButton.icon(
                    onPressed: _simulateUploadSignature,
                    icon: const Icon(Icons.upload_file, size: 16),
                    label: const Text('آپلود فایل امضا', style: TextStyle(fontSize: 11)),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: _points.isNotEmpty ? _confirmSignature : null,
                    icon: const Icon(Icons.check, size: 16),
                    label: const Text('تایید امضا', style: TextStyle(fontSize: 11)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0D9488),
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                    ),
                  ),
                ] else ...[
                  const Icon(Icons.check_circle, color: Color(0xFF10B981), size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'ثبت‌شده در: ${_signatureTimestamp ?? ""}',
                      style: const TextStyle(fontSize: 11, color: Color(0xFF065F46)),
                    ),
                  ),
                  TextButton(
                    onPressed: _clear,
                    child: const Text('امضای مجدد', style: TextStyle(fontSize: 11)),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildReadOnlyDisplay() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF0FDF4),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFF10B981).withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.verified, color: Color(0xFF10B981), size: 18),
              const SizedBox(width: 8),
              Text(
                'امضای الکترونیک تایید شده: ${widget.signerName}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Color(0xFF065F46)),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(color: const Color(0xFF10B981).withOpacity(0.3)),
                ),
                child: const Text(
                  'معتبر و غیرقابل‌انکار',
                  style: TextStyle(fontSize: 9, color: Color(0xFF10B981), fontWeight: FontWeight.bold),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Container(
            height: 70,
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: Stack(
              alignment: Alignment.center,
              children: [
                // Simulated digital signature graphic
                Positioned(
                  left: 20,
                  right: 20,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.draw, size: 28, color: Color(0xFF0D9488)),
                      const SizedBox(width: 12),
                      Text(
                        'امضا شده به نام: ${widget.signerName}',
                        style: const TextStyle(
                          fontFamily: 'Courier',
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF0F766E),
                          fontStyle: FontStyle.italic,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          Text(
            'زمان ثبت دیجیتال: ${_signatureTimestamp ?? "۱۴۰۵/۰۶/۳۰ ساعت ۱۱:۴۵"} • شناسه رهگیری امضا: SHA256-ACAD-${widget.signerName.hashCode.abs()}',
            style: TextStyle(fontSize: 10, color: Colors.grey.shade700),
          ),
        ],
      ),
    );
  }
}

extension RenderBoxExtension on BuildContext {
  RenderBox findRenderBox() => findRenderObject() as RenderBox;
}

class _SignaturePainter extends CustomPainter {
  final List<Offset?> points;
  final bool isConfirmed;

  _SignaturePainter(this.points, this.isConfirmed);

  @override
  void paint(Canvas canvas, Size size) {
    // Watermark signature line
    final linePaint = Paint()
      ..color = Colors.grey.shade300
      ..strokeWidth = 1.0;
    canvas.drawLine(
      Offset(20, size.height - 30),
      Offset(size.width - 20, size.height - 30),
      linePaint,
    );

    final signaturePaint = Paint()
      ..color = isConfirmed ? const Color(0xFF065F46) : const Color(0xFF0D9488)
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 3.0;

    for (int i = 0; i < points.length - 1; i++) {
      if (points[i] != null && points[i + 1] != null) {
        canvas.drawLine(points[i]!, points[i + 1]!, signaturePaint);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _SignaturePainter oldDelegate) => true;
}
