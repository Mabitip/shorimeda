import 'package:flutter/foundation.dart';
import '../core/utils/json_helpers.dart';

@immutable
class CategoryModel {
  const CategoryModel({
    required this.id,
    required this.slug,
    required this.name,
    this.imageUrl,
    this.productCount = 0,
  });

  final String id;
  final String slug;
  final String name;
  final String? imageUrl;
  final int productCount;

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    return CategoryModel(
      id: JsonHelpers.str(json, ['id', '_id', 'slug']),
      slug: JsonHelpers.str(json, ['slug', 'id']),
      name: JsonHelpers.str(json, ['name', 'title']),
      imageUrl: JsonHelpers.strOrNull(json, ['imageUrl', 'image_url', 'image']),
      productCount: JsonHelpers.integer(json, ['productCount', 'product_count', 'count']),
    );
  }

  /// Canonical Shiromeda marketplace categories from the specification.
  static const List<CategoryModel> canonicalCategories = [
    CategoryModel(
      id: 'womens-habesha',
      slug: 'womens-habesha',
      name: "Women's Habesha Clothing",
      imageUrl: 'assets/images/products/womens_habesha.jpg',
    ),
    CategoryModel(
      id: 'mens-traditional',
      slug: 'mens-traditional',
      name: "Men's Traditional Clothing",
      imageUrl: 'assets/images/products/mens_traditional.jpg',
    ),
    CategoryModel(
      id: 'childrens-clothing',
      slug: 'childrens-clothing',
      name: "Children's Clothing",
      imageUrl: 'assets/images/products/childrens_kemis.jpg',
    ),
    CategoryModel(
      id: 'habesha-kemis',
      slug: 'habesha-kemis',
      name: 'Habesha Kemis',
      imageUrl: 'assets/images/products/raya_kemis.jpg',
    ),
    CategoryModel(
      id: 'cultural-accessories',
      slug: 'cultural-accessories',
      name: 'Cultural Accessories',
      imageUrl: 'assets/images/products/netela_shawl.jpg',
    ),
    CategoryModel(
      id: 'traditional-jewelry',
      slug: 'traditional-jewelry',
      name: 'Traditional Jewelry',
      imageUrl: 'assets/images/products/filigree_necklace.jpg',
    ),
    CategoryModel(
      id: 'shoes',
      slug: 'shoes',
      name: 'Shoes',
      imageUrl: 'assets/images/products/ethiopian_shoes.jpg',
    ),
    CategoryModel(
      id: 'bags',
      slug: 'bags',
      name: 'Bags',
      imageUrl: 'assets/images/products/tibeb_bag.jpg',
    ),
    CategoryModel(
      id: 'handmade-products',
      slug: 'handmade-products',
      name: 'Handmade Products',
      imageUrl: 'assets/images/products/mesob_jebena.jpg',
    ),
    CategoryModel(
      id: 'other-products',
      slug: 'other-products',
      name: 'Other Products',
      imageUrl: 'assets/images/products/gondar_kemis.jpg',
    ),
  ];

  /// Cultural occasion & regional filters matching the Discover mockup.
  static const List<String> discoverFilters = [
    'All',
    'Timket & Holidays',
    'Weddings',
    'Gondar',
    'Tigray',
    'Oromo',
    'Gurage',
  ];
}
