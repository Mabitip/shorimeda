import 'dart:io';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:uuid/uuid.dart';
import '../core/network/api_exception.dart';
import '../core/utils/local_media_helper.dart';
import '../features/products/models/product_location_model.dart';
import '../models/posting_allowance_model.dart';
import '../models/product_model.dart';
import 'auth_provider.dart';
import 'core_providers.dart';

class PostingDraft {
  const PostingDraft({
    this.title = '',
    this.description = '',
    this.categoryId = 'habesha-kemis',
    this.listingType = ListingType.buy,
    this.rentPeriod = 'day',
    this.securityDepositText = '',
    this.minimumRentalDuration = '1 day',
    this.maximumRentalDuration = '',
    this.rentalTerms = '',
    this.deliveryOptions = 'Pickup & Delivery',
    this.availabilityStatus = 'available',
    this.priceText = '',
    this.sizes = const [],
    this.colors = const [],
    this.condition = 'New',
    this.location = 'Addis Ababa',
    this.locationDetails,
    this.brand = '',
    this.material = '',
    this.quantity = 1,
    this.targetAudience = 'Women',
    this.productType = '',
    this.sellerPhone = '',
    this.localImagePaths = const [],
    this.uploadedImageUrls = const [],
    this.idempotencyKey = '',
  });

  final String title;
  final String description;
  final String categoryId;
  final ListingType listingType;
  final String rentPeriod;
  final String securityDepositText;
  final String minimumRentalDuration;
  final String maximumRentalDuration;
  final String rentalTerms;
  final String deliveryOptions;
  final String availabilityStatus;
  final String priceText;
  final List<String> sizes;
  final List<String> colors;
  final String condition;
  final String location;
  final ProductLocationModel? locationDetails;
  final String brand;
  final String material;
  final int quantity;
  final String targetAudience;
  final String productType;
  final String sellerPhone;
  final List<String> localImagePaths;
  final List<String> uploadedImageUrls;
  final String idempotencyKey;

  Map<String, dynamic> toJson() => {
        'title': title,
        'description': description,
        'categoryId': categoryId,
        'listingType': listingType.value,
        'rentPeriod': rentPeriod,
        'securityDepositText': securityDepositText,
        'minimumRentalDuration': minimumRentalDuration,
        'maximumRentalDuration': maximumRentalDuration,
        'rentalTerms': rentalTerms,
        'deliveryOptions': deliveryOptions,
        'availabilityStatus': availabilityStatus,
        'priceText': priceText,
        'sizes': sizes,
        'colors': colors,
        'condition': condition,
        'location': location,
        if (locationDetails != null) 'locationDetails': locationDetails!.toJson(),
        'brand': brand,
        'material': material,
        'quantity': quantity,
        'targetAudience': targetAudience,
        'productType': productType,
        'sellerPhone': sellerPhone,
        'localImagePaths': localImagePaths,
        'uploadedImageUrls': uploadedImageUrls,
        'idempotencyKey': idempotencyKey,
      };

