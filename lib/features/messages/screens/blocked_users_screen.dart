import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/shiromeda_palette.dart';
import '../../../core/utils/formatters.dart';
import '../../../providers/chat_provider.dart';
import '../../../widgets/shiromeda_image.dart';
import '../../../widgets/state_views.dart';

class BlockedUsersScreen extends ConsumerWidget {
  const BlockedUsersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final blockedAsync = ref.watch(blockedUsersProvider);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        title: const Text('Blocked Accounts'),
      ),
      body: blockedAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => ErrorStateView(
          message: 'Unable to load blocked accounts.',
          onRetry: () => ref.read(blockedUsersProvider.notifier).load(),
        ),
        data: (users) {
          if (users.isEmpty) {
            return const EmptyStateView(
              icon: Icons.verified_user_outlined,
              title: 'No blocked accounts',
              subtitle:
                  'Users you block from conversations appear here. You can unblock them anytime.',
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.all(16),
            itemCount: users.length,
            separatorBuilder: (_, _) => Divider(height: 1, color: palette.divider),
            itemBuilder: (context, idx) {
              final user = users[idx];
              return ListTile(
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 4, vertical: 6),
                leading: CircleAvatar(
                  backgroundColor: palette.secondaryBackground,
                  child: user.avatarUrl != null
                      ? ClipOval(
                          child: ShiromedaImage(
                            source: user.avatarUrl,
                            fit: BoxFit.cover,
                          ),
                        )
                      : Text(
                          user.fullName.isNotEmpty
                              ? user.fullName[0].toUpperCase()
                              : 'U',
                          style: TextStyle(
                            color: palette.primaryGreen,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                ),
                title: Text(
                  user.fullName,
                  style: TextStyle(
                    color: palette.primaryText,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                subtitle: user.blockedAt != null
                    ? Text(
                        'Blocked ${Formatters.dateShort(user.blockedAt!)}',
                        style: TextStyle(
                          color: palette.secondaryText,
                          fontSize: 12,
                        ),
                      )
                    : null,
                trailing: OutlinedButton(
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (ctx) => AlertDialog(
                        title: const Text('Unblock user?'),
                        content: Text(
                          '${user.fullName} will be able to message you again about Shiromeda listings.',
                        ),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(ctx, false),
                            child: const Text('Cancel'),
                          ),
                          FilledButton(
                            onPressed: () => Navigator.pop(ctx, true),
                            child: const Text('Unblock'),
                          ),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      await ref
                          .read(blockedUsersProvider.notifier)
                          .unblock(user.userId);
                    }
                  },
                  child: const Text('Unblock'),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
