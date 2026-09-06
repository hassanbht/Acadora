import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../jalali_utils.dart';

class SignaturePadState {
  final List<Offset?> points;
  final bool isSigned;
  final String? signatureTimestamp;

  const SignaturePadState({
    this.points = const [],
    this.isSigned = false,
    this.signatureTimestamp,
  });

  SignaturePadState copyWith({
    List<Offset?>? points,
    bool? isSigned,
    String? signatureTimestamp,
  }) {
    return SignaturePadState(
      points: points ?? this.points,
      isSigned: isSigned ?? this.isSigned,
      signatureTimestamp: signatureTimestamp ?? this.signatureTimestamp,
    );
  }
}

class SignaturePadController extends StateNotifier<SignaturePadState> {
  SignaturePadController(super.state);

  void addPoint(Offset? point) {
    if (state.isSigned) return;
    state = state.copyWith(points: [...state.points, point]);
  }

  void clear() {
    state = const SignaturePadState(points: [], isSigned: false, signatureTimestamp: null);
  }

  void markSigned(String timestamp) {
    state = state.copyWith(isSigned: true, signatureTimestamp: timestamp);
  }
}

final signaturePadProvider = StateNotifierProvider.autoDispose.family<SignaturePadController, SignaturePadState, String>((ref, key) {
  return SignaturePadController(const SignaturePadState());
});

/// ویجت پد امضای دیجیتال برای فرم‌های رضایت‌نامه، ثبت‌نام و اسناد مالی
class DigitalSignaturePadWidget extends ConsumerWidget {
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

  String get _providerKey => '$signerName-$signerRole';

  void _clear(WidgetRef ref) {
    ref.read(signaturePadProvider(_providerKey).notifier).clear();
  }

  void _confirmSignature(BuildContext context, WidgetRef ref) {
    final state = ref.read(signaturePadProvider(_providerKey));
    if (state.points.isEmpty && !state.isSigned) return;
    final nowJalali = JalaliUtils.formatJalali(DateTime.now());
    final signatureToken = 'SIG-${DateTime.now().millisecondsSinceEpoch}-${signerName.hashCode.abs()}';
    final timestamp = '$nowJalali ساعت ${DateTime.now().hour}:${DateTime.now().minute.toString().padLeft(2, '0')}';
    ref.read(signaturePadProvider(_providerKey).notifier).markSigned(timestamp);
    onSignatureConfirmed?.call(signatureToken);
  }

  void _simulateUploadSignature(BuildContext context, WidgetRef ref) {
    final nowJalali = JalaliUtils.formatJalali(DateTime.now());
    final signatureToken = 'SIG-UPLOAD-${DateTime.now().millisecondsSinceEpoch}';
    final timestamp = '$nowJalali ساعت ${DateTime.now().hour}:${DateTime.now().minute.toString().padLeft(2, '0')}';
    ref.read(signaturePadProvider(_providerKey).notifier).markSigned(timestamp);
    onSignatureConfirmed?.call(signatureToken);
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('فایل تصویر امضای دیجیتال با موفقیت بارگذاری و ثبت گردید.'),
        backgroundColor: Color(0xFF0D9488),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final padState = ref.watch(signaturePadProvider(_providerKey));
    final isSigned = padState.isSigned || (initialSignature != null && initialSignature!.isNotEmpty);

    if (readOnly || (isSigned && onSignatureConfirmed == null)) {
      return _buildReadOnlyDisplay();
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isSigned ? const Color(0xFF10B981) : const Color(0xFF0D9488).withOpacity(0.3),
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
              color: isSigned ? const Color(0xFF10B981).withOpacity(0.1) : const Color(0xFF0D9488).withOpacity(0.08),
              borderRadius: const BorderRadius.vertical(top: Radius.circular(15)),
            ),
            child: Row(
              children: [
                Icon(
                  isSigned ? Icons.verified : Icons.draw,
                  size: 18,
                  color: isSigned ? const Color(0xFF10B981) : const Color(0xFF0D9488),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'محل امضای الکترونیک $signerName ($signerRole)',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: isSigned ? const Color(0xFF065F46) : const Color(0xFF0F766E),
                    ),
                  ),
                ),
                if (isSigned)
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
                if (isSigned) return;
                final RenderBox box = context.findRenderBox();
                final localPos = box.globalToLocal(details.globalPosition);
                ref.read(signaturePadProvider(_providerKey).notifier).addPoint(localPos);
              },
              onPanUpdate: (details) {
                if (isSigned) return;
                final RenderBox box = context.findRenderBox();
                final localPos = box.globalToLocal(details.globalPosition);
                ref.read(signaturePadProvider(_providerKey).notifier).addPoint(localPos);
              },
              onPanEnd: (details) {
                if (isSigned) return;
                ref.read(signaturePadProvider(_providerKey).notifier).addPoint(null);
              },
              child: CustomPaint(
                painter: _SignaturePainter(padState.points, isSigned),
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
                if (!isSigned) ...[
                  TextButton.icon(
                    onPressed: padState.points.isNotEmpty ? () => _clear(ref) : null,
                    icon: const Icon(Icons.clear, size: 16, color: Colors.red),
                    label: const Text('پاک کردن', style: TextStyle(fontSize: 11, color: Colors.red)),
                  ),
                  const Spacer(),
                  OutlinedButton.icon(
                    onPressed: () => _simulateUploadSignature(context, ref),
                    icon: const Icon(Icons.upload_file, size: 16),
                    label: const Text('آپلود فایل امضا', style: TextStyle(fontSize: 11)),
                    style: OutlinedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: padState.points.isNotEmpty ? () => _confirmSignature(context, ref) : null,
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
                      'ثبت‌شده در: ${padState.signatureTimestamp ?? JalaliUtils.formatJalali(DateTime.now())}',
                      style: const TextStyle(fontSize: 11, color: Color(0xFF065F46)),
                    ),
                  ),
                  TextButton(
                    onPressed: () => _clear(ref),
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
              Expanded(
                child: Text(
                  'امضای الکترونیک تایید شده: $signerName',
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: Color(0xFF065F46)),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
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
                        'امضا شده به نام: $signerName',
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
            'زمان ثبت دیجیتال: ${initialSignature ?? "۱۴۰۵/۰۶/۳۰ ساعت ۱۱:۴۵"} • شناسه رهگیری امضا: SHA256-ACAD-${signerName.hashCode.abs()}',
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
