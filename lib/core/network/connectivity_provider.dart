import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Streams whether the device currently has an active network interface.
final connectivityStreamProvider = StreamProvider<bool>((ref) async* {
  final connectivity = Connectivity();
  final initial = await connectivity.checkConnectivity();
  yield _hasNetwork(initial);

  await for (final results in connectivity.onConnectivityChanged) {
    yield _hasNetwork(results);
  }
});

final isOnlineProvider = Provider<bool>((ref) {
  final asyncStatus = ref.watch(connectivityStreamProvider);
  return asyncStatus.maybeWhen(data: (online) => online, orElse: () => true);
});

bool _hasNetwork(List<ConnectivityResult> results) {
  return results.any((r) => r != ConnectivityResult.none);
}
