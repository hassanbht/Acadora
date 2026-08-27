import 'package:flutter/material.dart';
import '../../core/theme.dart';

class CopilotMessageModel {
  final String text;
  final bool isUser;
  final String? category;
  final DateTime timestamp;

  CopilotMessageModel({
    required this.text,
    required this.isUser,
    this.category,
    required this.timestamp,
  });
}

class AcademyAiCopilotScreen extends StatefulWidget {
  final List<CopilotMessageModel>? sampleMessages;
  final Function(String query)? onSendQuery;

  const AcademyAiCopilotScreen({
    super.key,
    this.sampleMessages,
    this.onSendQuery,
  });

  @override
  State<AcademyAiCopilotScreen> createState() => _AcademyAiCopilotScreenState();
}

class _AcademyAiCopilotScreenState extends State<AcademyAiCopilotScreen> {
  late List<CopilotMessageModel> _messages;
  final _inputController = TextEditingController();

  final List<String> _quickPrompts = [
    'وضعیت مطالبات و بدهکاران شهریه',
    'ریسک ریزش و انصراف هنرجویان',
    'وضعیت تکمیل ظرفیت کلاس‌ها',
  ];

  @override
  void initState() {
    super.initState();
    _messages = widget.sampleMessages ?? [
      CopilotMessageModel(
        text: 'سلام! من کوپایلوت هوشمند مدیریت آکادورا هستم. می‌توانید سوالات تحلیلی، آماری و مدیریتی خود را درباره آموزشگاه بپرسید.',
        isUser: false,
        timestamp: DateTime.now().subtract(const Duration(minutes: 10)),
      ),
    ];
  }

  void _handleSend(String query) {
    if (query.trim().isEmpty) return;

    setState(() {
      _messages.add(CopilotMessageModel(
        text: query.trim(),
        isUser: true,
        timestamp: DateTime.now(),
      ));

      String reply;
      if (query.contains('بدهکار') || query.contains('شهریه') || query.contains('مالی')) {
        reply = 'بر اساس تحلیل مالی دوره، در حال حاضر ۱۷ میلیون تومان بدهی معوقه از ۸ هنرجو شناسایی شده است. پیشنهاد می‌شود برای ۳ هنرجوی با دیرکرد بالای ۱۰ روز، پیامک یادآوری هوشمند ارسال گردد.';
      } else if (query.contains('ریزش') || query.contains('انصراف') || query.contains('غیبت')) {
        reply = 'سیستم پایش هوشمند ۲ هنرجو را با ریسک بالای ریزش (۳ جلسه غیبت متوالی) شناسایی کرده است. تماس تلفنی مشاور با والدین این هنرجویان پیشنهاد می‌شود.';
      } else if (query.contains('ظرفیت') || query.contains('کلاس') || query.contains('دوره')) {
        reply = 'دوره «تصویرسازی دیجیتال پیشرفته» با ۹۲٪ ظرفیت در آستانه تکمیل است. در صورت تمایل می‌توانید یک گروه جدید در روزهای سه‌شنبه ساعت ۱۶ تعریف نمایید.';
      } else {
        reply = 'پاسخ هوشمند: داده‌های تحلیلی آکادمی حاکی از ثبات مطلوب ۹۸.۴٪ شاخص‌های آموزشی و وفاداری هنرجویان در ماه جاری است.';
      }

      _messages.add(CopilotMessageModel(
        text: reply,
        isUser: false,
        timestamp: DateTime.now(),
      ));
    });

    widget.onSendQuery?.call(query.trim());
    _inputController.clear();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.auto_awesome, color: AcadoraTheme.accent, size: 20),
            SizedBox(width: 8),
            Text('دستیار هوشمند و کوپایلوت مدیریت'),
          ],
        ),
      ),
      body: Column(
        children: [
          // Quick Prompts Chips
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            child: Row(
              children: _quickPrompts.map((p) {
                return Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: ActionChip(
                    label: Text(p, style: const TextStyle(fontSize: 11)),
                    avatar: const Icon(Icons.flash_on, size: 14, color: AcadoraTheme.accent),
                    backgroundColor: AcadoraTheme.surfaceLight,
                    onPressed: () => _handleSend(p),
                  ),
                );
              }).toList(),
            ),
          ),

          // Messages List
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length,
              itemBuilder: (context, index) {
                final msg = _messages[index];

                return Align(
                  alignment: msg.isUser ? Alignment.centerRight : Alignment.centerLeft,
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 12),
                    padding: const EdgeInsets.all(14),
                    constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.8),
                    decoration: BoxDecoration(
                      color: msg.isUser ? AcadoraTheme.primary : Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: msg.isUser ? null : Border.all(color: Colors.grey[300]!),
                      boxShadow: [
                        BoxShadow(color: Colors.black.withAlpha(8), blurRadius: 6, offset: const Offset(0, 2)),
                      ],
                    ),
                    child: Text(
                      msg.text,
                      style: TextStyle(
                        fontSize: 13,
                        color: msg.isUser ? Colors.white : Colors.black87,
                        height: 1.4,
                      ),
                    ),
                  ),
                );
              },
            ),
          ),

          // Input Row
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(color: Colors.black.withAlpha(10), blurRadius: 4, offset: const Offset(0, -2)),
              ],
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _inputController,
                    decoration: const InputDecoration(
                      hintText: 'سوال خود را از کوپایلوت بپرسید...',
                      border: OutlineInputBorder(),
                      contentPadding: EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                    ),
                    onSubmitted: _handleSend,
                  ),
                ),
                const SizedBox(width: 8),
                IconButton(
                  icon: const Icon(Icons.send_rounded, color: AcadoraTheme.primary),
                  onPressed: () => _handleSend(_inputController.text),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
