import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme.dart';
import 'application/ai_copilot_controller.dart';

/// دستیار هوشمند و کوپایلوت مدیریت — متصل به API واقعی
/// POST /api/v1/ai/management-copilot/query
class AcademyAiCopilotScreen extends ConsumerStatefulWidget {
  const AcademyAiCopilotScreen({super.key});

  @override
  ConsumerState<AcademyAiCopilotScreen> createState() => _AcademyAiCopilotScreenState();
}

class _AcademyAiCopilotScreenState extends ConsumerState<AcademyAiCopilotScreen> {
  final _inputController = TextEditingController();

  final List<String> _quickPrompts = [
    'وضعیت مطالبات و بدهکاران شهریه',
    'ریسک ریزش و انصراف هنرجویان',
    'وضعیت تکمیل ظرفیت کلاس‌ها',
  ];

  void _handleSend(String query) {
    if (query.trim().isEmpty) return;
    ref.read(aiCopilotControllerProvider.notifier).sendQuery(query);
    _inputController.clear();
  }

  @override
  void dispose() {
    _inputController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(aiCopilotControllerProvider);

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
                    onPressed: state.isLoading ? null : () => _handleSend(p),
                  ),
                );
              }).toList(),
            ),
          ),

          if (state.errorMessage != null)
            Container(
              margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red.shade200),
              ),
              child: Row(
                children: [
                  Icon(Icons.error_outline, color: Colors.red.shade700, size: 18),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      state.errorMessage!,
                      style: TextStyle(color: Colors.red.shade800, fontSize: 12),
                    ),
                  ),
                ],
              ),
            ),

          // Messages List
          Expanded(
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: state.messages.length + (state.isLoading ? 1 : 0),
              itemBuilder: (context, index) {
                if (index == state.messages.length) {
                  return const Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: EdgeInsets.only(bottom: 12),
                      child: SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      ),
                    ),
                  );
                }

                final msg = state.messages[index];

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
                    enabled: !state.isLoading,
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
                  onPressed: state.isLoading ? null : () => _handleSend(_inputController.text),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
