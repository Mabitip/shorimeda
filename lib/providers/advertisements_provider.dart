import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:uuid/uuid.dart';
import '../models/advertisement_model.dart';
import '../models/product_model.dart';
import '../repositories/advertisement_repository.dart';
import 'core_providers.dart';
import 'discover_provider.dart';

final advertisementRepositoryProvider = Provider<AdvertisementRepository>((ref) {
  return AdvertisementRepository(
    ref.read(apiClientProvider),
    ref.read(localCacheServiceProvider),
  );
});

final adSessionIdProvider = Provider<String>((ref) {
  return const Uuid().v4();
});

class AdPlacementQuery {
  const AdPlacementQuery({
    required this.placement,
    this.audience,
    this.category,
  });

  final String placement;
  final String? audience;
  final String? category;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AdPlacementQuery &&
          runtimeType == other.runtimeType &&
          placement == other.placement &&
          audience == other.audience &&
          category == other.category;

  @override
  int get hashCode => Object.hash(placement, audience, category);
}

final activeAdsProvider =
    FutureProvider.family<ActiveAdsResponse, AdPlacementQuery>((ref, query) async {
  final repo = ref.read(advertisementRepositoryProvider);
  try {
    return await repo.fetchActiveAds(
      placement: query.placement,
      audience: query.audience,
      category: query.category,
    );
  } catch (_) {
    return const ActiveAdsResponse(items: []);
  }
});

class AdTrackerController {
  AdTrackerController(this._ref);
  final Ref _ref;
  final Set<String> _impressedKeys = <String>{};
  final Set<String> _dismissedIds = <String>{};

  bool isDismissed(String adId) => _dismissedIds.contains(adId);

  void dismissFloating(String adId) {
    _dismissedIds.add(adId);
  }

  Future<void> trackImpressionOnce(AdvertisementModel ad) async {
    final key = '${ad.id}:${ad.placement}';
    if (_impressedKeys.contains(key)) return;
    _impressedKeys.add(key);

    await _ref.read(advertisementRepositoryProvider).recordImpression(
          advertisementId: ad.id,
          sessionId: _ref.read(adSessionIdProvider),
          placement: ad.placement,
        );
  }

  Future<void> handleAdTap(BuildContext context, AdvertisementModel ad) async {
    final repo = _ref.read(advertisementRepositoryProvider);
    final verifiedUrl = await repo.recordClick(
      advertisementId: ad.id,
      sessionId: _ref.read(adSessionIdProvider),
      placement: ad.placement,
    );

    final target = (verifiedUrl != null && verifiedUrl.isNotEmpty)
        ? verifiedUrl
        : ad.destinationUrl;

    if (!AdvertisementModel.isSafeDestination(target)) return;
    if (!context.mounted) return;

    if (target.startsWith('https://')) {
      final uri = Uri.tryParse(target);
      if (uri != null) {
        await launchUrl(uri, mode: LaunchMode.externalApplication);
      }
      return;
    }

    final parsed = Uri.tryParse(target);
    if (parsed == null) return;

    if (parsed.path == '/discover') {
      final listingParam = parsed.queryParameters['listingType']?.toUpperCase();
      if (listingParam == 'RENT') {
        _ref.read(discoverProvider.notifier).applyFilters(listingType: ListingType.rent);
      } else if (listingParam == 'SALE' || listingParam == 'BUY') {
        _ref.read(discoverProvider.notifier).applyFilters(listingType: ListingType.buy);
      } else {
        _ref.read(discoverProvider.notifier).applyFilters(clearListingType: true);
      }
      context.go('/discover');
      return;
    }

    if (parsed.path.startsWith('/products/')) {
      final productId = parsed.pathSegments.lastOrNull;
      if (productId != null && productId.isNotEmpty) {
        context.push('/product/$productId');
        return;
      }
    }

    context.push(target);
  }
}

final adTrackerProvider = Provider<AdTrackerController>((ref) {
  return AdTrackerController(ref);
});
