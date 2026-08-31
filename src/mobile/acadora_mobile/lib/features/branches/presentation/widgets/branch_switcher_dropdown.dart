import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../application/branches_controller.dart';
import '../../data/branches_repository.dart';

class BranchSwitcherDropdown extends ConsumerWidget {
  final double? width;
  const BranchSwitcherDropdown({super.key, this.width});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(branchesControllerProvider);
    final currentBranch = state.currentBranch;

    if (currentBranch == null || state.branches.isEmpty) {
      return const SizedBox.shrink();
    }

    return SizedBox(
      width: width ?? 180,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFF0D9488).withOpacity(0.4)),
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: currentBranch.branchId,
            isDense: true,
            isExpanded: true,
            icon: const Icon(Icons.keyboard_arrow_down, size: 18, color: Color(0xFF0D9488)),
            items: state.branches.map((b) {
              return DropdownMenuItem(
                value: b.branchId,
                child: Row(
                  children: [
                    const Icon(Icons.location_on, size: 15, color: Color(0xFF0D9488)),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        b.name,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 12),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
            onChanged: (val) {
              if (val != null && val != currentBranch.branchId) {
                ref.read(branchesControllerProvider.notifier).switchBranch(val);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    backgroundColor: Color(0xFF0D9488),
                    content: Text('شعبه فعال آموزشگاه با موفقیت تغییر یافت.'),
                  ),
                );
              }
            },
          ),
        ),
      ),
    );
  }
}
