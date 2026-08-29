import 'package:flutter/material.dart';
import '../../data/equipment_repository.dart';

class AssetCardWidget extends StatelessWidget {
  final AssetModel asset;
  final VoidCallback onLoan;
  final VoidCallback onReturn;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

  const AssetCardWidget({
    super.key,
    required this.asset,
    required this.onLoan,
    required this.onReturn,
    this.onEdit,
    this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    final isAvailable = asset.status == 'available';
    final isLoaned = asset.status == 'loaned';
    final isMaintenance = asset.status == 'maintenance';

    return Card(
      margin: const EdgeInsets.only(bottom: 14),
      elevation: 2,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(
          color: isLoaned ? Colors.amber.shade300 : (isMaintenance ? Colors.red.shade200 : Colors.grey.shade200),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Top Row: Category, Status Badge & Actions
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFF0D9488).withOpacity(0.12),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        asset.category,
                        style: const TextStyle(color: Color(0xFF0D9488), fontSize: 11, fontWeight: FontWeight.bold),
                      ),
                    ),
                    const SizedBox(width: 8),
                    _buildStatusBadge(),
                  ],
                ),
                Row(
                  children: [
                    if (onEdit != null)
                      IconButton(
                        icon: const Icon(Icons.edit_outlined, size: 18, color: Color(0xFF0D9488)),
                        tooltip: 'ویرایش کالا',
                        constraints: const BoxConstraints(),
                        padding: const EdgeInsets.all(4),
                        onPressed: onEdit,
                      ),
                    if (onDelete != null)
                      IconButton(
                        icon: const Icon(Icons.delete_outline, size: 18, color: Colors.red),
                        tooltip: 'حذف کالا',
                        constraints: const BoxConstraints(),
                        padding: const EdgeInsets.all(4),
                        onPressed: onDelete,
                      ),
                  ],
                ),
              ],
            ),

            const SizedBox(height: 10),

            // Asset Name
            Text(
              asset.assetName,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
            ),

            const SizedBox(height: 6),

            // Serial Number & Location
            Row(
              children: [
                const Icon(Icons.qr_code_2, size: 16, color: Colors.grey),
                const SizedBox(width: 4),
                Text(
                  'سریال: ${asset.serialNumber}',
                  style: const TextStyle(fontSize: 11, fontFamily: 'monospace', color: Colors.black87),
                ),
                const SizedBox(width: 14),
                _buildConditionBadge(),
              ],
            ),

            const SizedBox(height: 4),

            Row(
              children: [
                const Icon(Icons.location_on_outlined, size: 16, color: Colors.grey),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'استقرار: ${asset.location}',
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                  ),
                ),
              ],
            ),

            // Current Borrower info if loaned
            if (isLoaned) ...[
              const Divider(height: 16),
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: Colors.amber.shade50,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.amber.shade200),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.person_pin, size: 18, color: Colors.amber),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'امانت‌گیرنده: ${asset.currentBorrowerName}',
                            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.black87),
                          ),
                          Text(
                            'سررسید بازگشت: ${asset.dueJalaliDate}',
                            style: TextStyle(fontSize: 11, color: Colors.grey.shade700),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 12),

            // Action Button
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                if (isAvailable)
                  ElevatedButton.icon(
                    onPressed: onLoan,
                    icon: const Icon(Icons.handshake_outlined, size: 16),
                    label: const Text('ثبت امانت به هنرجو/استاد', style: TextStyle(fontSize: 12)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF0D9488),
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
                if (isLoaned)
                  ElevatedButton.icon(
                    onPressed: onReturn,
                    icon: const Icon(Icons.assignment_turned_in_outlined, size: 16),
                    label: const Text('ثبت عودت و تحویل‌گیری', style: TextStyle(fontSize: 12)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blueGrey.shade700,
                      foregroundColor: Colors.white,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStatusBadge() {
    Color bg;
    Color fg;
    String label;

    switch (asset.status) {
      case 'available':
        bg = const Color(0xFFDCFCE7);
        fg = const Color(0xFF16A34A);
        label = 'موجود در انبار';
        break;
      case 'loaned':
        bg = const Color(0xFFFEF3C7);
        fg = const Color(0xFFD97706);
        label = 'به امانت رفته';
        break;
      default:
        bg = const Color(0xFFFEE2E2);
        fg = const Color(0xFFDC2626);
        label = 'در دست تعمیر';
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(8)),
      child: Text(label, style: TextStyle(color: fg, fontSize: 11, fontWeight: FontWeight.bold)),
    );
  }

  Widget _buildConditionBadge() {
    Color color;
    switch (asset.condition) {
      case 'عالی':
        color = Colors.green;
        break;
      case 'سالم':
        color = Colors.blue;
        break;
      default:
        color = Colors.orange;
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(Icons.health_and_safety_outlined, size: 14, color: color),
        const SizedBox(width: 3),
        Text('سلامت: ${asset.condition}', style: TextStyle(fontSize: 11, color: color, fontWeight: FontWeight.bold)),
      ],
    );
  }
}
