import 'package:flutter/material.dart';
import '../core/utils/json_helpers.dart';

class AdDesignConfig {
  const AdDesignConfig({
    this.presetTheme = 'shiromeda_green_gold',
    this.textAlign = 'left',
    this.imagePosition = 'background',
    this.textPosition = 'left',
    this.backgroundColor = '#0E4B30',
    this.textColor = '#FFFFFF',
    this.buttonColor = '#D99B26',
    this.buttonTextColor = '#1B1B1B',
    this.borderRadius = 16,
    this.overlayIntensity = 0.45,
    this.bannerHeight = 176,
    this.focalPointX = 0.5,
    this.focalPointY = 0.5,
    this.badgeText = '',
    this.priceText = '',
  });

  final String presetTheme;
  final String textAlign;
  final String imagePosition;
  final String textPosition;
  final String backgroundColor;
  final String textColor;
  final String buttonColor;
  final String buttonTextColor;
  final double borderRadius;
  final double overlayIntensity;
  final double bannerHeight;
  final double focalPointX;
  final double focalPointY;
  final String badgeText;
  final String priceText;

  factory AdDesignConfig.fromJson(Map<String, dynamic>? json) {
    if (json == null) return const AdDesignConfig();
    return AdDesignConfig(
      presetTheme: JsonHelpers.str(json, ['presetTheme'], 'shiromeda_green_gold'),
      textAlign: JsonHelpers.str(json, ['textAlign'], 'left'),
      imagePosition: JsonHelpers.str(json, ['imagePosition'], 'background'),
      textPosition: JsonHelpers.str(json, ['textPosition'], 'left'),
      backgroundColor: JsonHelpers.str(json, ['backgroundColor'], '#0E4B30'),
      textColor: JsonHelpers.str(json, ['textColor'], '#FFFFFF'),
      buttonColor: JsonHelpers.str(json, ['buttonColor'], '#D99B26'),
      buttonTextColor: JsonHelpers.str(json, ['buttonTextColor'], '#1B1B1B'),
      borderRadius: JsonHelpers.dbl(json, ['borderRadius'], 16).clamp(4, 28).toDouble(),
      overlayIntensity: JsonHelpers.dbl(json, ['overlayIntensity'], 0.45).clamp(0.0, 0.85).toDouble(),
      bannerHeight: JsonHelpers.dbl(json, ['bannerHeight'], 176).clamp(96, 280).toDouble(),
      focalPointX: JsonHelpers.dbl(json, ['focalPointX'], 0.5).clamp(0.0, 1.0).toDouble(),
      focalPointY: JsonHelpers.dbl(json, ['focalPointY'], 0.5).clamp(0.0, 1.0).toDouble(),
      badgeText: JsonHelpers.str(json, ['badgeText']),
      priceText: JsonHelpers.str(json, ['priceText']),
    );
  }

  Alignment get imageAlignment => Alignment(
        (focalPointX * 2) - 1,
        (focalPointY * 2) - 1,
      );

  TextAlign get resolvedTextAlign {
    switch (textAlign) {
      case 'center':
        return TextAlign.center;
      case 'right':
        return TextAlign.right;
      default:
        return TextAlign.left;
    }
  }

  CrossAxisAlignment get resolvedCrossAxis {
    switch (textAlign) {
      case 'center':
        return CrossAxisAlignment.center;
      case 'right':
        return CrossAxisAlignment.end;
      default:
        return CrossAxisAlignment.start;
    }
  }

  static Color parseColor(String hex, Color fallback) {
    final cleaned = hex.trim().replaceFirst('#', '');
    if (cleaned.length == 6) {
      final parsed = int.tryParse('FF$cleaned', radix: 16);
      if (parsed != null) return Color(parsed);
    } else if (cleaned.length == 8) {
      final parsed = int.tryParse(cleaned, radix: 16);
      if (parsed != null) return Color(parsed);
    }
    return fallback;
  }
}

class AdvertisementModel {
  const AdvertisementModel({
    required this.id,
    required this.title,
    required this.slogan,
    required this.description,
    required this.imageUrl,
    this.mobileImageUrl,
    required this.destinationUrl,
    required this.buttonText,
    required this.displayStyle,
    required this.designConfig,
    required this.placement,
    this.status = 'active',
    this.priority = 5,
    this.displayOrder = 0,
  });

  final String id;
  final String title;
  final String slogan;
  final String description;
  final String imageUrl;
  final String? mobileImageUrl;
  final String destinationUrl;
  final String buttonText;
  final String displayStyle;
  final AdDesignConfig designConfig;
  final String placement;
  final String status;
  final int priority;
  final int displayOrder;

  String get preferredImageUrl =>
      (mobileImageUrl != null && mobileImageUrl!.trim().isNotEmpty)
          ? mobileImageUrl!
          : imageUrl;

  factory AdvertisementModel.fromJson(Map<String, dynamic> json) {
    final rawDesign = json['designConfig'] ?? json['design_config'];
    return AdvertisementModel(
      id: JsonHelpers.str(json, ['id']),
      title: JsonHelpers.str(json, ['title']),
      slogan: JsonHelpers.str(json, ['slogan']),
      description: JsonHelpers.str(json, ['description']),
      imageUrl: JsonHelpers.str(json, ['imageUrl', 'image_url']),
      mobileImageUrl: JsonHelpers.strOrNull(json, ['mobileImageUrl', 'mobile_image_url']),
      destinationUrl: JsonHelpers.str(json, ['destinationUrl', 'destination_url'], '/discover'),
      buttonText: JsonHelpers.str(json, ['buttonText', 'button_text'], 'Explore Now'),
      displayStyle: JsonHelpers.str(json, ['displayStyle', 'display_style'], 'hero_banner'),
      designConfig: AdDesignConfig.fromJson(
        rawDesign is Map<String, dynamic> ? rawDesign : null,
      ),
      placement: JsonHelpers.str(json, ['placement'], 'HOME_TOP'),
      status: JsonHelpers.str(json, ['status'], 'active'),
      priority: JsonHelpers.integer(json, ['priority'], 5),
      displayOrder: JsonHelpers.integer(json, ['displayOrder', 'display_order'], 0),
    );
  }

  static bool isSafeDestination(String url) {
    final trimmed = url.trim();
    if (trimmed.isEmpty) return true;
    final lower = trimmed.toLowerCase();
    if (lower.startsWith('javascript:') ||
        lower.startsWith('data:') ||
        lower.startsWith('vbscript:')) {
      return false;
    }
    if (trimmed.startsWith('/') && !trimmed.startsWith('//')) return true;
    final uri = Uri.tryParse(trimmed);
    return uri != null && uri.scheme == 'https';
  }
}

class ActiveAdsResponse {
  const ActiveAdsResponse({
    required this.items,
    this.rotationIntervalSeconds = 5,
  });

  final List<AdvertisementModel> items;
  final int rotationIntervalSeconds;
}
