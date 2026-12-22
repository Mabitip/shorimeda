import 'package:flutter/material.dart';
import '../../../core/theme/shiromeda_colors.dart';

class DeleteConfirmationDialog extends StatelessWidget {
  const DeleteConfirmationDialog({
    super.key,
    required this.productTitle,
  });

  final String productTitle;

  static Future<bool> show(
    BuildContext context, {
    required String productTitle,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => DeleteConfirmationDialog(productTitle: productTitle),
    );
    return result == true;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Delete Product'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            productTitle,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          const Text(
            'Are you sure you want to delete this product? This action may not be reversible.',
          ),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: ShiromedaColors.error,
          ),
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Delete Product'),
        ),
      ],
    );
  }
}
