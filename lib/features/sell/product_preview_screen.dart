import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/shiromeda_palette.dart';
import '../../core/utils/formatters.dart';
import '../../core/utils/local_media_helper.dart';
import '../../models/category_model.dart';
import '../../models/product_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/posting_provider.dart';
import '../../widgets/shiromeda_image.dart';

class ProductPreviewScreen extends ConsumerWidget {
  const ProductPreviewScreen({super.key, required this.draft});

  final PostingDraft draft;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final categoryName = CategoryModel.canonicalCategories
        .firstWhere(
          (c) => c.id == draft.categoryId,
          orElse: () => CategoryModel.canonicalCategories.first,
        )
        .name;
    final price = double.tryParse(draft.priceText.trim()) ?? 0;
    final seller = ref.watch(authProvider).user;
    final totalImages =
        draft.uploadedImageUrls.length + draft.localImagePaths.length;

    return Scaffold(
      appBar: AppBar(title: const Text('Product Preview')),
      body: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 300,
              child: totalImages == 0
                  ? Container(
                      color: context.palette.inputBackground,
                      child: const Center(
                        child: Icon(Icons.image_outlined, size: 54),
                      ),
                    )
                  : PageView.builder(
                      itemCount: totalImages,
                      itemBuilder: (_, i) {
                        if (i < draft.uploadedImageUrls.length) {
                          return ShiromedaImage(
                            source: draft.uploadedImageUrls[i],
                            fit: BoxFit.cover,
                          );
                        }
                        final localIdx = i - draft.uploadedImageUrls.length;
                        return LocalMediaHelper.imagePreview(
                          draft.localImagePaths[localIdx],
                          fit: BoxFit.cover,
                        );
                      },
                    ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                    decoration: BoxDecoration(
                      color: draft.listingType == ListingType.rent
                          ? ShiromedaColors.deepGreen
                          : ShiromedaColors.ethiopianGold,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      draft.listingType.label,
                      style: const TextStyle(
                        color: ShiromedaColors.white,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Text(
                    draft.title,
                    style: Theme.of(context).textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    Formatters.etb(
                      price,
                      isRent: draft.listingType == ListingType.rent,
                      rentPeriod: draft.rentPeriod,
                    ),
                    style: const TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w800,
                      color: ShiromedaColors.deepGreen,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    '$categoryName • ${draft.condition} • ${draft.locationDetails?.publicDisplay ?? draft.location}',
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          fontWeight: FontWeight.w600,
                          fontSize: 13,
                        ),
                  ),
                  if (draft.sizes.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text('Sizes: ${draft.sizes.join(', ')}'),
                  ],
                  if (draft.colors.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text('Colors: ${draft.colors.join(', ')}'),
                  ],
                  if (draft.material.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text('Material: ${draft.material}'),
                  ],
                  if (draft.brand.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text('Brand: ${draft.brand}'),
                  ],
                  const SizedBox(height: 4),
                  Text('Quantity available: ${draft.quantity}'),
                  const SizedBox(height: 16),
                  const Text(
                    'Description',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    draft.description,
                    style: const TextStyle(height: 1.5),
                  ),
                  if (seller != null) ...[
                    const SizedBox(height: 18),
                    Card(
                      child: ListTile(
                        leading: CircleAvatar(
                          backgroundColor: context.palette.greenSoft,
                          child: Icon(
                            Icons.storefront_outlined,
                            color: context.palette.primaryGreen,
                          ),
                        ),
                        title: Text(
                          seller.fullName,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        subtitle: Text(
                          draft.locationDetails?.publicDisplay ??
                              seller.location,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context, false),
                  child: const Text('Edit'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context, true),
                  child: const Text('Publish Now'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
