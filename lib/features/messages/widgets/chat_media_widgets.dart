import 'dart:async';
import 'dart:io';
import 'package:audioplayers/audioplayers.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:record/record.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:video_player/video_player.dart';
import '../../../config/api_config.dart';
import '../../../core/theme/shiromeda_palette.dart';
import '../../../core/utils/local_media_helper.dart';
import '../../../models/chat_models.dart';

String resolveChatMediaUrl(String raw) {
  final trimmed = raw.trim();
  if (trimmed.isEmpty) return '';
  if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
    return trimmed;
  }
  final base = ApiConfig.baseUrl.replaceAll(RegExp(r'/+$'), '');
  final path = trimmed.startsWith('/') ? trimmed : '/$trimmed';
  return '$base$path';
}

String formatChatDuration(int seconds) {
  final s = seconds.clamp(0, 3599);
  final mins = (s ~/ 60).toString();
  final secs = (s % 60).toString().padLeft(2, '0');
  return '$mins:$secs';
}

String formatFileSize(int bytes) {
  if (bytes <= 0) return 'Document';
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(0)} KB';
  return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
}

/// Full-screen swipeable & pinch-zoomable chat image gallery viewer.
class ChatImageViewerPage extends StatefulWidget {
  const ChatImageViewerPage({
    super.key,
    required this.urls,
    this.initialIndex = 0,
  });

  final List<String> urls;
  final int initialIndex;

  @override
  State<ChatImageViewerPage> createState() => _ChatImageViewerPageState();
}

class _ChatImageViewerPageState extends State<ChatImageViewerPage> {
  late final PageController _controller;
  late int _index;

  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex.clamp(0, (widget.urls.length - 1).clamp(0, 999));
    _controller = PageController(initialPage: _index);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: Text(
          widget.urls.length > 1
              ? '${_index + 1} / ${widget.urls.length}'
              : 'Photo',
          style: const TextStyle(color: Colors.white),
        ),
      ),
      body: PageView.builder(
        controller: _controller,
        itemCount: widget.urls.length,
        onPageChanged: (i) => setState(() => _index = i),
        itemBuilder: (context, idx) {
          final src = widget.urls[idx];
          final resolved = resolveChatMediaUrl(src);
          return Center(
            child: InteractiveViewer(
              minScale: 0.8,
              maxScale: 4.0,
              child: LocalMediaHelper.existsSync(src)
                  ? LocalMediaHelper.imagePreview(src, fit: BoxFit.contain)
                  : CachedNetworkImage(
                      imageUrl: resolved,
                      fit: BoxFit.contain,
                      placeholder: (_, _) => const CircularProgressIndicator(
                        color: Colors.white,
                      ),
                      errorWidget: (_, _, _) => const Icon(
                        Icons.broken_image_outlined,
                        color: Colors.white70,
                        size: 56,
                      ),
                    ),
            ),
          );
        },
      ),
    );
  }
}

/// Full-screen video player for chat video attachments.
class ChatVideoPlayerPage extends StatefulWidget {
  const ChatVideoPlayerPage({
    super.key,
    required this.url,
    this.isLocalFile = false,
  });

  final String url;
  final bool isLocalFile;

  @override
  State<ChatVideoPlayerPage> createState() => _ChatVideoPlayerPageState();
}

class _ChatVideoPlayerPageState extends State<ChatVideoPlayerPage> {
  VideoPlayerController? _controller;
  String? _error;

  @override
  void initState() {
    super.initState();
    _init();
  }

