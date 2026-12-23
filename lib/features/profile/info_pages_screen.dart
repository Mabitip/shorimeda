import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../core/theme/shiromeda_palette.dart';

class _LegalSection {
  const _LegalSection(this.title, this.body);
  final String title;
  final String body;
}

class InfoPageScreen extends StatelessWidget {
  const InfoPageScreen({super.key, required this.pageKey});

  final String pageKey;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final (title, subtitle, effectiveDate, sections) = _contentForKey(pageKey);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(title: Text(title)),
      body: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 32),
        itemCount: sections.length + 2,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          if (index == 0) {
            return Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: palette.greenSoft.withValues(alpha: 0.45),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: palette.primaryGreen.withValues(alpha: 0.25),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        pageKey == 'privacy'
                            ? Icons.privacy_tip_outlined
                            : pageKey == 'terms'
                                ? Icons.gavel_rounded
                                : Icons.info_outline_rounded,
                        color: palette.primaryGreen,
                        size: 20,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: palette.primaryText,
                          ),
                        ),
                      ),
                      if (effectiveDate != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: palette.cardBackground,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: palette.border),
                          ),
                          child: Text(
                            effectiveDate,
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                              color: palette.secondaryText,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 1.45,
                      color: palette.secondaryText,
                    ),
                  ),
                ],
              ),
            );
          }

          if (index == sections.length + 1) {
            return _FooterCrossLink(pageKey: pageKey);
          }

          final section = sections[index - 1];
          return Card(
            color: palette.cardBackground,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: BorderSide(color: palette.border),
            ),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    section.title,
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 15,
                      color: palette.primaryGreen,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    section.body,
                    style: TextStyle(
                      height: 1.55,
                      fontSize: 13.5,
                      color: palette.primaryText,
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  (String, String, String?, List<_LegalSection>) _contentForKey(String key) {
    switch (key) {
      case 'privacy':
        return (
          'Privacy Policy',
          'This Privacy Policy explains how Shiromeda collects, uses, stores, protects, and shares your information across the Shiromeda mobile application, website, and marketplace services.',
          'Updated Dec 2026',
          _privacySections,
        );
      case 'terms':
        return (
          'Terms & Conditions',
          'These Terms & Conditions govern your access to and use of the Shiromeda Ethiopian cultural fashion marketplace, including browsing, Rent and Buy listings, ETB wallet top-ups, and real-time messaging.',
          'Updated Dec 2026',
          _termsSections,
        );
      case 'about':
        return (
          'About Shiromeda',
          'Ethiopia’s dedicated marketplace connecting local weavers, designers, boutiques, and shoppers around authentic cultural fashion.',
          'v1.0.0',
          _aboutSections,
        );
      default:
        return (
          'Help & Support',
          'Quick guidance on daily free listings, Rent & Buy items, Telebirr wallet top-ups, messaging safety, and direct customer support.',
          null,
          _helpSections,
        );
    }
  }
}

class _FooterCrossLink extends StatelessWidget {
  const _FooterCrossLink({required this.pageKey});

  final String pageKey;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    if (pageKey != 'privacy' && pageKey != 'terms') {
      return const SizedBox.shrink();
    }
    final isPrivacy = pageKey == 'privacy';
    return Card(
      color: palette.secondaryBackground,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: palette.border),
      ),
      child: ListTile(
        leading: Icon(
          isPrivacy ? Icons.gavel_rounded : Icons.privacy_tip_outlined,
          color: palette.primaryGreen,
        ),
        title: Text(
          isPrivacy ? 'Read Terms & Conditions' : 'Read Privacy Policy',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            color: palette.primaryText,
          ),
        ),
        subtitle: Text(
          isPrivacy
              ? 'Review marketplace rules, posting fees, and wallet policies'
              : 'Review how we collect, verify, and protect your personal data',
          style: TextStyle(fontSize: 12.5, color: palette.secondaryText),
        ),
        trailing: const Icon(Icons.chevron_right_rounded),
        onTap: () => context.pushReplacement(
          isPrivacy ? '/info/terms' : '/info/privacy',
        ),
      ),
    );
  }
}

