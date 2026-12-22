import '../../models/banner_model.dart';
import '../../models/category_model.dart';
import '../../models/product_model.dart';
import '../../repositories/product_repository.dart';

/// Curated 10-product Ethiopian cultural sample catalog used when previewing
/// without a live Next.js backend connection.
abstract final class SampleCatalogData {
  static const List<PromoBanner> banners = [
    PromoBanner(
      id: 'banner-timket',
      title: 'Timket & Holiday Heritage',
      subtitle: 'Handwoven Kemis, Netela & ceremonial attire from master weavers.',
      imageUrl: 'assets/images/products/timket_banner.jpg',
      ctaLabel: 'Explore',
      occasion: 'Timket & Holidays',
    ),
    PromoBanner(
      id: 'banner-coffee',
      title: 'Traditional Coffee Ceremony',
      subtitle: 'Authentic Mesob baskets & handcrafted clay Jebena sets.',
      imageUrl: 'assets/images/products/coffee_ceremony.jpg',
      ctaLabel: 'Shop Crafts',
      occasion: 'All',
    ),
  ];

  static const List<CreatorSpotlight> creators = [
    CreatorSpotlight(
      id: 'seller-lydia',
      fullName: 'Lydia Habesha',
      username: 'lydia_habesha',
      rating: 4.9,
      isVerified: true,
      location: 'Addis Ababa',
    ),
    CreatorSpotlight(
      id: 'seller-kenenisa',
      fullName: 'Kenenisa Crafts',
      username: 'kenenisa_crafts',
      rating: 4.8,
      isVerified: true,
      location: 'Adama',
    ),
    CreatorSpotlight(
      id: 'seller-saba',
      fullName: 'Saba Boutique',
      username: 'saba_boutique',
      rating: 4.9,
      isVerified: true,
      location: 'Bole, Addis Ababa',
    ),
    CreatorSpotlight(
      id: 'seller-taitu',
      fullName: 'Taitu Heritage',
      username: 'taitu_heritage',
      rating: 4.7,
      isVerified: true,
      location: 'Gondar',
    ),
  ];

