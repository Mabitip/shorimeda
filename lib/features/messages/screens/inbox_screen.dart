import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/shiromeda_palette.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/chat_models.dart';
import '../../../models/product_model.dart';
import '../../../providers/chat_provider.dart';
import '../../../widgets/shiromeda_image.dart';
import '../../../widgets/state_views.dart';

class InboxScreen extends ConsumerStatefulWidget {
  const InboxScreen({super.key});

  @override
  ConsumerState<InboxScreen> createState() => _InboxScreenState();
}

class _InboxScreenState extends ConsumerState<InboxScreen> {
  final _searchCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(inboxProvider.notifier).loadConversations();
      ref.read(inboxProvider.notifier).refreshUnreadCount();
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _showConversationActions(ConversationModel conv) async {
    final notifier = ref.read(inboxProvider.notifier);
    final hasUnread = conv.unreadCount > 0 || conv.markedUnread;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: Icon(
                conv.isPinned ? Icons.push_pin_outlined : Icons.push_pin_rounded,
              ),
              title: Text(conv.isPinned ? 'Unpin conversation' : 'Pin to top'),
              onTap: () {
                Navigator.pop(ctx);
                notifier.togglePinConversation(conv);
              },
            ),
            ListTile(
              leading: Icon(
                hasUnread
                    ? Icons.mark_chat_read_outlined
                    : Icons.mark_chat_unread_outlined,
              ),
              title: Text(hasUnread ? 'Mark as read' : 'Mark as unread'),
              onTap: () {
                Navigator.pop(ctx);
                notifier.toggleMarkUnread(conv);
              },
            ),
            ListTile(
              leading: Icon(
                conv.muted
                    ? Icons.notifications_active_outlined
                    : Icons.notifications_off_outlined,
              ),
              title: Text(conv.muted ? 'Unmute alerts' : 'Mute notifications'),
              onTap: () {
                Navigator.pop(ctx);
                notifier.toggleMuteConversation(conv);
              },
            ),
            ListTile(
              leading: Icon(
                conv.archived ? Icons.unarchive_outlined : Icons.archive_outlined,
              ),
              title: Text(conv.archived ? 'Unarchive' : 'Archive conversation'),
              onTap: () {
                Navigator.pop(ctx);
                notifier.toggleArchiveConversation(conv);
              },
            ),
            ListTile(
              leading: Icon(
                Icons.delete_outline_rounded,
                color: context.palette.error,
              ),
              title: Text(
                'Delete conversation',
                style: TextStyle(color: context.palette.error),
              ),
              onTap: () async {
                Navigator.pop(ctx);
                final confirm = await showDialog<bool>(
                  context: context,
                  builder: (dCtx) => AlertDialog(
                    title: const Text('Delete conversation?'),
                    content: const Text(
                      'This removes the conversation from your inbox. The other participant keeps their copy.',
                    ),
                    actions: [
                      TextButton(
                        onPressed: () => Navigator.pop(dCtx, false),
                        child: const Text('Cancel'),
                      ),
                      FilledButton(
                        onPressed: () => Navigator.pop(dCtx, true),
                        child: const Text('Delete'),
                      ),
                    ],
                  ),
                );
                if (confirm == true) {
                  await notifier.deleteConversation(conv.id);
                }
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(inboxProvider);
    final palette = context.palette;

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        title: const Text('Messages'),
        actions: [
          IconButton(
            tooltip: 'Chat & Privacy Settings',
            icon: const Icon(Icons.tune_rounded),
            onPressed: () => context.push('/messages/settings'),
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
            child: TextField(
              controller: _searchCtrl,
              onChanged: ref.read(inboxProvider.notifier).onSearchChanged,
              decoration: InputDecoration(
                hintText: 'Search conversations, vendors, or products...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close_rounded),
                        onPressed: () {
                          _searchCtrl.clear();
                          ref.read(inboxProvider.notifier).onSearchChanged('');
                          setState(() {});
                        },
                      )
                    : null,
              ),
            ),
          ),
          SizedBox(
            height: 44,
            child: ListView.separated(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              itemCount: InboxFilter.values.length,
              separatorBuilder: (_, _) => const SizedBox(width: 8),
              itemBuilder: (context, idx) {
                final f = InboxFilter.values[idx];
                final selected = state.filter == f;
                return ChoiceChip(
                  label: Text(
                    f == InboxFilter.unread && state.unreadTotal > 0
                        ? '${f.label} (${state.unreadTotal})'
                        : f.label,
                  ),
                  selected: selected,
                  selectedColor: palette.greenSoft,
                  labelStyle: TextStyle(
                    color: selected ? palette.primaryGreen : palette.secondaryText,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  ),
                  onSelected: (_) =>
                      ref.read(inboxProvider.notifier).setFilter(f),
                );
              },
            ),
          ),
          const SizedBox(height: 6),
          Expanded(
            child: RefreshIndicator(
              onRefresh: () async {
                await Future.wait([
                  ref.read(inboxProvider.notifier).loadConversations(),
                  ref.read(inboxProvider.notifier).refreshUnreadCount(),
                ]);
              },
              child: _buildBody(state),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBody(InboxState state) {
    final palette = context.palette;

    if (state.isLoading && state.conversations.isEmpty) {
      return const Center(child: CircularProgressIndicator());
    }
    if (state.error != null && state.conversations.isEmpty) {
      return ErrorStateView(
        message: state.error!,
        onRetry: () => ref.read(inboxProvider.notifier).loadConversations(),
      );
    }
    if (state.conversations.isEmpty) {
      return EmptyStateView(
        icon: Icons.chat_bubble_outline_rounded,
        title: 'No conversations found',
        subtitle: state.filter == InboxFilter.archived
            ? 'Archived vendor and buyer conversations appear here.'
            : 'Open any product and tap Chat with Seller or Contact Owner to start.',
      );
    }

    return ListView.separated(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: state.conversations.length,
      separatorBuilder: (_, _) => Divider(height: 1, color: palette.divider),
      itemBuilder: (context, idx) {
        final conv = state.conversations[idx];
        return _ConversationTile(
          conversation: conv,
          onTap: () => context.push('/messages/${conv.id}'),
          onLongPress: () => _showConversationActions(conv),
        );
      },
    );
  }
}

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({
    required this.conversation,
    required this.onTap,
    required this.onLongPress,
  });

  final ConversationModel conversation;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final other = conversation.otherParticipant;
    final prod = conversation.product;
    final isUnread = conversation.unreadCount > 0 || conversation.markedUnread;

    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        color: conversation.isPinned
            ? palette.greenSoft.withValues(alpha: 0.35)
            : null,
        padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 6),
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                CircleAvatar(
                  radius: 26,
                  backgroundColor: palette.secondaryBackground,
                  child: other.avatarUrl != null && other.avatarUrl!.isNotEmpty
                      ? ClipOval(
                          child: SizedBox(
                            width: 52,
                            height: 52,
                            child: ShiromedaImage(source: other.avatarUrl),
                          ),
                        )
                      : Text(
                          other.fullName.isNotEmpty
                              ? other.fullName[0].toUpperCase()
                              : 'S',
                          style: TextStyle(
                            color: palette.primaryGreen,
                            fontWeight: FontWeight.w700,
                            fontSize: 18,
                          ),
                        ),
                ),
                if (other.isOnline)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      width: 13,
                      height: 13,
                      decoration: BoxDecoration(
                        color: palette.success,
                        shape: BoxShape.circle,
                        border: Border.all(
                          color: palette.background,
                          width: 2,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      if (conversation.isPinned) ...[
                        Icon(
                          Icons.push_pin_rounded,
                          size: 14,
                          color: palette.primaryGreen,
                        ),
                        const SizedBox(width: 4),
                      ],
                      Flexible(
                        child: Text(
                          other.fullName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight:
                                isUnread ? FontWeight.w700 : FontWeight.w600,
                            color: palette.primaryText,
                          ),
                        ),
                      ),
                      if (other.isVerified) ...[
                        const SizedBox(width: 4),
                        Icon(
                          Icons.verified_rounded,
                          size: 15,
                          color: palette.primaryGreen,
                        ),
                      ],
                      if (conversation.muted) ...[
                        const SizedBox(width: 4),
                        Icon(
                          Icons.volume_off_rounded,
                          size: 14,
                          color: palette.mutedText,
                        ),
                      ],
                      const Spacer(),
                      if (conversation.lastMessageAt != null)
                        Text(
                          _formatTime(conversation.lastMessageAt!),
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight:
                                isUnread ? FontWeight.w700 : FontWeight.w400,
                            color: isUnread
                                ? palette.primaryGreen
                                : palette.mutedText,
                          ),
                        ),
                    ],
                  ),
                  if (prod != null) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: prod.listingType == ListingType.rent
                                ? ShiromedaColors.deepGreen
                                : ShiromedaColors.ethiopianGold,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            prod.listingType == ListingType.rent ? 'Rent' : 'Buy',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            '${prod.title} • ${Formatters.etb(prod.price, isRent: prod.listingType == ListingType.rent, rentPeriod: prod.rentPeriod)}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12,
                              color: palette.secondaryText,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          conversation.lastMessageText ??
                              'Start the conversation...',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 13,
                            color: isUnread
                                ? palette.primaryText
                                : palette.secondaryText,
                            fontWeight:
                                isUnread ? FontWeight.w600 : FontWeight.w400,
                          ),
                        ),
                      ),
                      if (conversation.unreadCount > 0) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: palette.primaryAction,
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            conversation.unreadCount > 99
                                ? '99+'
                                : '${conversation.unreadCount}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ] else if (conversation.markedUnread) ...[
                        const SizedBox(width: 8),
                        Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: palette.primaryAction,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            if (prod?.thumbnailUrl != null && prod!.thumbnailUrl!.isNotEmpty) ...[
              const SizedBox(width: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 46,
                  height: 46,
                  child: ShiromedaImage(source: prod.thumbnailUrl),
                ),
              ),
            ],
            IconButton(
              padding: EdgeInsets.zero,
              constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
              icon: Icon(
                Icons.more_vert_rounded,
                size: 18,
                color: palette.mutedText,
              ),
              onPressed: onLongPress,
            ),
          ],
        ),
      ),
    );
  }

  String _formatTime(DateTime dt) {
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.inDays == 0 && now.day == dt.day) {
      final hh = dt.hour.toString().padLeft(2, '0');
      final mm = dt.minute.toString().padLeft(2, '0');
      return '$hh:$mm';
    }
    if (diff.inDays <= 1) return 'Yesterday';
    return '${dt.month}/${dt.day}';
  }
}
