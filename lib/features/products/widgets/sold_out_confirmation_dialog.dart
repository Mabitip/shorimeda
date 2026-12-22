import 'package:flutter/material.dart';
import '../../../core/theme/shiromeda_colors.dart';

class SoldOutConfirmationDialog extends StatelessWidget {
  const SoldOutConfirmationDialog({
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
      builder: (_) => SoldOutConfirmationDialog(productTitle: productTitle),
    );
    return result == true;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Mark as Sold Out'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            productTitle,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          const Text('Have you successfully sold this product?'),
        ],
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: ShiromedaColors.deepGreen,
          ),
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Yes, Mark as Sold'),
        ),
      ],
    );
  }
}

class RestoreProductConfirmationDialog extends StatelessWidget {
  const RestoreProductConfirmationDialog({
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
      builder: (_) =>
          RestoreProductConfirmationDialog(productTitle: productTitle),
    );
    return result == true;
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: const Text('Mark as Available'),
      content: Text(
        'Reactivate "$productTitle" so shoppers can view and purchase it again according to Shiromeda availability rules?',
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          style: ElevatedButton.styleFrom(
            backgroundColor: ShiromedaColors.deepGreen,
          ),
          onPressed: () => Navigator.pop(context, true),
          child: const Text('Mark as Available'),
        ),
      ],
    );
  }
}
