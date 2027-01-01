import 'dart:io';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/theme/shiromeda_palette.dart';
import '../../../core/utils/formatters.dart';
import '../../../core/utils/local_media_helper.dart';
import '../../../models/chat_models.dart';
import '../../../models/product_model.dart';
import '../../../providers/auth_provider.dart';
import '../../../providers/chat_provider.dart';
import '../../../widgets/shiromeda_image.dart';
import '../../../widgets/state_views.dart';
import '../widgets/chat_media_widgets.dart';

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
  final _searchCtrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  final _picker = ImagePicker();
  bool _showSearchBar = false;
  bool _isRecordingVoice = false;
  bool _showSavedReplies = false;
  ActiveConversationIdNotifier? _activeConvNotifier;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    if (widget.initialDraftMessage != null &&
        widget.initialDraftMessage!.trim().isNotEmpty) {
      _textCtrl.text = widget.initialDraftMessage!.trim();
    }
    Future.microtask(() {
      if (!mounted) return;
      _activeConvNotifier = ref.read(activeConversationIdProvider.notifier);
      _activeConvNotifier?.setActive(widget.conversationId);
    });
    _scrollCtrl.addListener(_onScroll);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    Future.microtask(() {
      _activeConvNotifier?.setActive(null);
    });
    _scrollCtrl.dispose();
    _textCtrl.dispose();
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    ref
        .read(chatThreadProvider(widget.conversationId).notifier)
        .setAppLifecycleState(state);
  }

  void _onScroll() {
    if (_scrollCtrl.position.pixels <= 60) {
      ref
          .read(chatThreadProvider(widget.conversationId).notifier)
          .loadOlderMessages();
    }
  }

  Future<void> _pickGalleryImages() async {
    final picked = await _picker.pickMultiImage(
      imageQuality: 85,
      maxWidth: 1600,
    );
    if (picked.isEmpty) return;
    await LocalMediaHelper.registerXFiles(picked);
    final files = picked.map((x) => File(x.path)).toList();
    await ref
        .read(chatThreadProvider(widget.conversationId).notifier)
        .sendTextOrImages(text: _textCtrl.text, imageFiles: files);
    _textCtrl.clear();
  }

  Future<void> _pickCameraPhoto() async {
    final picked = await _picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 85,
      maxWidth: 1600,
    );
    if (picked == null) return;
    await LocalMediaHelper.registerXFile(picked);
    await ref
        .read(chatThreadProvider(widget.conversationId).notifier)
        .sendTextOrImages(text: _textCtrl.text, imageFiles: [File(picked.path)]);
    _textCtrl.clear();
  }

  Future<void> _pickVideo() async {
    final picked = await _picker.pickVideo(
      source: ImageSource.gallery,
      maxDuration: const Duration(minutes: 3),
    );
    if (picked == null) return;
    await LocalMediaHelper.registerXFile(picked);
    await ref
        .read(chatThreadProvider(widget.conversationId).notifier)
        .sendAttachments(
          files: [File(picked.path)],
          messageType: 'video',
          caption: _textCtrl.text,
        );
    _textCtrl.clear();
  }

  Future<void> _pickDocument() async {
    final picked = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: const ['pdf', 'doc', 'docx', 'txt'],
    );
    if (picked == null) return;
    final xf = picked.xFile;
    await LocalMediaHelper.registerXFile(xf);
    final docKey =
        picked.path ?? xf.path;
    await ref
        .read(chatThreadProvider(widget.conversationId).notifier)
        .sendAttachments(
          files: [File(docKey)],
          messageType: 'file',
          caption: _textCtrl.text,
        );
    _textCtrl.clear();
  }

  void _openAttachmentMenu() {
    final palette = context.palette;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
          child: Wrap(
            spacing: 16,
            runSpacing: 16,
            alignment: WrapAlignment.spaceEvenly,
            children: [
              _AttachActionChip(
                icon: Icons.photo_library_outlined,
                label: 'Gallery',
                color: palette.primaryGreen,
                onTap: () {
                  Navigator.pop(ctx);
                  _pickGalleryImages();
                },
              ),
              _AttachActionChip(
                icon: Icons.camera_alt_outlined,
                label: 'Camera',
                color: ShiromedaColors.ethiopianGold,
                onTap: () {
                  Navigator.pop(ctx);
                  _pickCameraPhoto();
                },
              ),
              _AttachActionChip(
                icon: Icons.videocam_outlined,
                label: 'Video',
                color: palette.info,
                onTap: () {
                  Navigator.pop(ctx);
                  _pickVideo();
                },
              ),
              _AttachActionChip(
                icon: Icons.description_outlined,
                label: 'Document',
                color: palette.success,
                onTap: () {
                  Navigator.pop(ctx);
                  _pickDocument();
                },
              ),
              _AttachActionChip(
                icon: Icons.mic_none_rounded,
                label: 'Voice',
                color: palette.error,
                onTap: () {
                  Navigator.pop(ctx);
                  setState(() => _isRecordingVoice = true);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _send() async {
    final notifier = ref.read(chatThreadProvider(widget.conversationId).notifier);
    final state = ref.read(chatThreadProvider(widget.conversationId));
    final text = _textCtrl.text.trim();
    if (text.isEmpty) return;
    _textCtrl.clear();
    setState(() {});

    if (state.editingMessage != null) {
      await notifier.submitEditMessage(text);
    } else {
      await notifier.sendTextOrImages(text: text);
    }

    if (_scrollCtrl.hasClients) {
      Future.delayed(const Duration(milliseconds: 120), () {
        if (_scrollCtrl.hasClients) {
          _scrollCtrl.animateTo(
            _scrollCtrl.position.maxScrollExtent,
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOut,
          );
        }
      });
    }
  }

  Future<void> _showForwardDialog(ChatMessageModel msg) async {
    final inbox = ref.read(inboxProvider).conversations;
    final candidates =
        inbox.where((c) => c.id != widget.conversationId).toList();
    if (candidates.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('No other conversations available to forward to.'),
        ),
      );
      return;
    }
    final selected = await showDialog<ConversationModel>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Forward Message To'),
        content: SizedBox(
          width: double.maxFinite,
          height: 300,
          child: ListView.builder(
            itemCount: candidates.length,
            itemBuilder: (_, idx) {
              final conv = candidates[idx];
              return ListTile(
                title: Text(conv.otherParticipant.fullName),
                subtitle: conv.product != null
                    ? Text(conv.product!.title, maxLines: 1)
                    : null,
                onTap: () => Navigator.pop(ctx, conv),
              );
            },
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
        ],
      ),
    );
    if (selected != null && mounted) {
      await ref
          .read(chatThreadProvider(widget.conversationId).notifier)
          .forwardMessageTo(
            messageId: msg.id,
            targetConversationId: selected.id,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Forwarded to ${selected.otherParticipant.fullName}'),
          ),
        );
      }
    }
  }

  Future<void> _showReportDialog({String? messageId}) async {
    String reason = 'Spam or scam';
    final detailsCtrl = TextEditingController();
    final submitted = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) => AlertDialog(
          title: const Text('Report Conversation'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              DropdownButtonFormField<String>(
                initialValue: reason,
                items: const [
                  DropdownMenuItem(
                    value: 'Spam or scam',
                    child: Text('Spam or scam'),
                  ),
                  DropdownMenuItem(
                    value: 'Harassment or abuse',
                    child: Text('Harassment or abuse'),
                  ),
                  DropdownMenuItem(
                    value: 'Misleading listing',
                    child: Text('Misleading product information'),
                  ),
                  DropdownMenuItem(
                    value: 'Unsafe payment request',
                    child: Text('Outside-platform payment scam'),
                  ),
                ],
                onChanged: (v) => setLocal(() => reason = v ?? reason),
                decoration: const InputDecoration(labelText: 'Reason'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: detailsCtrl,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Additional details (optional)',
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
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Submit Report'),
            ),
          ],
        ),
      ),
    );
    if (submitted == true && mounted) {
      await ref.read(chatThreadProvider(widget.conversationId).notifier).report(
            messageId: messageId,
            reason: reason,
            details: detailsCtrl.text,
          );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Report submitted to Shiromeda Safety Team.'),
          ),
        );
      }
    }
  }

  void _showMessageActions(ChatMessageModel msg, bool isMe) {
    final notifier = ref.read(chatThreadProvider(widget.conversationId).notifier);
    final age = DateTime.now().difference(msg.createdAt);
    final canEdit =
        isMe && !msg.isDeleted && msg.messageType == 'text' && age.inMinutes < 15;
    final canDeleteEveryone = isMe && !msg.isDeleted && age.inMinutes < 30;
    const quickEmojis = ['👍', '❤️', '😂', '🙏', '🔥'];

    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (!msg.isDeleted)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: quickEmojis
                      .map(
                        (e) => InkWell(
                          borderRadius: BorderRadius.circular(24),
                          onTap: () {
                            Navigator.pop(ctx);
                            notifier.toggleReaction(msg.id, e);
                          },
                          child: Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: context.palette.secondaryBackground,
                              shape: BoxShape.circle,
                            ),
                            child: Text(e, style: const TextStyle(fontSize: 22)),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
            const Divider(height: 1),
            ListTile(
              leading: const Icon(Icons.reply_rounded),
              title: const Text('Reply'),
              onTap: () {
                Navigator.pop(ctx);
                notifier.setReplyTo(msg);
              },
            ),
            if (msg.messageText.isNotEmpty && !msg.isDeleted)
              ListTile(
                leading: const Icon(Icons.copy_rounded),
                title: const Text('Copy text'),
                onTap: () {
                  Clipboard.setData(ClipboardData(text: msg.messageText));
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Message copied')),
                  );
                },
              ),
            if (canEdit)
              ListTile(
                leading: const Icon(Icons.edit_outlined),
                title: const Text('Edit message'),
                onTap: () {
                  Navigator.pop(ctx);
                  _textCtrl.text = msg.messageText;
                  notifier.startEditing(msg);
                  setState(() {});
                },
              ),
            if (!msg.isDeleted)
              ListTile(
                leading: Icon(
                  msg.isPinned ? Icons.push_pin_outlined : Icons.push_pin_rounded,
                ),
                title: Text(msg.isPinned ? 'Unpin message' : 'Pin message'),
                onTap: () {
                  Navigator.pop(ctx);
                  notifier.togglePinMessage(msg);
                },
              ),
            if (!msg.isDeleted)
              ListTile(
                leading: const Icon(Icons.forward_rounded),
                title: const Text('Forward'),
                onTap: () {
                  Navigator.pop(ctx);
                  _showForwardDialog(msg);
                },
              ),
            ListTile(
              leading: const Icon(Icons.delete_outline_rounded),
              title: const Text('Delete for me'),
              onTap: () {
                Navigator.pop(ctx);
                notifier.deleteMessage(msg.id, scope: 'me');
              },
            ),
            if (canDeleteEveryone)
              ListTile(
                leading: Icon(
                  Icons.delete_forever_rounded,
                  color: context.palette.error,
                ),
                title: Text(
                  'Delete for everyone',
                  style: TextStyle(color: context.palette.error),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  notifier.deleteMessage(msg.id, scope: 'everyone');
                },
              ),
            if (!isMe && !msg.isDeleted)
              ListTile(
                leading: Icon(
                  Icons.flag_outlined,
                  color: context.palette.error,
                ),
                title: Text(
                  'Report message',
                  style: TextStyle(color: context.palette.error),
                ),
                onTap: () {
                  Navigator.pop(ctx);
                  _showReportDialog(messageId: msg.id);
                },
              ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(chatThreadProvider(widget.conversationId));
    final currentUserId = ref.watch(authProvider).user?.id ?? '';
    final palette = context.palette;
    final conv = state.conversation;
    final other = conv?.otherParticipant;
    final displayMessages = state.displayMessages;
    final pinned = state.pinnedMessages;

    return Scaffold(
      backgroundColor: palette.background,
      appBar: AppBar(
        titleSpacing: 0,
        title: _showSearchBar
            ? TextField(
                controller: _searchCtrl,
                autofocus: true,
                decoration: const InputDecoration(
                  hintText: 'Search in conversation...',
                  border: InputBorder.none,
                  filled: false,
                ),
                onSubmitted: ref
                    .read(chatThreadProvider(widget.conversationId).notifier)
                    .searchMessages,
                onChanged: (v) {
                  if (v.isEmpty) {
                    ref
                        .read(chatThreadProvider(widget.conversationId).notifier)
                        .clearSearch();
                  }
                },
              )
            : (other == null
                ? const Text('Chat')
                : Row(
                    children: [
                      Stack(
                        children: [
                          CircleAvatar(
                            radius: 18,
                            backgroundColor: palette.secondaryBackground,
                            child: other.avatarUrl != null
                                ? ClipOval(
                                    child: ShiromedaImage(source: other.avatarUrl),
                                  )
                                : Text(
                                    other.fullName.isNotEmpty
                                        ? other.fullName[0].toUpperCase()
                                        : 'U',
                                    style: TextStyle(
                                      color: palette.primaryGreen,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                          ),
                          if (other.isOnline)
                            Positioned(
                              right: 0,
                              bottom: 0,
                              child: Container(
                                width: 10,
                                height: 10,
                                decoration: BoxDecoration(
                                  color: palette.success,
                                  shape: BoxShape.circle,
                                  border: Border.all(
                                    color: palette.background,
                                    width: 1.5,
                                  ),
                                ),
                              ),
                            ),
                        ],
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
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w700,
                                      color: palette.primaryText,
                                    ),
                                  ),
                                ),
                                if (other.isVerified) ...[
                                  const SizedBox(width: 4),
                                  Icon(
                                    Icons.verified_rounded,
                                    size: 14,
                                    color: palette.primaryGreen,
                                  ),
                                ],
                              ],
                            ),
                            Text(
                              state.otherTyping
                                  ? 'Typing...'
                                  : (other.isOnline
                                      ? 'Online'
                                      : (other.lastSeenAt != null
                                          ? 'Last seen ${_formatLastSeen(other.lastSeenAt!)}'
                                          : 'Shiromeda member')),
                              style: TextStyle(
                                fontSize: 11.5,
                                color: state.otherTyping
                                    ? palette.primaryGreen
                                    : palette.secondaryText,
                                fontWeight: state.otherTyping
                                    ? FontWeight.w600
                                    : FontWeight.w400,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  )),
        actions: [
          IconButton(
            tooltip: _showSearchBar ? 'Close search' : 'Search messages',
            icon: Icon(_showSearchBar ? Icons.close_rounded : Icons.search_rounded),
            onPressed: () {
              setState(() => _showSearchBar = !_showSearchBar);
              if (!_showSearchBar) {
                _searchCtrl.clear();
                ref
                    .read(chatThreadProvider(widget.conversationId).notifier)
                    .clearSearch();
              }
            },
          ),
          if (conv != null)
            PopupMenuButton<String>(
              onSelected: (action) {
                final notifier = ref
                    .read(chatThreadProvider(widget.conversationId).notifier);
                if (action == 'pin') notifier.togglePinConversation();
                if (action == 'mute') notifier.toggleMute();
                if (action == 'archive') notifier.toggleArchive();
                if (action == 'block') notifier.toggleBlock();
                if (action == 'report') _showReportDialog();
                if (action == 'replies') context.push('/messages/saved-replies');
                if (action == 'settings') context.push('/messages/settings');
              },
              itemBuilder: (_) => [
                PopupMenuItem(
                  value: 'pin',
                  child: Text(conv.isPinned ? 'Unpin chat' : 'Pin chat'),
                ),
                PopupMenuItem(
                  value: 'mute',
                  child: Text(conv.muted ? 'Unmute notifications' : 'Mute notifications'),
                ),
                PopupMenuItem(
                  value: 'archive',
                  child: Text(conv.archived ? 'Unarchive' : 'Archive chat'),
                ),
                PopupMenuItem(
                  value: 'replies',
                  child: const Text('Saved Quick Replies'),
                ),
                PopupMenuItem(
                  value: 'settings',
                  child: const Text('Chat & Privacy Settings'),
                ),
                PopupMenuItem(
                  value: 'block',
                  child: Text(conv.blockedByMe ? 'Unblock user' : 'Block user'),
                ),
                const PopupMenuItem(
                  value: 'report',
                  child: Text('Report user'),
                ),
              ],
            ),
        ],
      ),
      body: Column(
        children: [
          if (conv?.product != null) _ProductContextBanner(product: conv!.product!),
          if (pinned.isNotEmpty)
            _PinnedMessageBanner(
              message: pinned.last,
              onUnpin: () => ref
                  .read(chatThreadProvider(widget.conversationId).notifier)
                  .togglePinMessage(pinned.last),
            ),
          if (state.searchQuery.isNotEmpty)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
              color: palette.secondaryBackground,
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      'Search results for "${state.searchQuery}" (${displayMessages.length})',
                      style: TextStyle(
                        color: palette.secondaryText,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      _searchCtrl.clear();
                      setState(() => _showSearchBar = false);
                      ref
                          .read(chatThreadProvider(widget.conversationId).notifier)
                          .clearSearch();
                    },
                    child: const Text('Clear'),
                  ),
                ],
              ),
            ),
          Expanded(
            child: state.isLoading && displayMessages.isEmpty
                ? const Center(child: CircularProgressIndicator())
                : state.error != null && displayMessages.isEmpty
                    ? ErrorStateView(
                        message: state.error!,
                        onRetry: () => ref
                            .read(chatThreadProvider(widget.conversationId).notifier)
                            .loadInitial(),
                      )
                    : ListView.builder(
                        controller: _scrollCtrl,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                        itemCount: displayMessages.length +
                            (state.isLoadingMore ? 1 : 0),
                        itemBuilder: (context, idx) {
                          if (state.isLoadingMore && idx == 0) {
                            return const Padding(
                              padding: EdgeInsets.all(8),
                              child: Center(
                                child: CircularProgressIndicator(strokeWidth: 2),
                              ),
                            );
                          }
                          final msgIdx = state.isLoadingMore ? idx - 1 : idx;
                          final msg = displayMessages[msgIdx];
                          final prev =
                              msgIdx > 0 ? displayMessages[msgIdx - 1] : null;
                          final showDateHeader = prev == null ||
                              prev.createdAt.day != msg.createdAt.day ||
                              prev.createdAt.month != msg.createdAt.month ||
                              prev.createdAt.year != msg.createdAt.year;

                          final isMe = msg.senderId == currentUserId;
                          final isReadByOther = isMe &&
                              (msg.deliveryStatus == 'read' ||
                                  (state.otherLastReadAt != null &&
                                      !msg.createdAt.isAfter(state.otherLastReadAt!)));

                          return Column(
                            children: [
                              if (showDateHeader)
                                Padding(
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: palette.secondaryBackground,
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: Text(
                                      _dateSeparator(msg.createdAt),
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: palette.secondaryText,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ),
                              _MessageBubble(
                                message: msg,
                                isMe: isMe,
                                isReadByOther: isReadByOther,
                                onLongPress: () => _showMessageActions(msg, isMe),
                                onTapRetry: msg.hasFailed
                                    ? () => ref
                                        .read(
                                          chatThreadProvider(widget.conversationId)
                                              .notifier,
                                        )
                                        .retryFailedMessage(msg)
                                    : null,
                                onTapReaction: (emoji) => ref
                                    .read(
                                      chatThreadProvider(widget.conversationId)
                                          .notifier,
                                    )
                                    .toggleReaction(msg.id, emoji),
                              ),
                            ],
                          );
                        },
                      ),
          ),
          if (state.uploadProgress != null)
            LinearProgressIndicator(
              value: state.uploadProgress,
              minHeight: 3,
              backgroundColor: palette.secondaryBackground,
              color: palette.primaryGreen,
            ),
          if (_showSavedReplies && conv?.blocked != true) _buildSavedRepliesStrip(),
          if (conv?.blocked == true)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              color: palette.errorSoft,
              child: Text(
                conv!.blockedByMe
                    ? 'You blocked this user. Unblock from the menu to resume chatting.'
                    : 'You can no longer send messages in this conversation.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: palette.error,
                  fontWeight: FontWeight.w600,
                  fontSize: 12.5,
                ),
              ),
            )
          else
            _ChatComposer(
              controller: _textCtrl,
              replyTo: state.replyTo,
              editingMessage: state.editingMessage,
              isRecordingVoice: _isRecordingVoice,
              showSavedReplies: _showSavedReplies,
              onToggleSavedReplies: () =>
                  setState(() => _showSavedReplies = !_showSavedReplies),
              onCancelReplyOrEdit: () {
                final notifier = ref
                    .read(chatThreadProvider(widget.conversationId).notifier);
                if (state.editingMessage != null) {
                  _textCtrl.clear();
                  notifier.startEditing(null);
                } else {
                  notifier.setReplyTo(null);
                }
              },
              onChanged: (_) {
                setState(() {});
                if (state.editingMessage == null) {
                  ref
                      .read(chatThreadProvider(widget.conversationId).notifier)
                      .notifyTyping();
                }
              },
              onOpenAttachments: _openAttachmentMenu,
              onStartVoice: () => setState(() => _isRecordingVoice = true),
              onCancelVoice: () => setState(() => _isRecordingVoice = false),
              onSendVoice: (file, secs) async {
                setState(() => _isRecordingVoice = false);
                await ref
                    .read(chatThreadProvider(widget.conversationId).notifier)
                    .sendAttachments(
                      files: [file],
                      messageType: 'voice',
                      durationSeconds: secs,
                    );
              },
              onSend: _send,
            ),
        ],
      ),
    );
  }

  Widget _buildSavedRepliesStrip() {
    final palette = context.palette;
    final replies = ref.watch(savedRepliesProvider).value ?? const [];

    return Container(
      height: 46,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: palette.secondaryBackground,
        border: Border(top: BorderSide(color: palette.divider)),
      ),
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: replies.length + 1,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (context, idx) {
          if (idx == replies.length) {
            return ActionChip(
              avatar: Icon(Icons.edit_note_rounded, size: 16, color: palette.primaryGreen),
              label: const Text('Manage'),
              onPressed: () => context.push('/messages/saved-replies'),
            );
          }
          final item = replies[idx];
          return ActionChip(
            backgroundColor: palette.cardBackground,
            side: BorderSide(color: palette.border),
            label: Text(
              item.title,
              style: TextStyle(
                color: palette.primaryText,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
            onPressed: () {
              _textCtrl.text = item.content;
              setState(() => _showSavedReplies = false);
            },
          );
        },
      ),
    );
  }

  String _formatLastSeen(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${dt.month}/${dt.day}';
  }

  String _dateSeparator(DateTime dt) {
    final now = DateTime.now();
    if (dt.year == now.year && dt.month == now.month && dt.day == now.day) {
      return 'Today';
    }
    final yesterday = now.subtract(const Duration(days: 1));
    if (dt.year == yesterday.year &&
        dt.month == yesterday.month &&
        dt.day == yesterday.day) {
      return 'Yesterday';
    }
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  }
}