const List<_LegalSection> _privacySections = [
  _LegalSection(
    '1. Overview & Data Controller',
    'Shiromeda ("we", "our", "us") operates the Shiromeda Ethiopian cultural shopping and rental marketplace. We are committed to handling personal data transparently, securely, and only to the extent necessary to run a trustworthy marketplace for buyers, renters, artisans, and vendors.',
  ),
  _LegalSection(
    '2. Information You Provide Directly',
    '• Account Registration & Profile Data: Full name, phone number, email address, encrypted password hash, optional profile image, and preferred display location.\n'
        '• Google Sign-In Data: If you choose Continue with Google, our backend verifies your Google ID token and stores your unique Google account identifier (sub), verified email address, full name, and profile photo URL.\n'
        '• Product Listings (Rent & Buy): Product titles, descriptions, photos, ETB prices, category, condition, rental period, security deposit terms, and seller-approved public city/region/sub-city location.\n'
        '• Messages & Attachments: Text messages, photos, videos, voice recordings, and supported documents (PDF/DOC/TXT) exchanged with other marketplace users, along with any abuse reports you submit.\n'
        '• Support Inquiries: Ticket subject, description, and reference IDs sent to customer support.',
  ),
  _LegalSection(
    '3. Wallet Top-Up & Payment Receipt Verification Data',
    'When you submit an ETB wallet top-up request (such as via Telebirr or configured bank transfer), we collect:\n'
        '• Requested top-up amount, selected payment provider, and transaction timestamp.\n'
        '• Uploaded payment receipt screenshots or PDFs, stored in restricted private storage (never exposed as public URLs).\n'
        '• Automated OCR-extracted transaction ID, payment reference, sender name/phone (if visible on the receipt), amount, and confidence scores for duplicate detection and administrator verification.\n'
        '• Shiromeda never asks for, collects, or stores your Telebirr PIN, ATM PIN, or online banking password.',
  ),
  _LegalSection(
    '4. Information Collected Automatically',
    '• Authentication & Session Security: Encrypted device token storage (FlutterSecureStorage), session expiration timestamps, and IP/rate-limit security signals used to prevent unauthorized logins and OTP abuse.\n'
        '• Notifications: Firebase Cloud Messaging (FCM) device tokens associated with your signed-in account so push notifications arrive reliably across devices.\n'
        '• Local App Preferences: Your chosen language (English, Amharic, Afaan Oromo, Tigrinya), theme mode (Light, Dark, System), recently viewed items, and cached offline message queues.',
  ),
  _LegalSection(
    '5. How We Use Your Data',
    'We process your personal information to:\n'
        '• Create, authenticate, and protect your account (including email/phone OTP recovery and Google Sign-In linking).\n'
        '• Publish and manage Rent and Buy cultural fashion listings and enforce the 2 free daily product posts allowance.\n'
        '• Maintain accurate PostgreSQL-backed ETB wallet balances, posting fee deductions, and fraud-checked top-up approvals.\n'
        '• Deliver real-time chats, typing/read status (subject to your privacy settings), and marketplace/wallet/security notifications.\n'
        '• Detect duplicate payment receipts, counterfeit listings, spam, and policy violations.',
  ),
  _LegalSection(
    '6. Location Privacy Protection',
    'When you use GPS or location selection while publishing a listing, Shiromeda derives administrative region, city/town, and optional neighborhood/sub-city details. Precise home street coordinates are not publicly displayed to shoppers unless you explicitly include public pickup details in your seller-approved location text.',
  ),
  _LegalSection(
    '7. How Information Is Shared',
    '• Public Shoppers: Can see your public seller name, verification badge (if applicable), active listings, prices, and seller-approved public location.\n'
        '• Chat Participants: See only your public display info, product inquiry context, online/last-seen status (if enabled in settings), and messages you send them. Your email address, wallet balance, and private settings are never shown to other users.\n'
        '• Infrastructure Providers: Hosting, PostgreSQL storage, Google token verification, and Firebase Cloud Messaging processors bound to strict confidentiality.\n'
        '• Authorized Administrators: Can inspect reported content and payment proofs strictly for fraud prevention and moderation; administrator actions are recorded in audit logs.\n'
        '• We never sell or rent your personal information to third-party advertisers or data brokers.',
  ),
  _LegalSection(
    '8. Your Privacy Controls & Rights',
    'You control your experience through in-app settings:\n'
        '• Profile & Phone Visibility: Configure Public, Verified Shoppers Only, or Private profile visibility and toggle phone visibility on listings in Settings -> Privacy Settings.\n'
        '• Chat Privacy & Blocking: Independently toggle Show Online Status, Show Last Seen, Read Receipts, and Who Can Contact You in Messages -> Chat & Privacy Settings, and block or unblock users anytime.\n'
        '• Notification Controls: Opt out of Promotional notifications while keeping essential security, wallet, and message alerts active.\n'
        '• Access, Correction & Deletion: Edit your profile details anytime or request permanent account deletion via Profile -> Delete Account.',
  ),
  _LegalSection(
    '9. Data Security & Retention',
    'We protect data in transit using HTTPS/TLS and store sensitive device credentials in encrypted secure storage. OTP codes are never permanently stored on your device. Wallet ledger entries, duplicate-transaction hashes, and security audit records may be retained after account closure only as required for financial integrity, dispute resolution, and legal compliance under Ethiopian law.',
  ),
  _LegalSection(
    '10. Children’s Privacy',
    'Shiromeda is intended for adults aged 18 and older capable of entering marketplace, rental, and payment agreements. We do not knowingly collect personal information from children under 13. If you believe a child registered without guardian authorization, contact support@shiromeda.et for prompt removal.',
  ),
  _LegalSection(
    '11. Changes & Privacy Contact',
    'We may update this Privacy Policy as we add new marketplace capabilities. Material updates will be announced through the app. Questions, access requests, or privacy concerns may be sent to support@shiromeda.et.',
  ),
];

