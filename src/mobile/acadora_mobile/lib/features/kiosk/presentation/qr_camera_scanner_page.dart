import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

/// بررسی اینکه آیا پلتفرم فعلی از اسکن با دوربین توسط mobile_scanner پشتیبانی می‌کند یا خیر.
/// بسته mobile_scanner تنها از Android, iOS, macOS و Web پشتیبانی می‌کند
/// و روی پلتفرم‌های دسکتاپ Windows و Linux پیاده‌سازی نیتیو ندارد.
bool get isCameraScannerSupported {
  if (kIsWeb) return true;
  return defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS ||
      defaultTargetPlatform == TargetPlatform.macOS;
}

/// صفحه اسکن QR/بارکد کیوسک — با تشخیص اولین بارکد معتبر، مقدار متن آن را
/// از طریق Navigator.pop برمی‌گرداند.
/// روی پلتفرم‌های موبایل و وب از دوربین استفاده می‌کند؛
/// روی دسکتاپ (ویندوز) یا در صورت بروز خطای دوربین، فرم ورود بارکدخوان سخت‌افزاری (USB)
/// و دستی با دکمه‌های شبیه‌سازی تست کیوسک ارائه می‌شود تا خطای MissingPluginException رخ ندهد.
class QrCameraScannerPage extends StatefulWidget {
  const QrCameraScannerPage({super.key});

  @override
  State<QrCameraScannerPage> createState() => _QrCameraScannerPageState();
}

