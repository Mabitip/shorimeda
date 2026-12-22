import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import '../../../core/theme/shiromeda_colors.dart';
import '../../../providers/core_providers.dart';
import '../models/product_location_model.dart';
import '../providers/product_management_provider.dart';

class ProductLocationScreen extends ConsumerStatefulWidget {
  const ProductLocationScreen({super.key, this.initialLocation});

  final ProductLocationModel? initialLocation;

  @override
  ConsumerState<ProductLocationScreen> createState() =>
      _ProductLocationScreenState();
}

class _ProductLocationScreenState extends ConsumerState<ProductLocationScreen> {
  final _searchCtrl = TextEditingController();
  final _cityCtrl = TextEditingController();
  final _subCityCtrl = TextEditingController();
  final _detailsCtrl = TextEditingController();

  String _selectedRegion = 'Addis Ababa';
  double? _lat;
  double? _lng;
  bool _exposeApproximateMap = false;
  bool _exposeExactCoordinates = false;
  bool _locatingGps = false;
  String? _gpsMessage;
  String _searchQuery = '';

  @override
  void initState() {
    super.initState();
    final init = widget.initialLocation;
    if (init != null) {
      _selectedRegion = init.region.isNotEmpty ? init.region : 'Addis Ababa';
      _cityCtrl.text = init.city;
      _subCityCtrl.text = init.subCity ?? '';
      _detailsCtrl.text = init.details ?? '';
      _lat = init.latitude;
      _lng = init.longitude;
      _exposeApproximateMap = init.exposeApproximateMap;
      _exposeExactCoordinates = init.exposeExactCoordinates;
    } else {
      _cityCtrl.text = 'Addis Ababa';
    }
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _cityCtrl.dispose();
    _subCityCtrl.dispose();
    _detailsCtrl.dispose();
    super.dispose();
  }

  ProductLocationModel get _previewLocation => ProductLocationModel(
        region: _selectedRegion,
        city: _cityCtrl.text.trim().isEmpty
            ? _selectedRegion
            : _cityCtrl.text.trim(),
        subCity: _subCityCtrl.text.trim().isEmpty
            ? null
            : _subCityCtrl.text.trim(),
        details: _detailsCtrl.text.trim().isEmpty
            ? null
            : _detailsCtrl.text.trim(),
        latitude: _lat,
        longitude: _lng,
        exposeApproximateMap: _exposeApproximateMap,
        exposeExactCoordinates: _exposeExactCoordinates,
      );

