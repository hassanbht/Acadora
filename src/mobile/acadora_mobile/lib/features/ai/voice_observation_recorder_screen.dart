import 'package:flutter/material.dart';
import '../../core/jalali_utils.dart';
import '../../core/theme.dart';

class VoiceObservationRecorderScreen extends StatefulWidget {
  final String studentName;
  final String courseName;
  final Function(String transcription, int score)? onSaveObservation;

  const VoiceObservationRecorderScreen({
    super.key,
    this.studentName = 'آرتین بهتویی',
    this.courseName = 'تصویرسازی دیجیتال پیشرفته',
    this.onSaveObservation,
  });

  @override
  State<VoiceObservationRecorderScreen> createState() => _VoiceObservationRecorderScreenState();
}

class _VoiceObservationRecorderScreenState extends State<VoiceObservationRecorderScreen> {
  bool _isRecording = false;
  bool _isTranscribed = false;
  String _transcription = '';
  final List<String> _tags = ['تسلط به قلم نوری', 'خلاقیت در رنگ‌آمیزی', 'تحویل به‌موقع تکلیف'];
  final int _suggestedScore = 95;

  void _toggleRecording() {
    setState(() {
      if (!_isRecording) {
        _isRecording = true;
        _isTranscribed = false;
        _transcription = '';
      } else {
        _isRecording = false;
        _isTranscribed = true;
        _transcription = 'هنرجو در کارگاه امروز تسلط بسیار بالایی در لایه‌بندی فتوشاپ و ترکیب رنگ‌های مکمل نشان داد. پروژه طراحی کاراکتر فانتزی را با دقت بالا و پیش از پایان تایم کلاس تحویل داد.';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('ثبت صوتی بازخورد کلاسی استاد'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // Student Banner
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AcadoraTheme.surfaceLight,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.withAlpha(60)),
              ),
              child: Row(
                children: [
                  const CircleAvatar(
                    backgroundColor: AcadoraTheme.primary,
                    child: Icon(Icons.person, color: Colors.white),
                  ),
                  const SizedBox(width: 12),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.studentName, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                      Text(widget.courseName, style: const TextStyle(fontSize: 11, color: Colors.grey)),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),

            // Microphone Big Button
            Center(
              child: Column(
                children: [
                  GestureDetector(
                    onTap: _toggleRecording,
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      width: _isRecording ? 90 : 80,
                      height: _isRecording ? 90 : 80,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: _isRecording ? AcadoraTheme.errorColor : AcadoraTheme.primary,
                        boxShadow: [
                          BoxShadow(
                            color: (_isRecording ? AcadoraTheme.errorColor : AcadoraTheme.primary).withAlpha(100),
                            blurRadius: _isRecording ? 20 : 10,
                            spreadRadius: _isRecording ? 6 : 2,
                          ),
                        ],
                      ),
                      child: Icon(
                        _isRecording ? Icons.stop : Icons.mic,
                        color: Colors.white,
                        size: 36,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _isRecording ? 'در حال ضبط صدا... برای اتمام ضربه بزنید' : 'برای ضبط بازخورد صوتی ضربه بزنید',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: _isRecording ? AcadoraTheme.errorColor : Colors.grey[700],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 30),

            // Transcription Box
            if (_isTranscribed) ...[
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(Icons.auto_awesome, color: AcadoraTheme.accent, size: 18),
                          SizedBox(width: 6),
                          Text('متن پیاده‌شده هوش مصنوعی:', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(_transcription, style: const TextStyle(fontSize: 13, height: 1.5)),
                      const SizedBox(height: 14),

                      const Text('برچسب‌های مهارتی استخراج‌شده:', style: TextStyle(fontSize: 11, color: Colors.grey)),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: _tags.map((t) => Chip(label: Text(t, style: const TextStyle(fontSize: 10)))).toList(),
                      ),
                      const Divider(height: 20),

                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          const Text('نمره پیشنهادی هوش مصنوعی:', style: TextStyle(fontSize: 12)),
                          Text(
                            '${JalaliUtils.toPersianDigits(_suggestedScore.toString())} از ۱۰۰',
                            style: const TextStyle(fontWeight: FontWeight.bold, color: AcadoraTheme.successColor, fontSize: 14),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 20),

              ElevatedButton.icon(
                onPressed: () {
                  widget.onSaveObservation?.call(_transcription, _suggestedScore);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('بازخورد صوتی و نمره کلاسی با موفقیت در پرونده هنرجو ثبت شد.'),
                      backgroundColor: AcadoraTheme.successColor,
                    ),
                  );
                },
                icon: const Icon(Icons.save),
                label: const Text('تأیید و درج در پرونده و کارنامه هنرجو'),
                style: ElevatedButton.styleFrom(minimumSize: const Size.fromHeight(46)),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
