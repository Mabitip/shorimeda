import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/theme/shiromeda_colors.dart';
import '../../../core/theme/shiromeda_palette.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/chat_models.dart';
import '../../../models/product_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/chat_provider.dart';
import '../../../widgets/shiromeda_image.dart';
import '../../../widgets/skeleton_loader.dart';
import '../../../widgets/state_views.dart';
import '../../../widgets/tibeb_pattern.dart';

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
      if (ref.read(authProvider).isAuthenticated) {
        ref.read(inboxProvider.notifier).loadConversations();
        ref.read(inboxProvider.notifier).refreshUnreadCount();
      }
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authProvider);
    final inbox = ref.watch(inboxProvider);
    final palette = context.palette;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: ShiromedaColors.deepGreen,
        foregroundColor: Colors.white,
        title: Row(
          children: [
            const Text(
              'Messages',
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (inbox.unreadTotal > 0) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: ShiromedaColors.ethiopianGold,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '${inbox.unreadTotal}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
      body: TibebCulturalBackground(
        patternOpacity: 0.04,
        child: !auth.isAuthenticated
            ? EmptyStateView(
                icon: Icons.chat_bubble_outline_rounded,
                title: 'Sign in to message vendors',
                subtitle:
                    'Ask about Habesha Kemis sizing, rental availability, and delivery.',
                actionLabel: 'Sign In',
                onAction: () => context.push('/login'),
              )
            : Column(
                children: [
                  const TibebWovenStrip(height: 4),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
                    child: TextField(
                      controller: _searchCtrl,
                      onChanged:
                          ref.read(inboxProvider.notifier).onSearchChanged,
                      decoration: InputDecoration(
                        hintText: 'Search vendor, buyer, or product...',
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _searchCtrl.text.isNotEmpty
                            ? IconButton(
                                icon: const Icon(Icons.close_rounded),
                                onPressed: () {
                                  _searchCtrl.clear();
                                  ref
                                      .read(inboxProvider.notifier)
                                      .onSearchChanged('');
                                  setState(() {});
                                },
                              )
                            : null,
                      ),
                    ),
                  ),
                  SizedBox(
                    height: 44,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      children: InboxFilter.values.map((f) {
                        final selected = inbox.filter == f;
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: Text(f.label),
                            selected: selected,
                            showCheckmark: false,
                            onSelected: (_) =>
                                ref.read(inboxProvider.notifier).setFilter(f),
                          ),
                        );
                      }).toList(),
                    ),
                  ),
                  Expanded(
                    child: inbox.isLoading && inbox.conversations.isEmpty
                        ? ListView.builder(
                            padding: const EdgeInsets.all(16),
                            itemCount: 5,
                            itemBuilder: (_, _) => const Padding(
                              padding: EdgeInsets.only(bottom: 12),
                              child: SkeletonBox(
                                height: 84,
                                width: double.infinity,
                              ),
                            ),
                          )
                        : inbox.error != null && inbox.conversations.isEmpty
                            ? ErrorStateView(
                                message: inbox.error!,
                                onRetry: () => ref
                                    .read(inboxProvider.notifier)
                                    .loadConversations(),
                              )
                            : inbox.conversations.isEmpty
                                ? EmptyStateView(
                                    icon: Icons.forum_outlined,
                                    title: inbox.filter == InboxFilter.unread
                                        ? 'No unread conversations'
                                        : inbox.filter == InboxFilter.archived
                                            ? 'No archived chats'
                                            : 'No conversations yet',
                                    subtitle:
                                        'Tap "Message Vendor" on any Rent or Buy listing to start chatting.',
                                    actionLabel: 'Browse Marketplace',
                                    onAction: () => context.go('/home'),
                                  )
                                : RefreshIndicator(
                                    color: palette.primaryGreen,
                                    onRefresh: () => ref
                                        .read(inboxProvider.notifier)
                                        .loadConversations(),
                                    child: ListView.separated(
                                      padding: const EdgeInsets.fromLTRB(
                                        16,
                                        8,
                                        16,
                                        24,
                                      ),
                                      itemCount: inbox.conversations.length,
                                      separatorBuilder: (_, _) =>
                                          const SizedBox(height: 10),
                                      itemBuilder: (context, index) {
                                        final conv = inbox.conversations[index];
                                        return _ConversationTile(
                                          conv: conv,
                                          onTap: () => context
                                              .push('/messages/${conv.id}'),
                                        );
                                      },
                                    ),
                                  ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _ConversationTile extends StatelessWidget {
  const _ConversationTile({
    required this.conv,
    required this.onTap,
  });

  final ConversationModel conv;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final other = conv.otherParticipant;
    final product = conv.product;
    final hasUnread = conv.unreadCount > 0;
    final isRent = product?.listingType == ListingType.rent;

    return Card(
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            children: [
              Stack(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: palette.greenSoft,
                    backgroundImage: other.avatarUrl != null &&
                            other.avatarUrl!.isNotEmpty
                        ? CachedNetworkImageProvider(other.avatarUrl!)
                        : null,
                    child: other.avatarUrl == null || other.avatarUrl!.isEmpty
                        ? Text(
                            other.fullName.isNotEmpty
                                ? other.fullName[0].toUpperCase()
                                : 'S',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              color: palette.primaryGreen,
                            ),
                          )
                        : null,
                  ),
                  if (other.isOnline)
                    Positioned(
                      right: 1,
                      bottom: 1,
                      child: Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: ShiromedaColors.success,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 2),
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
                        Expanded(
                          child: Row(
                            children: [
                              Flexible(
                                child: Text(
                                  other.fullName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontWeight: hasUnread
                                        ? FontWeight.w800
                                        : FontWeight.w700,
                                    fontSize: 14.5,
                                  ),
                                ),
                              ),
                              if (other.isVerified) ...[
                                const SizedBox(width: 4),
                                Icon(
                                  Icons.verified_rounded,
                                  size: 14,
                                  color: palette.goldAccent,
                                ),
                              ],
                              if (conv.muted) ...[
                                const SizedBox(width: 4),
                                Icon(
                                  Icons.volume_off_rounded,
                                  size: 14,
                                  color: palette.secondaryText,
                                ),
                              ],
                            ],
                          ),
                        ),
                        if (conv.lastMessageAt != null)
                          Text(
                            Formatters.dateTimeShort(conv.lastMessageAt),
                            style: TextStyle(
                              fontSize: 11,
                              color: hasUnread
                                  ? palette.primaryGreen
                                  : palette.secondaryText,
                              fontWeight:
                                  hasUnread ? FontWeight.w700 : FontWeight.w500,
                            ),
                          ),
                      ],
                    ),
                    if (product != null) ...[
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 1.5,
                            ),
                            decoration: BoxDecoration(
                              color: isRent
                                  ? ShiromedaColors.deepGreen
                                  : ShiromedaColors.ethiopianGold,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Text(
                              isRent ? 'Rent' : 'Buy',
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
                              product.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: palette.primaryGreen,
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
                            conv.lastMessageText ?? 'Start the conversation...',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 12.5,
                              color: hasUnread
                                  ? palette.primaryText
                                  : palette.secondaryText,
                              fontWeight:
                                  hasUnread ? FontWeight.w600 : FontWeight.w400,
                            ),
                          ),
                        ),
                        if (hasUnread)
                          Container(
                            margin: const EdgeInsets.only(left: 6),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: palette.primaryGreen,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${conv.unreadCount}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              if (product?.thumbnailUrl != null &&
                  product!.thumbnailUrl!.isNotEmpty) ...[
                const SizedBox(width: 10),
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox(
                    width: 48,
                    height: 48,
                    child: ShiromedaImage(
                      source: product.thumbnailUrl!,
                      fit: BoxFit.cover,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