class _AttachActionChip extends StatelessWidget {
  const _AttachActionChip({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: onTap,
      child: SizedBox(
        width: 72,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 50,
              height: 50,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(icon, color: color, size: 24),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              style: TextStyle(
                color: context.palette.primaryText,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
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
    final palette = context.palette;
    final isRent = product.listingType == ListingType.rent;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: palette.cardBackground,
        border: Border(
          top: BorderSide(color: palette.divider),
          bottom: BorderSide(color: palette.divider),
        ),
      ),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: SizedBox(
              width: 48,
              height: 48,
              child: ShiromedaImage(source: product.thumbnailUrl),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: isRent
                            ? ShiromedaColors.deepGreen
                            : ShiromedaColors.ethiopianGold,
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        isRent ? 'RENT' : 'BUY',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 9.5,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: product.isAvailable
                            ? palette.successSoft
                            : palette.errorSoft,
                        borderRadius: BorderRadius.circular(5),
                      ),
                      child: Text(
                        product.availabilityLabel,
                        style: TextStyle(
                          color: product.isAvailable
                              ? palette.success
                              : palette.error,
                          fontSize: 9.5,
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
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: palette.primaryText,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  Formatters.etb(
                    product.price,
                    isRent: isRent,
                    rentPeriod: product.rentPeriod,
                  ),
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: palette.primaryGreen,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: () => context.push('/product/${product.id}'),
            child: const Text('View Product'),
          ),
        ],
      ),
    );
  }
}

