import 'package:flutter/material.dart';
import '../../../registration/presentation/staff_student_profile_sheet.dart';
import '../../../registration/application/registration_wizard_controller.dart';
import '../../../registration/presentation/registration_wizard_screen.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/staff_controller.dart';
import '../../data/staff_repository.dart';
import 'student_360_drawer.dart';
import 'quick_enrollment_wizard_dialog.dart';

class OmnisearchDialog extends ConsumerStatefulWidget {
  const OmnisearchDialog({super.key});

  @override
  ConsumerState<OmnisearchDialog> createState() => _OmnisearchDialogState();
}

class _OmnisearchDialogState extends ConsumerState<OmnisearchDialog> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(staffControllerProvider);
    final theme = Theme.of(context);

    return Dialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Container(
        width: 600,
        height: 500,
        padding: const EdgeInsets.all(20),
        child: Column(
          children: [
            // Search Input Header
            TextField(
              controller: _searchController,
              autofocus: true,
              decoration: InputDecoration(
                hintText: 'جستجوی هوشمند هنرجو، ولی، استاد، کلاس... (Ctrl+K)',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          ref.read(staffControllerProvider.notifier).search('');
                        },
                      )
                    : null,
                contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(16)),
              ),
              onChanged: (val) {
                ref.read(staffControllerProvider.notifier).search(val);
              },
            ),

            const SizedBox(height: 12),

            // Results List
            Expanded(
              child: state.isSearching
                  ? const Center(child: CircularProgressIndicator())
                  : state.searchResults.isEmpty
                      ? const Center(child: Text('موردی یافت نشد', style: TextStyle(color: Colors.grey)))
                      : ListView.separated(
                          itemCount: state.searchResults.length,
                          separatorBuilder: (context, index) => const Divider(height: 1),
                          itemBuilder: (context, index) {
                            final item = state.searchResults[index];
                            return ListTile(
                              leading: _buildLeadingIcon(item.type, theme),
                              title: Text(item.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 13)),
                              subtitle: Text(item.subtitle, style: TextStyle(fontSize: 11, color: Colors.grey.shade600)),
                              trailing: const Icon(Icons.chevron_left, size: 18),
                              onTap: () async {
                                if (item.type == SearchResultType.student && item.fromServer) {
                                  Navigator.pop(context);
                                  StaffStudentProfileSheet.show(context, studentId: item.id, fullName: item.title, subtitle: item.subtitle);
                                } else if (item.type == SearchResultType.student) {
                                  await ref.read(staffControllerProvider.notifier).loadStudent360(item.id);
                                  final profile = ref.read(staffControllerProvider).selectedStudent360;
                                  if (profile != null && context.mounted) {
                                    Navigator.pop(context);
                                    showModalBottomSheet(
                                      context: context,
                                      isScrollControlled: true,
                                      shape: const RoundedRectangleBorder(
                                        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                                      ),
                                      builder: (context) => Student360Drawer(
                                        profile: profile,
                                        onQuickEnroll: () {
                                          Navigator.pop(context);
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (context) => const RegistrationWizardScreen(mode: RegistrationMode.staff),
                                            ),
                                          );
                                        },
                                      ),
                                    );
                                  }
                                } else {
                                  Navigator.pop(context);
                                }
                              },
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLeadingIcon(SearchResultType type, ThemeData theme) {
    return switch (type) {
      SearchResultType.student => CircleAvatar(
          backgroundColor: theme.colorScheme.primary.withOpacity(0.12),
          child: Icon(Icons.school, color: theme.colorScheme.primary, size: 20),
        ),
      SearchResultType.guardian => CircleAvatar(
          backgroundColor: Colors.indigo.shade50,
          child: Icon(Icons.family_restroom, color: Colors.indigo.shade600, size: 20),
        ),
      SearchResultType.teacher => CircleAvatar(
          backgroundColor: Colors.amber.shade50,
          child: Icon(Icons.person, color: Colors.amber.shade800, size: 20),
        ),
      SearchResultType.courseClass => CircleAvatar(
          backgroundColor: Colors.teal.shade50,
          child: Icon(Icons.class_, color: Colors.teal.shade700, size: 20),
        ),
    };
  }
}