const List<_LegalSection> _termsSections = [
  _LegalSection(
    '1. Acceptance of Terms',
    'By creating an account, browsing as a guest, listing items for rent or sale, topping up an ETB wallet, or messaging vendors on Shiromeda, you agree to be bound by these Terms & Conditions and our Privacy Policy. If you do not agree, do not use the platform.',
  ),
  _LegalSection(
    '2. Accounts, Eligibility & Security',
    '• You must be at least 18 years old (or acting with legal guardian supervision) and provide truthful registration details (full name, phone number, and email address).\n'
        '• Each person should maintain a single genuine account; creating duplicate accounts to bypass posting limits or suspensions is prohibited.\n'
        '• You are responsible for keeping your password, Google account access, and OTP verification codes confidential. Notify support immediately if you suspect unauthorized access.',
  ),
  _LegalSection(
    '3. Cultural Marketplace Standards (Rent & Buy)',
    'Shiromeda specializes in Ethiopian cultural attire and handcrafted goods, including Habesha Kemis, traditional men’s and women’s wear, Netela, Tilf/Gabi, jewelry, and accessories.\n'
        '• Mandatory Listing Classification: Every listing must accurately select either Rent or Sell/Buy.\n'
        '• Rental Listings: Must specify accurate ETB rental rate, rental period (Hour, Day, Week, or Month), any required security deposit, minimum/maximum rental duration, pickup/delivery options, and care/return conditions.\n'
        '• Sale Listings: Must specify the complete ETB selling price, accurate New/Used condition, and available stock quantity.\n'
        '• Status Accuracy: Sellers must promptly tap Mark as Sold Out once an item sells out or update rental availability when booked.',
  ),
  _LegalSection(
    '4. Daily Free Posting Allowance & Fees',
    '• Free Daily Allowance: Every registered user receives two (2) free product posts per calendar day, enforced by the Shiromeda backend.\n'
        '• Paid Additional Posts: Publishing additional listings beyond your daily free allowance requires sufficient available ETB balance in your Shiromeda Wallet. The applicable posting fee is fetched dynamically from the backend prior to confirmation and deducted atomically upon submission.\n'
        '• Rejected or Removed Policy Violations: Posting fees consumed on listings that deliberately violate prohibited-item or fraud rules are non-refundable.',
  ),
  _LegalSection(
    '5. Shiromeda Wallet, Top-Ups & OCR Verification',
    '• Digital Balance: Your Shiromeda Wallet tracks ETB deposits, approved top-ups, and marketplace posting deductions.\n'
        '• Official Payment Details Only: Users must pay only to the official payment provider instructions retrieved directly from the backend inside the Top-Up flow.\n'
        '• Screenshot & OCR Policy: Automated OCR extraction helps pre-fill transaction IDs, amounts, dates, and references from uploaded receipts, but OCR output is NEVER proof of payment by itself. Wallet funds are credited exclusively after backend duplicate checks and authorized administrator verification.\n'
        '• Fraud Zero-Tolerance: Uploading edited, fabricated, recycled, or duplicate payment screenshots or attempting replay fraud will result in immediate rejection, wallet freeze, and account suspension.',
  ),
  _LegalSection(
    '6. Moderation & Prohibited Conduct',
    'You agree not to publish or engage in:\n'
        '• Counterfeit, stolen, illegal, hazardous, misleading, or non-cultural spam listings.\n'
        '• Misrepresenting machine-made or damaged garments as new handwoven items.\n'
        '• Harassment, hate speech, impersonation, phishing links, or off-platform payment scams in chat.\n'
        '• Automated scraping, API abuse, or attempting to bypass authentication, CAPTCHA/bot defenses, or role permissions.\n'
        'Shiromeda moderators reserve the right to approve, reject (with documented reasons), suspend, or remove listings and accounts that violate marketplace trust.',
  ),
  _LegalSection(
    '7. Buyer, Renter & Vendor Transactions',
    'Shiromeda provides the discovery, communication, and listing platform connecting independent vendors with buyers and renters. Except where an explicit platform guarantee or order flow applies:\n'
        '• Vendors are solely responsible for product authenticity, hygiene/care of rented garments, accurate sizing, and lawful right to sell or rent.\n'
        '• Buyers and renters should inspect items upon pickup/delivery, verify rental return deadlines and deposit terms in chat, and transact safely in public or agreed pickup locations.',
  ),
  _LegalSection(
    '8. Real-Time Messaging & Acceptable Media',
    'All messages, photos, videos, voice notes, and documents shared in Shiromeda chat must relate to legitimate marketplace inquiries or support. Abuse reports are reviewed by authorized administrators, and users may block or report abusive counterparts at any time.',
  ),
  _LegalSection(
    '9. Intellectual Property',
    'By uploading product photos, descriptions, or promotional media, you confirm that you own or hold permission to display them and grant Shiromeda a non-exclusive license to host, compress, optimize, and display that media across the app and promotional feeds. Shiromeda’s trademarks, logo, Tibeb UI elements, and codebase remain our exclusive intellectual property.',
  ),
  _LegalSection(
    '10. Suspension, Termination & Account Deletion',
    'You may delete your account at any time from Profile -> Delete Account, provided no unresolved fraud investigations or pending obligations remain. We may suspend or terminate access without prior notice if we detect payment fraud, repeated moderation rejections, or security threats.',
  ),
  _LegalSection(
    '11. Disclaimers & Limitation of Liability',
    'Shiromeda services are provided on an "as available" basis. While we maintain high security, uptime, and receipt verification standards, Shiromeda is not liable for indirect losses, network outages outside our control, or independent disputes between buyers, renters, and third-party sellers to the fullest extent permitted by law.',
  ),
  _LegalSection(
    '12. Governing Law & Contact',
    'These Terms & Conditions are governed by the laws of the Federal Democratic Republic of Ethiopia. For legal notices, disputes, or account questions, contact Shiromeda Support at support@shiromeda.et.',
  ),
];

