import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/theme/shiromeda_colors.dart';
import '../../../core/theme/shiromeda_palette.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/chat_models.dart';
import '../../../models/product_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/chat_provider.dart';
import '../../../widgets/shiromeda_image.dart';
import '../../../widgets/state_views.dart';

class ChatThreadScreen extends ConsumerStatefulWidget {
  const ChatThreadScreen({
    super.key,
    required this.conversationId,
    this.initialDraftMessage,
  });

  final String conversationId;
  final String? initialDraftMessage;

  @override
  ConsumerState<ChatThreadScreen> createState() => _ChatThreadScreenState();
}

class _ChatThreadScreenState extends ConsumerState<ChatThreadScreen>
    with WidgetsBindingObserver {
  final _textCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final List<File> _stagedImages = [];
  bool _showScrollToBottom = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.initialDraftMessage != null &&
        widget.initialDraftMessage!.isNotEmpty) {
      _textCtrl.text = widget.initialDraftMessage!;
    }
    _scrollCtrl.addListener(_onScroll);
  }

  void _onScroll() {
    if (!_scrollCtrl.hasClients) return;
    final atBottom = _scrollCtrl.position.pixels >=
        _scrollCtrl.position.maxScrollExtent - 80;
    if (_showScrollToBottom == atBottom) {
      setState(() => _showScrollToBottom = !atBottom);
    }
    if (_scrollCtrl.position.pixels <= 80) {
      ref
          .read(chatThreadProvider(widget.conversationId).notifier)
          .loadOlderMessages();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    ref
        .read(chatThreadProvider(widget.conversationId).notifier)
        .setAppLifecycleState(state);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _textCtrl.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    if (!_scrollCtrl.hasClients) return;
    _scrollCtrl.animateTo(
      _scrollCtrl.position.maxScrollExtent,
      duration: const Duration(milliseconds: 240),
      curve: Curves.easeOut,
    );
  }

  Future<void> _pickImages() async {
    final picked = await ImagePicker().pickMultiImage(
      maxWidth: 1600,
      imageQuality: 85,
    );
    if (picked.isEmpty || !mounted) return;
    setState(() {
      _stagedImages.addAll(picked.map((x) => File(x.path)));
      if (_stagedImages.length > 6) {
        _stagedImages.removeRange(6, _stagedImages.length);
      }
    });
  }

  Future<void> _send() async {
    final text = _textCtrl.text.trim();
    if (text.isEmpty && _stagedImages.isEmpty) return;
    final imagesCopy = List<File>.from(_stagedImages);
    _textCtrl.clear();
    setState(() => _stagedImages.clear());

    await ref
        .read(chatThreadProvider(widget.conversationId).notifier)
        .sendTextOrImages(text: text, imageFiles: imagesCopy);

    WidgetsBinding.instance.addPostFrameCallback((_) => _scrollToBottom());
  }

  Future<void> _reportDialog({String? messageId}) async {
    final reasons = [
      'Spam or scam attempt',
      'Abusive or inappropriate language',
      'Counterfeit or misleading product',
      'Suspicious off-platform payment request',
    ];
    String chosen = reasons.first;
    final detailsCtrl = TextEditingController();

    final submit = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setModalState) => AlertDialog(
          title: const Text('Report Content'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: chosen,
                isExpanded: true,
                items: reasons
                    .map((r) => DropdownMenuItem(value: r, child: Text(r)))
                    .toList(),
                onChanged: (v) {
                  if (v != null) setModalState(() => chosen = v);
                },
              ),
              const SizedBox(height: 10),
              TextField(
                controller: detailsCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  hintText: 'Additional context for Shiromeda Trust & Safety...',
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Submit Report'),
            ),
          ],
        ),
      ),
    );

    if (submit == true && mounted) {
      try {
        await ref
            .read(chatThreadProvider(widget.conversationId).notifier)
            .report(
              messageId: messageId,
              reason: chosen,
              details: detailsCtrl.text,
            );
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: ShiromedaColors.deepGreen,
            content: Text('Report submitted to Shiromeda Moderation.'),
          ),
        );
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final thread = ref.watch(chatThreadProvider(widget.conversationId));
    final currentUserId = ref.watch(authProvider).user?.id ?? '';
    final conv = thread.conversation;
    final other = conv?.otherParticipant;
    final product = conv?.product;

    ref.listen<ChatThreadState>(
      chatThreadProvider(widget.conversationId),
      (prev, next) {
        if ((prev?.messages.length ?? 0) < next.messages.length &&
            !_showScrollToBottom) {
          WidgetsBinding.instance
              .addPostFrameCallback((_) => _scrollToBottom());
        }
      },
    );

    return Scaffold(
      backgroundColor: palette.secondaryBackground,
      appBar: AppBar(
        backgroundColor: ShiromedaColors.deepGreen,
        foregroundColor: Colors.white,
        titleSpacing: 0,
        title: other == null
            ? const Text(
                'Conversation',
                style: TextStyle(color: Colors.white),
              )
            : Row(
                children: [
                  CircleAvatar(
                    radius: 18,
                    backgroundColor: Colors.white.withValues(alpha: 0.16),
                    backgroundImage: other.avatarUrl != null &&
                            other.avatarUrl!.isNotEmpty
                        ? CachedNetworkImageProvider(other.avatarUrl!)
                        : null,
                    child: other.avatarUrl == null || other.avatarUrl!.isEmpty
                        ? Text(
                            other.fullName.isNotEmpty
                                ? other.fullName[0].toUpperCase()
                                : 'S',
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          )
                        : null,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                other.fullName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                            if (other.isVerified) ...[
                              const SizedBox(width: 4),
                              const Icon(
                                Icons.verified_rounded,
                                size: 14,
                                color: ShiromedaColors.ethiopianGold,
                              ),
                            ],
                          ],
                        ),
                        Text(
                          thread.otherTyping
                              ? 'Typing...'
                              : other.isOnline
                                  ? 'Online'
                                  : other.lastSeenAt != null
                                      ? 'Last seen ${Formatters.dateTimeShort(other.lastSeenAt)}'
                                      : 'Shiromeda Member',
                          style: TextStyle(
                            fontSize: 11,
                            color: thread.otherTyping || other.isOnline
                                ? ShiromedaColors.ethiopianGoldSoft
                                : Colors.white.withValues(alpha: 0.8),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
        actions: [
          if (conv != null)
            PopupMenuButton<String>(
              icon: const Icon(Icons.more_vert_rounded, color: Colors.white),
              onSelected: (v) async {
                final notifier = ref.read(
                  chatThreadProvider(widget.conversationId).notifier,
                );
                if (v == 'mute') {
                  await notifier.toggleMute();
                } else if (v == 'archive') {
                  await notifier.toggleArchive();
                  if (context.mounted) context.pop();
                } else if (v == 'block') {
                  await notifier.toggleBlock();
                } else if (v == 'report') {
                  await _reportDialog();
                }
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'mute',
                  child: Text(conv.muted ? 'Unmute notifications' : 'Mute chat'),
                ),
                PopupMenuItem(
                  value: 'archive',
                  child: Text(conv.archived ? 'Unarchive chat' : 'Archive chat'),
                ),
                PopupMenuItem(
                  value: 'block',
                  child: Text(conv.blockedByMe ? 'Unblock user' : 'Block user'),
                ),
                const PopupMenuItem(
                  value: 'report',
                  child: Text('Report conversation'),
                ),
              ],
            ),
        ],
      ),
      body: Column(
        children: [
          if (product != null) _ProductContextBanner(product: product),
          Expanded(
            child: thread.isLoading
                ? const Center(
                    child: CircularProgressIndicator(
                      color: ShiromedaColors.deepGreen,
                    ),
                  )
                : thread.error != null && thread.messages.isEmpty
                    ? ErrorStateView(
                        message: thread.error!,
                        onRetry: () => ref
                            .read(
                              chatThreadProvider(widget.conversationId)
                                  .notifier,
                            )
                            .loadInitial(),
                      )
                    : Stack(
                        children: [
                          ListView.builder(
                            controller: _scrollCtrl,
                            padding: const EdgeInsets.fromLTRB(14, 14, 14, 18),
                            itemCount: thread.messages.length,
                            itemBuilder: (context, index) {
                              final msg = thread.messages[index];
                              final prev = index > 0
                                  ? thread.messages[index - 1]
                                  : null;
                              final showDateHeader = prev == null ||
                                  prev.createdAt.day != msg.createdAt.day ||
                                  prev.createdAt.month != msg.createdAt.month ||
                                  prev.createdAt.year != msg.createdAt.year;

                              final isMine = msg.senderId == currentUserId;
                              return Column(
                                children: [
                                  if (showDateHeader)
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        vertical: 10,
                                      ),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 12,
                                          vertical: 4,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius:
                                              BorderRadius.circular(14),
                                          border:
                                              Border.all(color: palette.border),
                                        ),
                                        child: Text(
                                          Formatters.dateShort(msg.createdAt),
                                          style: TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w600,
                                            color: palette.secondaryText,
                                          ),
                                        ),
                                      ),
                                    ),
                                  _MessageBubble(
                                    message: msg,
                                    isMine: isMine,
                                    onRetry: msg.hasFailed
                                        ? () => ref
                                            .read(
                                              chatThreadProvider(
                                                widget.conversationId,
                                              ).notifier,
                                            )
                                            .retryFailedMessage(msg)
                                        : null,
                                    onLongPress: () => _showMessageActions(
                                      msg,
                                      isMine,
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                          if (_showScrollToBottom)
                            Positioned(
                              right: 16,
                              bottom: 14,
                              child: FloatingActionButton.small(
                                backgroundColor: ShiromedaColors.deepGreen,
                                foregroundColor: Colors.white,
                                onPressed: _scrollToBottom,
                                child: const Icon(Icons.arrow_downward_rounded),
                              ),
                            ),
                        ],
                      ),
          ),

          if (conv?.blocked == true)
            Container(
              width: double.infinity,
              color: ShiromedaColors.errorSoft,
              padding: const EdgeInsets.all(12),
              child: Text(
                conv!.blockedByMe
                    ? 'You blocked this user. Unblock from the menu to resume chatting.'
                    : 'Messaging is unavailable in this conversation.',
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: ShiromedaColors.error,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            )
          else
            _ChatComposer(
              controller: _textCtrl,
              stagedImages: _stagedImages,
              replyTo: thread.replyTo,
              onCancelReply: () => ref
                  .read(chatThreadProvider(widget.conversationId).notifier)
                  .setReplyTo(null),
              onRemoveImage: (i) => setState(() => _stagedImages.removeAt(i)),
              onPickImages: _pickImages,
              onChanged: () => ref
                  .read(chatThreadProvider(widget.conversationId).notifier)
                  .notifyTyping(),
              onSend: _send,
            ),
        ],
      ),
    );
  }

  void _showMessageActions(ChatMessageModel msg, bool isMine) {
    if (msg.isDeleted) return;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.reply_rounded),
              title: const Text('Reply'),
              onTap: () {
                Navigator.pop(ctx);
                ref
                    .read(chatThreadProvider(widget.conversationId).notifier)
                    .setReplyTo(msg);
              },
            ),
            if (msg.messageText.isNotEmpty)
              ListTile(
                leading: const Icon(Icons.copy_rounded),
                title: const Text('Copy text'),
                onTap: () {
                  Clipboard.setData(ClipboardData(text: msg.messageText));
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Copied to clipboard')),
                  );
                },
              ),
            if (isMine && !msg.isPending)
              ListTile(
                leading: const Icon(
                  Icons.delete_outline_rounded,
                  color: ShiromedaColors.error,
                ),
                title: const Text(
                  'Delete message',
                  style: TextStyle(color: ShiromedaColors.error),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  ref
                      .read(chatThreadProvider(widget.conversationId).notifier)
                      .deleteMessage(msg.id);
                },
              ),
            if (!isMine)
              ListTile(
                leading: const Icon(
                  Icons.flag_outlined,
                  color: ShiromedaColors.error,
                ),
                title: const Text('Report message'),
                onTap: () {
                  Navigator.pop(ctx);
                  _reportDialog(messageId: msg.id);
                },
              ),
          ],
        ),
      ),
    );
  }
}