  Future<void> _detectCurrentLocation() async {
    if (_locatingGps) return;
    setState(() {
      _locatingGps = true;
      _gpsMessage = null;
    });

    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        setState(() {
          _locatingGps = false;
          _gpsMessage =
              'Device location services are disabled. Please enable GPS or select manually.';
        });
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        setState(() {
          _locatingGps = false;
          _gpsMessage =
              'Location permission denied. You can still select your Ethiopian region and city manually.';
        });
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.medium,
          timeLimit: Duration(seconds: 12),
        ),
      );

      final resolved = await ref.read(productRepositoryProvider).reverseGeocode(
            latitude: pos.latitude,
            longitude: pos.longitude,
          );

      if (!mounted) return;
      setState(() {
        _lat = pos.latitude;
        _lng = pos.longitude;
        if (resolved != null) {
          _selectedRegion = resolved.region;
          _cityCtrl.text = resolved.city;
          _subCityCtrl.text = resolved.subCity ?? '';
          _gpsMessage =
              'Detected: ${resolved.publicDisplay}. Exact GPS coordinates remain private by default.';
        } else {
          _gpsMessage =
              'GPS coordinates captured privately (${pos.latitude.toStringAsFixed(3)}, ${pos.longitude.toStringAsFixed(3)}). Confirm your region & city below.';
        }
        _locatingGps = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _locatingGps = false;
        _gpsMessage =
            'Unable to obtain GPS fix. Please select your region and city manually.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final regionsAsync = ref.watch(ethiopianRegionsProvider);
    final regions =
        regionsAsync.value ?? EthiopiaRegionModel.ethiopianRegions;

    final selectedRegionObj = regions.firstWhere(
      (r) => r.name.toLowerCase() == _selectedRegion.toLowerCase(),
      orElse: () => regions.first,
    );

    final searchMatches = <({String region, String city})>[];
    if (_searchQuery.trim().isNotEmpty) {
      final q = _searchQuery.trim().toLowerCase();
      for (final r in regions) {
        if (r.name.toLowerCase().contains(q)) {
          for (final c in r.cities) {
            searchMatches.add((region: r.name, city: c));
          }
        } else {
          for (final c in r.cities) {
            if (c.toLowerCase().contains(q)) {
              searchMatches.add((region: r.name, city: c));
            }
          }
        }
      }
      for (final sc in EthiopiaRegionModel.addisAbabaSubCities) {
        if (sc.toLowerCase().contains(q)) {
          searchMatches.add((region: 'Addis Ababa', city: 'Addis Ababa ($sc)'));
        }
      }
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Select Product Location')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // GPS Current Location Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OutlinedButton.icon(
                    onPressed: _locatingGps ? null : _detectCurrentLocation,
                    icon: _locatingGps
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.my_location_rounded),
                    label: Text(
                      _locatingGps
                          ? 'Detecting Current Location...'
                          : 'Use Current GPS Location',
                    ),
                  ),
                  if (_gpsMessage != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _gpsMessage!,
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 14),

          // Manual Location Search
          TextField(
            controller: _searchCtrl,
            onChanged: (v) => setState(() => _searchQuery = v),
            decoration: InputDecoration(
              labelText: 'Search Ethiopian Region, City or Sub-city',
              hintText: 'e.g. Bole, Bahir Dar, Adama, Hawassa...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchCtrl.clear();
                        setState(() => _searchQuery = '');
                      },
                    )
                  : null,
            ),
          ),
          if (searchMatches.isNotEmpty) ...[
            const SizedBox(height: 8),
            Card(
              child: Column(
                children: searchMatches.take(6).map((m) {
                  return ListTile(
                    dense: true,
                    leading: const Icon(
                      Icons.place_outlined,
                      color: ShiromedaColors.deepGreen,
                    ),
                    title: Text(m.city),
                    subtitle: Text(m.region),
                    onTap: () {
                      setState(() {
                        _selectedRegion = m.region;
                        if (m.city.contains('(')) {
                          _cityCtrl.text = 'Addis Ababa';
                          _subCityCtrl.text = m.city
                              .replaceAll('Addis Ababa (', '')
                              .replaceAll(')', '');
                        } else {
                          _cityCtrl.text = m.city;
                        }
                        _searchQuery = '';
                        _searchCtrl.clear();
                      });
                    },
                  );
                }).toList(),
              ),
            ),
          ],
          const SizedBox(height: 16),

          // Region Dropdown
          DropdownButtonFormField<String>(
            initialValue: selectedRegionObj.name,
            decoration: const InputDecoration(labelText: 'Region *'),
            items: regions
                .map((r) => DropdownMenuItem(value: r.name, child: Text(r.name)))
                .toList(),
            onChanged: (val) {
              if (val == null) return;
              final nextRegion = regions.firstWhere((r) => r.name == val);
              setState(() {
                _selectedRegion = nextRegion.name;
                _cityCtrl.text = nextRegion.cities.isNotEmpty
                    ? nextRegion.cities.first
                    : nextRegion.name;
                _lat ??= nextRegion.centerLat;
                _lng ??= nextRegion.centerLng;
              });
            },
          ),
          const SizedBox(height: 12),

          // Quick City Chips for Selected Region
          if (selectedRegionObj.cities.isNotEmpty) ...[
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: selectedRegionObj.cities
                  .map(
                    (c) => ChoiceChip(
                      label: Text(c),
                      selected:
                          _cityCtrl.text.trim().toLowerCase() == c.toLowerCase(),
                      onSelected: (_) => setState(() => _cityCtrl.text = c),
                    ),
                  )
                  .toList(),
            ),
            const SizedBox(height: 12),
          ],

          TextFormField(
            controller: _cityCtrl,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'City or Town *',
              hintText: 'e.g. Addis Ababa, Gondar, Hawassa',
            ),
          ),
          const SizedBox(height: 12),

          TextFormField(
            controller: _subCityCtrl,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Neighborhood or Sub-city',
              hintText: 'e.g. Bole, Kirkos, Piazza',
            ),
          ),
          if (_selectedRegion == 'Addis Ababa') ...[
            const SizedBox(height: 8),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: EthiopiaRegionModel.addisAbabaSubCities
                  .map(
                    (sc) => ActionChip(
                      label: Text(sc, style: const TextStyle(fontSize: 12)),
                      onPressed: () => setState(() => _subCityCtrl.text = sc),
                    ),
                  )
                  .toList(),
            ),
          ],
          const SizedBox(height: 12),

          TextFormField(
            controller: _detailsCtrl,
            maxLines: 2,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Additional Location Details (Optional)',
              hintText: 'e.g. Near Edna Mall / Shiromeda Market',
            ),
          ),
          const SizedBox(height: 16),

          // Location Privacy Controls
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  value: _exposeApproximateMap,
                  activeThumbColor: ShiromedaColors.deepGreen,
                  title: const Text('Show Area on Map'),
                  subtitle: const Text(
                    'Allow shoppers to view the general city/area on a map.',
                  ),
                  onChanged: (v) => setState(() => _exposeApproximateMap = v),
                ),
                const Divider(),
                SwitchListTile(
                  value: _exposeExactCoordinates,
                  activeThumbColor: ShiromedaColors.deepGreen,
                  title: const Text('Allow Exact Pin Navigation'),
                  subtitle: const Text(
                    'Keep OFF to protect your private home address/GPS coordinates.',
                  ),
                  onChanged: (v) => setState(() => _exposeExactCoordinates = v),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Live Public Preview
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: ShiromedaColors.deepGreenSoft,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: ShiromedaColors.deepGreen.withValues(alpha: 0.3),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Public Location Preview',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: ShiromedaColors.deepGreen,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _previewLocation.publicDisplay,
                  style: const TextStyle(
                    fontSize: 15.5,
                    fontWeight: FontWeight.w800,
                    color: ShiromedaColors.deepGreen,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 22),

          ElevatedButton.icon(
            onPressed: () => Navigator.pop(context, _previewLocation),
            icon: const Icon(Icons.check_rounded),
            label: const Text('Confirm Location'),
          ),
        ],
      ),
    );
  }
}
