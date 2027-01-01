import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../core/services/location_service.dart';
import '../core/theme/shiromeda_palette.dart';
import '../features/products/models/product_location_model.dart';
import '../providers/core_providers.dart';

/// Opens the Select Location sheet, automatically detecting the user's exact
/// GPS place on open and returning the chosen place string.
Future<String?> showSelectLocationSheet(
  BuildContext context, {
  required String currentLocation,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (_) => _SelectLocationSheet(currentLocation: currentLocation),
  );
}

class _SelectLocationSheet extends ConsumerStatefulWidget {
  const _SelectLocationSheet({required this.currentLocation});

  final String currentLocation;

  @override
  ConsumerState<_SelectLocationSheet> createState() =>
      _SelectLocationSheetState();
}

class _SelectLocationSheetState extends ConsumerState<_SelectLocationSheet> {
  static const List<String> _presetPlaces = [
    'Addis Ababa',
    'Addis Ababa, Bole',
    'Addis Ababa, Shiromeda',
    'Addis Ababa, Piazza',
    'Addis Ababa, Kazanchis',
    'Adama',
    'Bahir Dar',
    'Gondar',
    'Hawassa',
    'Mekelle',
    'Dire Dawa',
    'Jimma',
  ];

  final _searchCtrl = TextEditingController();
  bool _detecting = true;
  LocationDetectionResult? _result;
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _detectExactPlace());
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _detectExactPlace() async {
    if (!mounted) return;
    setState(() => _detecting = true);
    final result =
        await ref.read(locationDetectionServiceProvider).detectCurrentPlace();
    if (!mounted) return;
    setState(() {
      _result = result;
      _detecting = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;
    final detected = _result?.location;
    final q = _query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? _presetPlaces
        : _presetPlaces
            .where((p) => p.toLowerCase().contains(q))
            .toList(growable: false);

    return SafeArea(
      child: DraggableScrollableSheet(
        expand: false,
        initialChildSize: 0.72,
        minChildSize: 0.45,
        maxChildSize: 0.92,
        builder: (_, scrollCtrl) => Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Select Location',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                      ),
                      IconButton(
                        tooltip: 'Re-detect location',
                        onPressed: _detecting ? null : _detectExactPlace,
                        icon: const Icon(
                          Icons.my_location_rounded,
                          color: ShiromedaColors.deepGreen,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  _DetectedLocationCard(
                    detecting: _detecting,
                    result: _result,
                    detected: detected,
                    onUseDetected: detected == null
                        ? null
                        : () => Navigator.pop(context, detected.shortDisplay),
                    onRetry: _detectExactPlace,
                    onOpenLocationSettings: () => ref
                        .read(locationDetectionServiceProvider)
                        .openLocationSettings(),
                    onOpenAppSettings: () => ref
                        .read(locationDetectionServiceProvider)
                        .openAppSettings(),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _searchCtrl,
                    onChanged: (v) => setState(() => _query = v),
                    decoration: InputDecoration(
                      hintText: 'Search city or area in Ethiopia...',
                      prefixIcon: const Icon(Icons.search_rounded),
                      isDense: true,
                      suffixIcon: _query.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.close_rounded),
                              onPressed: () {
                                _searchCtrl.clear();
                                setState(() => _query = '');
                              },
                            )
                          : null,
                    ),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                controller: scrollCtrl,
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 16),
                children: [
                  if (_query.trim().isNotEmpty &&
                      !filtered.any(
                        (p) => p.toLowerCase() == _query.trim().toLowerCase(),
                      ))
                    ListTile(
                      leading: Icon(
                        Icons.add_location_alt_outlined,
                        color: palette.primaryGreen,
                      ),
                      title: Text('Use "${_query.trim()}"'),
                      onTap: () => Navigator.pop(context, _query.trim()),
                    ),
                  ...filtered.map(
                    (place) => ListTile(
                      leading: Icon(
                        Icons.location_on_outlined,
                        color: palette.primaryGreen,
                      ),
                      title: Text(place),
                      trailing: place == widget.currentLocation
                          ? Icon(
                              Icons.check_circle,
                              color: palette.primaryGreen,
                            )
                          : null,
                      onTap: () => Navigator.pop(context, place),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DetectedLocationCard extends StatelessWidget {
  const _DetectedLocationCard({
    required this.detecting,
    required this.result,
    required this.detected,
    required this.onUseDetected,
    required this.onRetry,
    required this.onOpenLocationSettings,
    required this.onOpenAppSettings,
  });

  final bool detecting;
  final LocationDetectionResult? result;
  final ProductLocationModel? detected;
  final VoidCallback? onUseDetected;
  final VoidCallback onRetry;
  final VoidCallback onOpenLocationSettings;
  final VoidCallback onOpenAppSettings;

  @override
  Widget build(BuildContext context) {
    final palette = context.palette;

    if (detecting) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: palette.greenSoft,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: palette.primaryGreen.withValues(alpha: 0.25),
          ),
        ),
        child: Row(
          children: [
            SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                color: palette.primaryGreen,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                'Detecting your exact location...',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: palette.primaryGreen,
                ),
              ),
            ),
          ],
        ),
      );
    }

    if (detected != null) {
      return InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onUseDetected,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: palette.greenSoft,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: palette.primaryGreen.withValues(alpha: 0.35),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: palette.primaryGreen,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.my_location_rounded,
                  color: Colors.white,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Detected Current Place',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w600,
                        color: palette.primaryGreen,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      detected!.shortDisplay,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: palette.primaryText,
                      ),
                    ),
                    Text(
                      detected!.publicDisplay,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        color: palette.secondaryText,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: palette.primaryGreen,
                  foregroundColor: Colors.white,
                  minimumSize: const Size(0, 36),
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
                onPressed: onUseDetected,
                child: const Text('Use', style: TextStyle(fontSize: 13)),
              ),
            ],
          ),
        ),
      );
    }

    final status = result?.status;
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: palette.inputBackground,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: palette.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            result?.message ??
                'Could not auto-detect your exact location. Select a place below.',
            style: TextStyle(fontSize: 12.5, color: palette.secondaryText),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            children: [
              TextButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Retry'),
              ),
              if (status == LocationDetectionStatus.serviceDisabled)
                TextButton.icon(
                  onPressed: onOpenLocationSettings,
                  icon: const Icon(Icons.gps_fixed_rounded, size: 16),
                  label: const Text('Enable GPS'),
                ),
              if (status == LocationDetectionStatus.permissionDeniedForever)
                TextButton.icon(
                  onPressed: onOpenAppSettings,
                  icon: const Icon(Icons.settings_outlined, size: 16),
                  label: const Text('App Settings'),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