class _ProductContextBanner extends StatelessWidget {
  const _ProductContextBanner({required this.product});

  final ChatProductSummary product;

  @override
  Widget build(BuildContext context) {
    final isRent = product.listingType == ListingType.rent;
    return Material(
      color: Colors.white,
      child: InkWell(
        onTap: () => context.push('/product/${product.id}'),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: const BoxDecoration(
            border: Border(bottom: BorderSide(color: ShiromedaColors.divider)),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 46,
                  height: 46,
                  child: product.thumbnailUrl != null &&
                          product.thumbnailUrl!.isNotEmpty
                      ? ShiromedaImage(source: product.thumbnailUrl!)
                      : Container(
                          color: ShiromedaColors.surfaceAlt,
                          child: const Icon(Icons.checkroom_outlined, size: 22),
                        ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      product.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13.5,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      Formatters.etb(
                        product.price,
                        isRent: isRent,
                        rentPeriod: product.rentPeriod,
                      ),
                      style: const TextStyle(
                        color: ShiromedaColors.deepGreen,
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isRent
                      ? ShiromedaColors.deepGreen
                      : ShiromedaColors.ethiopianGold,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  isRent ? 'Rent' : 'Buy',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.isMine,
    required this.onLongPress,
    this.onRetry,
  });

  final ChatMessageModel message;
  final bool isMine;
  final VoidCallback onLongPress;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final bgColor = isMine ? ShiromedaColors.deepGreen : Colors.white;
    final fgColor = isMine ? Colors.white : ShiromedaColors.primaryText;
    final subColor = isMine
        ? Colors.white.withValues(alpha: 0.78)
        : ShiromedaColors.secondaryText;

    return Align(
      alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: onLongPress,
        child: Container(
          constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.78,
          ),
          margin: const EdgeInsets.only(bottom: 8),
          padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 10),
          decoration: BoxDecoration(
            color: bgColor,
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(16),
              topRight: const Radius.circular(16),
              bottomLeft: Radius.circular(isMine ? 16 : 4),
              bottomRight: Radius.circular(isMine ? 4 : 16),
            ),
            border: isMine
                ? null
                : Border.all(color: ShiromedaColors.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (message.replyTo != null)
                Container(
                  margin: const EdgeInsets.only(bottom: 6),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                  decoration: BoxDecoration(
                    color: isMine
                        ? Colors.white.withValues(alpha: 0.14)
                        : ShiromedaColors.surfaceAlt,
                    borderRadius: BorderRadius.circular(8),
                    border: const Border(
                      left: BorderSide(
                        color: ShiromedaColors.ethiopianGold,
                        width: 3,
                      ),
                    ),
                  ),
                  child: Text(
                    message.replyTo!.messageText,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11.5, color: subColor),
                  ),
                ),

              if (message.attachments.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: message.attachments.map((att) {
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: SizedBox(
                          width: 140,
                          height: 140,
                          child: ShiromedaImage(source: att.fileUrl),
                        ),
                      );
                    }).toList(),
                  ),
                )
              else if (message.localAttachmentPaths.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: message.localAttachmentPaths.map((p) {
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(10),
                        child: Image.file(
                          File(p),
                          width: 120,
                          height: 120,
                          fit: BoxFit.cover,
                        ),
                      );
                    }).toList(),
                  ),
                ),

