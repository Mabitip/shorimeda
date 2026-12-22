import 'package:flutter/foundation.dart';
import '../core/utils/json_helpers.dart';

@immutable
class PromoBanner {
  const PromoBanner({
    required this.id,
    required this.title,
    this.subtitle,
    this.imageUrl,
    this.ctaLabel,
    this.occasion,
    this.categorySlug,
  });

  final String id;
  final String title;
  final String? subtitle;
  final String? imageUrl;
  final String? ctaLabel;
  final String? occasion;
  final String? categorySlug;

  factory PromoBanner.fromJson(Map<String, dynamic> json) {
    return PromoBanner(
      id: JsonHelpers.str(json, ['id', '_id']),
      title: JsonHelpers.str(json, ['title']),
      subtitle: JsonHelpers.strOrNull(json, ['subtitle', 'description']),
      imageUrl: JsonHelpers.strOrNull(json, ['imageUrl', 'image']),
      ctaLabel: JsonHelpers.strOrNull(json, ['ctaLabel', 'cta']),
      occasion: JsonHelpers.strOrNull(json, ['occasion']),
      categorySlug: JsonHelpers.strOrNull(json, ['categorySlug', 'category']),
    );
  }
}

@immutable
class CreatorSpotlight {
  const CreatorSpotlight({
    required this.id,
    required this.fullName,
    this.username,
    this.avatarUrl,
    this.rating = 0,
    this.isVerified = false,
    this.isFollowing = false,
    this.location,
  });

  final String id;
  final String fullName;
  final String? username;
  final String? avatarUrl;
  final double rating;
  final bool isVerified;
  final bool isFollowing;
  final String? location;

  factory CreatorSpotlight.fromJson(Map<String, dynamic> json) {
    return CreatorSpotlight(
      id: JsonHelpers.str(json, ['id', '_id']),
      fullName: JsonHelpers.str(json, ['fullName', 'full_name', 'name']),
      username: JsonHelpers.strOrNull(json, ['username', 'handle']),
      avatarUrl: JsonHelpers.strOrNull(json, ['avatarUrl', 'avatar_url', 'image']),
      rating: JsonHelpers.dbl(json, ['rating', 'averageRating']),
      isVerified: JsonHelpers.boolean(json, ['isVerified', 'verified']),
      isFollowing: JsonHelpers.boolean(json, ['isFollowing', 'following']),
      location: JsonHelpers.strOrNull(json, ['location', 'city']),
    );
  }

  CreatorSpotlight copyWith({bool? isFollowing}) {
    return CreatorSpotlight(
      id: id,
      fullName: fullName,
      username: username,
      avatarUrl: avatarUrl,
      rating: rating,
      isVerified: isVerified,
      isFollowing: isFollowing ?? this.isFollowing,
      location: location,
    );
  }
}
