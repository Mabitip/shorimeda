import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/localization/app_localizations.dart';
import '../../../core/theme/shiromeda_palette.dart';
import '../../../core/utils/formatters.dart';
import '../../../models/posting_allowance_model.dart';
import '../../../models/product_model.dart';
import '../../../providers/home_provider.dart';
import '../../../providers/locale_provider.dart';
import '../../../providers/posting_provider.dart';
import '../../../providers/profile_provider.dart';
import '../../sell/product_preview_screen.dart';
import '../models/product_location_model.dart';
import '../widgets/product_form.dart';
import '../widgets/product_image_gallery.dart';

class CreateProductScreen extends ConsumerStatefulWidget {
  const CreateProductScreen({super.key});

  @override
  ConsumerState<CreateProductScreen> createState() =>
      _CreateProductScreenState();
}

class _CreateProductScreenState extends ConsumerState<CreateProductScreen> {
  final _formKey = GlobalKey<ProductFormState>();
  bool _restoredDraftPrompted = false;
  List<String> _uploadedUrlsFromDraft = const [];

  @override
  void initState() {
    super.initState();
    Future.microtask(() {
      ref.read(postingProvider.notifier).fetchAllowance();
    });
  }

  PostingDraft _toDraft(ProductFormResult r) {
    return PostingDraft(
      title: r.title,
      description: r.description,
      categoryId: r.categoryId,
      listingType: r.listingType,
      rentPeriod: r.rentPeriod,
      securityDepositText: r.securityDeposit != null
          ? r.securityDeposit!.toStringAsFixed(0)
          : '',
      minimumRentalDuration: r.minimumRentalDuration,
      maximumRentalDuration: r.maximumRentalDuration,
      rentalTerms: r.rentalTerms,
      deliveryOptions: r.deliveryOptions,
      availabilityStatus: r.availabilityStatus,
      priceText: r.price > 0 ? r.price.toStringAsFixed(0) : '',
      sizes: r.sizes,
      colors: r.colors,
      condition: r.condition,
      location: r.locationDetails.shortDisplay,
      locationDetails: r.locationDetails,
      brand: r.brand,
      material: r.material,
      quantity: r.quantity,
      targetAudience: r.targetAudience,
      productType: r.productType,
      sellerPhone: r.sellerPhone,
      localImagePaths: r.images
          .where((img) => img.isLocal)
          .map((img) => img.localPath!)
          .toList(),
      uploadedImageUrls: _uploadedUrlsFromDraft,
    );
  }

  void _applyDraft(PostingDraft draft) {
    _uploadedUrlsFromDraft = draft.uploadedImageUrls;
    _formKey.currentState?.applyExternalValues(
      title: draft.title,
      description: draft.description,
      categoryId: draft.categoryId,
      listingType: draft.listingType,
      rentPeriod: draft.rentPeriod,
      securityDepositText: draft.securityDepositText,
      minimumRentalDuration: draft.minimumRentalDuration,
      maximumRentalDuration: draft.maximumRentalDuration,
      rentalTerms: draft.rentalTerms,
      deliveryOptions: draft.deliveryOptions,
      availabilityStatus: draft.availabilityStatus,
      priceText: draft.priceText,
      condition: draft.condition,
      locationDetails: draft.locationDetails ??
          ProductLocationModel.fromDisplayString(draft.location),
      sizes: draft.sizes,
      colors: draft.colors,
      brand: draft.brand,
      material: draft.material,
      quantity: draft.quantity,
      targetAudience: draft.targetAudience,
      productType: draft.productType,
      sellerPhone: draft.sellerPhone,
      images: [
        ...draft.uploadedImageUrls.map(EditableProductImage.remote),
        ...draft.localImagePaths.map(EditableProductImage.local),
      ],
    );
  }

