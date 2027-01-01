import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/api_exception.dart';
import '../../../core/theme/shiromeda_palette.dart';
import '../../../core/utils/local_media_helper.dart';
import '../../../models/product_model.dart';
import '../../../providers/core_providers.dart';
import '../../../providers/profile_provider.dart';
import '../../../widgets/state_views.dart';
import '../models/product_location_model.dart';
import '../widgets/product_form.dart';
import '../widgets/product_image_gallery.dart';

class EditProductScreen extends ConsumerStatefulWidget {
  const EditProductScreen({
    super.key,
    required this.productId,
    this.initialProduct,
  });

  final String productId;
  final ProductModel? initialProduct;

  @override
  ConsumerState<EditProductScreen> createState() => _EditProductScreenState();
}

class _EditProductScreenState extends ConsumerState<EditProductScreen> {
  ProductModel? _product;
  bool _isLoading = false;
  double _uploadProgress = 0;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _product = widget.initialProduct;
    if (_product == null) {
      _loadProduct();
    }
  }

  Future<void> _loadProduct() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final fetched = await ref
          .read(productRepositoryProvider)
          .fetchProductDetail(widget.productId);
      if (!mounted) return;
      setState(() {
        _product = fetched;
        _isLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loadError = e.message;
        _isLoading = false;
      });
    }
  }

  Future<void> _saveChanges(ProductFormResult r) async {
    final existingUrls = r.images
        .where((img) => img.isRemote)
        .map((img) => img.url!)
        .toList();
    final newFiles = r.images
        .where((img) => img.isLocal && LocalMediaHelper.existsSync(img.localPath!))
        .map((img) => File(img.localPath!))
        .toList();

    final isRejectedResubmit = _product?.status == ProductStatus.rejected;

    final updated = await ref.read(myProductsProvider.notifier).updateProduct(
          id: widget.productId,
          newImageFiles: newFiles,
          onUploadProgress: (p) {
            if (mounted) setState(() => _uploadProgress = p);
          },
          updates: {
            'title': r.title,
            'description': r.description,
            'categoryId': r.categoryId,
            'listingType': r.listingType == ListingType.rent ? 'RENT' : 'SALE',
            if (r.listingType == ListingType.rent) ...{
              'rentPeriod': r.rentPeriod,
              if (r.securityDeposit != null)
                'securityDeposit': r.securityDeposit,
              if (r.minimumRentalDuration.isNotEmpty)
                'minimumRentalDuration': r.minimumRentalDuration,
              if (r.maximumRentalDuration.isNotEmpty)
                'maximumRentalDuration': r.maximumRentalDuration,
              if (r.rentalTerms.isNotEmpty) 'rentalTerms': r.rentalTerms,
            },
            'deliveryOptions': r.deliveryOptions,
            'availabilityStatus': r.availabilityStatus,
            'price': r.price,
            'condition': r.condition,
            'quantity': r.quantity,
            'trackQuantity': true,
            'location': r.locationDetails.shortDisplay,
            'region': r.locationDetails.region,
            'city': r.locationDetails.city,
            'locationDetails': r.locationDetails.toJson(),
            'sizes': r.sizes,
            'colors': r.colors,
            if (r.brand.isNotEmpty) 'brand': r.brand,
            if (r.material.isNotEmpty) 'material': r.material,
            if (r.targetAudience.isNotEmpty) 'targetAudience': r.targetAudience,
            if (r.productType.isNotEmpty) 'productType': r.productType,
            if (r.sellerPhone.isNotEmpty) 'sellerPhone': r.sellerPhone,
            'images': existingUrls,
            if (isRejectedResubmit) 'resubmit': true,
          },
        );

    if (!mounted) return;
    if (updated != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: ShiromedaColors.deepGreen,
          content: Text(
            isRejectedResubmit
                ? 'Product updated and published.'
                : 'Product updated successfully.',
          ),
        ),
      );
      Navigator.pop(context, updated);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading && _product == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Edit Product')),
        body: const Center(child: CircularProgressIndicator()),
      );
    }
    if (_loadError != null && _product == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Edit Product')),
        body: ErrorStateView(message: _loadError!, onRetry: _loadProduct),
      );
    }

    final product = _product!;
    final state = ref.watch(myProductsProvider);
    final isSaving = state.busyProductId == product.id;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          product.status == ProductStatus.rejected
              ? 'Edit & Resubmit Product'
              : 'Edit Product',
        ),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (product.status == ProductStatus.rejected &&
                product.rejectionReason != null) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: context.palette.errorSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Rejection reason: ${product.rejectionReason!}\nFix the issue below and resubmit for review.',
                  style: TextStyle(
                    color: context.palette.error,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
            ProductForm(
              initialTitle: product.title,
              initialDescription: product.description,
              initialCategoryId: product.categoryId ?? 'habesha-kemis',
              initialListingType: product.listingType,
              initialRentPeriod: product.rentPeriod ?? 'day',
              initialSecurityDepositText: product.securityDeposit != null
                  ? product.securityDeposit!.toStringAsFixed(0)
                  : '',
              initialMinimumRentalDuration:
                  product.minimumRentalDuration ?? '1 day',
              initialMaximumRentalDuration:
                  product.maximumRentalDuration ?? '',
              initialRentalTerms: product.rentalTerms ?? '',
              initialDeliveryOptions:
                  product.deliveryOptions ?? 'Pickup & Delivery',
              initialAvailabilityStatus: product.availabilityStatus,
              initialPriceText: product.price.toStringAsFixed(0),
              initialCondition: product.condition,
              initialLocation: product.locationDetails ??
                  ProductLocationModel.fromDisplayString(product.location),
              initialSizes: product.sizes,
              initialColors: product.colors,
              initialBrand: product.brand ?? '',
              initialMaterial: product.material ?? '',
              initialQuantity: product.quantity,
              initialTargetAudience: product.targetAudience ?? 'Women',
              initialProductType: product.productType ?? '',
              initialSellerPhone: product.seller?.phone ?? '',
              initialImages: product.images.isNotEmpty
                  ? product.images.map(EditableProductImage.remote).toList()
                  : (product.primaryImage != null
                      ? [EditableProductImage.remote(product.primaryImage!)]
                      : const []),
              isSubmitting: isSaving,
              uploadProgress: _uploadProgress,
              errorText: state.error,
              submitLabel: product.status == ProductStatus.rejected
                  ? 'Save & Resubmit'
                  : 'Save Changes',
              secondaryLabel: 'Cancel',
              onSecondaryPressed: (_) => Navigator.pop(context),
              onSubmit: _saveChanges,
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