  static final List<ProductModel> products = [
    ProductModel(
      id: 'sample-1',
      title: 'Handwoven Raya Habesha Kemis',
      description:
          'Authentic hand-loomed white cotton Raya Habesha Kemis featuring vibrant emerald, gold, and burgundy diamond Tibeb embroidery with matching waist sash.',
      price: 1500,
      listingType: ListingType.rent,
      rentPeriod: 'day',
      category: 'Habesha Kemis',
      categoryId: 'habesha-kemis',
      occasion: 'Weddings',
      region: 'Tigray',
      images: const ['assets/images/products/raya_kemis.jpg'],
      thumbnailUrl: 'assets/images/products/raya_kemis.jpg',
      sizes: const ['S', 'M', 'L'],
      colors: const ['Ivory', 'Emerald', 'Gold'],
      condition: 'Handcrafted',
      location: 'Addis Ababa, Bole',
      rating: 4.9,
      reviewCount: 42,
      seller: const ProductSeller(
        id: 'seller-hanna',
        fullName: 'Hanna Tadesse',
        username: 'hanna_habesha',
        location: 'Addis Ababa, Ethiopia',
        phone: '+251911234567',
        isVerified: true,
        rating: 4.9,
      ),
      createdAt: DateTime(2026, 12, 20),
    ),
    ProductModel(
      id: 'sample-2',
      title: 'Traditional Woven Mesob & Jebena Set',
      description:
          'Handwoven natural grass Mesob dining basket paired with a seasoned black clay Ethiopian Jebena coffee pot, woven coaster, and serving cup.',
      price: 4800,
      listingType: ListingType.buy,
      category: 'Handmade Products',
      categoryId: 'handmade-products',
      occasion: 'Timket & Holidays',
      region: 'Oromo',
      images: const ['assets/images/products/mesob_jebena.jpg'],
      thumbnailUrl: 'assets/images/products/mesob_jebena.jpg',
      sizes: const ['Standard'],
      colors: const ['Natural Straw', 'Crimson', 'Black Clay'],
      condition: 'New',
      location: 'Addis Ababa, Shiromeda',
      rating: 4.9,
      reviewCount: 31,
      seller: const ProductSeller(
        id: 'seller-kenenisa',
        fullName: 'Kenenisa Crafts',
        username: 'kenenisa_crafts',
        location: 'Adama / Addis Ababa',
        phone: '+251912345678',
        isVerified: true,
        rating: 4.8,
      ),
      createdAt: DateTime(2026, 12, 20),
    ),
    ProductModel(
      id: 'sample-3',
      title: 'Gondar Style Habesha Kemis',
      description:
          'Regal Gondar ceremonial cotton gown adorned with wide golden-thread geometric Tibeb border down the front panel and flared cuffs.',
      price: 1800,
      listingType: ListingType.rent,
      rentPeriod: 'day',
      category: 'Habesha Kemis',
      categoryId: 'habesha-kemis',
      occasion: 'Timket & Holidays',
      region: 'Gondar',
      images: const ['assets/images/products/gondar_kemis.jpg'],
      thumbnailUrl: 'assets/images/products/gondar_kemis.jpg',
      sizes: const ['S', 'M', 'L', 'XL'],
      colors: const ['Pure White', 'Ethiopian Gold'],
      condition: 'Like New',
      location: 'Gondar & Addis Ababa',
      rating: 4.9,
      reviewCount: 28,
      seller: const ProductSeller(
        id: 'seller-fasil',
        fullName: 'Fasil Heritage',
        username: 'fasil_heritage',
        location: 'Gondar',
        phone: '+251913456789',
        isVerified: true,
        rating: 4.9,
      ),
      createdAt: DateTime(2026, 12, 19),
    ),
    ProductModel(
      id: 'sample-4',
      title: 'Silver Ethiopian Filigree Necklace',
      description:
          'Artisan-crafted sterling silver filigree Lalibela-inspired medallion pendant on a delicate Ethiopian chain.',
      price: 6500,
      listingType: ListingType.buy,
      category: 'Traditional Jewelry',
      categoryId: 'traditional-jewelry',
      occasion: 'Weddings',
      region: 'Gondar',
      images: const ['assets/images/products/filigree_necklace.jpg'],
      thumbnailUrl: 'assets/images/products/filigree_necklace.jpg',
      sizes: const ['45cm Chain'],
      colors: const ['Sterling Silver'],
      condition: 'Handcrafted',
      location: 'Addis Ababa, Piazza',
      rating: 4.8,
      reviewCount: 19,
      seller: const ProductSeller(
        id: 'seller-zewd',
        fullName: 'Zewd Jewelry',
        username: 'zewd_jewelry',
        location: 'Piazza, Addis Ababa',
        phone: '+251914567890',
        isVerified: true,
        rating: 4.8,
      ),
      createdAt: DateTime(2026, 12, 19),
    ),
    ProductModel(
      id: 'sample-5',
      title: "Yeha Men's Traditional Cotton Suit",
      description:
          'Breathable Ethiopian spun cotton shirt and tailored trousers finished with deep green and gold woven Tibeb along the collar and cuffs.',
      price: 5400,
      listingType: ListingType.buy,
      category: "Men's Traditional Clothing",
      categoryId: 'mens-traditional',
      occasion: 'Timket & Holidays',
      region: 'Tigray',
      images: const ['assets/images/products/mens_traditional.jpg'],
      thumbnailUrl: 'assets/images/products/mens_traditional.jpg',
      sizes: const ['M', 'L', 'XL'],
      colors: const ['White', 'Deep Green', 'Gold'],
      condition: 'New',
      location: 'Addis Ababa, Kazanchis',
      rating: 4.8,
      reviewCount: 24,
      seller: const ProductSeller(
        id: 'seller-saba',
        fullName: 'Saba Boutique',
        username: 'saba_boutique',
        location: 'Bole, Addis Ababa',
        phone: '+251915678901',
        isVerified: true,
        rating: 4.9,
      ),
      createdAt: DateTime(2026, 12, 18),
    ),
    ProductModel(
      id: 'sample-6',
      title: "Children's Holiday Habesha Kemis Set",
      description:
          'Soft handwoven cotton dress for children with bright emerald and Ethiopian gold Tibeb motifs, comfortable for Timket and family celebrations.',
      price: 2600,
      listingType: ListingType.buy,
      category: "Children's Clothing",
      categoryId: 'childrens-clothing',
      occasion: 'Timket & Holidays',
      region: 'Gurage',
      images: const ['assets/images/products/childrens_kemis.jpg'],
      thumbnailUrl: 'assets/images/products/childrens_kemis.jpg',
      sizes: const ['4Y', '6Y', '8Y', '10Y'],
      colors: const ['Cream', 'Gold', 'Emerald'],
      condition: 'New',
      location: 'Hawassa',
      rating: 4.9,
      reviewCount: 16,
      seller: const ProductSeller(
        id: 'seller-lydia',
        fullName: 'Lydia Habesha',
        username: 'lydia_habesha',
        location: 'Addis Ababa',
        phone: '+251916789012',
        isVerified: true,
        rating: 4.9,
      ),
      createdAt: DateTime(2026, 12, 18),
    ),
    ProductModel(
      id: 'sample-7',
      title: 'Handwoven Gold-Border Netela Shawl',
      description:
          'Featherlight double-layered Ethiopian shemma Netela shawl with shimmering gold and deep green Tibeb bands at both ends.',
      price: 2200,
      listingType: ListingType.buy,
      category: 'Cultural Accessories',
      categoryId: 'cultural-accessories',
      occasion: 'Timket & Holidays',
      region: 'Oromo',
      images: const ['assets/images/products/netela_shawl.jpg'],
      thumbnailUrl: 'assets/images/products/netela_shawl.jpg',
      sizes: const ['Full Length (280cm)'],
      colors: const ['Ivory', 'Gold', 'Forest Green'],
      condition: 'Handcrafted',
      location: 'Addis Ababa, Merkato',
      rating: 4.7,
      reviewCount: 35,
      seller: const ProductSeller(
        id: 'seller-taitu',
        fullName: 'Taitu Heritage',
        username: 'taitu_heritage',
        location: 'Gondar',
        phone: '+251917890123',
        isVerified: true,
        rating: 4.7,
      ),
      createdAt: DateTime(2026, 12, 17),
    ),
    ProductModel(
      id: 'sample-8',
      title: 'Ethiopian Leather & Tibeb Tote Bag',
      description:
          'Full-grain Ethiopian highland brown leather tote inlaid with an authentic hand-loomed Habesha Tibeb fabric panel.',
      price: 3900,
      listingType: ListingType.buy,
      category: 'Bags',
      categoryId: 'bags',
      occasion: 'All',
      region: 'Oromo',
      images: const ['assets/images/products/tibeb_bag.jpg'],
      thumbnailUrl: 'assets/images/products/tibeb_bag.jpg',
      sizes: const ['Medium Tote'],
      colors: const ['Cognac Brown', 'Gold Trim'],
      condition: 'New',
      location: 'Addis Ababa, Sarbet',
      rating: 4.8,
      reviewCount: 21,
      seller: const ProductSeller(
        id: 'seller-kenenisa',
        fullName: 'Kenenisa Crafts',
        username: 'kenenisa_crafts',
        location: 'Adama',
        phone: '+251912345678',
        isVerified: true,
        rating: 4.8,
      ),
      createdAt: DateTime(2026, 12, 16),
    ),
    ProductModel(
      id: 'sample-9',
      title: 'Artisan Leather & Tibeb Sandals',
      description:
          'Hand-stitched tan Ethiopian leather sandals accented with woven geometric Tibeb straps and cushioned sole for all-day comfort.',
      price: 2950,
      listingType: ListingType.buy,
      category: 'Shoes',
      categoryId: 'shoes',
      occasion: 'All',
      region: 'Gurage',
      images: const ['assets/images/products/ethiopian_shoes.jpg'],
      thumbnailUrl: 'assets/images/products/ethiopian_shoes.jpg',
      sizes: const ['38', '39', '40', '41', '42'],
      colors: const ['Tan Leather', 'Woven Gold'],
      condition: 'New',
      location: 'Bahir Dar',
      rating: 4.7,
      reviewCount: 14,
      seller: const ProductSeller(
        id: 'seller-saba',
        fullName: 'Saba Boutique',
        username: 'saba_boutique',
        location: 'Addis Ababa',
        phone: '+251915678901',
        isVerified: true,
        rating: 4.9,
      ),
      createdAt: DateTime(2026, 12, 15),
    ),
    ProductModel(
      id: 'sample-10',
      title: "Modern Two-Piece Women's Habesha Set",
      description:
          'Contemporary two-piece ivory Habesha cotton tunic and wrap skirt embroidered with emerald and gold geometric heritage borders.',
      price: 2100,
      listingType: ListingType.rent,
      rentPeriod: 'day',
      category: "Women's Habesha Clothing",
      categoryId: 'womens-habesha',
      occasion: 'Weddings',
      region: 'Gurage',
      images: const ['assets/images/products/womens_habesha.jpg'],
      thumbnailUrl: 'assets/images/products/womens_habesha.jpg',
      sizes: const ['S', 'M', 'L'],
      colors: const ['Ivory', 'Emerald', 'Gold'],
      condition: 'Handcrafted',
      location: 'Addis Ababa, CMC',
      rating: 4.9,
      reviewCount: 33,
      seller: const ProductSeller(
        id: 'seller-hanna',
        fullName: 'Hanna Tadesse',
        username: 'hanna_habesha',
        location: 'Addis Ababa, Ethiopia',
        phone: '+251911234567',
        isVerified: true,
        rating: 4.9,
      ),
      createdAt: DateTime(2026, 12, 14),
    ),
  ];

