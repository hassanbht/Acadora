import 'package:flutter/material.dart';
import '../../data/crm_repository.dart';

class LeadCardWidget extends StatelessWidget {
  final LeadModel lead;
  final List<PipelineStageInfo> stages;
  final ValueChanged<String> onStageChanged;
  final VoidCallback onAddNote;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const LeadCardWidget({
    super.key,
    required this.lead,
    required this.stages,
    required this.onStageChanged,
    required this.onAddNote,
    this.onEdit,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: Colors.grey.shade200),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header Row (Name & Source Badge & Actions)
            Row(
              children: [
                Expanded(
                  child: Text(
                    lead.fullName,
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                ),
                _buildSourceBadge(lead.source),
                if (onEdit != null || onDelete != null) ...[
                  const SizedBox(width: 4),
                  PopupMenuButton<String>(
                    icon: const Icon(Icons.more_vert, size: 18, color: Colors.grey),
                    padding: EdgeInsets.zero,
                    constraints: const BoxConstraints(),
                    tooltip: 'عملیات سرنخ',
                    onSelected: (val) {
                      if (val == 'edit') {
                        onEdit?.call();
                      } else if (val == 'delete') {
                        onDelete?.call();
                      }
                    },
                    itemBuilder: (ctx) => [
                      if (onEdit != null)
                        const PopupMenuItem(
                          value: 'edit',
                          child: Row(
                            children: [
                              Icon(Icons.edit_outlined, size: 16, color: Color(0xFF0D9488)),
                              SizedBox(width: 8),
                              Text('ویرایش سرنخ', style: TextStyle(fontSize: 12)),
                            ],
                          ),
                        ),
                      if (onDelete != null)
                        const PopupMenuItem(
                          value: 'delete',
                          child: Row(
                            children: [
                              Icon(Icons.delete_outline, size: 16, color: Colors.red),
                              SizedBox(width: 8),
                              Text('حذف سرنخ', style: TextStyle(fontSize: 12, color: Colors.red)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),

            const SizedBox(height: 6),

            // Phone & Course
            Row(
              children: [
                const Icon(Icons.phone_iphone, size: 14, color: Colors.grey),
                const SizedBox(width: 4),
                Text(lead.phoneNumber, style: TextStyle(fontSize: 12, color: Colors.grey.shade700)),
              ],
            ),
            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.school, size: 14, color: Color(0xFF0D9488)),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    lead.interestedCourseTitle,
                    style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Color(0xFF0D9488)),
                  ),
                ),
              ],
            ),

            if (lead.teacherName != null && lead.teacherName!.isNotEmpty) ...[
              const SizedBox(height: 4),
              Row(
                children: [
                  const Icon(Icons.person, size: 14, color: Color(0xFF0D9488)),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      'استاد: ${lead.teacherName}',
                      style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500, color: Colors.grey.shade800),
                    ),
                  ),
                ],
              ),
            ],

            if (lead.notes != null) ...[
              const SizedBox(height: 8),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  lead.notes!,
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade800),
                ),
              ),
            ],

            const SizedBox(height: 10),

            // Next Followup Row
            Row(
              children: [
                const Icon(Icons.access_time, size: 14, color: Colors.amber),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'پیگیری: ${lead.nextFollowupJalali}',
                    style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold, color: Colors.black87),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 4),
            Row(
              children: [
                const Icon(Icons.person_outline, size: 14, color: Colors.grey),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'کارشناس: ${lead.assignedStaffName}',
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),

            const Divider(height: 16),

            // Stage Transition Row
            Row(
              children: [
                const Text('انتقال:', style: TextStyle(fontSize: 11, color: Colors.grey)),
                const SizedBox(width: 8),
                Expanded(
                  child: DropdownButton<String>(
                    value: lead.stage,
                    isDense: true,
                    isExpanded: true,
                    underline: const SizedBox.shrink(),
                    items: stages.map((stg) {
                      return DropdownMenuItem(
                        value: stg.stageKey,
                        child: Text(
                          stg.title,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                            color: Color(stg.badgeColorValue),
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null && val != lead.stage) {
                        onStageChanged(val);
                      }
                    },
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSourceBadge(LeadSource source) {
    final (label, color, bgColor) = switch (source) {
      LeadSource.instagram => ('اینستاگرام', Colors.purple.shade700, Colors.purple.shade50),
      LeadSource.website => ('وب‌سایت', Colors.blue.shade700, Colors.blue.shade50),
      LeadSource.referral => ('معرفی هنرجو', Colors.green.shade700, Colors.green.shade50),
      LeadSource.walkin => ('مراجعه حضوری', Colors.amber.shade800, Colors.amber.shade50),
      LeadSource.phoneCall => ('تماس تلفنی', Colors.teal.shade700, Colors.teal.shade50),
    };

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(
        label,
        style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: color),
      ),
    );
  }
}
