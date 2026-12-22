import 'package:flutter/foundation.dart';
import '../core/utils/json_helpers.dart';

@immutable
class UserSettingsModel {
  const UserSettingsModel({
    this.pushNotifications = true,
    this.messageNotifications = true,
    this.rentalNotifications = true,
    this.promotionalNotifications = false,
    this.generalAnnouncements = true,
    this.orderNotifications = true,
    this.walletNotifications = true,
    this.productApprovedNotifications = true,
    this.productRejectedNotifications = true,
    this.productStatusNotifications = true,
    this.systemNotifications = true,
    this.profileVisibility = 'public',
    this.showPhoneOnListings = true,
    this.showLocationOnProfile = true,
    this.notificationPrivacy = false,
    this.allowPersonalizedRecommendations = true,
    this.preferredLanguage = 'en',
  });

  final bool pushNotifications;
  final bool messageNotifications;
  final bool rentalNotifications;
  final bool promotionalNotifications;
  final bool generalAnnouncements;
  final bool orderNotifications;
  final bool walletNotifications;
  final bool productApprovedNotifications;
  final bool productRejectedNotifications;
  final bool productStatusNotifications;
  final bool systemNotifications;
  final String profileVisibility;
  final bool showPhoneOnListings;
  final bool showLocationOnProfile;
  final bool notificationPrivacy;
  final bool allowPersonalizedRecommendations;
  final String preferredLanguage;

  factory UserSettingsModel.fromJson(Map<String, dynamic> raw) {
    final json = JsonHelpers.unwrapData(raw);
    return UserSettingsModel(
      pushNotifications: JsonHelpers.boolean(
        json,
        ['pushNotifications', 'push_notifications', 'pushEnabled'],
        true,
      ),
      messageNotifications: JsonHelpers.boolean(
        json,
        ['messageNotifications', 'messageEnabled', 'message_enabled'],
        true,
      ),
      rentalNotifications: JsonHelpers.boolean(
        json,
        ['rentalNotifications', 'rentalEnabled', 'rental_enabled'],
        true,
      ),
      promotionalNotifications: JsonHelpers.boolean(
        json,
        ['promotionalNotifications', 'promotional_notifications', 'promotionEnabled'],
        false,
      ),
      generalAnnouncements: JsonHelpers.boolean(
        json,
        ['generalAnnouncements', 'general_announcements', 'promotionEnabled'],
        true,
      ),
      orderNotifications: JsonHelpers.boolean(
        json,
        ['orderNotifications', 'order_notifications', 'orderEnabled'],
        true,
      ),
      walletNotifications: JsonHelpers.boolean(
        json,
        ['walletNotifications', 'wallet_notifications', 'walletEnabled'],
        true,
      ),
      productApprovedNotifications: JsonHelpers.boolean(
        json,
        ['productApprovedNotifications', 'product_approved_notifications', 'productEnabled'],
        true,
      ),
      productRejectedNotifications: JsonHelpers.boolean(
        json,
        ['productRejectedNotifications', 'product_rejected_notifications', 'productEnabled'],
        true,
      ),
      productStatusNotifications: JsonHelpers.boolean(
        json,
        ['productStatusNotifications', 'product_status_notifications', 'productEnabled'],
        true,
      ),
      systemNotifications: JsonHelpers.boolean(
        json,
        ['systemNotifications', 'systemEnabled', 'system_enabled'],
        true,
      ),
      profileVisibility: JsonHelpers.str(
        json,
        ['profileVisibility', 'profile_visibility'],
        'public',
      ),
      showPhoneOnListings: JsonHelpers.boolean(
        json,
        ['showPhoneOnListings', 'show_phone_on_listings'],
        true,
      ),
      showLocationOnProfile: JsonHelpers.boolean(
        json,
        ['showLocationOnProfile', 'show_location_on_profile'],
        true,
      ),
      notificationPrivacy: JsonHelpers.boolean(
        json,
        ['notificationPrivacy', 'notification_privacy'],
        false,
      ),
      allowPersonalizedRecommendations: JsonHelpers.boolean(
        json,
        ['allowPersonalizedRecommendations', 'personalizedRecommendations'],
        true,
      ),
      preferredLanguage: JsonHelpers.str(
        json,
        ['preferredLanguage', 'language'],
        'en',
      ),
    );
  }