const List<_LegalSection> _aboutSections = [
  _LegalSection(
    'Celebrating Ethiopian Cultural Fashion',
    'Shiromeda is Ethiopia’s digital marketplace dedicated to authentic Habesha Kemis, Gondar & Tigray handwoven attire, traditional netela shawls, filigree jewelry, and handmade cultural items.',
  ),
  _LegalSection(
    'Empowering Local Artisans & Creators',
    'Every member gets one unified account to both shop and sell — supporting both Rent and Buy listings, 2 free product posts every calendar day, and ETB wallet integration with Telebirr and verified bank transfers.',
  ),
  _LegalSection(
    'Built for Speed & Reliability',
    'Engineered with responsive image optimization, real-time SSE chat, encrypted token storage, and offline resilience for Ethiopian mobile networks.',
  ),
];

const List<_LegalSection> _helpSections = [
  _LegalSection(
    'Daily Free Posts',
    'Every registered user gets 2 free product posts every calendar day. When your free allowance is 0/2, additional posts deduct the backend posting fee from your ETB wallet.',
  ),
  _LegalSection(
    'Wallet Top-Up & Receipt Verification',
    'Open Profile -> My Wallet -> Top Up Wallet, choose an amount and payment provider (such as Telebirr), pay using the verified details shown, and upload your receipt screenshot for OCR extraction and admin confirmation.',
  ),
  _LegalSection(
    'Rent & Buy Messaging',
    'Tap Chat with Seller or Contact Owner on any product to open a product-linked chat where you can confirm sizes, rental periods, security deposits, and pickup locations.',
  ),
  _LegalSection(
    'Need Direct Assistance?',
    'Contact Shiromeda Support anytime at support@shiromeda.et or via Settings -> Help & Support.',
  ),
];
