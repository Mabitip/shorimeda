import 'package:flutter/material.dart';
import '../core/theme/shiromeda_colors.dart';
import '../core/theme/shiromeda_palette.dart';
import '../core/utils/formatters.dart';
import '../models/product_model.dart';
import 'shiromeda_image.dart';
import 'tibeb_pattern.dart';

class ProductCard extends StatelessWidget {
  const ProductCard({
    super.key,
    required this.product,
    required this.onTap,
    required this.onWishlistTap,
    this.isWishlisted,
  });

  final ProductModel product;
  final VoidCallback onTap;
  final VoidCallback onWishlistTap;
  final bool? isWishlisted;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final saved = isWishlisted ?? product.isWishlisted;
    final isRent = product.listingType == ListingType.rent;
    final imageUrl = product.primaryImage;

    final borderAccent = isRent
        ? ShiromedaColors.deepGreen.withValues(alpha: 0.22)
        : ShiromedaColors.ethiopianGold.withValues(alpha: 0.34);

    return RepaintBoundary(
      child: Container(
        decoration: BoxDecoration(
          color: palette.cardBackground,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: borderAccent, width: 1.1),
          boxShadow: [
            BoxShadow(
              color: ShiromedaColors.deepGreen.withValues(alpha: 0.06),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        clipBehavior: Clip.antiAlias,
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Product photography with traditional Tibeb badge & frosted wishlist button
                AspectRatio(
                  aspectRatio: 1.08,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      if (imageUrl != null && imageUrl.isNotEmpty)
                        ShiromedaImage(
                          source: imageUrl,
                          fit: BoxFit.cover,
                          memCacheWidth: 480,
                        )
                      else
                        Container(
                          color: palette.secondaryBackground,
                          child: Center(
                            child: Icon(
                              Icons.checkroom_outlined,
                              color: palette.disabledText,
                              size: 32,
                            ),
                          ),
                        ),
                      // Subtle bottom vignette for crisp separation into Tibeb hem
                      Positioned(
                        left: 0,
                        right: 0,
                        bottom: 0,
                        height: 28,
                        child: IgnorePointer(
                          child: DecoratedBox(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topCenter,
                                end: Alignment.bottomCenter,
                                colors: [
                                  Colors.transparent,
                                  Colors.black.withValues(alpha: 0.14),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 8,
                        left: 8,
                        child: Material(
                          color: palette.cardBackground.withValues(alpha: 0.94),
                          shape: CircleBorder(
                            side: BorderSide(
                              color: ShiromedaColors.ethiopianGold
                                  .withValues(alpha: 0.35),
                            ),
                          ),
                          elevation: 1,
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: onWishlistTap,
                            child: Padding(
                              padding: const EdgeInsets.all(6),
                              child: Icon(
                                saved ? Icons.favorite : Icons.favorite_border,
                                size: 16,
                                color: saved
                                    ? palette.error
                                    : ShiromedaColors.deepGreen,
                              ),
                            ),
                          ),
                        ),
                      ),
                      Positioned(
                        top: 8,
                        right: 8,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: isRent
                                  ? const [
                                      ShiromedaColors.deepGreen,
                                      ShiromedaColors.deepGreenLight,
                                    ]
                                  : const [
                                      ShiromedaColors.ethiopianGold,
                                      ShiromedaColors.ethiopianGoldDark,
                                    ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: isRent
                                  ? ShiromedaColors.ethiopianGold
                                      .withValues(alpha: 0.7)
                                  : ShiromedaColors.white.withValues(alpha: 0.5),
                              width: 0.9,
                            ),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: 0.16),
                                blurRadius: 4,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Transform.rotate(
                                angle: 0.785398,
                                child: Container(
                                  width: 4.5,
                                  height: 4.5,
                                  decoration: BoxDecoration(
                                    color: isRent
                                        ? ShiromedaColors.ethiopianGold
                                        : ShiromedaColors.white,
                                    borderRadius: BorderRadius.circular(1),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                isRent ? 'Rent' : 'Buy',
                                style: const TextStyle(
                                  color: ShiromedaColors.white,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: 0.2,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // Signature traditional woven Tibeb trim
                const TibebWovenStrip(height: 3),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(10, 8, 10, 9),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          product.title,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style:
                              Theme.of(context).textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    height: 1.24,
                                  ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Expanded(
                                  child: Text(
                                    Formatters.etb(
                                      product.price,
                                      isRent: isRent,
                                      rentPeriod: product.rentPeriod,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w800,
                                      color: isRent
                                          ? palette.primaryGreen
                                          : ShiromedaColors.ethiopianGoldDark,
                                    ),
                                  ),
                                ),
                                if (product.rating > 0) ...[
                                  const SizedBox(width: 4),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 5,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: ShiromedaColors.ethiopianGoldSoft,
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        const Icon(
                                          Icons.star_rounded,
                                          size: 12,
                                          color: ShiromedaColors.ethiopianGold,
                                        ),
                                        const SizedBox(width: 2),
                                        Text(
                                          product.rating.toStringAsFixed(1),
                                          style: const TextStyle(
                                            fontSize: 11,
                                            fontWeight: FontWeight.w700,
                                            color:
                                                ShiromedaColors.ethiopianGoldDark,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ],
                            ),
                            const SizedBox(height: 5),
                            Row(
                              children: [
                                if (product.seller != null) ...[
                                  CircleAvatar(
                                    radius: 9,
                                    backgroundColor: palette.greenSoft,
                                    backgroundImage: shiromedaImageProvider(
                                      product.seller!.avatarUrl,
                                    ),
                                    child: product.seller!.avatarUrl == null ||
                                            product.seller!.avatarUrl!.isEmpty
                                        ? Text(
                                            product.seller!.fullName.isNotEmpty
                                                ? product.seller!.fullName[0]
                                                    .toUpperCase()
                                                : 'S',
                                            style: TextStyle(
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w700,
                                              color: palette.primaryGreen,
                                            ),
                                          )
                                        : null,
                                  ),
                                  const SizedBox(width: 5),
                                  Expanded(
                                    child: Text(
                                      product.seller!.fullName,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style:
                                          Theme.of(context).textTheme.bodySmall,
                                    ),
                                  ),
                                  if (product.seller!.isVerified) ...[
                                    const SizedBox(width: 3),
                                    const Icon(
                                      Icons.verified_rounded,
                                      size: 13,
                                      color: ShiromedaColors.ethiopianGold,
                                    ),
                                  ],
                                ] else ...[
                                  Icon(
                                    Icons.location_on_outlined,
                                    size: 13,
                                    color: palette.primaryGreen,
                                  ),
                                  const SizedBox(width: 3),
                                  Expanded(
                                    child: Text(
                                      product.location,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style:
                                          Theme.of(context).textTheme.bodySmall,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