  factory PostingDraft.fromJson(Map<String, dynamic> json) {
    final locRaw = json['locationDetails'];
    return PostingDraft(
      title: json['title']?.toString() ?? '',
      description: json['description']?.toString() ?? '',
      categoryId: json['categoryId']?.toString() ?? 'habesha-kemis',
      listingType: ListingType.fromString(json['listingType']?.toString()),
      rentPeriod: json['rentPeriod']?.toString() ?? 'day',
      securityDepositText: json['securityDepositText']?.toString() ?? '',
      minimumRentalDuration:
          json['minimumRentalDuration']?.toString() ?? '1 day',
      maximumRentalDuration: json['maximumRentalDuration']?.toString() ?? '',
      rentalTerms: json['rentalTerms']?.toString() ?? '',
      deliveryOptions:
          json['deliveryOptions']?.toString() ?? 'Pickup & Delivery',
      availabilityStatus:
          json['availabilityStatus']?.toString() ?? 'available',
      priceText: json['priceText']?.toString() ?? '',
      sizes: (json['sizes'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      colors: (json['colors'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      condition: json['condition']?.toString() ?? 'New',
      location: json['location']?.toString() ?? 'Addis Ababa',
      locationDetails: locRaw is Map<String, dynamic>
          ? ProductLocationModel.fromJson(locRaw)
          : null,
      brand: json['brand']?.toString() ?? '',
      material: json['material']?.toString() ?? '',
      quantity: (json['quantity'] is num) ? (json['quantity'] as num).toInt() : 1,
      targetAudience: json['targetAudience']?.toString() ?? 'Women',
      productType: json['productType']?.toString() ?? '',
      sellerPhone: json['sellerPhone']?.toString() ?? '',
      localImagePaths: (json['localImagePaths'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .where(LocalMediaHelper.existsSync)
              .toList() ??
          const [],
      uploadedImageUrls: (json['uploadedImageUrls'] as List<dynamic>?)
              ?.map((e) => e.toString())
              .toList() ??
          const [],
      idempotencyKey:
          json['idempotencyKey']?.toString() ?? const Uuid().v4(),
    );
  }
}

class PostingState {
  const PostingState({
    this.allowance,
    this.isLoadingAllowance = false,
    this.isSubmitting = false,
    this.uploadProgress = 0,
    this.error,
    this.uploadFailed = false,
    this.insufficientWalletBalance = false,
    this.hasSavedDraft = false,
  });

  final PostingAllowance? allowance;
  final bool isLoadingAllowance;
  final bool isSubmitting;
  final double uploadProgress;
  final String? error;
  final bool uploadFailed;
  final bool insufficientWalletBalance;
  final bool hasSavedDraft;

  PostingState copyWith({
    PostingAllowance? allowance,
    bool? isLoadingAllowance,
    bool? isSubmitting,
    double? uploadProgress,
    String? error,
    bool clearError = false,
    bool? uploadFailed,
    bool? insufficientWalletBalance,
    bool? hasSavedDraft,
  }) {
    return PostingState(
      allowance: allowance ?? this.allowance,
      isLoadingAllowance: isLoadingAllowance ?? this.isLoadingAllowance,
      isSubmitting: isSubmitting ?? this.isSubmitting,
      uploadProgress: uploadProgress ?? this.uploadProgress,
      error: clearError ? null : (error ?? this.error),
      uploadFailed: clearError ? false : (uploadFailed ?? this.uploadFailed),
      insufficientWalletBalance:
          insufficientWalletBalance ?? this.insufficientWalletBalance,
      hasSavedDraft: hasSavedDraft ?? this.hasSavedDraft,
    );
  }
}

final postingProvider = NotifierProvider<PostingNotifier, PostingState>(
  PostingNotifier.new,
);

class PostingNotifier extends Notifier<PostingState> {
  static const _uuid = Uuid();

  @override
  PostingState build() {
    final draft = ref.read(localCacheServiceProvider).getProductDraft();
    return PostingState(hasSavedDraft: draft != null);
  }

  /// Always queries the backend for authoritative daily free posts & wallet balance.
  Future<PostingAllowance?> fetchAllowance() async {
    state = state.copyWith(isLoadingAllowance: true, clearError: true);
    try {
      final allowance =
          await ref.read(productRepositoryProvider).fetchPostingAllowance();
      ref
          .read(authProvider.notifier)
          .updateLocalWalletBalance(allowance.walletBalanceEtb);
      state = state.copyWith(
        allowance: allowance,
        isLoadingAllowance: false,
      );
      return allowance;
    } on ApiException catch (e) {
      state = state.copyWith(isLoadingAllowance: false, error: e.message);
      return null;
    }
  }

  PostingDraft? loadSavedDraft() {
    final raw = ref.read(localCacheServiceProvider).getProductDraft();
    if (raw == null) return null;
    return PostingDraft.fromJson(raw);
  }

  Future<void> saveDraftLocally(PostingDraft draft) async {
    final ensured = draft.idempotencyKey.isEmpty
        ? PostingDraft(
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
            sizes: draft.sizes,
            colors: draft.colors,
            condition: draft.condition,
            location: draft.location,
            locationDetails: draft.locationDetails,
            brand: draft.brand,
            material: draft.material,
            quantity: draft.quantity,
            targetAudience: draft.targetAudience,
            productType: draft.productType,
            sellerPhone: draft.sellerPhone,
            localImagePaths: draft.localImagePaths,
            uploadedImageUrls: draft.uploadedImageUrls,
            idempotencyKey: _uuid.v4(),
          )
        : draft;
    await ref.read(localCacheServiceProvider).saveProductDraft(ensured.toJson());
    state = state.copyWith(hasSavedDraft: true);
  }

  Future<void> clearSavedDraft() async {
    await ref.read(localCacheServiceProvider).clearProductDraft();
    state = state.copyWith(hasSavedDraft: false);
  }

  Future<ProductModel?> submitProduct({
    required PostingDraft draft,
    required bool confirmWalletDeduction,
    bool isDraft = false,
  }) async {
    if (state.isSubmitting) return null;
    state = state.copyWith(
      isSubmitting: true,
      uploadProgress: 0,
      clearError: true,
      uploadFailed: false,
      insufficientWalletBalance: false,
    );

    final repo = ref.read(productRepositoryProvider);
    final idempotencyKey =
        draft.idempotencyKey.isNotEmpty ? draft.idempotencyKey : _uuid.v4();

    // Persist draft before attempting network upload so power/connection drops
    // never lose the user's listing details.
    await saveDraftLocally(
      PostingDraft(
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
        sizes: draft.sizes,
        colors: draft.colors,
        condition: draft.condition,
        location: draft.location,
        locationDetails: draft.locationDetails,
        brand: draft.brand,
        material: draft.material,
        quantity: draft.quantity,
        targetAudience: draft.targetAudience,
        productType: draft.productType,
        sellerPhone: draft.sellerPhone,
        localImagePaths: draft.localImagePaths,
        uploadedImageUrls: draft.uploadedImageUrls,
        idempotencyKey: idempotencyKey,
      ),
    );

    var uploadedUrls = List<String>.from(draft.uploadedImageUrls);
    try {
      final imageFiles = draft.localImagePaths
          .where(LocalMediaHelper.existsSync)
          .map(File.new)
          .toList();

      if (imageFiles.isNotEmpty && uploadedUrls.isEmpty) {
        uploadedUrls = await repo.uploadProductImages(
          imageFiles,
          onProgress: (p) => state = state.copyWith(uploadProgress: p * 0.8),
        );
        // Save uploaded URLs to draft so retry after partial failure skips re-upload.
        await saveDraftLocally(
          PostingDraft(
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
            sizes: draft.sizes,
            colors: draft.colors,
            condition: draft.condition,
            location: draft.location,
            locationDetails: draft.locationDetails,
            brand: draft.brand,
            material: draft.material,
            quantity: draft.quantity,
            targetAudience: draft.targetAudience,
            productType: draft.productType,
            sellerPhone: draft.sellerPhone,
            localImagePaths: draft.localImagePaths,
            uploadedImageUrls: uploadedUrls,
            idempotencyKey: idempotencyKey,
          ),
        );
      }

      state = state.copyWith(uploadProgress: 0.9);

      final created = await repo.createProduct(
        title: draft.title,
        description: draft.description,
        categoryId: draft.categoryId,
        price: double.parse(draft.priceText.trim()),
        listingType: draft.listingType,
        rentPeriod:
            draft.listingType == ListingType.rent ? draft.rentPeriod : null,
        securityDeposit: draft.listingType == ListingType.rent
            ? double.tryParse(draft.securityDepositText.trim())
            : null,
        minimumRentalDuration: draft.listingType == ListingType.rent
            ? draft.minimumRentalDuration
            : null,
        maximumRentalDuration: draft.listingType == ListingType.rent
            ? draft.maximumRentalDuration
            : null,
        rentalTerms:
            draft.listingType == ListingType.rent ? draft.rentalTerms : null,
        deliveryOptions: draft.deliveryOptions,
        availabilityStatus: draft.availabilityStatus,
        imageUrls: uploadedUrls,
        sizes: draft.sizes,
        colors: draft.colors,
        condition: draft.condition,
        location: draft.locationDetails?.shortDisplay ?? draft.location,
        locationDetails: draft.locationDetails,
        brand: draft.brand,
        material: draft.material,
        quantity: draft.quantity,
        targetAudience: draft.targetAudience,
        productType: draft.productType,
        sellerPhone: draft.sellerPhone,
        isDraft: isDraft,
        confirmWalletDeduction: confirmWalletDeduction,
        idempotencyKey: idempotencyKey,
      );

      await clearSavedDraft();
      await fetchAllowance();
      await ref.read(authProvider.notifier).refreshUser();

      state = state.copyWith(isSubmitting: false, uploadProgress: 1.0);
      return created;
    } on ApiException catch (e) {
      state = state.copyWith(
        isSubmitting: false,
        error: e.message,
        uploadFailed: e.isNetworkIssue || uploadedUrls.isEmpty,
        insufficientWalletBalance: e.kind == ApiErrorKind.insufficientFunds,
      );
      return null;
    }
  }
}
