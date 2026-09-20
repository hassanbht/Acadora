import 'dart:io';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:share_plus/share_plus.dart';

/// سرویس جامع تولید، خروجی و اشتراک‌گذاری اسناد، کارنامه‌ها و گواهی‌نامه‌ها
class DocumentExportService {
  DocumentExportService._();

  /// تبدیل فریم ویجت به بایت‌های تصویر PNG با کیفیت رندر بالا (3.0 pixel ratio)
  static Future<Uint8List?> captureWidgetToPng(GlobalKey boundaryKey) async {
    try {
      final context = boundaryKey.currentContext;
      if (context == null) return null;

      final boundary = context.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) return null;

      final ui.Image image = await boundary.toImage(pixelRatio: 3.0);
      final ByteData? byteData =
          await image.toByteData(format: ui.ImageByteFormat.png);
      return byteData?.buffer.asUint8List();
    } catch (e) {
      debugPrint('DocumentExportService.captureWidgetToPng error: $e');
      return null;
    }
  }

  /// تولید سند PDF استاندارد تک‌صفحه یا چندصفحه از بایت‌های تصویر رندر شده
  static Future<Uint8List> generatePdfFromImageBytes(
    Uint8List pngBytes, {
    String documentTitle = 'سند رسمی',
  }) async {
    final pdf = pw.Document(title: documentTitle);
    final pdfImage = pw.MemoryImage(pngBytes);

    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(16),
        build: (pw.Context context) {
          return pw.Center(
            child: pw.Image(pdfImage, fit: pw.BoxFit.contain),
          );
        },
      ),
    );

    return pdf.save();
  }

  /// اشتراک‌گذاری مستقیم فایل تصویر در پیام‌رسان‌ها (واتساپ، تلگرام، ایتا، بله، ایمیل و...)
  static Future<bool> shareImageFile({
    required Uint8List bytes,
    required String fileName,
    required String text,
    String? subject,
  }) async {
    try {
      final cleanName =
          fileName.toLowerCase().endsWith('.png') ? fileName : '$fileName.png';

      if (kIsWeb) {
        final xFile = XFile.fromData(
          bytes,
          mimeType: 'image/png',
          name: cleanName,
        );
        await Share.shareXFiles([xFile], text: text, subject: subject);
        return true;
      }

      final tempDir = await getTemporaryDirectory();
      final file = File('${tempDir.path}/$cleanName');
      await file.writeAsBytes(bytes);

      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'image/png', name: cleanName)],
        text: text,
        subject: subject,
      );
      return true;
    } catch (e) {
      debugPrint('DocumentExportService.shareImageFile error: $e');
      // فالبک به اشتراک‌گذاری متنی
      try {
        await Share.share(text, subject: subject);
        return true;
      } catch (_) {
        return false;
      }
    }
  }

  /// اشتراک‌گذاری فایل PDF رسمی در پیام‌رسان‌ها و برنامه‌ها
  static Future<bool> sharePdfFile({
    required Uint8List bytes,
    required String fileName,
    required String text,
    String? subject,
  }) async {
    try {
      final cleanName =
          fileName.toLowerCase().endsWith('.pdf') ? fileName : '$fileName.pdf';

      if (kIsWeb) {
        final xFile = XFile.fromData(
          bytes,
          mimeType: 'application/pdf',
          name: cleanName,
        );
        await Share.shareXFiles([xFile], text: text, subject: subject);
        return true;
      }

      final tempDir = await getTemporaryDirectory();
      final file = File('${tempDir.path}/$cleanName');
      await file.writeAsBytes(bytes);

      await Share.shareXFiles(
        [XFile(file.path, mimeType: 'application/pdf', name: cleanName)],
        text: text,
        subject: subject,
      );
      return true;
    } catch (e) {
      debugPrint('DocumentExportService.sharePdfFile error: $e');
      try {
        await Share.share(text, subject: subject);
        return true;
      } catch (_) {
        return false;
      }
    }
  }

  /// نمایش کادر چاپ و ذخیره سیستمی سند PDF (Print / Save to PDF)
  static Future<bool> printOrSavePdf({
    required Uint8List pdfBytes,
    required String documentName,
  }) async {
    try {
      return await Printing.layoutPdf(
        onLayout: (PdfPageFormat format) async => pdfBytes,
        name: documentName,
      );
    } catch (e) {
      debugPrint('DocumentExportService.printOrSavePdf error: $e');
      return false;
    }
  }

  /// کپی لینک استعلام برخط در کلیپ‌بورد همراه با فیدبک
  static void copyVerificationLink(
    BuildContext context,
    String url, {
    String message = 'لینک استعلام برخط کپی گردید.',
  }) {
    final messenger = ScaffoldMessenger.of(context);
    Clipboard.setData(ClipboardData(text: url));
    messenger.showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(Icons.check_circle, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(message)),
          ],
        ),
        backgroundColor: const Color(0xFF0D9488),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  /// نمایش برگه گزینه‌های رسمی اشتراک‌گذاری، دریافت PDF و تصویر
  static void showDocumentShareSheet({
    required BuildContext context,
    required GlobalKey boundaryKey,
    required String title,
    required String documentFileName,
    required String verificationUrl,
    required String shareMessage,
    String? subject,
    VoidCallback? onPdfGeneratedHook,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => _DocumentShareBottomSheet(
        boundaryKey: boundaryKey,
        title: title,
        documentFileName: documentFileName,
        verificationUrl: verificationUrl,
        shareMessage: shareMessage,
        subject: subject,
        onPdfGeneratedHook: onPdfGeneratedHook,
      ),
    );
  }
}

