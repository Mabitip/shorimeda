import 'package:flutter/material.dart';
import '../../../core/theme/shiromeda_palette.dart';
import '../../../models/product_model.dart';

class ProductStatusBadge extends StatelessWidget {
  const ProductStatusBadge({
    super.key,
    required this.status,
    this.compact = false,
  });

  final ProductStatus status;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final (color, icon) = switch (status) {
      ProductStatus.draft => (palette.secondaryText, Icons.edit_note_rounded),
      ProductStatus.pending => (palette.warning, Icons.hourglass_top_rounded),
      ProductStatus.active => (palette.success, Icons.check_circle_outline),
      ProductStatus.sold => (palette.secondaryText, Icons.sell_outlined),
      ProductStatus.rejected => (palette.error, Icons.cancel_outlined),
      ProductStatus.expired => (palette.disabledText, Icons.event_busy_outlined),
      ProductStatus.suspended => (palette.error, Icons.block_rounded),
    };

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: compact ? 8 : 10,
        vertical: compact ? 3 : 4,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: compact ? 12 : 14, color: color),
          const SizedBox(width: 4),
          Text(
            status.label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}