              if (message.messageText.isNotEmpty)
                Text(
                  message.messageText,
                  style: TextStyle(
                    fontSize: 14,
                    height: 1.38,
                    color: message.isDeleted ? subColor : fgColor,
                    fontStyle: message.isDeleted
                        ? FontStyle.italic
                        : FontStyle.normal,
                  ),
                ),

              const SizedBox(height: 4),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    Formatters.dateTimeShort(message.createdAt),
                    style: TextStyle(fontSize: 10.5, color: subColor),
                  ),
                  if (isMine) ...[
                    const SizedBox(width: 5),
                    if (message.hasFailed)
                      GestureDetector(
                        onTap: onRetry,
                        child: const Text(
                          'Failed · Tap to retry',
                          style: TextStyle(
                            fontSize: 10.5,
                            fontWeight: FontWeight.w700,
                            color: ShiromedaColors.ethiopianGoldSoft,
                          ),
                        ),
                      )
                    else
                      Icon(
                        message.isPending
                            ? Icons.access_time_rounded
                            : message.deliveryStatus == 'sent'
                                ? Icons.check_rounded
                                : Icons.done_all_rounded,
                        size: 14,
                        color: message.deliveryStatus == 'read'
                            ? ShiromedaColors.ethiopianGoldSoft
                            : subColor,
                      ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ChatComposer extends StatelessWidget {
  const _ChatComposer({
    required this.controller,
    required this.stagedImages,
    required this.replyTo,
    required this.onCancelReply,
    required this.onRemoveImage,
    required this.onPickImages,
    required this.onChanged,
    required this.onSend,
  });

  final TextEditingController controller;
  final List<File> stagedImages;
  final ChatMessageModel? replyTo;
  final VoidCallback onCancelReply;
  final ValueChanged<int> onRemoveImage;
  final VoidCallback onPickImages;
  final VoidCallback onChanged;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.white,
      padding: EdgeInsets.fromLTRB(
        10,
        8,
        10,
        8 + MediaQuery.of(context).padding.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (replyTo != null)
            Container(
              margin: const EdgeInsets.only(bottom: 6),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: ShiromedaColors.surfaceAlt,
                borderRadius: BorderRadius.circular(10),
                border: const Border(
                  left: BorderSide(
                    color: ShiromedaColors.ethiopianGold,
                    width: 3,
                  ),
                ),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Replying to: ${replyTo!.messageText}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12),
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close_rounded, size: 18),
                    onPressed: onCancelReply,
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ),
            ),

          if (stagedImages.isNotEmpty)
            SizedBox(
              height: 64,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: stagedImages.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (_, i) => Stack(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: Image.file(
                        stagedImages[i],
                        width: 60,
                        height: 60,
                        fit: BoxFit.cover,
                      ),
                    ),
                    Positioned(
                      right: 2,
                      top: 2,
                      child: GestureDetector(
                        onTap: () => onRemoveImage(i),
                        child: Container(
                          decoration: const BoxDecoration(
                            color: Colors.black54,
                            shape: BoxShape.circle,
                          ),
                          padding: const EdgeInsets.all(2),
                          child: const Icon(
                            Icons.close,
                            size: 14,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          Row(
            children: [
              IconButton(
                tooltip: 'Attach Images',
                onPressed: onPickImages,
                icon: const Icon(
                  Icons.photo_library_outlined,
                  color: ShiromedaColors.deepGreen,
                ),
              ),
              Expanded(
                child: TextField(
                  controller: controller,
                  minLines: 1,
                  maxLines: 4,
                  onChanged: (_) => onChanged(),
                  decoration: const InputDecoration(
                    hintText: 'Write a message...',
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              CircleAvatar(
                backgroundColor: ShiromedaColors.deepGreen,
                child: IconButton(
                  tooltip: 'Send Message',
                  onPressed: onSend,
                  icon: const Icon(
                    Icons.send_rounded,
                    color: Colors.white,
                    size: 19,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