class _QrCameraScannerPageState extends State<QrCameraScannerPage> {
  MobileScannerController? _controller;
  bool _handled = false;
  late bool _isManualMode;
  final TextEditingController _textController = TextEditingController();
  final FocusNode _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _isManualMode = !isCameraScannerSupported;
    if (isCameraScannerSupported) {
      _controller = MobileScannerController();
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    _textController.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onDetect(BarcodeCapture capture) {
    if (_handled) return;
    final value = capture.barcodes.firstOrNull?.rawValue;
    if (value == null || value.trim().isEmpty) return;

    _handled = true;
    Navigator.of(context).pop(value.trim());
  }

  void _submitCode([String? directValue]) {
    final value = (directValue ?? _textController.text).trim();
    if (value.isEmpty || _handled) return;
    _handled = true;
    Navigator.of(context).pop(value);
  }

  void _fillSampleUserQr() {
    final nowSec = DateTime.now().toUtc().millisecondsSinceEpoch ~/ 1000;
    final sample =
        'acad://kiosk?uid=USR-DEMO-01&t=DYNAMIC_TOKEN_1405&ts=$nowSec';
    _textController.text = sample;
    _submitCode(sample);
  }

  void _fillSampleStudentCode() {
    const sample = '0011223344';
    _textController.text = sample;
    _submitCode(sample);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF0F172A),
      appBar: AppBar(
        backgroundColor: const Color(0xFF0F172A),
        elevation: 0,
        title: Text(
          _isManualMode
              ? (isCameraScannerSupported
                  ? 'ورود بارکد / اسکنر سخت‌افزاری'
                  : 'بارکدخوان کیوسک (ویندوز)')
              : 'اسکن QR کیوسک',
          style: const TextStyle(color: Colors.white, fontSize: 16),
        ),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          if (isCameraScannerSupported) ...[
            IconButton(
              tooltip: _isManualMode ? 'دوربین' : 'بارکدخوان / کیبورد',
              icon: Icon(
                _isManualMode ? Icons.camera_alt : Icons.keyboard,
                color: Colors.white,
              ),
              onPressed: () {
                setState(() {
                  _isManualMode = !_isManualMode;
                });
              },
            ),
            if (!_isManualMode)
              IconButton(
                tooltip: 'فلاش',
                icon: const Icon(Icons.flash_on, color: Colors.white),
                onPressed: () => _controller?.toggleTorch(),
              ),
          ],
        ],
      ),
      body: _isManualMode ? _buildManualInputView() : _buildCameraScannerView(),
    );
  }

  Widget _buildCameraScannerView() {
    if (_controller == null) {
      return _buildManualInputView();
    }

    return Stack(
      alignment: Alignment.center,
      children: [
        MobileScanner(
          controller: _controller,
          onDetect: _onDetect,
          errorBuilder: (context, error, child) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24.0),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.videocam_off,
                        color: Colors.amber, size: 56),
                    const SizedBox(height: 16),
                    Text(
                      'خطا در راه‌اندازی دوربین: ${error.errorCode.name}',
                      style: const TextStyle(color: Colors.white, fontSize: 14),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 20),
                    ElevatedButton.icon(
                      onPressed: () {
                        setState(() {
                          _isManualMode = true;
                        });
                      },
                      icon: const Icon(Icons.keyboard),
                      label: const Text(
                          'استفاده از بارکدخوان سخت‌افزاری / ورود دستی'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF0D9488),
                        foregroundColor: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        Container(
          width: 260,
          height: 260,
          decoration: BoxDecoration(
            border: Border.all(color: const Color(0xFF0D9488), width: 3),
            borderRadius: BorderRadius.circular(24),
          ),
        ),
        const Positioned(
          bottom: 32,
          child: Text(
            'کد QR کیوسک را مقابل دوربین بگیرید',
            style: TextStyle(color: Colors.white70, fontSize: 13),
          ),
        ),
      ],
    );
  }

  Widget _buildManualInputView() {
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24.0),
        child: Container(
          constraints: const BoxConstraints(maxWidth: 480),
          padding: const EdgeInsets.all(24.0),
          decoration: BoxDecoration(
            color: const Color(0xFF1E293B),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(
                color: const Color(0xFF0D9488).withOpacity(0.5)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.3),
                blurRadius: 16,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFF0D9488).withOpacity(0.2),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: const Icon(
                      Icons.qr_code_scanner,
                      color: Color(0xFF0D9488),
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'ثبت بارکد / QR کد کیوسک',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'پشتیبانی از اسکنر سخت‌افزاری USB و ورود دستی',
                          style:
                              TextStyle(color: Colors.white60, fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              if (!isCameraScannerSupported)
                Container(
                  padding: const EdgeInsets.all(12),
                  margin: const EdgeInsets.only(bottom: 16),
                  decoration: BoxDecoration(
                    color: Colors.blueGrey.withOpacity(0.2),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.blueGrey.shade700),
                  ),
                  child: const Row(
                    children: [
                      Icon(Icons.info_outline,
                          color: Colors.lightBlueAccent, size: 20),
                      SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'در ویندوز دسکتاپ، بارکدخوان‌های USB متصل به سیستم بلافاصله پس از اسکن، متن را ثبت می‌کنند.',
                          style:
                              TextStyle(color: Colors.white70, fontSize: 11),
                        ),
                      ),
                    ],
                  ),
                ),
              TextField(
                controller: _textController,
                focusNode: _focusNode,
                autofocus: true,
                style: const TextStyle(color: Colors.white, fontSize: 14),
                textDirection: TextDirection.ltr,
                decoration: InputDecoration(
                  labelText: 'مقدار بارکد یا توکن QR',
                  labelStyle: const TextStyle(color: Colors.white70),
                  hintText: 'کد را وارد کرده یا با اسکنر بخوانید...',
                  hintStyle:
                      const TextStyle(color: Colors.white30, fontSize: 12),
                  prefixIcon: const Icon(Icons.barcode_reader,
                      color: Color(0xFF0D9488)),
                  suffixIcon: IconButton(
                    icon: const Icon(Icons.clear, color: Colors.white54),
                    onPressed: () => _textController.clear(),
                  ),
                  filled: true,
                  fillColor: const Color(0xFF0F172A),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Colors.white24),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide:
                        const BorderSide(color: Color(0xFF0D9488), width: 2),
                  ),
                ),
                onSubmitted: _submitCode,
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () => _submitCode(),
                icon: const Icon(Icons.check_circle_outline),
                label: const Text('ثبت و ارسال به کیوسک'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF0D9488),
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
              const SizedBox(height: 20),
              const Row(
                children: [
                  Expanded(child: Divider(color: Colors.white24)),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8.0),
                    child: Text(
                      'کلیدهای میانبر تست',
                      style: TextStyle(color: Colors.white38, fontSize: 11),
                    ),
                  ),
                  Expanded(child: Divider(color: Colors.white24)),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _fillSampleUserQr,
                      icon: const Icon(Icons.person_pin,
                          size: 16, color: Colors.amber),
                      label: const Text(
                        'QR کیوسک کاربر',
                        style: TextStyle(color: Colors.amber, fontSize: 11),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Colors.amber),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _fillSampleStudentCode,
                      icon: const Icon(Icons.badge,
                          size: 16, color: Color(0xFF14B8A6)),
                      label: const Text(
                        'بارکد هنرجو',
                        style:
                            TextStyle(color: Color(0xFF14B8A6), fontSize: 11),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFF14B8A6)),
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
