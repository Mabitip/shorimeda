import 'package:flutter/material.dart';
import '../../core/theme/shiromeda_colors.dart';

class InfoPageScreen extends StatelessWidget {
  const InfoPageScreen({super.key, required this.pageKey});

  final String pageKey;

  @override
  Widget build(BuildContext context) {
    final (title, sections) = switch (pageKey) {
      'about' => (
          'About Shiromeda',
          const [
            (
              'Celebrating Ethiopian Cultural Fashion',
              'Shiromeda is Ethiopia’s digital marketplace dedicated to authentic Habesha Kemis, Gondar & Tigray handwoven attire, traditional netela shawls, filigree jewelry, and handmade cultural items.'
            ),
            (
              'Empowering Local Artisans & Creators',
              'Every member gets one unified account to both shop and sell, including 2 free product listings every calendar day and seamless ETB wallet integration with Ethiopian payment providers.'
            ),
            (
              'Built for Speed & Reliability',
              'Engineered with image optimization, encrypted token storage, and offline resilience for Ethiopian mobile networks.'
            ),
          ],
        ),
      'privacy' => (
          'Privacy Policy',
          const [
            (
              '1. Data Protection',
              'Shiromeda protects your account credentials and stores authentication tokens exclusively in encrypted device secure storage.'
            ),
            (
              '2. Marketplace Listings',
              'Product photos, prices, and public seller details you publish are visible to Shiromeda shoppers to facilitate inquiries.'
            ),
            (
              '3. Payments & Wallet',
              'Wallet top-ups are processed by authorized Ethiopian payment providers and verified server-side. Shiromeda never stores payment PINs.'
            ),
          ],
        ),
      'terms' => (
          'Terms & Conditions',
          const [
            (
              '1. Authentic Cultural Marketplace',
              'Sellers must accurately represent Habesha Kemis, traditional attire, jewelry, and handmade cultural items.'
            ),
            (
              '2. Daily Free Posting Policy',
              'Every registered account receives 2 free product posts per calendar day, enforced by the Shiromeda backend. Additional posts require sufficient ETB wallet balance.'
            ),
            (
              '3. Safety & Moderation',
              'Prohibited, counterfeit, or misleading listings may be rejected or removed by Shiromeda moderators.'
            ),
          ],
        ),
      _ => (
          'Help & Support',
          const [
            (
              'Daily Free Posts',
              'You get 2 free product posts every day. When your free allowance is 0/2, additional posts deduct the backend posting fee from your ETB wallet.'
            ),
            (
              'Telebirr Wallet Top-Up',
              'Open Account -> My Wallet -> Top Up Wallet, enter your amount, complete checkout, and tap Verify to confirm with the server.'
            ),
            (
              'Need Direct Assistance?',
              'Contact Shiromeda Support at support@shiromeda.et or +251 11 000 0000.'
            ),
          ],
        ),
    };

    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: sections.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (_, i) {
          final section = sections[i];
          return Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    section.$1,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: ShiromedaColors.deepGreen,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    section.$2,
                    style: const TextStyle(height: 1.5),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