class _DocumentShareBottomSheet extends StatefulWidget {
  final GlobalKey boundaryKey;
  final String title;
  final String documentFileName;
  final String verificationUrl;
  final String shareMessage;
  final String? subject;
  final VoidCallback? onPdfGeneratedHook;

  const _DocumentShareBottomSheet({
    required this.boundaryKey,
    required this.title,
    required this.documentFileName,
    required this.verificationUrl,
    required this.shareMessage,
    this.subject,
    this.onPdfGeneratedHook,
  });

  @override
  State<_DocumentShareBottomSheet> createState() =>
      _DocumentShareBottomSheetState();
}

class _DocumentShareBottomSheetState extends State<_DocumentShareBottomSheet> {
  bool _isLoading = false;
  String _loadingMessage = '';

  Future<Uint8List?> _getCapturedPng() async {
    return await DocumentExportService.captureWidgetToPng(widget.boundaryKey);
  }

  Future<Uint8List> _getGeneratedPdf(Uint8List? pngBytes) async {
    if (pngBytes != null) {
      return await DocumentExportService.generatePdfFromImageBytes(
        pngBytes,
        documentTitle: widget.title,
      );
    }

    // فالبک سند PDF متنی استاندارد در صورت عدم دسترسی به بوم گرافیکی
    final pdf = pw.Document(title: widget.title);
    pdf.addPage(
      pw.Page(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(32),
        build: (context) => pw.Center(
          child: pw.Column(
            mainAxisAlignment: pw.MainAxisAlignment.center,
            children: [
              pw.Text(widget.title, style: const pw.TextStyle(fontSize: 18)),
              pw.SizedBox(height: 16),
              pw.Text(widget.shareMessage,
                  style: const pw.TextStyle(fontSize: 12)),
              pw.SizedBox(height: 24),
              pw.Text('کد رهگیری و استعلام: ${widget.verificationUrl}'),
            ],
          ),
        ),
      ),
    );
    return pdf.save();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Header
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: const Color(0xFF0D9488).withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child:
                    const Icon(Icons.share, color: Color(0xFF0D9488), size: 26),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      style: const TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                    Text(
                      widget.documentFileName,
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade600,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),

          const Divider(height: 28),

          if (_isLoading) ...[
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24),
              child: Column(
                children: [
                  const CircularProgressIndicator(color: Color(0xFF0D9488)),
                  const SizedBox(height: 14),
                  Text(
                    _loadingMessage,
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                  ),
                ],
              ),
            ),
          ] else ...[
            // گزینه ۱: اشتراک به صورت تصویر PNG با کیفیت بالا
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: Colors.grey.shade200),
              ),
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF3C7),
                  borderRadius: BorderRadius.circular(10),
                ),
                child:
                    const Icon(Icons.image_outlined, color: Color(0xFFD97706)),
              ),
              title: const Text(
                'اشتراک‌گذاری تصویر باکیفیت (PNG)',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              subtitle: const Text(
                'ارسال مستقیم به عنوان عکس در پیام‌رسان‌ها (واتساپ، ایتا، بله، تلگرام)',
                style: TextStyle(fontSize: 11),
              ),
              onTap: () async {
                setState(() {
                  _isLoading = true;
                  _loadingMessage = 'در حال ساخت فایل تصویر باکیفیت...';
                });
                final pngBytes = await _getCapturedPng();
                if (!mounted) return;

                if (pngBytes != null) {
                  await DocumentExportService.shareImageFile(
                    bytes: pngBytes,
                    fileName: widget.documentFileName,
                    text:
                        '${widget.shareMessage}\n\nلینک استعلام برخط:\n${widget.verificationUrl}',
                    subject: widget.subject ?? widget.title,
                  );
                } else {
                  await Share.share(
                    '${widget.shareMessage}\n\nلینک استعلام برخط:\n${widget.verificationUrl}',
                    subject: widget.subject ?? widget.title,
                  );
                }

                if (mounted) Navigator.pop(context);
              },
            ),

            const SizedBox(height: 10),

            // گزینه ۲: اشتراک فایل PDF رسمی
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: Colors.grey.shade200),
              ),
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(10),
                ),
                child:
                    const Icon(Icons.picture_as_pdf, color: Color(0xFF2563EB)),
              ),
              title: const Text(
                'اشتراک‌گذاری فایل رسمی (PDF)',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              subtitle: const Text(
                'ارسال فایل PDF استاندارد با مهر و امضای دیجیتال برای اولیا یا سازمان',
                style: TextStyle(fontSize: 11),
              ),
              onTap: () async {
                setState(() {
                  _isLoading = true;
                  _loadingMessage = 'در حال تولید سند رسمی PDF...';
                });
                final pngBytes = await _getCapturedPng();
                final pdfBytes = await _getGeneratedPdf(pngBytes);
                widget.onPdfGeneratedHook?.call();

                if (!mounted) return;

                await DocumentExportService.sharePdfFile(
                  bytes: pdfBytes,
                  fileName: widget.documentFileName,
                  text:
                      '${widget.shareMessage}\n\nلینک استعلام برخط:\n${widget.verificationUrl}',
                  subject: widget.subject ?? widget.title,
                );

                if (mounted) Navigator.pop(context);
              },
            ),

            const SizedBox(height: 10),

            // گزینه ۳: چاپ مستقیم یا ذخیره در حافظه دستگاه
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: Colors.grey.shade200),
              ),
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(10),
                ),
                child:
                    const Icon(Icons.print_outlined, color: Color(0xFF059669)),
              ),
              title: const Text(
                'پیش‌نمایش چاپ و ذخیره در دستگاه (Print / PDF)',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              subtitle: const Text(
                'باز کردن پنجره استاندارد پرینت یا ذخیره مستقیم به عنوان فایل PDF در پوشه دانلودها',
                style: TextStyle(fontSize: 11),
              ),
              onTap: () async {
                setState(() {
                  _isLoading = true;
                  _loadingMessage = 'در حال آماده‌سازی پنجره پرینت و ذخیره...';
                });
                final pngBytes = await _getCapturedPng();
                final pdfBytes = await _getGeneratedPdf(pngBytes);
                widget.onPdfGeneratedHook?.call();

                if (!mounted) return;

                await DocumentExportService.printOrSavePdf(
                  pdfBytes: pdfBytes,
                  documentName: widget.documentFileName,
                );

                if (mounted) Navigator.pop(context);
              },
            ),

            const SizedBox(height: 10),

            // گزینه ۴: کپی لینک اختصاصی استعلام
            ListTile(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
                side: BorderSide(color: Colors.grey.shade200),
              ),
              leading: Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.grey.shade100,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.copy, color: Colors.grey.shade700),
              ),
              title: const Text(
                'کپی لینک استعلام و مشاهده برخط',
                style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
              ),
              subtitle: Text(
                widget.verificationUrl,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontSize: 10, fontFamily: 'monospace'),
              ),
              onTap: () {
                final messenger = ScaffoldMessenger.of(context);
                Navigator.pop(context);
                Clipboard.setData(ClipboardData(text: widget.verificationUrl));
                messenger.showSnackBar(
                  SnackBar(
                    content: const Row(
                      children: [
                        Icon(Icons.check_circle, color: Colors.white, size: 20),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'لینک استعلام برخط کپی شد و آماده ارسال به اولیا می‌باشد.',
                          ),
                        ),
                      ],
                    ),
                    backgroundColor: const Color(0xFF0D9488),
                    behavior: SnackBarBehavior.floating,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10),
                    ),
                    duration: const Duration(seconds: 2),
                  ),
                );
              },
            ),
          ],
        ],
      ),
    );
  }
}
