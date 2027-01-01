import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import '../config/api_config.dart';
import '../core/theme/shiromeda_palette.dart';

/// Unified fast image widget supporting both local bundled asset paths
/// (used for sample/brand assets) and cached remote network URLs.
class ShiromedaImage extends StatelessWidget {
  const ShiromedaImage({
    super.key,
    required this.source,
    this.fit = BoxFit.cover,
    this.alignment = Alignment.center,
    this.memCacheWidth = 400,
    this.color,
    this.colorBlendMode,
    this.placeholderIcon = Icons.checkroom_outlined,
  });

  final String? source;
  final BoxFit fit;
  final Alignment alignment;
  final int? memCacheWidth;
  final Color? color;
  final BlendMode? colorBlendMode;
  final IconData placeholderIcon;

  @override
  Widget build(BuildContext context) {
    final path = source?.trim() ?? '';
    if (path.isEmpty) {
      return _placeholder(context);
    }

    if (path.startsWith('assets/')) {
      return Image.asset(
        path,
        fit: fit,
        alignment: alignment,
        color: color,
        colorBlendMode: colorBlendMode,
        errorBuilder: (ctx, _, _) => _placeholder(ctx),
      );
    }

    final resolvedUrl =
        path.startsWith('/') ? '${ApiConfig.baseUrl}$path' : path;
    final diskCacheWidth = memCacheWidth != null ? memCacheWidth! * 2 : 800;

    return CachedNetworkImage(
      imageUrl: resolvedUrl,
      fit: fit,
      alignment: alignment,
      memCacheWidth: memCacheWidth,
      maxWidthDiskCache: diskCacheWidth,
      color: color,
      colorBlendMode: colorBlendMode,
      fadeInDuration: const Duration(milliseconds: 140),
      placeholder: (ctx, _) => _placeholder(ctx),
      errorWidget: (ctx, _, _) => _placeholder(ctx),
    );
  }

  Widget _placeholder(BuildContext context) {
    final palette = context.palette;
    return Container(
      color: palette.inputBackground,
      child: Center(
        child: Icon(
          placeholderIcon,
          color: palette.mutedText,
          size: 28,
        ),
      ),
    );
  }
}

ImageProvider? shiromedaImageProvider(String? source) {
  final path = source?.trim() ?? '';
  if (path.isEmpty) return null;
  if (path.startsWith('assets/')) {
    return AssetImage(path);
  }
  final resolvedUrl = path.startsWith('/') ? '${ApiConfig.baseUrl}$path' : path;
  return CachedNetworkImageProvider(resolvedUrl);
}

/// Pre-warms a small bounded batch of above-the-fold product thumbnails.
void precacheProductThumbnails(
  BuildContext context,
  Iterable<String?> sources, {
  int limit = 4,
}) {
  if (!context.mounted) return;
  for (final source in sources.take(limit)) {
    final provider = shiromedaImageProvider(source);
    if (provider != null) {
      precacheImage(provider, context).ignore();
    }
  }
}
