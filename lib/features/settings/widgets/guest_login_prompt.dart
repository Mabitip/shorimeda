import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/shiromeda_palette.dart';

/// Prompt displayed whenever a guest attempts to open an authenticated-only feature
/// (wallet, orders, publishing, saved account wishlist, private notifications).
class GuestLoginPrompt extends StatelessWidget {
  const GuestLoginPrompt({
    super.key,
    this.featureName,
  });

  final String? featureName;

  static Future<void> show(
    BuildContext context, {
    String? featureName,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => GuestLoginPrompt(featureName: featureName),
    );
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    return AlertDialog(
      icon: CircleAvatar(
        radius: 26,
        backgroundColor: palette.greenSoft,
        child: Icon(
          Icons.lock_outline_rounded,
          color: palette.primaryGreen,
          size: 26,
        ),
      ),
      title: Text(
        featureName != null ? 'Sign in for $featureName' : 'Account Required',
        textAlign: TextAlign.center,
      ),
      content: const Text(
        'Create your Shiromeda account to unlock this feature.',
        textAlign: TextAlign.center,
      ),
      actionsAlignment: MainAxisAlignment.center,
      actions: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                context.push('/login');
              },
              child: const Text('Log In'),
            ),
            const SizedBox(height: 8),
            OutlinedButton(
              onPressed: () {
                Navigator.pop(context);
                context.push('/register');
              },
              child: const Text('Create Account'),
            ),
            const SizedBox(height: 4),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
          ],
        ),
      ],
    );
  }
}
