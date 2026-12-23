import 'package:flutter/material.dart';
import '../../../core/theme/shiromeda_palette.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/product_model.dart';
import '../../../widgets/shiromeda_image.dart';
import '../../../widgets/tibeb_pattern.dart';
import 'product_status_badge.dart';

/// Seller-focused product management card displaying photo, ETB price,
/// location, category, publication date, status badge, views, stock quantity,
/// rejection explanation, and action controls.
class SellerProductCard extends StatelessWidget {
  const SellerProductCard({
    super.key,
    required this.product,
    this.isBusy = false,
    required this.onView,
    required this.onEdit,
    required this.onDelete,
    required this.onShare,
    this.onMarkSoldOut,
    this.onMarkAvailable,
    this.onRepost,
    this.onIncrementQuantity,
    this.onDecrementQuantity,
  });

  final ProductModel product;
  final bool isBusy;
  final VoidCallback onView;
  final VoidCallback onEdit;
  final VoidCallback onDelete;
  final VoidCallback onShare;
  final VoidCallback? onMarkSoldOut;
  final VoidCallback? onMarkAvailable;
  final VoidCallback? onRepost;
  final VoidCallback? onIncrementQuantity;
  final VoidCallback? onDecrementQuantity;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final isRent = product.listingType == ListingType.rent;

    return Container(
      decoration: BoxDecoration(
        color: palette.cardBackground,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: palette.border,
        ),
        boxShadow: palette.isDark
            ? null
            : [
                BoxShadow(
                  color: ShiromedaColors.deepGreen.withValues(alpha: 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onView,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TibebWovenStrip(height: 3.5, dark: palette.isDark),
              Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: SizedBox(
                          width: 86,
                          height: 86,
                          child: ShiromedaImage(
                            source: product.primaryImage,
                            fit: BoxFit.cover,
                          ),
                        ),
                      ),
                      if (product.isSoldOut)
                        Positioned.fill(
                          child: Container(
                            decoration: BoxDecoration(
                              color: Colors.black54,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            alignment: Alignment.center,
                            child: const Text(
                              'SOLD OUT',
                              style: TextStyle(
                                color: ShiromedaColors.white,
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                letterSpacing: 0.5,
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
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Text(
                                product.title,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            ProductStatusBadge(
                              status: product.status,
                              compact: true,
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        Text(
                          Formatters.etb(
                            product.price,
                            isRent: isRent,
                            rentPeriod: product.rentPeriod,
                          ),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                            color: ShiromedaColors.deepGreen,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Wrap(
                          spacing: 10,
                          runSpacing: 4,
                          children: [
                            _MetaChip(
                              icon: Icons.category_outlined,
                              text: product.category,
                            ),
                            _MetaChip(
                              icon: Icons.location_on_outlined,
                              text: product.locationDetails?.shortDisplay ??
                                  product.location,
                            ),
                            if (product.createdAt != null)
                              _MetaChip(
                                icon: Icons.calendar_today_outlined,
                                text: Formatters.dateShort(product.createdAt),
                              ),
                            if (product.viewsCount > 0)
                              _MetaChip(
                                icon: Icons.visibility_outlined,
                                text: '${product.viewsCount} views',
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),

              if (product.trackQuantity || product.quantity > 1) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: product.isOutOfStock
                        ? palette.errorSoft
                        : palette.greenSoft.withValues(alpha: 0.7),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.inventory_2_outlined,
                        size: 16,
                        color: product.isOutOfStock
                            ? palette.error
                            : palette.primaryGreen,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          product.isOutOfStock
                              ? 'Out of stock (Quantity: 0)'
                              : 'Available quantity: ${product.quantity}',
                          style: TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w700,
                            color: product.isOutOfStock
                                ? palette.error
                                : palette.primaryGreen,
                          ),
                        ),
                      ),
                      if (onDecrementQuantity != null)
                        _QtyIconButton(
                          icon: Icons.remove_rounded,
                          onTap: isBusy ? null : onDecrementQuantity,
                        ),
                      if (onIncrementQuantity != null) ...[
                        const SizedBox(width: 6),
                        _QtyIconButton(
                          icon: Icons.add_rounded,
                          onTap: isBusy ? null : onIncrementQuantity,
                        ),
                      ],
                    ],
                  ),
                ),
              ],

              if (product.status == ProductStatus.rejected &&
                  product.rejectionReason != null) ...[
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: palette.errorSoft,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    'Rejection reason: ${product.rejectionReason!}',
                    style: TextStyle(
                      fontSize: 12,
                      color: palette.error,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],

              if (isBusy) ...[
                const SizedBox(height: 10),
                const LinearProgressIndicator(
                  color: ShiromedaColors.ethiopianGold,
                  minHeight: 3,
                ),
              ],

              const SizedBox(height: 10),
              const Divider(),
              const SizedBox(height: 6),

              // Primary Status & Management Actions
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (product.status == ProductStatus.active &&
                      onMarkSoldOut != null)
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        minimumSize: const Size(0, 38),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        textStyle: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      onPressed: isBusy ? null : onMarkSoldOut,
                      icon: const Icon(Icons.sell_outlined, size: 15),
                      label: const Text('Mark as Sold Out'),
                    ),
                  if (product.status == ProductStatus.sold &&
                      onMarkAvailable != null)
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: ShiromedaColors.deepGreen,
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        textStyle: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: isBusy ? null : onMarkAvailable,
                      icon: const Icon(Icons.restore_rounded, size: 15),
                      label: const Text('Mark as Available'),
                    ),
                  if (product.status == ProductStatus.expired &&
                      onRepost != null)
                    ElevatedButton.icon(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: ShiromedaColors.deepGreen,
                        minimumSize: const Size(0, 36),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 6,
                        ),
                        textStyle: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      onPressed: isBusy ? null : onRepost,
                      icon: const Icon(Icons.refresh_rounded, size: 15),
                      label: const Text('Repost'),
                    ),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 36),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 6,
                      ),
                      textStyle: const TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    onPressed: isBusy ? null : onEdit,
                    icon: const Icon(Icons.edit_outlined, size: 15),
                    label: Text(
                      product.status == ProductStatus.rejected
                          ? 'Edit & Resubmit'
                          : 'Edit',
                    ),
                  ),
                  IconButton(
                    tooltip: 'Share Product',
                    onPressed: onShare,
                    icon: const Icon(Icons.share_outlined, size: 20),
                  ),
                  IconButton(
                    tooltip: 'Delete Product',
                    onPressed: isBusy ? null : onDelete,
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      size: 20,
                      color: ShiromedaColors.error,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(icon, size: 13, color: palette.secondaryText),
        const SizedBox(width: 4),
        Text(
          text,
          style: Theme.of(context).textTheme.bodySmall,
        ),
      ],
    );
  }
}

class _QtyIconButton extends StatelessWidget {
  const _QtyIconButton({required this.icon, this.onTap});

  final IconData icon;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: palette.primaryGreen),
        ),
        child: Icon(icon, size: 16, color: palette.primaryGreen),
      ),
    );
  }
}
