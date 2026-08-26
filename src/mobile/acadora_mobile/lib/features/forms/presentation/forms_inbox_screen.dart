import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../application/forms_controller.dart';
import '../data/forms_repository.dart';

class FormsInboxScreen extends ConsumerStatefulWidget {
  const FormsInboxScreen({super.key});

  @override
  ConsumerState<FormsInboxScreen> createState() => _FormsInboxScreenState();
}

class _FormsInboxScreenState extends ConsumerState<FormsInboxScreen> {
  String _selectedFilter = 'all'; // 'all', 'pending', 'approved', 'rejected'

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(formsControllerProvider);
    final theme = Theme.of(context);

    final filteredList = state.submissions.where((s) {
      if (_selectedFilter == 'all') return true;
      return s.status == _selectedFilter;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text('صندوق کارتابل فرم‌ها و رضایت‌نامه‌ها'),
      ),
      body: Column(
        children: [
          // Filter Chips Row
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            color: Colors.grey.shade50,
            child: Row(
              children: [
                _buildFilterChip('all', 'همه (${state.submissions.length})'),
                const SizedBox(width: 8),
                _buildFilterChip('pending', 'در انتظار بررسی'),
                const SizedBox(width: 8),
                _buildFilterChip('approved', 'تایید شده'),
              ],
            ),
          ),

          const Divider(height: 1),

          // Submissions List
          Expanded(
            child: filteredList.isEmpty
                ? const Center(child: Text('هیچ فرمی در این دسته‌بندی یافت نشد', style: TextStyle(color: Colors.grey)))
                : ListView.builder(
                    padding: const EdgeInsets.all(16),
                    itemCount: filteredList.length,
                    itemBuilder: (context, index) {
                      final item = filteredList[index];
                      return Card(
                        margin: const EdgeInsets.only(bottom: 12),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
                        elevation: 1,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(Icons.assignment, color: theme.colorScheme.primary, size: 20),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      item.templateTitle,
                                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                                    ),
                                  ),
                                  _buildStatusBadge(item.status),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Text(
                                'تکمیل‌کننده: ${item.submitterName} • تاریخ: ${item.submittedAtJalali}',
                                style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                              ),
                              const SizedBox(height: 10),

                              // Hash integrity badge
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                decoration: BoxDecoration(
                                  color: Colors.grey.shade100,
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(color: Colors.grey.shade300),
                                ),
                                child: Row(
                                  children: [
                                    const Icon(Icons.fingerprint, size: 16, color: Colors.blueGrey),
                                    const SizedBox(width: 6),
                                    Expanded(
                                      child: Text(
                                        'پلمپ امنیتی SHA-256: ${item.signatureHash.substring(0, 16)}...',
                                        style: const TextStyle(fontSize: 11, fontFamily: 'monospace', color: Colors.blueGrey),
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              if (item.status == 'pending') ...[
                                const SizedBox(height: 12),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.end,
                                  children: [
                                    OutlinedButton.icon(
                                      onPressed: () {
                                        ref.read(formsControllerProvider.notifier).updateStatus(item.submissionId, 'rejected');
                                      },
                                      icon: const Icon(Icons.close, size: 16, color: Colors.red),
                                      label: const Text('رد فرم', style: TextStyle(color: Colors.red, fontSize: 12)),
                                    ),
                                    const SizedBox(width: 8),
                                    ElevatedButton.icon(
                                      onPressed: () {
                                        ref.read(formsControllerProvider.notifier).updateStatus(item.submissionId, 'approved');
                                        ScaffoldMessenger.of(context).showSnackBar(
                                          const SnackBar(
                                            backgroundColor: Color(0xFF10B981),
                                            content: Text('فرم با موفقیت تایید شد و به پرونده ضمیمه گردید.'),
                                          ),
                                        );
                                      },
                                      icon: const Icon(Icons.check, size: 16),
                                      label: const Text('تایید نهایی منشی', style: TextStyle(fontSize: 12)),
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor: const Color(0xFF0D9488),
                                        foregroundColor: Colors.white,
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildFilterChip(String filterKey, String label) {
    final isSelected = _selectedFilter == filterKey;
    return ChoiceChip(
      label: Text(label, style: TextStyle(fontSize: 12, fontWeight: isSelected ? FontWeight.bold : FontWeight.normal)),
      selected: isSelected,
      onSelected: (selected) {
        if (selected) {
          setState(() => _selectedFilter = filterKey);
        }
      },
    );
  }

  Widget _buildStatusBadge(String status) {
    return switch (status) {
      'approved' => Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.green.shade50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.green.shade300),
          ),
          child: const Text('تایید شده', style: TextStyle(color: Colors.green, fontSize: 11, fontWeight: FontWeight.bold)),
        ),
      'rejected' => Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.red.shade50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.red.shade300),
          ),
          child: const Text('رد شده', style: TextStyle(color: Colors.red, fontSize: 11, fontWeight: FontWeight.bold)),
        ),
      _ => Container(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          decoration: BoxDecoration(
            color: Colors.amber.shade50,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.amber.shade300),
          ),
          child: Text('در انتظار بررسی', style: TextStyle(color: Colors.amber.shade900, fontSize: 11, fontWeight: FontWeight.bold)),
        ),
    };
  }
}