  Future<void> _preview(ProductFormResult r) async {
    final draft = _toDraft(r);
    await ref.read(postingProvider.notifier).saveDraftLocally(draft);
    if (!mounted) return;
    final shouldPublish = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => ProductPreviewScreen(draft: draft),
      ),
    );
    if (shouldPublish == true && mounted) {
      await _publish(r);
    }
  }

  Future<void> _publish(ProductFormResult r) async {
    final draft = _toDraft(r);

    // Re-check backend allowance right before submission so client never drifts.
    final allowance =
        await ref.read(postingProvider.notifier).fetchAllowance();
    if (!mounted) return;

    if (allowance == null) {
      await ref.read(postingProvider.notifier).saveDraftLocally(draft);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ref.read(postingProvider).error ??
                'Unable to verify daily posting allowance. Your draft has been saved locally.',
          ),
        ),
      );
      return;
    }

    var confirmDeduction = false;
    if (allowance.requiresWalletPayment) {
      if (!allowance.hasSufficientBalance) {
        await _showInsufficientBalanceDialog(allowance);
        return;
      }
      final confirmed = await _showWalletDeductionDialog(allowance);
      if (confirmed != true) return;
      confirmDeduction = true;
    }

    final created = await ref.read(postingProvider.notifier).submitProduct(
          draft: draft,
          confirmWalletDeduction: confirmDeduction,
        );

    if (!mounted) return;
    if (created != null) {
      ref.invalidate(myProductsProvider);
      ref.invalidate(homeProvider);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: ShiromedaColors.deepGreen,
          content: Text(
            created.status == ProductStatus.draft
                ? 'Product saved as draft.'
                : 'Product published! Your listing is now live.',
          ),
        ),
      );
      final router = GoRouter.of(context);
      router.go('/home');
      WidgetsBinding.instance.addPostFrameCallback((_) {
        router.push('/product/${created.id}', extra: created);
      });
    } else if (ref.read(postingProvider).insufficientWalletBalance) {
      await _showInsufficientBalanceDialog(allowance);
    }
  }

  Future<bool?> _showWalletDeductionDialog(PostingAllowance allowance) {
    return showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Confirm Wallet Deduction'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'You have used all 2 free posts for today. Publishing this additional item will deduct the posting fee from your wallet.',
            ),
            const SizedBox(height: 14),
            _DialogAmountRow(
              label: 'Posting Fee',
              value: Formatters.etb(allowance.paidPostFeeEtb),
            ),
            const SizedBox(height: 6),
            _DialogAmountRow(
              label: 'Current Wallet Balance',
              value: Formatters.etb(allowance.walletBalanceEtb),
            ),
            const SizedBox(height: 6),
            _DialogAmountRow(
              label: 'Balance After Post',
              value: Formatters.etb(
                allowance.walletBalanceEtb - allowance.paidPostFeeEtb,
              ),
              highlight: true,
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
            child: const Text('Confirm & Publish'),
          ),
        ],
      ),
    );
  }

  Future<void> _showInsufficientBalanceDialog(
    PostingAllowance allowance,
  ) async {
    final goTopUp = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Insufficient Wallet Balance'),
        content: Text(
          'Free posts remaining today: ${allowance.remainingFreeToday}/${allowance.dailyFreeLimit}\n'
          'Additional posting fee: ${Formatters.etb(allowance.paidPostFeeEtb)}.\n'
          'Wallet balance: ${Formatters.etb(allowance.walletBalanceEtb)}\n\n'
          'Your wallet balance is insufficient. Please top up your wallet to continue.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Later'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Top Up Wallet'),
          ),
        ],
      ),
    );
    if (goTopUp == true && mounted) {
      await context.push('/wallet/top-up');
      if (mounted) {
        ref.read(postingProvider.notifier).fetchAllowance();
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(postingProvider);
    final lang = ref.watch(localeProvider);
    final strings = AppStrings(lang);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Create Product'),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (state.hasSavedDraft && !_restoredDraftPrompted)
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: context.palette.warningSoft,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: context.palette.warning.withValues(alpha: 0.4),
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.restore_rounded,
                      color: context.palette.warning,
                    ),
                    const SizedBox(width: 10),
                    const Expanded(
                      child: Text(
                        'Saved draft found from your previous session.',
                        style: TextStyle(fontSize: 12.5),
                      ),
                    ),
                    TextButton(
                      onPressed: () {
                        final draft =
                            ref.read(postingProvider.notifier).loadSavedDraft();
                        if (draft != null) _applyDraft(draft);
                        setState(() => _restoredDraftPrompted = true);
                      },
                      child: const Text('Restore'),
                    ),
                  ],
                ),
              ),
            _AllowanceBanner(
              state: state,
              strings: strings,
              onRefresh: () =>
                  ref.read(postingProvider.notifier).fetchAllowance(),
              onTopUp: () => context.push('/wallet/top-up'),
            ),
            const SizedBox(height: 18),
            if (state.uploadFailed && state.error != null) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 14),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: context.palette.warningSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Upload interrupted. Your form data and images are preserved locally — tap Publish Product again to retry.',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: context.palette.warning,
                  ),
                ),
              ),
            ],
            ProductForm(
              key: _formKey,
              initialListingType: null,
              isSubmitting: state.isSubmitting,
              uploadProgress: state.uploadProgress,
              errorText: state.error,
              submitLabel: 'Publish Product',
              secondaryLabel: 'Preview',
              onSecondaryPressed: _preview,
              onSubmit: _publish,
              onChanged: (r) {
                ref.read(postingProvider.notifier).saveDraftLocally(_toDraft(r));
              },
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}

