import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../providers/core_providers.dart';
import '../models/product_location_model.dart';

export '../../../providers/posting_provider.dart';
export '../../../providers/profile_provider.dart';

final ethiopianRegionsProvider =
    FutureProvider<List<EthiopiaRegionModel>>((ref) async {
  return ref.read(productRepositoryProvider).fetchEthiopianRegions();
});
