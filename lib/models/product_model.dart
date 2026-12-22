import 'package:flutter/foundation.dart';
import '../core/utils/json_helpers.dart';
import '../features/products/models/product_location_model.dart';

enum ListingType {
  buy('buy', 'Buy'),
  rent('rent', 'Rent');

  const ListingType(this.value, this.label);
  final String value;
  final String label;

  static ListingType fromString(String? raw) {
    final v = raw?.toLowerCase().trim();
    if (v == 'rent') return ListingType.rent;
    return ListingType.buy;
  }
}

enum ProductStatus {
  draft('draft', 'Draft'),
  pending('pending', 'Pending Approval'),
  active('active', 'Active'),
  sold('sold', 'Sold Out'),
  rejected('rejected', 'Rejected'),
  expired('expired', 'Expired'),
  suspended('suspended', 'Suspended');

  const ProductStatus(this.value, this.label);
  final String value;
  final String label;

  static ProductStatus fromString(String? raw) {
    switch (raw?.toLowerCase().trim()) {
      case 'draft':
        return ProductStatus.draft;
      case 'pending':
      case 'pending_approval':
        return ProductStatus.pending;
      case 'rejected':
        return ProductStatus.rejected;
      case 'sold':
      case 'sold_out':
        return ProductStatus.sold;
      case 'expired':
        return ProductStatus.expired;
      case 'suspended':
        return ProductStatus.suspended;
      default:
        return ProductStatus.active;
    }
  }
}

@immutable
class ProductSeller {
  const ProductSeller({
    required this.id,
    required this.fullName,
    this.username,
    this.avatarUrl,
    this.location,
    this.phone,
    this.isVerified = false,
    this.rating = 0,
  });

  final String id;
  final String fullName;
  final String? username;
  final String? avatarUrl;
  final String? location;
  final String? phone;
  final bool isVerified;
  final double rating;

  factory ProductSeller.fromJson(Map<String, dynamic> json) {
    return ProductSeller(
      id: JsonHelpers.str(json, ['id', '_id', 'sellerId']),
      fullName: JsonHelpers.str(json, ['fullName', 'full_name', 'name'], 'Shiromeda Seller'),
      username: JsonHelpers.strOrNull(json, ['username', 'handle']),
      avatarUrl: JsonHelpers.strOrNull(json, ['avatarUrl', 'avatar_url', 'image']),
      location: JsonHelpers.strOrNull(json, ['location', 'city']),
      phone: JsonHelpers.strOrNull(json, ['phone', 'phoneNumber', 'contactPhone']),
      isVerified: JsonHelpers.boolean(json, ['isVerified', 'is_verified', 'verified']),
      rating: JsonHelpers.dbl(json, ['rating', 'averageRating']),
    );
  }
}