  Future<void> _init() async {
    try {
      final ctrl = widget.isLocalFile && !kIsWeb
          ? VideoPlayerController.file(File(widget.url))
          : VideoPlayerController.networkUrl(
              Uri.parse(resolveChatMediaUrl(widget.url)),
            );
      _controller = ctrl;
      await ctrl.initialize();
      if (!mounted) return;
      ctrl.addListener(() {
        if (mounted) setState(() {});
      });
      await ctrl.play();
      setState(() {});
    } catch (_) {
      if (mounted) {
        setState(() => _error = 'Unable to play this video attachment.');
      }
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final ctrl = _controller;
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Video', style: TextStyle(color: Colors.white)),
      ),
      body: Center(
        child: _error != null
            ? Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.videocam_off_outlined,
                      color: Colors.white70,
                      size: 48,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      _error!,
                      style: const TextStyle(color: Colors.white70),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              )
            : (ctrl == null || !ctrl.value.isInitialized)
                ? const CircularProgressIndicator(color: Colors.white)
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: AspectRatio(
                          aspectRatio: ctrl.value.aspectRatio == 0
                              ? 16 / 9
                              : ctrl.value.aspectRatio,
                          child: VideoPlayer(ctrl),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 20),
                        child: VideoProgressIndicator(
                          ctrl,
                          allowScrubbing: true,
                          colors: const VideoProgressColors(
                            playedColor: ShiromedaColors.ethiopianGold,
                            bufferedColor: Colors.white30,
                            backgroundColor: Colors.white12,
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            formatChatDuration(ctrl.value.position.inSeconds),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(width: 16),
                          IconButton.filled(
                            style: IconButton.styleFrom(
                              backgroundColor: ShiromedaColors.deepGreen,
                              foregroundColor: Colors.white,
                            ),
                            icon: Icon(
                              ctrl.value.isPlaying
                                  ? Icons.pause_rounded
                                  : Icons.play_arrow_rounded,
                            ),
                            onPressed: () {
                              ctrl.value.isPlaying ? ctrl.pause() : ctrl.play();
                            },
                          ),
                          const SizedBox(width: 16),
                          Text(
                            formatChatDuration(ctrl.value.duration.inSeconds),
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
      ),
    );
  }
}

/// Compact clickable video preview inside a chat bubble.
class ChatVideoThumbnailCard extends StatelessWidget {
  const ChatVideoThumbnailCard({
    super.key,
    required this.attachment,
    this.localPath,
    required this.isMe,
  });

  final ChatAttachment? attachment;
  final String? localPath;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final fg = isMe ? Colors.white : palette.primaryText;
    final subFg = isMe ? Colors.white70 : palette.secondaryText;
    final bg = isMe
        ? Colors.white.withValues(alpha: 0.14)
        : palette.secondaryBackground;