class _PinnedMessageBanner extends StatelessWidget {
  const _PinnedMessageBanner({
    required this.message,
    required this.onUnpin,
  });

  final ChatMessageModel message;
  final VoidCallback onUnpin;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
      decoration: BoxDecoration(
        color: palette.greenSoft.withValues(alpha: 0.45),
        border: Border(bottom: BorderSide(color: palette.divider)),
      ),
      child: Row(
        children: [
          Icon(Icons.push_pin_rounded, size: 15, color: palette.primaryGreen),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message.messageText.isNotEmpty
                  ? message.messageText
                  : 'Pinned attachment',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: palette.primaryText,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          InkWell(
            onTap: onUnpin,
            child: Icon(Icons.close_rounded, size: 16, color: palette.mutedText),
          ),
        ],
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  const _MessageBubble({
    required this.message,
    required this.isMe,
    required this.isReadByOther,
    required this.onLongPress,
    this.onTapRetry,
    required this.onTapReaction,
  });

  final ChatMessageModel message;
  final bool isMe;
  final bool isReadByOther;
  final VoidCallback onLongPress;
  final VoidCallback? onTapRetry;
  final void Function(String emoji) onTapReaction;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final bubbleColor =
        isMe ? palette.primaryAction : palette.elevatedSurface;
    final textColor = isMe ? Colors.white : palette.primaryText;

    final imageUrls = [
      ...message.attachments.where((a) => a.isImage).map((a) => a.fileUrl),
      if (message.attachments.isEmpty &&
          (message.messageType == 'image' || message.messageType == 'multi_image'))
        ...message.localAttachmentPaths,
    ];
    final videoAttachments = message.attachments.where((a) => a.isVideo).toList();
    final voiceAttachments = message.attachments.where((a) => a.isVoice).toList();
    final docAttachments = message.attachments.where((a) => a.isDocument).toList();

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: GestureDetector(
        onLongPress: onLongPress,
        child: Column(
          crossAxisAlignment:
              isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start,
          children: [
            Container(
              margin: const EdgeInsets.symmetric(vertical: 3),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
              constraints: BoxConstraints(
                maxWidth: MediaQuery.of(context).size.width * 0.78,
              ),
              decoration: BoxDecoration(
                color: bubbleColor,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomLeft: Radius.circular(isMe ? 16 : 4),
                  bottomRight: Radius.circular(isMe ? 4 : 16),
                ),
                border: isMe ? null : Border.all(color: palette.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (message.isForwarded && !message.isDeleted)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 4),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.forward_rounded,
                            size: 13,
                            color: isMe ? Colors.white70 : palette.mutedText,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            'Forwarded',
                            style: TextStyle(
                              fontSize: 11,
                              fontStyle: FontStyle.italic,
                              color: isMe ? Colors.white70 : palette.mutedText,
                            ),
                          ),
                        ],
                      ),
                    ),
                  if (message.replyTo != null && !message.isDeleted)
                    Container(
                      margin: const EdgeInsets.only(bottom: 6),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: isMe
                            ? Colors.white.withValues(alpha: 0.14)
                            : palette.secondaryBackground,
                        borderRadius: BorderRadius.circular(8),
                        border: Border(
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
                        style: TextStyle(
                          fontSize: 12,
                          color: isMe ? Colors.white70 : palette.secondaryText,
                        ),
                      ),
                    ),
                  if (!message.isDeleted && imageUrls.isNotEmpty) ...[
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        for (int i = 0; i < imageUrls.length; i++)
                          GestureDetector(
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => ChatImageViewerPage(
                                  urls: imageUrls,
                                  initialIndex: i,
                                ),
                              ),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(10),
                              child: SizedBox(
                                width: imageUrls.length == 1 ? 210 : 98,
                                height: imageUrls.length == 1 ? 185 : 98,
                                child: LocalMediaHelper.existsSync(imageUrls[i])
                                    ? LocalMediaHelper.imagePreview(
                                        imageUrls[i],
                                        fit: BoxFit.cover,
                                      )
                                    : CachedNetworkImage(
                                        imageUrl:
                                            resolveChatMediaUrl(imageUrls[i]),
                                        fit: BoxFit.cover,
                                      ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    if (message.messageText.isNotEmpty)
                      const SizedBox(height: 6),
                  ],
                  if (!message.isDeleted &&
                      (videoAttachments.isNotEmpty ||
                          (message.messageType == 'video' &&
                              message.localAttachmentPaths.isNotEmpty))) ...[
                    ChatVideoThumbnailCard(
                      attachment:
                          videoAttachments.isNotEmpty ? videoAttachments.first : null,
                      localPath: videoAttachments.isEmpty &&
                              message.localAttachmentPaths.isNotEmpty
                          ? message.localAttachmentPaths.first
                          : null,
                      isMe: isMe,
                    ),
                    if (message.messageText.isNotEmpty)
                      const SizedBox(height: 6),
                  ],
                  if (!message.isDeleted &&
                      (voiceAttachments.isNotEmpty ||
                          (message.messageType == 'voice' &&
                              message.localAttachmentPaths.isNotEmpty))) ...[
                    ChatVoiceMessageTile(
                      fileUrl: voiceAttachments.isNotEmpty
                          ? voiceAttachments.first.fileUrl
                          : message.localAttachmentPaths.first,
                      durationSeconds: voiceAttachments.isNotEmpty
                          ? voiceAttachments.first.durationSeconds
                          : null,
                      isLocalFile: voiceAttachments.isEmpty,
                      isMe: isMe,
                    ),
                    if (message.messageText.isNotEmpty)
                      const SizedBox(height: 6),
                  ],
                  if (!message.isDeleted && docAttachments.isNotEmpty) ...[
                    for (final doc in docAttachments)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 6),
                        child: ChatDocumentTile(attachment: doc, isMe: isMe),
                      ),
                  ],
                  if (message.messageText.isNotEmpty)
                    Text(
                      message.messageText,
                      style: TextStyle(
                        fontSize: 14.5,
                        color: textColor,
                        fontStyle: message.isDeleted
                            ? FontStyle.italic
                            : FontStyle.normal,
                      ),
                    ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (message.isPinned) ...[
                        Icon(
                          Icons.push_pin_rounded,
                          size: 11,
                          color: isMe ? Colors.white70 : palette.mutedText,
                        ),
                        const SizedBox(width: 4),
                      ],
                      if (message.isEdited && !message.isDeleted) ...[
                        Text(
                          'edited',
                          style: TextStyle(
                            fontSize: 10,
                            color: isMe ? Colors.white70 : palette.mutedText,
                          ),
                        ),
                        const SizedBox(width: 4),
                      ],
                      Text(
                        '${message.createdAt.hour.toString().padLeft(2, '0')}:${message.createdAt.minute.toString().padLeft(2, '0')}',
                        style: TextStyle(
                          fontSize: 10.5,
                          color: isMe ? Colors.white70 : palette.mutedText,
                        ),
                      ),
                      if (isMe) ...[
                        const SizedBox(width: 4),
                        if (message.hasFailed)
                          GestureDetector(
                            onTap: onTapRetry,
                            child: Row(
                              children: [
                                Icon(
                                  Icons.error_outline,
                                  size: 14,
                                  color: Colors.amber.shade200,
                                ),
                                const SizedBox(width: 2),
                                const Text(
                                  'Retry',
                                  style: TextStyle(
                                    fontSize: 10.5,
                                    color: Colors.white,
                                    decoration: TextDecoration.underline,
                                  ),
                                ),
                              ],
                            ),
                          )
                        else if (message.isPending)
                          const Icon(
                            Icons.access_time_rounded,
                            size: 13,
                            color: Colors.white70,
                          )
                        else
                          Icon(
                            isReadByOther ||
                                    message.deliveryStatus == 'delivered' ||
                                    message.deliveryStatus == 'read'
                                ? Icons.done_all_rounded
                                : Icons.done_rounded,
                            size: 14,
                            color: isReadByOther
                                ? ShiromedaColors.ethiopianGold
                                : Colors.white70,
                          ),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            if (message.reactions.isNotEmpty && !message.isDeleted)
              Padding(
                padding: const EdgeInsets.only(bottom: 4, top: 1),
                child: Wrap(
                  spacing: 4,
                  children: message.reactions
                      .map(
                        (r) => InkWell(
                          onTap: () => onTapReaction(r.reaction),
                          borderRadius: BorderRadius.circular(12),
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: r.reactedByMe
                                  ? palette.greenSoft
                                  : palette.cardBackground,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: r.reactedByMe
                                    ? palette.primaryGreen
                                    : palette.border,
                              ),
                            ),
                            child: Text(
                              '${r.reaction} ${r.count}',
                              style: TextStyle(
                                fontSize: 11.5,
                                color: palette.primaryText,
                                fontWeight: r.reactedByMe
                                    ? FontWeight.w700
                                    : FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _ChatComposer extends StatelessWidget {
  const _ChatComposer({
    required this.controller,
    required this.replyTo,
    required this.editingMessage,
    required this.isRecordingVoice,
    required this.showSavedReplies,
    required this.onToggleSavedReplies,
    required this.onCancelReplyOrEdit,
    required this.onChanged,
    required this.onOpenAttachments,
    required this.onStartVoice,
    required this.onCancelVoice,
    required this.onSendVoice,
    required this.onSend,
  });

  final TextEditingController controller;
  final ChatMessageModel? replyTo;
  final ChatMessageModel? editingMessage;
  final bool isRecordingVoice;
  final bool showSavedReplies;
  final VoidCallback onToggleSavedReplies;
  final VoidCallback onCancelReplyOrEdit;
  final ValueChanged<String> onChanged;
  final VoidCallback onOpenAttachments;
  final VoidCallback onStartVoice;
  final VoidCallback onCancelVoice;
  final Future<void> Function(File file, int secs) onSendVoice;
  final VoidCallback onSend;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final hasText = controller.text.trim().isNotEmpty;

    return SafeArea(
      top: false,
      child: Container(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
        decoration: BoxDecoration(
          color: palette.cardBackground,
          border: Border(top: BorderSide(color: palette.divider)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (editingMessage != null)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: palette.secondaryBackground,
                  borderRadius: BorderRadius.circular(10),
                  border: Border(
                    left: BorderSide(
                      color: ShiromedaColors.ethiopianGold,
                      width: 3,
                    ),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.edit_outlined,
                      size: 16,
                      color: palette.primaryGreen,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Editing: ${editingMessage!.messageText}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 12.5,
                          color: palette.secondaryText,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: onCancelReplyOrEdit,
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              )
            else if (replyTo != null)
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: palette.secondaryBackground,
                  borderRadius: BorderRadius.circular(10),
                  border: Border(
                    left: BorderSide(
                      color: palette.primaryGreen,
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
                        style: TextStyle(
                          fontSize: 12.5,
                          color: palette.secondaryText,
                        ),
                      ),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close_rounded, size: 18),
                      onPressed: onCancelReplyOrEdit,
                      visualDensity: VisualDensity.compact,
                    ),
                  ],
                ),
              ),
            if (isRecordingVoice)
              VoiceRecorderBar(
                onCancel: onCancelVoice,
                onSendRecording: onSendVoice,
              )
            else
              Row(
                children: [
                  IconButton(
                    tooltip: 'Attach media or document',
                    onPressed: onOpenAttachments,
                    icon: Icon(
                      Icons.add_circle_outline_rounded,
                      color: palette.primaryGreen,
                    ),
                  ),
                  IconButton(
                    tooltip: 'Quick Saved Replies',
                    onPressed: onToggleSavedReplies,
                    icon: Icon(
                      Icons.flash_on_rounded,
                      color: showSavedReplies
                          ? ShiromedaColors.ethiopianGold
                          : palette.secondaryText,
                    ),
                  ),
                  Expanded(
                    child: TextField(
                      controller: controller,
                      minLines: 1,
                      maxLines: 4,
                      textCapitalization: TextCapitalization.sentences,
                      onChanged: onChanged,
                      decoration: InputDecoration(
                        hintText: editingMessage != null
                            ? 'Update your message...'
                            : 'Write a message...',
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (!hasText && editingMessage == null)
                    IconButton.filled(
                      tooltip: 'Record voice message',
                      style: IconButton.styleFrom(
                        backgroundColor: palette.secondaryBackground,
                        foregroundColor: palette.primaryGreen,
                      ),
                      onPressed: onStartVoice,
                      icon: const Icon(Icons.mic_rounded),
                    )
                  else
                    IconButton.filled(
                      style: IconButton.styleFrom(
                        backgroundColor: palette.primaryAction,
                        foregroundColor: Colors.white,
                      ),
                      onPressed: onSend,
                      icon: Icon(
                        editingMessage != null
                            ? Icons.check_rounded
                            : Icons.send_rounded,
                      ),
                    ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