  Map<String, dynamic> toJson() => {
        'pushNotifications': pushNotifications,
        'messageNotifications': messageNotifications,
        'rentalNotifications': rentalNotifications,
        'promotionalNotifications': promotionalNotifications,
        'generalAnnouncements': generalAnnouncements,
        'orderNotifications': orderNotifications,
        'walletNotifications': walletNotifications,
        'productApprovedNotifications': productApprovedNotifications,
        'productRejectedNotifications': productRejectedNotifications,
        'productStatusNotifications': productStatusNotifications,
        'systemNotifications': systemNotifications,
        'profileVisibility': profileVisibility,
        'showPhoneOnListings': showPhoneOnListings,
        'showLocationOnProfile': showLocationOnProfile,
        'notificationPrivacy': notificationPrivacy,
        'allowPersonalizedRecommendations': allowPersonalizedRecommendations,
        'preferredLanguage': preferredLanguage,
      };

  Map<String, dynamic> toNotificationPrefsPayload() => {
        'pushEnabled': pushNotifications,
        'messageEnabled': messageNotifications,
        'walletEnabled': walletNotifications,
        'orderEnabled': orderNotifications,
        'rentalEnabled': rentalNotifications,
        'productEnabled':
            productApprovedNotifications || productStatusNotifications,
        'promotionEnabled': promotionalNotifications || generalAnnouncements,
        'systemEnabled': systemNotifications,
      };

  UserSettingsModel copyWith({
    bool? pushNotifications,
    bool? messageNotifications,
    bool? rentalNotifications,
    bool? promotionalNotifications,
    bool? generalAnnouncements,
    bool? orderNotifications,
    bool? walletNotifications,
    bool? productApprovedNotifications,
    bool? productRejectedNotifications,
    bool? productStatusNotifications,
    bool? systemNotifications,
    String? profileVisibility,
    bool? showPhoneOnListings,
    bool? showLocationOnProfile,
    bool? notificationPrivacy,
    bool? allowPersonalizedRecommendations,
    String? preferredLanguage,
  }) {
    return UserSettingsModel(
      pushNotifications: pushNotifications ?? this.pushNotifications,
      messageNotifications: messageNotifications ?? this.messageNotifications,
      rentalNotifications: rentalNotifications ?? this.rentalNotifications,
      promotionalNotifications:
          promotionalNotifications ?? this.promotionalNotifications,
      generalAnnouncements: generalAnnouncements ?? this.generalAnnouncements,
      orderNotifications: orderNotifications ?? this.orderNotifications,
      walletNotifications: walletNotifications ?? this.walletNotifications,
      productApprovedNotifications:
          productApprovedNotifications ?? this.productApprovedNotifications,
      productRejectedNotifications:
          productRejectedNotifications ?? this.productRejectedNotifications,
      productStatusNotifications:
          productStatusNotifications ?? this.productStatusNotifications,
      systemNotifications: systemNotifications ?? this.systemNotifications,
      profileVisibility: profileVisibility ?? this.profileVisibility,
      showPhoneOnListings: showPhoneOnListings ?? this.showPhoneOnListings,
      showLocationOnProfile:
          showLocationOnProfile ?? this.showLocationOnProfile,
      notificationPrivacy: notificationPrivacy ?? this.notificationPrivacy,
      allowPersonalizedRecommendations: allowPersonalizedRecommendations ??
          this.allowPersonalizedRecommendations,
      preferredLanguage: preferredLanguage ?? this.preferredLanguage,
    );
  }
}