    return GestureDetector(
      onTap: () {
        final target = localPath ?? attachment?.fileUrl ?? '';
        if (target.isEmpty) return;
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ChatVideoPlayerPage(
              url: target,
              isLocalFile: localPath != null,
            ),
          ),
        );
      },
      child: Container(
        width: 220,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isMe ? Colors.white24 : palette.border,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: isMe
                    ? ShiromedaColors.ethiopianGold
                    : palette.primaryGreen,
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.play_arrow_rounded,
                color: Colors.white,
                size: 26,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    attachment?.displayFileName ?? 'Video message',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: fg,
                      fontWeight: FontWeight.w600,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    attachment != null && attachment!.fileSize > 0
                        ? formatFileSize(attachment!.fileSize)
                        : 'Tap to play video',
                    style: TextStyle(color: subFg, fontSize: 11.5),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Inline playable voice note tile inside a chat bubble.
class ChatVoiceMessageTile extends StatefulWidget {
  const ChatVoiceMessageTile({
    super.key,
    required this.fileUrl,
    this.durationSeconds,
    this.isLocalFile = false,
    required this.isMe,
  });

  final String fileUrl;
  final int? durationSeconds;
  final bool isLocalFile;
  final bool isMe;

  @override
  State<ChatVoiceMessageTile> createState() => _ChatVoiceMessageTileState();
}

class _ChatVoiceMessageTileState extends State<ChatVoiceMessageTile> {
  final AudioPlayer _player = AudioPlayer();
  bool _isPlaying = false;
  Duration _position = Duration.zero;
  Duration _duration = Duration.zero;
  StreamSubscription<PlayerState>? _stateSub;
  StreamSubscription<Duration>? _posSub;
  StreamSubscription<Duration>? _durSub;

  @override
  void initState() {
    super.initState();
    if (widget.durationSeconds != null && widget.durationSeconds! > 0) {
      _duration = Duration(seconds: widget.durationSeconds!);
    }
    _stateSub = _player.onPlayerStateChanged.listen((s) {
      if (!mounted) return;
      setState(() => _isPlaying = s == PlayerState.playing);
      if (s == PlayerState.completed) {
        setState(() {
          _isPlaying = false;
          _position = Duration.zero;
        });
      }
    });
    _posSub = _player.onPositionChanged.listen((p) {
      if (mounted) setState(() => _position = p);
    });
    _durSub = _player.onDurationChanged.listen((d) {
      if (mounted && d.inMilliseconds > 0) {
        setState(() => _duration = d);
      }
    });
  }

  @override
  void dispose() {
    _stateSub?.cancel();
    _posSub?.cancel();
    _durSub?.cancel();
    _player.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    try {
      if (_isPlaying) {
        await _player.pause();
      } else {
        if (widget.isLocalFile && !kIsWeb) {
          await _player.play(DeviceFileSource(widget.fileUrl));
        } else {
          await _player.play(UrlSource(resolveChatMediaUrl(widget.fileUrl)));
        }
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Unable to play voice message')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final fg = isMeColor(palette);
    final totalSec = _duration.inSeconds > 0
        ? _duration.inSeconds
        : (widget.durationSeconds ?? 0);
    final ratio = totalSec > 0
        ? (_position.inMilliseconds / (_duration.inMilliseconds > 0 ? _duration.inMilliseconds : totalSec * 1000))
            .clamp(0.0, 1.0)
        : 0.0;

    return SizedBox(
      width: 215,
      child: Row(
        children: [
          InkWell(
            onTap: _toggle,
            borderRadius: BorderRadius.circular(20),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: widget.isMe
                    ? Colors.white.withValues(alpha: 0.2)
                    : palette.primaryGreen.withValues(alpha: 0.14),
                shape: BoxShape.circle,
              ),
              child: Icon(
                _isPlaying ? Icons.pause_rounded : Icons.play_arrow_rounded,
                color: fg,
                size: 22,
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                LinearProgressIndicator(
                  value: ratio,
                  minHeight: 4,
                  borderRadius: BorderRadius.circular(4),
                  backgroundColor: widget.isMe
                      ? Colors.white.withValues(alpha: 0.25)
                      : palette.border,
                  valueColor: AlwaysStoppedAnimation<Color>(
                    widget.isMe ? ShiromedaColors.ethiopianGold : palette.primaryGreen,
                  ),
                ),
                const SizedBox(height: 4),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      formatChatDuration(
                        _isPlaying || _position.inSeconds > 0
                            ? _position.inSeconds
                            : totalSec,
                      ),
                      style: TextStyle(
                        color: widget.isMe ? Colors.white70 : palette.secondaryText,
                        fontSize: 11,
                      ),
                    ),
                    Icon(
                      Icons.graphic_eq_rounded,
                      size: 14,
                      color: widget.isMe ? Colors.white70 : palette.mutedText,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Color isMeColor(ShiromedaPalette palette) =>
      widget.isMe ? Colors.white : palette.primaryGreen;
}

/// Clickable document/PDF attachment card inside a chat bubble.
class ChatDocumentTile extends StatelessWidget {
  const ChatDocumentTile({
    super.key,
    required this.attachment,
    required this.isMe,
  });

  final ChatAttachment attachment;
  final bool isMe;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final fg = isMe ? Colors.white : palette.primaryText;
    final subFg = isMe ? Colors.white70 : palette.secondaryText;

    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: () async {
        final uri = Uri.tryParse(resolveChatMediaUrl(attachment.fileUrl));
        if (uri != null) {
          await launchUrl(uri, mode: LaunchMode.externalApplication);
        }
      },
      child: Container(
        width: 225,
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isMe
              ? Colors.white.withValues(alpha: 0.14)
              : palette.secondaryBackground,
          borderRadius: BorderRadius.circular(10),
          border: Border.all(
            color: isMe ? Colors.white24 : palette.border,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 38,
              height: 38,
              decoration: BoxDecoration(
                color: isMe
                    ? ShiromedaColors.ethiopianGold.withValues(alpha: 0.25)
                    : palette.primaryGreen.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                attachment.fileType.contains('pdf')
                    ? Icons.picture_as_pdf_rounded
                    : Icons.description_outlined,
                color: isMe ? Colors.white : palette.primaryGreen,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    attachment.displayFileName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: fg,
                      fontWeight: FontWeight.w600,
                      fontSize: 12.5,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${formatFileSize(attachment.fileSize)} • Tap to open',
                    style: TextStyle(color: subFg, fontSize: 11),
                  ),
                ],
              ),
            ),
            Icon(Icons.download_rounded, size: 18, color: subFg),
          ],
        ),
      ),
    );
  }
}

/// Voice message recording bar that replaces the composer while recording audio.
class VoiceRecorderBar extends StatefulWidget {
  const VoiceRecorderBar({
    super.key,
    required this.onCancel,
    required this.onSendRecording,
  });

  final VoidCallback onCancel;
  final Future<void> Function(File audioFile, int durationSeconds) onSendRecording;

  @override
  State<VoiceRecorderBar> createState() => _VoiceRecorderBarState();
}

class _VoiceRecorderBarState extends State<VoiceRecorderBar> {
  final AudioRecorder _recorder = AudioRecorder();
  Timer? _timer;
  int _elapsedSeconds = 0;
  bool _isRecording = false;
  bool _isSending = false;

  @override
  void initState() {
    super.initState();
    _startRecording();
  }

  Future<void> _startRecording() async {
    if (kIsWeb) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Voice recording is available on the mobile app.'),
          ),
        );
        widget.onCancel();
      }
      return;
    }