class _AllowanceBanner extends StatelessWidget {
  const _AllowanceBanner({
    required this.state,
    required this.strings,
    required this.onRefresh,
    required this.onTopUp,
  });

  final PostingState state;
  final AppStrings strings;
  final VoidCallback onRefresh;
  final VoidCallback onTopUp;

  @override
  Widget build(BuildContext context) {
    if (state.isLoadingAllowance && state.allowance == null) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(14),
          child: Row(
            children: [
              SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
              SizedBox(width: 12),
              Text('Checking daily free posting allowance...'),
            ],
          ),
        ),
      );
    }

    final allowance = state.allowance;
    if (allowance == null) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: context.palette.warningSoft,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Row(
          children: [
            Icon(
              Icons.info_outline_rounded,
              color: context.palette.warning,
            ),
            const SizedBox(width: 10),
            const Expanded(
              child: Text(
                'Could not fetch posting allowance from server. Connect online before publishing.',
                style: TextStyle(fontSize: 12.5),
              ),
            ),
            TextButton(onPressed: onRefresh, child: const Text('Retry')),
          ],
        ),
      );
    }

    final hasFree = allowance.canPostForFree;
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: hasFree
            ? context.palette.greenSoft
            : context.palette.warningSoft,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: hasFree
              ? context.palette.primaryGreen.withValues(alpha: 0.3)
              : context.palette.warning.withValues(alpha: 0.45),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                hasFree
                    ? Icons.verified_outlined
                    : Icons.account_balance_wallet_outlined,
                color: hasFree
                    ? ShiromedaColors.deepGreen
                    : ShiromedaColors.ethiopianGoldDark,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  '${strings.freePostsRemaining}: ${allowance.remainingFreeToday}/${allowance.dailyFreeLimit}',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 14,
                    color: hasFree
                        ? ShiromedaColors.deepGreen
                        : ShiromedaColors.ethiopianGoldDark,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          if (!hasFree) ...[
            Text(
              'Additional posting fee: ${Formatters.etb(allowance.paidPostFeeEtb)}.',
              style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 4),
            if (!allowance.hasSufficientBalance) ...[
              Text(
                strings.insufficientWalletMessage,
                style: const TextStyle(
                  fontSize: 12,
                  color: ShiromedaColors.error,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 6),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: ShiromedaColors.ethiopianGold,
                  foregroundColor: ShiromedaColors.deepGreenDark,
                  minimumSize: const Size(double.infinity, 40),
                ),
                onPressed: onTopUp,
                child: const Text('Top Up Wallet'),
              ),
            ] else
              Text(
                'Wallet balance: ${Formatters.etb(allowance.walletBalanceEtb)}',
                style: const TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                ),
              ),
          ] else
            Text(
              'Resets automatically every calendar day. Wallet balance: ${Formatters.etb(allowance.walletBalanceEtb)}',
              style: TextStyle(
                fontSize: 12,
                color: context.palette.primaryGreen,
              ),
            ),
        ],
      ),
    );
  }
}

class _DialogAmountRow extends StatelessWidget {
  const _DialogAmountRow({
    required this.label,
    required this.value,
    this.highlight = false,
  });

  final String label;
  final String value;
  final bool highlight;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(color: palette.secondaryText)),
        Text(
          value,
          style: TextStyle(
            fontWeight: FontWeight.w800,
            color: highlight ? palette.primaryGreen : null,
          ),
        ),
      ],
    );
  }
}
