import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/shiromeda_palette.dart';
import '../../../providers/chat_provider.dart';
import '../../../widgets/state_views.dart';

class SavedRepliesScreen extends ConsumerWidget {
  const SavedRepliesScreen({super.key});

  Future<void> _showAddDialog(BuildContext context, WidgetRef ref) async {
    final titleCtrl = TextEditingController();
    final contentCtrl = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('New Saved Quick Reply'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              maxLength: 50,
              decoration: const InputDecoration(
                labelText: 'Short label (e.g. Bole Pickup)',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: contentCtrl,
              maxLines: 3,
              maxLength: 350,
              decoration: const InputDecoration(
                labelText: 'Reply message',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              if (titleCtrl.text.trim().isEmpty ||
                  contentCtrl.text.trim().isEmpty) {
                return;
              }
              await ref.read(savedRepliesProvider.notifier).addReply(
                    title: titleCtrl.text.trim(),
                    content: contentCtrl.text.trim(),
                  );
              if (ctx.mounted) Navigator.pop(ctx, true);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (saved == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Saved reply added')),
      );
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = context.palette;
    final repliesAsync = ref.watch(savedRepliesProvider);

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        title: const Text('Saved Quick Replies'),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: palette.primaryAction,
        foregroundColor: Colors.white,
        onPressed: () => _showAddDialog(context, ref),
        icon: const Icon(Icons.add_rounded),
        label: const Text('Add Reply'),
      ),
      body: repliesAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, _) => ErrorStateView(
          message: 'Unable to load saved replies.',
          onRetry: () => ref.read(savedRepliesProvider.notifier).load(),
        ),
        data: (items) {
          if (items.isEmpty) {
            return const EmptyStateView(
              icon: Icons.flash_on_rounded,
              title: 'No saved replies yet',
              subtitle:
                  'Create quick responses for common buyer and renter questions.',
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
            itemCount: items.length,
            separatorBuilder: (_, _) => const SizedBox(height: 10),
            itemBuilder: (context, idx) {
              final item = items[idx];
              return Card(
                child: ListTile(
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(
                          item.title,
                          style: TextStyle(
                            color: palette.primaryText,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (item.isDefault)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: palette.secondaryBackground,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'Default',
                            style: TextStyle(
                              color: palette.secondaryText,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                    ],
                  ),
                  subtitle: Padding(
                    padding: const EdgeInsets.only(top: 4),
                    child: Text(
                      item.content,
                      style: TextStyle(color: palette.secondaryText),
                    ),
                  ),
                  trailing: item.isDefault
                      ? null
                      : IconButton(
                          icon: Icon(
                            Icons.delete_outline_rounded,
                            color: palette.error,
                          ),
                          onPressed: () => ref
                              .read(savedRepliesProvider.notifier)
                              .deleteReply(item.id),
                        ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
