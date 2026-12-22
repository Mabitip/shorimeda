import 'package:flutter/foundation.dart';
import '../../../core/utils/json_helpers.dart';

/// Structured Ethiopian product location with privacy controls.
/// Precise coordinates are never exposed publicly unless approved by the seller.
@immutable
class ProductLocationModel {
  const ProductLocationModel({
    required this.region,
    required this.city,
    this.subCity,
    this.details,
    this.latitude,
    this.longitude,
    this.exposeApproximateMap = false,
    this.exposeExactCoordinates = false,
  });

  final String region;
  final String city;
  final String? subCity;
  final String? details;
  final double? latitude;
  final double? longitude;
  final bool exposeApproximateMap;
  final bool exposeExactCoordinates;

  bool get hasCoordinates => latitude != null && longitude != null;

  /// Privacy-safe public display string, e.g. "Addis Ababa, Bole, Ethiopia".
  String get publicDisplay {
    final parts = <String>[
      if (city.trim().isNotEmpty) city.trim(),
      if (subCity != null && subCity!.trim().isNotEmpty) subCity!.trim(),
      if (region.trim().isNotEmpty &&
          region.trim().toLowerCase() != city.trim().toLowerCase())
        region.trim(),
      'Ethiopia',
    ];
    return parts.join(', ');
  }

  /// Short card display string, e.g. "Addis Ababa, Bole".
  String get shortDisplay {
    if (subCity != null && subCity!.trim().isNotEmpty) {
      return '${city.trim()}, ${subCity!.trim()}';
    }
    if (city.trim().isNotEmpty) return city.trim();
    return region.trim().isNotEmpty ? region.trim() : 'Ethiopia';
  }

  factory ProductLocationModel.fromJson(Map<String, dynamic> json) {
    final lat = json['latitude'] ?? json['lat'];
    final lng = json['longitude'] ?? json['lng'] ?? json['lon'];
    return ProductLocationModel(
      region: JsonHelpers.str(json, ['region', 'state'], 'Addis Ababa'),
      city: JsonHelpers.str(json, ['city', 'town', 'location'], 'Addis Ababa'),
      subCity: JsonHelpers.strOrNull(json, ['subCity', 'sub_city', 'neighborhood', 'area']),
      details: JsonHelpers.strOrNull(json, ['details', 'landmark', 'note']),
      latitude: lat is num ? lat.toDouble() : double.tryParse(lat?.toString() ?? ''),
      longitude: lng is num ? lng.toDouble() : double.tryParse(lng?.toString() ?? ''),
      exposeApproximateMap: JsonHelpers.boolean(
        json,
        ['exposeApproximateMap', 'showMap', 'showApproximateMap'],
        false,
      ),
      exposeExactCoordinates: JsonHelpers.boolean(
        json,
        ['exposeExactCoordinates', 'showExactLocation'],
        false,
      ),
    );
  }

  factory ProductLocationModel.fromDisplayString(String raw) {
    final parts = raw
        .split(',')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty && e.toLowerCase() != 'ethiopia')
        .toList();
    if (parts.isEmpty) {
      return const ProductLocationModel(
        region: 'Addis Ababa',
        city: 'Addis Ababa',
      );
    }
    if (parts.length == 1) {
      return ProductLocationModel(region: parts.first, city: parts.first);
    }
    return ProductLocationModel(
      city: parts[0],
      subCity: parts[1],
      region: parts.length > 2 ? parts[2] : parts[0],
    );
  }

  Map<String, dynamic> toJson({bool includePrivateCoordinates = true}) => {
        'region': region.trim(),
        'city': city.trim(),
        if (subCity != null && subCity!.trim().isNotEmpty)
          'subCity': subCity!.trim(),
        if (details != null && details!.trim().isNotEmpty)
          'details': details!.trim(),
        if (includePrivateCoordinates && latitude != null) 'latitude': latitude,
        if (includePrivateCoordinates && longitude != null)
          'longitude': longitude,
        'exposeApproximateMap': exposeApproximateMap,
        'exposeExactCoordinates': exposeExactCoordinates,
        'displayLocation': shortDisplay,
      };

  ProductLocationModel copyWith({
    String? region,
    String? city,
    String? subCity,
    String? details,
    double? latitude,
    double? longitude,
    bool? exposeApproximateMap,
    bool? exposeExactCoordinates,
  }) {
    return ProductLocationModel(
      region: region ?? this.region,
      city: city ?? this.city,
      subCity: subCity ?? this.subCity,
      details: details ?? this.details,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      exposeApproximateMap: exposeApproximateMap ?? this.exposeApproximateMap,
      exposeExactCoordinates:
          exposeExactCoordinates ?? this.exposeExactCoordinates,
    );
  }
}

