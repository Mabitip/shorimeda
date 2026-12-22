import 'package:flutter/foundation.dart';
import '../../../core/utils/json_helpers.dart';

export '../../../models/user_settings_model.dart';

@immutable
class GuestPreferencesModel {
  const GuestPreferencesModel({
    this.promotionalNotifications = false,
    this.generalAnnouncements = true,
  });

  final bool promotionalNotifications;
  final bool generalAnnouncements;

  factory GuestPreferencesModel.fromJson(Map<String, dynamic> json) {
    return GuestPreferencesModel(
      promotionalNotifications: JsonHelpers.boolean(
        json,
        ['promotionalNotifications'],
        false,
      ),
      generalAnnouncements: JsonHelpers.boolean(
        json,
        ['generalAnnouncements'],
        true,
      ),
    );
  }

  Map<String, dynamic> toJson() => {
        'promotionalNotifications': promotionalNotifications,
        'generalAnnouncements': generalAnnouncements,
      };

  GuestPreferencesModel copyWith({
    bool? promotionalNotifications,
    bool? generalAnnouncements,
  }) {
    return GuestPreferencesModel(
      promotionalNotifications:
          promotionalNotifications ?? this.promotionalNotifications,
      generalAnnouncements: generalAnnouncements ?? this.generalAnnouncements,
    );
  }
}

@immutable
class ActiveSessionModel {
  const ActiveSessionModel({
    required this.id,
    required this.deviceName,
    this.platform,
    this.ipAddress,
    this.location,
    this.lastActiveAt,
    this.isCurrent = false,
  });

  final String id;
  final String deviceName;
  final String? platform;
  final String? ipAddress;
  final String? location;
  final DateTime? lastActiveAt;
  final bool isCurrent;

  factory ActiveSessionModel.fromJson(Map<String, dynamic> json) {
    return ActiveSessionModel(
      id: JsonHelpers.str(json, ['id', '_id', 'sessionId']),
      deviceName: JsonHelpers.str(
        json,
        ['deviceName', 'device', 'userAgent'],
        'Mobile Device',
      ),
      platform: JsonHelpers.strOrNull(json, ['platform', 'os']),
      ipAddress: JsonHelpers.strOrNull(json, ['ipAddress', 'ip']),
      location: JsonHelpers.strOrNull(json, ['location', 'city']),
      lastActiveAt: JsonHelpers.dateTime(json, ['lastActiveAt', 'updatedAt']),
      isCurrent: JsonHelpers.boolean(json, ['isCurrent', 'current']),
    );
  }
}
