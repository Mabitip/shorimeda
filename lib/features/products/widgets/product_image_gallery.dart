import 'package:flutter/material.dart';
import '../../../core/theme/shiromeda_colors.dart';
import '../../../core/utils/local_media_helper.dart';
import '../../../widgets/shiromeda_image.dart';

/// Represents either an existing remote image URL or a newly selected local image file.
class EditableProductImage {
  const EditableProductImage.remote(this.url) : localPath = null;
  const EditableProductImage.local(this.localPath) : url = null;

  final String? url;
  final String? localPath;

  bool get isRemote => url != null && url!.isNotEmpty;
  bool get isLocal => localPath != null && localPath!.isNotEmpty;
  String get keyId => url ?? localPath ?? '';
}

/// Interactive horizontal image manager supporting preview, reordering,
/// setting primary cover image, adding from gallery/camera, and removing.
class EditableProductImageStrip extends StatelessWidget {
  const EditableProductImageStrip({
    super.key,
    required this.images,
    required this.onAddFromGallery,
    required this.onAddFromCamera,
    required this.onRemove,
    required this.onMakeCover,
    required this.onMoveLeft,
    required this.onMoveRight,
    this.maxImages = 8,
  });

  final List<EditableProductImage> images;
  final VoidCallback onAddFromGallery;
  final VoidCallback onAddFromCamera;
  final void Function(int index) onRemove;
  final void Function(int index) onMakeCover;
  final void Function(int index) onMoveLeft;
  final void Function(int index) onMoveRight;
  final int maxImages;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Product Photos (${images.length}/$maxImages)',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            if (images.length < maxImages)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextButton.icon(
                    onPressed: onAddFromCamera,
                    icon: const Icon(Icons.camera_alt_outlined, size: 17),
                    label: const Text('Camera'),
                  ),
                  TextButton.icon(
                    onPressed: onAddFromGallery,
                    icon: const Icon(Icons.photo_library_outlined, size: 17),
                    label: const Text('Gallery'),
                  ),
                ],
              ),
          ],
        ),
        Text(
          'Images are automatically compressed. Tap the star to set the cover image or arrows to reorder.',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 132,
          child: ListView(
            scrollDirection: Axis.horizontal,
            children: [
              if (images.length < maxImages)
                GestureDetector(
                  onTap: () => _showPickerSheet(context),
                  child: Container(
                    width: 104,
                    margin: const EdgeInsets.only(right: 10),
                    decoration: BoxDecoration(
                      color: Theme.of(context).cardTheme.color,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(
                        color: ShiromedaColors.deepGreen,
                        width: 1.4,
                      ),
                    ),
                    child: const Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.add_photo_alternate_outlined,
                          color: ShiromedaColors.deepGreen,
                          size: 30,
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Add Photos',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: ShiromedaColors.deepGreen,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              for (var i = 0; i < images.length; i++)
                _ImageTile(
                  image: images[i],
                  index: i,
                  total: images.length,
                  onPreview: () => _openPreview(context, i),
                  onRemove: () => onRemove(i),
                  onMakeCover: () => onMakeCover(i),
                  onMoveLeft: () => onMoveLeft(i),
                  onMoveRight: () => onMoveRight(i),
                ),
            ],
          ),
        ),
      ],
    );
  }

  void _showPickerSheet(BuildContext context) {
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Wrap(
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Select Multiple from Gallery'),
              onTap: () {
                Navigator.pop(ctx);
                onAddFromGallery();
              },
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined),
              title: const Text('Capture Photo with Camera'),
              onTap: () {
                Navigator.pop(ctx);
                onAddFromCamera();
              },
            ),
          ],
        ),
      ),
    );
  }

  void _openPreview(BuildContext context, int initialIndex) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => EditableGalleryViewer(
          images: images,
          initialIndex: initialIndex,
        ),
      ),
    );
  }
}

class _ImageTile extends StatelessWidget {
  const _ImageTile({
    required this.image,
    required this.index,
    required this.total,
    required this.onPreview,
    required this.onRemove,
    required this.onMakeCover,
    required this.onMoveLeft,
    required this.onMoveRight,
  });

  final EditableProductImage image;
  final int index;
  final int total;
  final VoidCallback onPreview;
  final VoidCallback onRemove;
  final VoidCallback onMakeCover;
  final VoidCallback onMoveLeft;
  final VoidCallback onMoveRight;

  @override
  Widget build(BuildContext context) {
    final isCover = index == 0;

    return Container(
      width: 112,
      margin: const EdgeInsets.only(right: 10),
      child: Column(
        children: [
          Expanded(
            child: Stack(
              fit: StackFit.expand,
              children: [
                GestureDetector(
                  onTap: onPreview,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: image.isRemote
                        ? ShiromedaImage(
                            source: image.url,
                            fit: BoxFit.cover,
                          )
                        : LocalMediaHelper.imagePreview(
                            image.localPath!,
                            fit: BoxFit.cover,
                          ),
                  ),
                ),
                Positioned(
                  top: 4,
                  right: 4,
                  child: GestureDetector(
                    onTap: onRemove,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: Colors.black54,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.close,
                        size: 14,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
                Positioned(
                  top: 4,
                  left: 4,
                  child: GestureDetector(
                    onTap: isCover ? null : onMakeCover,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: isCover
                            ? ShiromedaColors.ethiopianGold
                            : Colors.black54,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isCover ? Icons.star_rounded : Icons.star_border,
                            size: 12,
                            color: Colors.white,
                          ),
                          if (isCover) ...[
                            const SizedBox(width: 2),
                            const Text(
                              'Cover',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 4),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              InkWell(
                onTap: index > 0 ? onMoveLeft : null,
                child: Icon(
                  Icons.chevron_left_rounded,
                  size: 20,
                  color: index > 0
                      ? ShiromedaColors.deepGreen
                      : ShiromedaColors.mutedText,
                ),
              ),
              Text(
                '${index + 1}',
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              InkWell(
                onTap: index < total - 1 ? onMoveRight : null,
                child: Icon(
                  Icons.chevron_right_rounded,
                  size: 20,
                  color: index < total - 1
                      ? ShiromedaColors.deepGreen
                      : ShiromedaColors.mutedText,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class EditableGalleryViewer extends StatelessWidget {
  const EditableGalleryViewer({
    super.key,
    required this.images,
    this.initialIndex = 0,
  });

  final List<EditableProductImage> images;
  final int initialIndex;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        backgroundColor: Colors.black,
        foregroundColor: Colors.white,
        title: const Text('Image Preview'),
      ),
      body: PageView.builder(
        controller: PageController(initialPage: initialIndex),
        itemCount: images.length,
        itemBuilder: (_, i) {
          final item = images[i];
          return InteractiveViewer(
            minScale: 1,
            maxScale: 4,
            child: Center(
              child: item.isRemote
                  ? ShiromedaImage(source: item.url!, fit: BoxFit.contain)
                  : LocalMediaHelper.imagePreview(
                      item.localPath!,
                      fit: BoxFit.contain,
                    ),
            ),
          );
        },
      ),
    );
  }
}