@immutable
class EthiopiaRegionModel {
  const EthiopiaRegionModel({
    required this.name,
    required this.cities,
    this.centerLat = 9.0192,
    this.centerLng = 38.7525,
  });

  final String name;
  final List<String> cities;
  final double centerLat;
  final double centerLng;

  factory EthiopiaRegionModel.fromJson(Map<String, dynamic> json) {
    final rawCities = json['cities'] ?? json['towns'] ?? json['zones'];
    return EthiopiaRegionModel(
      name: JsonHelpers.str(json, ['name', 'region', 'label']),
      cities: rawCities is List
          ? rawCities.map((e) => e.toString()).where((e) => e.isNotEmpty).toList()
          : const [],
      centerLat: JsonHelpers.dbl(json, ['centerLat', 'lat'], 9.0192),
      centerLng: JsonHelpers.dbl(json, ['centerLng', 'lng'], 38.7525),
    );
  }

  /// Authoritative fallback list of Ethiopia's administrative regions & chartered cities
  /// used if the backend `/api/locations/regions` endpoint is offline.
  static const List<EthiopiaRegionModel> ethiopianRegions = [
    EthiopiaRegionModel(
      name: 'Addis Ababa',
      cities: ['Addis Ababa'],
      centerLat: 9.0192,
      centerLng: 38.7525,
    ),
    EthiopiaRegionModel(
      name: 'Oromia',
      cities: ['Adama', 'Bishoftu', 'Jimma', 'Shashamane', 'Nekemte', 'Ambo', 'Asella', 'Bale Robe'],
      centerLat: 8.5400,
      centerLng: 39.2700,
    ),
    EthiopiaRegionModel(
      name: 'Amhara',
      cities: ['Bahir Dar', 'Gondar', 'Dessie', 'Debre Birhan', 'Lalibela', 'Debre Markos', 'Kombolcha'],
      centerLat: 11.5936,
      centerLng: 37.3908,
    ),
    EthiopiaRegionModel(
      name: 'Sidama',
      cities: ['Hawassa', 'Yirgalem', 'Aleta Wondo', 'Bensa'],
      centerLat: 7.0504,
      centerLng: 38.4955,
    ),
    EthiopiaRegionModel(
      name: 'Central Ethiopia',
      cities: ['Hossana', 'Wolkite', 'Worabe', 'Butajira', 'Halaba Kulito'],
      centerLat: 7.5498,
      centerLng: 37.8537,
    ),
    EthiopiaRegionModel(
      name: 'South Ethiopia',
      cities: ['Wolaita Sodo', 'Arba Minch', 'Dilla', 'Jinka', 'Sawla'],
      centerLat: 6.0206,
      centerLng: 37.5641,
    ),
    EthiopiaRegionModel(
      name: 'Tigray',
      cities: ['Mekelle', 'Axum', 'Adwa', 'Adigrat', 'Shire'],
      centerLat: 13.4967,
      centerLng: 39.4753,
    ),
    EthiopiaRegionModel(
      name: 'Somali',
      cities: ['Jijiga', 'Gode', 'Kebri Dahar', 'Degehabur'],
      centerLat: 9.3500,
      centerLng: 42.8000,
    ),
    EthiopiaRegionModel(
      name: 'Afar',
      cities: ['Semera', 'Asaita', 'Awash', 'Logiya'],
      centerLat: 11.7924,
      centerLng: 41.0086,
    ),
    EthiopiaRegionModel(
      name: 'Benishangul-Gumuz',
      cities: ['Assosa', 'Metekel', 'Gilgel Beles'],
      centerLat: 10.0620,
      centerLng: 34.5473,
    ),
    EthiopiaRegionModel(
      name: 'Gambella',
      cities: ['Gambella', 'Itang', 'Abobo'],
      centerLat: 8.2496,
      centerLng: 34.5916,
    ),
    EthiopiaRegionModel(
      name: 'Harari',
      cities: ['Harar'],
      centerLat: 9.3139,
      centerLng: 42.1182,
    ),
    EthiopiaRegionModel(
      name: 'Dire Dawa',
      cities: ['Dire Dawa'],
      centerLat: 9.6009,
      centerLng: 41.8501,
    ),
  ];

  static const List<String> addisAbabaSubCities = [
    'Addis Ketema',
    'Akaki Kality',
    'Arada',
    'Bole',
    'Gullele',
    'Kirkos',
    'Kolfe Keranio',
    'Lemi Kura',
    'Lideta',
    'Nifas Silk-Lafto',
    'Yeka',
  ];
}