@immutable
class ProductModel {
  const ProductModel({
    required this.id,
    required this.title,
    required this.description,
    required this.price,
    required this.category,
    required this.location,
    this.listingType = ListingType.buy,
    this.rentPeriod,
    this.securityDeposit,
    this.minimumRentalDuration,
    this.maximumRentalDuration,
    this.rentalTerms,
    this.deliveryOptions,
    this.availabilityStatus = 'available',
    this.categoryId,
    this.occasion,
    this.region,
    this.locationDetails,
    this.brand,
    this.material,
    this.targetAudience,
    this.productType,
    this.quantity = 1,
    this.trackQuantity = false,
    this.images = const [],
    this.thumbnailUrl,
    this.sizes = const [],
    this.colors = const [],
    this.condition = 'New',
    this.status = ProductStatus.active,
    this.isAvailable = true,
    this.isWishlisted = false,
    this.rating = 0,
    this.reviewCount = 0,
    this.viewsCount = 0,
    this.ownerId,
    this.seller,
    this.rejectionReason,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String title;
  final String description;
  final double price;
  final ListingType listingType;
  final String? rentPeriod;
  final double? securityDeposit;
  final String? minimumRentalDuration;
  final String? maximumRentalDuration;
  final String? rentalTerms;
  final String? deliveryOptions;
  final String availabilityStatus;
  final String category;
  final String? categoryId;
  final String? occasion;
  final String? region;
  final ProductLocationModel? locationDetails;
  final String? brand;
  final String? material;
  final String? targetAudience;
  final String? productType;
  final int quantity;
  final bool trackQuantity;
  final List<String> images;
  final String? thumbnailUrl;
  final List<String> sizes;
  final List<String> colors;
  final String condition;
  final String location;
  final ProductStatus status;
  final bool isAvailable;
  final bool isWishlisted;
  final double rating;
  final int reviewCount;
  final int viewsCount;
  final String? ownerId;
  final ProductSeller? seller;
  final String? rejectionReason;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  String? get primaryImage =>
      thumbnailUrl ?? (images.isNotEmpty ? images.first : null);

  bool get isSoldOut => status == ProductStatus.sold;

  bool get isOutOfStock => trackQuantity && quantity <= 0;

  bool get canPurchaseOrContact =>
      status == ProductStatus.active && isAvailable && !isOutOfStock;

  String get publicLocationText =>
      locationDetails?.publicDisplay ??
      (region != null && region!.isNotEmpty && !location.contains(region!)
          ? '$location, $region, Ethiopia'
          : location);

  factory ProductModel.fromJson(Map<String, dynamic> json) {
    final sellerRaw = json['seller'] ?? json['user'] ?? json['owner'];
    final seller = sellerRaw is Map<String, dynamic>
        ? ProductSeller.fromJson(sellerRaw)
        : (JsonHelpers.strOrNull(json, ['sellerName', 'seller_name']) != null
            ? ProductSeller(
                id: JsonHelpers.str(json, ['sellerId', 'seller_id', 'userId']),
                fullName: JsonHelpers.str(json, ['sellerName', 'seller_name']),
                avatarUrl: JsonHelpers.strOrNull(json, ['sellerAvatar']),
                phone: JsonHelpers.strOrNull(json, ['sellerPhone', 'contactPhone']),
                isVerified: JsonHelpers.boolean(json, ['sellerVerified']),
                rating: JsonHelpers.dbl(json, ['sellerRating']),
              )
            : null);

    final catRaw = json['category'];
    final categoryName = catRaw is Map<String, dynamic>
        ? JsonHelpers.str(catRaw, ['name', 'title'], 'Habesha Kemis')
        : JsonHelpers.str(json, ['categoryName', 'category'], 'Habesha Kemis');
    final categoryId = catRaw is Map<String, dynamic>
        ? JsonHelpers.strOrNull(catRaw, ['id', '_id', 'slug'])
        : JsonHelpers.strOrNull(json, ['categoryId', 'category_id']);

    final locRaw = json['locationDetails'] ?? json['structuredLocation'];
    final rawLocationString = JsonHelpers.str(
      json,
      ['location', 'city'],
      locRaw is Map<String, dynamic>
          ? JsonHelpers.str(locRaw, ['city', 'displayLocation'], 'Addis Ababa')
          : 'Addis Ababa',
    );
    final locationDetails = locRaw is Map<String, dynamic>
        ? ProductLocationModel.fromJson(locRaw)
        : ProductLocationModel.fromDisplayString(rawLocationString);

    final hasQty = json.containsKey('quantity') ||
        json.containsKey('stock') ||
        json.containsKey('availableQuantity');
    final parsedQuantity = JsonHelpers.integer(
      json,
      ['quantity', 'availableQuantity', 'stock'],
      1,
    );

    final parsedStatus = ProductStatus.fromString(
      JsonHelpers.strOrNull(json, ['status']),
    );
    final parsedAvailable = JsonHelpers.boolean(
      json,
      ['isAvailable', 'available'],
      parsedStatus == ProductStatus.active,
    );

    return ProductModel(
      id: JsonHelpers.str(json, ['id', '_id']),
      title: JsonHelpers.str(json, ['title', 'name']),
      description: JsonHelpers.str(json, ['description']),
      price: JsonHelpers.dbl(json, ['price', 'amount']),
      listingType: ListingType.fromString(
        JsonHelpers.strOrNull(json, ['listingType', 'listing_type', 'type']),
      ),
      rentPeriod: JsonHelpers.strOrNull(json, ['rentPeriod', 'rent_period']),
      securityDeposit:
          json['securityDeposit'] != null || json['security_deposit'] != null
              ? JsonHelpers.dbl(json, ['securityDeposit', 'security_deposit'])
              : null,
      minimumRentalDuration: JsonHelpers.strOrNull(
        json,
        ['minimumRentalDuration', 'minimum_rental_duration'],
      ),
      maximumRentalDuration: JsonHelpers.strOrNull(
        json,
        ['maximumRentalDuration', 'maximum_rental_duration'],
      ),
      rentalTerms: JsonHelpers.strOrNull(json, ['rentalTerms', 'rental_terms']),
      deliveryOptions: JsonHelpers.strOrNull(
        json,
        ['deliveryOptions', 'delivery_options'],
      ),
      availabilityStatus: JsonHelpers.str(
        json,
        ['availabilityStatus', 'availability_status'],
        'available',
      ),
      category: categoryName,
      categoryId: categoryId,
      occasion: JsonHelpers.strOrNull(json, ['occasion']),
      region: JsonHelpers.strOrNull(json, ['region']) ?? locationDetails.region,
      locationDetails: locationDetails,
      brand: JsonHelpers.strOrNull(json, ['brand']),
      material: JsonHelpers.strOrNull(json, ['material', 'fabric']),
      targetAudience: JsonHelpers.strOrNull(json, ['targetAudience', 'gender']),
      productType: JsonHelpers.strOrNull(json, ['productType', 'subCategory']),
      quantity: parsedQuantity,
      trackQuantity: JsonHelpers.boolean(json, ['trackQuantity'], hasQty),
      images: JsonHelpers.stringList(json, ['images', 'imageUrls', 'gallery']),
      thumbnailUrl: JsonHelpers.strOrNull(json, ['thumbnailUrl', 'thumbnail', 'coverImage']),
      sizes: JsonHelpers.stringList(json, ['sizes', 'availableSizes', 'size']),
      colors: JsonHelpers.stringList(json, ['colors', 'availableColors', 'color']),
      condition: JsonHelpers.str(json, ['condition'], 'New'),
      location: rawLocationString,
      status: parsedStatus,
      isAvailable: parsedAvailable,
      isWishlisted: JsonHelpers.boolean(json, ['isWishlisted', 'wishlisted', 'isSaved']),
      rating: JsonHelpers.dbl(json, ['rating', 'averageRating']),
      reviewCount: JsonHelpers.integer(json, ['reviewCount', 'reviewsCount']),
      viewsCount: JsonHelpers.integer(json, ['viewsCount', 'views', 'viewCount']),
      ownerId: JsonHelpers.strOrNull(json, ['ownerId', 'sellerId', 'userId']) ??
          seller?.id,
      seller: seller,
      rejectionReason: JsonHelpers.strOrNull(json, ['rejectionReason', 'rejection_reason']),
      createdAt: JsonHelpers.dateTime(json, ['createdAt', 'created_at']),
      updatedAt: JsonHelpers.dateTime(json, ['updatedAt', 'updated_at']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'price': price,
        'listingType': listingType.value,
        'rentPeriod': rentPeriod,
        if (securityDeposit != null) 'securityDeposit': securityDeposit,
        if (minimumRentalDuration != null)
          'minimumRentalDuration': minimumRentalDuration,
        if (maximumRentalDuration != null)
          'maximumRentalDuration': maximumRentalDuration,
        if (rentalTerms != null) 'rentalTerms': rentalTerms,
        if (deliveryOptions != null) 'deliveryOptions': deliveryOptions,
        'availabilityStatus': availabilityStatus,
        'category': category,
        'categoryId': categoryId,
        'occasion': occasion,
        'region': region,
        if (locationDetails != null)
          'locationDetails': locationDetails!.toJson(includePrivateCoordinates: false),
        if (brand != null) 'brand': brand,
        if (material != null) 'material': material,
        if (targetAudience != null) 'targetAudience': targetAudience,
        if (productType != null) 'productType': productType,
        'quantity': quantity,
        'trackQuantity': trackQuantity,
        'images': images,
        'thumbnailUrl': thumbnailUrl,
        'sizes': sizes,
        'colors': colors,
        'condition': condition,
        'location': location,
        'status': status.value,
        'isAvailable': isAvailable,
        'isWishlisted': isWishlisted,
        'rating': rating,
        'reviewCount': reviewCount,
        'viewsCount': viewsCount,
        if (ownerId != null) 'ownerId': ownerId,
        if (rejectionReason != null) 'rejectionReason': rejectionReason,
        if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
        if (updatedAt != null) 'updatedAt': updatedAt!.toIso8601String(),
      };

  ProductModel copyWith({
    String? title,
    String? description,
    double? price,
    ListingType? listingType,
    String? rentPeriod,
    double? securityDeposit,
    String? minimumRentalDuration,
    String? maximumRentalDuration,
    String? rentalTerms,
    String? deliveryOptions,
    String? availabilityStatus,
    String? category,
    String? categoryId,
    String? region,
    ProductLocationModel? locationDetails,
    String? brand,
    String? material,
    String? targetAudience,
    String? productType,
    int? quantity,
    bool? trackQuantity,
    List<String>? images,
    String? thumbnailUrl,
    List<String>? sizes,
    List<String>? colors,
    String? condition,
    String? location,
    ProductStatus? status,
    bool? isAvailable,
    bool? isWishlisted,
  }) {
    return ProductModel(
      id: id,
      title: title ?? this.title,
      description: description ?? this.description,
      price: price ?? this.price,
      listingType: listingType ?? this.listingType,
      rentPeriod: rentPeriod ?? this.rentPeriod,
      securityDeposit: securityDeposit ?? this.securityDeposit,
      minimumRentalDuration:
          minimumRentalDuration ?? this.minimumRentalDuration,
      maximumRentalDuration:
          maximumRentalDuration ?? this.maximumRentalDuration,
      rentalTerms: rentalTerms ?? this.rentalTerms,
      deliveryOptions: deliveryOptions ?? this.deliveryOptions,
      availabilityStatus: availabilityStatus ?? this.availabilityStatus,
      category: category ?? this.category,
      categoryId: categoryId ?? this.categoryId,
      occasion: occasion,
      region: region ?? this.region,
      locationDetails: locationDetails ?? this.locationDetails,
      brand: brand ?? this.brand,
      material: material ?? this.material,
      targetAudience: targetAudience ?? this.targetAudience,
      productType: productType ?? this.productType,
      quantity: quantity ?? this.quantity,
      trackQuantity: trackQuantity ?? this.trackQuantity,
      images: images ?? this.images,
      thumbnailUrl: thumbnailUrl ?? this.thumbnailUrl,
      sizes: sizes ?? this.sizes,
      colors: colors ?? this.colors,
      condition: condition ?? this.condition,
      location: location ?? this.location,
      status: status ?? this.status,
      isAvailable: isAvailable ?? this.isAvailable,
      isWishlisted: isWishlisted ?? this.isWishlisted,
      rating: rating,
      reviewCount: reviewCount,
      viewsCount: viewsCount,
      ownerId: ownerId,
      seller: seller,
      rejectionReason: rejectionReason,
      createdAt: createdAt,
      updatedAt: updatedAt,
    );
  }
}
