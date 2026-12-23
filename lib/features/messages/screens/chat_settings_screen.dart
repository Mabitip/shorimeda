import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/shiromeda_palette.dart';
import '../../../providers/chat_provider.dart';

class ChatSettingsScreen extends ConsumerWidget {
  const ChatSettingsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final privacyAsync = ref.watch(chatPrivacyProvider);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        title: const Text('Chat & Privacy Settings'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          privacyAsync.when(
            loading: () => const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ),
            ),
            error: (err, _) => Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    Icon(Icons.error_outline, color: palette.error),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Text('Unable to load chat privacy preferences.'),
                    ),
                    TextButton(
                      onPressed: () =>
                          ref.read(chatPrivacyProvider.notifier).load(),
                      child: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            ),
            data: (settings) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Presence & Read Receipts',
                  style: TextStyle(
                    color: palette.primaryText,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 8),
                Card(
                  child: Column(
                    children: [
                      SwitchListTile.adaptive(
                        value: settings.showOnlineStatus,
                        activeTrackColor: palette.primaryGreen,
                        title: const Text('Show Online Status'),
                        subtitle: const Text(
                          'Let buyers and vendors see when you are active',
                        ),
                        onChanged: (val) => ref
                            .read(chatPrivacyProvider.notifier)
                            .updateSettings(
                              settings.copyWith(showOnlineStatus: val),
                            ),
                      ),
                      Divider(height: 1, color: palette.divider),
                      SwitchListTile.adaptive(
                        value: settings.showLastSeen,
                        activeTrackColor: palette.primaryGreen,
                        title: const Text('Show Last Seen'),
                        subtitle: const Text(
                          'Display your last active timestamp in conversations',
                        ),
                        onChanged: (val) => ref
                            .read(chatPrivacyProvider.notifier)
                            .updateSettings(
                              settings.copyWith(showLastSeen: val),
                            ),
                      ),
                      Divider(height: 1, color: palette.divider),
                      SwitchListTile.adaptive(
                        value: settings.readReceiptsEnabled,
                        activeTrackColor: palette.primaryGreen,
                        title: const Text('Read Receipts'),
                        subtitle: const Text(
                          'Show double checkmarks when messages are read',
                        ),
                        onChanged: (val) => ref
                            .read(chatPrivacyProvider.notifier)
                            .updateSettings(
                              settings.copyWith(readReceiptsEnabled: val),
                            ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                Text(
                  'Who Can Start New Chats With You',
                  style: TextStyle(
                    color: palette.primaryText,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                  ),
                ),
                const SizedBox(height: 8),
                Card(
                  child: RadioGroup<String>(
                    groupValue: settings.allowMessagesFrom,
                    onChanged: (val) {
                      if (val != null) {
                        ref
                            .read(chatPrivacyProvider.notifier)
                            .updateSettings(
                              settings.copyWith(allowMessagesFrom: val),
                            );
                      }
                    },
                    child: Column(
                      children: [
                        const RadioListTile<String>(
                          value: 'everyone',
                          title: Text('Everyone on Shiromeda'),
                          subtitle: Text('Any signed-in buyer or renter'),
                        ),
                        Divider(height: 1, color: palette.divider),
                        const RadioListTile<String>(
                          value: 'buyers_only',
                          title: Text('Verified & Existing Contacts'),
                          subtitle: Text(
                            'Verified accounts or users who already messaged you',
                          ),
                        ),
                        Divider(height: 1, color: palette.divider),
                        const RadioListTile<String>(
                          value: 'nobody',
                          title: Text('Pause New Product Inquiries'),
                          subtitle: Text(
                            'Block new conversations while keeping existing chats open',
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          Text(
            'Messaging Tools & Safety',
            style: TextStyle(
              color: palette.primaryText,
              fontWeight: FontWeight.w700,
              fontSize: 15,
            ),
          ),
          const SizedBox(height: 8),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: Icon(Icons.flash_on_rounded, color: palette.primaryGreen),
                  title: const Text('Saved Quick Replies'),
                  subtitle: const Text('Create one-tap responses for product inquiries'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/messages/saved-replies'),
                ),
                Divider(height: 1, color: palette.divider),
                ListTile(
                  leading: Icon(Icons.block_rounded, color: palette.error),
                  title: const Text('Blocked Accounts'),
                  subtitle: const Text('View and unblock marketplace users'),
                  trailing: const Icon(Icons.chevron_right_rounded),
                  onTap: () => context.push('/messages/blocked'),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
