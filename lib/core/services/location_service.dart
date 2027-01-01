import 'dart:math' as math;
import 'package:geolocator/geolocator.dart';
import '../../features/products/models/product_location_model.dart';
import '../../repositories/product_repository.dart';

enum LocationDetectionStatus {
  success,
  serviceDisabled,
  permissionDenied,
  permissionDeniedForever,
  failed,
}

class LocationDetectionResult {
  const LocationDetectionResult({
    required this.status,
    this.location,
    this.latitude,
    this.longitude,
    this.message,
  });

  final LocationDetectionStatus status;
  final ProductLocationModel? location;
  final double? latitude;
  final double? longitude;
  final String? message;

  bool get isSuccess =>
      status == LocationDetectionStatus.success && location != null;
}

/// Detects the user's exact GPS coordinates and resolves the place name
/// through the backend reverse-geocoding endpoint with offline fallback.
class LocationDetectionService {
  LocationDetectionService(this._productRepository);

  final ProductRepository _productRepository;

  Future<LocationDetectionResult> detectCurrentPlace() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        return const LocationDetectionResult(
          status: LocationDetectionStatus.serviceDisabled,
          message:
              'Device location services are disabled. Enable GPS to auto-detect your exact place.',
        );
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied) {
        return const LocationDetectionResult(
          status: LocationDetectionStatus.permissionDenied,
          message:
              'Location permission denied. Allow location access or select manually below.',
        );
      }
      if (permission == LocationPermission.deniedForever) {
        return const LocationDetectionResult(
          status: LocationDetectionStatus.permissionDeniedForever,
          message:
              'Location permission permanently denied. Enable it in app settings or select manually below.',
        );
      }

      Position? pos;
      try {
        pos = await Geolocator.getCurrentPosition(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.high,
            timeLimit: Duration(seconds: 12),
          ),
        );
      } catch (_) {
        pos = await Geolocator.getLastKnownPosition();
      }

      if (pos == null) {
        return const LocationDetectionResult(
          status: LocationDetectionStatus.failed,
          message:
              'Unable to acquire a GPS fix right now. Please retry or choose a location below.',
        );
      }

      final resolved = await _productRepository.reverseGeocode(
        latitude: pos.latitude,
        longitude: pos.longitude,
      );

      final location = resolved ?? _nearestRegionFallback(pos.latitude, pos.longitude);
      return LocationDetectionResult(
        status: LocationDetectionStatus.success,
        location: location,
        latitude: pos.latitude,
        longitude: pos.longitude,
      );
    } catch (_) {
      return const LocationDetectionResult(
        status: LocationDetectionStatus.failed,
        message:
            'Unable to detect your location right now. Please select a location manually.',
      );
    }
  }

  Future<void> openLocationSettings() => Geolocator.openLocationSettings();

  Future<void> openAppSettings() => Geolocator.openAppSettings();

  ProductLocationModel _nearestRegionFallback(double lat, double lng) {
    var best = EthiopiaRegionModel.ethiopianRegions.first;
    var minDist = double.infinity;
    for (final region in EthiopiaRegionModel.ethiopianRegions) {
      final d = math.sqrt(
        math.pow(region.centerLat - lat, 2) + math.pow(region.centerLng - lng, 2),
      );
      if (d < minDist) {
        minDist = d;
        best = region;
      }
    }
    final city = best.cities.isNotEmpty ? best.cities.first : best.name;
    return ProductLocationModel(
      region: best.name,
      city: city,
      latitude: lat,
      longitude: lng,
    );
  }
}
