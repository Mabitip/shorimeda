import 'package:flutter/foundation.dart';
import '../core/utils/json_helpers.dart';

@immutable
class UserModel {
  const UserModel({
    required this.id,
    required this.fullName,
    required this.email,
    required this.phone,
    this.username,
    this.avatarUrl,
    this.location = 'Addis Ababa, Ethiopia',
    this.bio,
    this.isVerified = false,
    this.emailVerified = false,
    this.phoneVerified = false,
    this.rating = 0,
    this.listingsCount = 0,
    this.salesAndRentalsCount = 0,
    this.walletBalance = 0,
    this.createdAt,
  });

  final String id;
  final String fullName;
  final String? username;
  final String email;
  final String phone;
  final String? avatarUrl;
  final String location;
  final String? bio;
  final bool isVerified;
  final bool emailVerified;
  final bool phoneVerified;
  final double rating;
  final int listingsCount;
  final int salesAndRentalsCount;
  final double walletBalance;
  final DateTime? createdAt;

  String get displayHandle {
    if (username != null && username!.isNotEmpty) {
      return username!.startsWith('@') ? username! : '@$username';
    }
    final slug = fullName.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
    return '@${slug.isEmpty ? 'shiromeda_user' : slug}';
  }

  factory UserModel.fromJson(Map<String, dynamic> json) {
    return UserModel(
      id: JsonHelpers.str(json, ['id', '_id', 'userId']),
      fullName: JsonHelpers.str(json, ['fullName', 'full_name', 'name'], 'Shiromeda Member'),
      username: JsonHelpers.strOrNull(json, ['username', 'handle']),
      email: JsonHelpers.str(json, ['email']),
      phone: JsonHelpers.str(json, ['phone', 'phoneNumber', 'phone_number']),
      avatarUrl: JsonHelpers.strOrNull(json, ['avatarUrl', 'avatar_url', 'profileImage', 'image']),
      location: JsonHelpers.str(json, ['location', 'city'], 'Addis Ababa, Ethiopia'),
      bio: JsonHelpers.strOrNull(json, ['bio', 'about']),
      isVerified: JsonHelpers.boolean(json, ['isVerified', 'is_verified', 'verified']),
      emailVerified: JsonHelpers.boolean(json, ['emailVerified', 'email_verified']),
      phoneVerified: JsonHelpers.boolean(json, ['phoneVerified', 'phone_verified']),
      rating: JsonHelpers.dbl(json, ['rating', 'averageRating']),
      listingsCount: JsonHelpers.integer(json, ['listingsCount', 'listings_count']),
      salesAndRentalsCount: JsonHelpers.integer(
        json,
        ['salesAndRentalsCount', 'sales_and_rentals_count', 'completedCount'],
      ),
      walletBalance: JsonHelpers.dbl(json, ['walletBalance', 'wallet_balance', 'balance']),
      createdAt: JsonHelpers.dateTime(json, ['createdAt', 'created_at']),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'fullName': fullName,
        'username': username,
        'email': email,
        'phone': phone,
        'avatarUrl': avatarUrl,
        'location': location,
        'bio': bio,
        'isVerified': isVerified,
        'emailVerified': emailVerified,
        'phoneVerified': phoneVerified,
        'rating': rating,
        'listingsCount': listingsCount,
        'salesAndRentalsCount': salesAndRentalsCount,
        'walletBalance': walletBalance,
        if (createdAt != null) 'createdAt': createdAt!.toIso8601String(),
      };

  UserModel copyWith({
    String? fullName,
    String? username,
    String? email,
    String? phone,
    String? avatarUrl,
    String? location,
    String? bio,
    bool? isVerified,
    bool? emailVerified,
    bool? phoneVerified,
    double? rating,
    int? listingsCount,
    int? salesAndRentalsCount,
    double? walletBalance,
  }) {
    return UserModel(
      id: id,
      fullName: fullName ?? this.fullName,
      username: username ?? this.username,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      location: location ?? this.location,
      bio: bio ?? this.bio,
      isVerified: isVerified ?? this.isVerified,
      emailVerified: emailVerified ?? this.emailVerified,
      phoneVerified: phoneVerified ?? this.phoneVerified,
      rating: rating ?? this.rating,
      listingsCount: listingsCount ?? this.listingsCount,
      salesAndRentalsCount: salesAndRentalsCount ?? this.salesAndRentalsCount,
      walletBalance: walletBalance ?? this.walletBalance,
      createdAt: createdAt,
    );
  }
}