  static HomeFeedData buildHomeFeed() {
    return HomeFeedData(
      banners: banners,
      categories: CategoryModel.canonicalCategories,
      recentProducts: products,
      trendingProducts: [products[2], products[3], products[4], products[7]],
      recommendedProducts: [products[0], products[1], products[6], products[9]],
      newArrivals: [products[5], products[8], products[7], products[4]],
      featuredKemis: [products[0], products[2], products[9], products[5]],
      nearbyProducts: [products[1], products[3], products[0], products[6]],
    );
  }

  static List<ProductModel> filterProducts(ProductQuery query) {
    Iterable<ProductModel> list = products;

    if (query.category != null && query.category!.isNotEmpty) {
      list = list.where(
        (p) =>
            p.categoryId == query.category ||
            p.category.toLowerCase() == query.category!.toLowerCase(),
      );
    }
    if (query.occasion != null &&
        query.occasion!.isNotEmpty &&
        query.occasion != 'All') {
      list = list.where((p) => p.occasion == query.occasion);
    }
    if (query.region != null && query.region!.isNotEmpty) {
      list = list.where((p) => p.region == query.region);
    }
    if (query.listingType != null) {
      list = list.where((p) => p.listingType == query.listingType);
    }
    if (query.minPrice != null) {
      list = list.where((p) => p.price >= query.minPrice!);
    }
    if (query.maxPrice != null) {
      list = list.where((p) => p.price <= query.maxPrice!);
    }
    if (query.query != null && query.query!.trim().isNotEmpty) {
      final q = query.query!.trim().toLowerCase();
      list = list.where(
        (p) =>
            p.title.toLowerCase().contains(q) ||
            p.category.toLowerCase().contains(q) ||
            p.location.toLowerCase().contains(q) ||
            (p.seller?.fullName.toLowerCase().contains(q) ?? false),
      );
    }

    final result = list.toList();
    switch (query.sort) {
      case 'price_asc':
        result.sort((a, b) => a.price.compareTo(b.price));
        break;
      case 'price_desc':
        result.sort((a, b) => b.price.compareTo(a.price));
        break;
      case 'popular':
        result.sort((a, b) => b.reviewCount.compareTo(a.reviewCount));
        break;
      default:
        break;
    }
    return result;
  }
}