    try {
      final hasPerm = await _recorder.hasPermission();
      if (!hasPerm) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Microphone permission is required for voice notes.'),
            ),
          );
          widget.onCancel();
        }
        return;
      }
      final tempDir = await getTemporaryDirectory();
      final outPath = p.join(
        tempDir.path,
        'shiromeda_voice_${DateTime.now().millisecondsSinceEpoch}.m4a',
      );
      await _recorder.start(const RecordConfig(), path: outPath);
      if (!mounted) return;
      setState(() => _isRecording = true);
      _timer = Timer.periodic(const Duration(seconds: 1), (_) {
        if (mounted) {
          setState(() => _elapsedSeconds++);
        }
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Could not start audio recording.')),
        );
        widget.onCancel();
      }
    }
  }

  Future<void> _cancel() async {
    _timer?.cancel();
    try {
      await _recorder.cancel();
    } catch (_) {}
    widget.onCancel();
  }

  Future<void> _send() async {
    if (_isSending) return;
    _timer?.cancel();
    setState(() => _isSending = true);
    try {
      final path = await _recorder.stop();
      if (path != null && path.isNotEmpty) {
        final file = File(path);
        if (file.existsSync()) {
          await widget.onSendRecording(file, _elapsedSeconds.clamp(1, 600));
          return;
        }
      }
      widget.onCancel();
    } catch (_) {
      widget.onCancel();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _recorder.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: palette.secondaryBackground,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: palette.primaryGreen.withValues(alpha: 0.35)),
      ),
      child: Row(
        children: [
          IconButton(
            tooltip: 'Discard recording',
            onPressed: _isSending ? null : _cancel,
            icon: Icon(Icons.delete_outline_rounded, color: palette.error),
          ),
          Icon(
            Icons.mic_rounded,
            color: _isRecording ? palette.error : palette.mutedText,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              _isSending
                  ? 'Sending voice note...'
                  : 'Recording  ${formatChatDuration(_elapsedSeconds)}',
              style: TextStyle(
                color: palette.primaryText,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          IconButton.filled(
            style: IconButton.styleFrom(
              backgroundColor: palette.primaryGreen,
              foregroundColor: Colors.white,
            ),
            onPressed: _isSending ? null : _send,
            icon: _isSending
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.white,
                    ),
                  )
                : const Icon(Icons.send_rounded),
          ),
        ],
      ),
    );
  }
}
