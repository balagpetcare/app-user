part of '../../main.dart';

const _doctorAnimalCodes = ['CATTLE', 'GOAT', 'POULTRY', 'DOG', 'CAT', 'OTHER'];

/// Mutable filter draft. The list screen keeps one copy; the sheet edits a clone.
class _DoctorFilters {
  Map<String, dynamic>? area;
  String? animalType;
  Map<String, dynamic>? category;
  bool homeVisit = false;
  bool emergency = false;
  bool online = false;

  _DoctorFilters clone() => _DoctorFilters()
    ..area = area
    ..animalType = animalType
    ..category = category
    ..homeVisit = homeVisit
    ..emergency = emergency
    ..online = online;

  int get activeCount => [
    area != null,
    animalType != null,
    category != null,
    homeVisit,
    emergency,
    online,
  ].where((on) => on).length;
}

String _doctorAnimalLabel(String code, bool english) => switch (code) {
  'CATTLE' => english ? 'Cattle' : 'গরু',
  'GOAT' => english ? 'Goat' : 'ছাগল',
  'POULTRY' => english ? 'Poultry' : 'হাঁস-মুরগি',
  'DOG' => english ? 'Dog' : 'কুকুর',
  'CAT' => english ? 'Cat' : 'বিড়াল',
  _ => english ? 'Other' : 'অন্যান্য',
};

List<Map<String, dynamic>> _doctorMaps(dynamic raw) => raw is List
    ? raw
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList()
    : <Map<String, dynamic>>[];

class NearbyProviderDetailsScreen extends StatefulWidget {
  const NearbyProviderDetailsScreen({
    required this.api,
    required this.language,
    required this.kind,
    required this.providerId,
    super.key,
  });
  final AuthApi api;
  final AppLanguage language;
  final String kind;
  final String providerId;

  @override
  State<NearbyProviderDetailsScreen> createState() =>
      _NearbyProviderDetailsScreenState();
}

class _NearbyProviderDetailsScreenState
    extends State<NearbyProviderDetailsScreen> {
  Map<String, dynamic>? provider;
  String? error;
  String t(String bn, String en) => _authCopy(widget.language, bn, en);

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    try {
      final result = await widget.api.discoveryProvider(
        kind: widget.kind,
        id: widget.providerId,
      );
      if (mounted) setState(() => provider = result);
    } catch (_) {
      if (mounted) {
        setState(
          () => error = t(
            'সেবাদাতার তথ্য পাওয়া যায়নি।',
            'Provider details unavailable.',
          ),
        );
      }
    }
  }

  void book(Map<String, dynamic> service) {
    final mode = service['mode']?.toString() ?? 'HOME_VISIT';
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => _DiscoveryBookingScreen(
          api: widget.api,
          language: widget.language,
          item: {'offeringId': service['id']},
          species:
              (service['species'] as List?)?.whereType<String>().firstOrNull ??
              'cattle_goat',
          mode: mode,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final data = provider;
    final services = (data?['services'] as List? ?? [])
        .whereType<Map>()
        .map(Map<String, dynamic>.from)
        .toList();
    return Scaffold(
      appBar: AppBar(
        title: Text(
          data?['name']?.toString() ?? t('সেবাদাতা', 'Service provider'),
        ),
      ),
      body: error != null
          ? Center(child: Text(error!))
          : data == null
          ? const Center(child: CircularProgressIndicator())
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Text(
                  data['subtitle']?.toString() ?? '',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                if (data['bio'] != null) ...[
                  const SizedBox(height: 12),
                  Text(data['bio'].toString()),
                ],
                const SizedBox(height: 20),
                Text(
                  t('সেবা', 'Services'),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                ...services.map(
                  (service) => Card(
                    child: ListTile(
                      title: Text(
                        service['title']?.toString() ?? t('সেবা', 'Service'),
                      ),
                      subtitle: Text('৳${service['priceBdt'] ?? '-'}'),
                      trailing: FilledButton(
                        onPressed: () => book(service),
                        child: Text(t('বুক করুন', 'Book')),
                      ),
                    ),
                  ),
                ),
                if (services.isEmpty)
                  Text(t('এখন কোনো সেবা নেই।', 'No services available now.')),
              ],
            ),
    );
  }
}

class NearbyProviderScreen extends StatefulWidget {
  const NearbyProviderScreen({
    required this.language,
    required this.api,
    this.onOpenProvider,
    super.key,
  });
  final AppLanguage language;
  final AuthApi api;
  final ValueChanged<Map<String, dynamic>>? onOpenProvider;

  @override
  State<NearbyProviderScreen> createState() => _NearbyProviderScreenState();
}

class _NearbyProviderScreenState extends State<NearbyProviderScreen> {
  static const _locationChannel = MethodChannel('pranidoctor/service-location');
  static const _defaultLat = 23.8103;
  static const _defaultLng = 90.4125;
  bool loading = false;
  List<Map<String, dynamic>> providers = [];
  int providerPage = 1;
  bool hasMoreProviders = false;
  bool locating = true;
  bool mapMode = true;
  bool permissionDenied = false;
  double? latitude;
  double? longitude;
  double? userLatitude;
  double? userLongitude;
  DateTime? refreshedAt;
  String? error;
  Timer? refreshDebounce;
  bool tileOffline = false;
  double? searchNorth;
  double? searchSouth;
  double? searchEast;
  double? searchWest;
  double searchRadiusKm = 30;

  bool get english => widget.language == AppLanguage.english;
  String copy(String bn, String en) => _authCopy(widget.language, bn, en);

  @override
  void initState() {
    super.initState();
    locateAndSearch();
  }

  @override
  void dispose() {
    refreshDebounce?.cancel();
    super.dispose();
  }

  Future<void> locateAndSearch() async {
    setState(() {
      locating = true;
      error = null;
    });
    try {
      final value = await _locationChannel.invokeMethod<dynamic>('current');
      final point = value is Map ? value : const <String, dynamic>{};
      final lat = (point['lat'] as num?)?.toDouble();
      final lng = (point['lng'] as num?)?.toDouble();
      if (lat == null || lng == null) {
        throw const FormatException('Invalid location.');
      }
      if (mounted) {
        setState(() {
          userLatitude = lat;
          userLongitude = lng;
          permissionDenied = false;
        });
      }
      await search(lat, lng);
    } on PlatformException catch (_) {
      if (!mounted) return;
      setState(() {
        userLatitude ??= _defaultLat;
        userLongitude ??= _defaultLng;
        latitude ??= _defaultLat;
        longitude ??= _defaultLng;
        locating = false;
        error = permissionDenied
            ? copy(
                'লোকেশন অনুমতি না থাকায় ম্যাপে পিন সরিয়ে এলাকা বেছে নিন।',
                'Location permission is off. Move the map pin to choose an area.',
              )
            : copy(
                'আপনার অবস্থান পাওয়া যায়নি। ম্যাপে এলাকা বেছে নিন।',
                'Your location is unavailable. Choose an area on the map.',
              );
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        userLatitude ??= _defaultLat;
        userLongitude ??= _defaultLng;
        latitude ??= _defaultLat;
        longitude ??= _defaultLng;
        error = copy(
          'আপনার অবস্থান পাওয়া যায়নি। ম্যাপে এলাকা বেছে নিন।',
          'Your location is unavailable. Choose an area on the map.',
        );
      });
    }
  }

  int _searchRequest = 0;

  Future<void> search(
    double lat,
    double lng, {
    double? north,
    double? south,
    double? east,
    double? west,
    bool next = false,
  }) async {
    if (lat.abs() > 90 || lng.abs() > 180 || (lat == 0 && lng == 0)) return;
    refreshDebounce?.cancel();
    final page = next ? providerPage + 1 : 1;
    final request = ++_searchRequest;
    if (next) {
      lat = latitude ?? lat;
      lng = longitude ?? lng;
      north = searchNorth;
      south = searchSouth;
      east = searchEast;
      west = searchWest;
    } else {
      searchNorth = north;
      searchSouth = south;
      searchEast = east;
      searchWest = west;
      searchRadiusKm = 30;
    }
    if (mounted) {
      setState(() {
        latitude = lat;
        longitude = lng;
        locating = false;
        loading = true;
        error = null;
        if (!next) providers = [];
      });
    }
    try {
      final results = await Future.wait(
        ['DOCTOR', 'AI_TECHNICIAN', 'HEALTH_WORKER'].map(
          (kind) => widget.api.nearbyProviders(
            lat: lat,
            lng: lng,
            kind: kind,
            radiusKm: searchRadiusKm,
            north: north,
            south: south,
            east: east,
            west: west,
            page: page,
          ),
        ),
      );
      final items = <Map<String, dynamic>>[];
      final seen = <String>{};
      for (final data in results) {
        final raw = data['items'];
        if (raw is! List) {
          throw const FormatException('Invalid nearby response.');
        }
        for (final item in raw.whereType<Map>()) {
          final mapped = Map<String, dynamic>.from(item);
          if (seen.add('${mapped['kind']}:${mapped['id']}')) {
            items.add(mapped);
          }
        }
      }
      final more = results.any(
        (data) =>
            data['hasMore'] == true ||
            (data['meta'] is Map && data['meta']['hasMore'] == true),
      );
      if (!mounted || request != _searchRequest) return;
      setState(() {
        providers = next ? [...providers, ...items] : items;
        providerPage = page;
        hasMoreProviders = more;
        loading = false;
        refreshedAt = DateTime.now();
      });
    } catch (_) {
      if (mounted && request == _searchRequest) {
        setState(() {
          loading = false;
          error = copy(
            'সেবাদাতাদের তালিকা পাওয়া যায়নি।',
            'Could not load nearby providers.',
          );
        });
      }
    }
  }

  void scheduleRefresh(
    double lat,
    double lng,
    double north,
    double south,
    double east,
    double west,
  ) {
    if ([lat, lng, north, south, east, west].any((value) => !value.isFinite) ||
        north <= south ||
        north - south > 4 ||
        east <= west ||
        east - west > 6) {
      return;
    }
    refreshDebounce?.cancel();
    refreshDebounce = Timer(
      const Duration(milliseconds: 600),
      () =>
          search(lat, lng, north: north, south: south, east: east, west: west),
    );
  }

  void loadMore() {
    if (!hasMoreProviders || loading || latitude == null || longitude == null) {
      return;
    }
    search(latitude!, longitude!, next: true);
  }

  Widget providerCard(Map<String, dynamic> item) {
    final distance = item['distanceKm']?.toString() ?? '-';
    final name =
        item['name']?.toString() ?? copy('সেবাদাতা', 'Service provider');
    final kind = item['kind']?.toString() ?? 'DOCTOR';
    final id = item['id']?.toString();
    return Card(
      child: ListTile(
        leading: const CircleAvatar(
          child: Icon(Icons.medical_services_outlined),
        ),
        title: Text(name),
        subtitle: Text(copy('$distance কিমি দূরে', '$distance km away')),
        trailing: item['isOnline'] == true
            ? Chip(label: Text(copy('সক্রিয়', 'Available')))
            : Chip(label: Text(copy('অফলাইন', 'Offline'))),
        onTap: id == null
            ? null
            : () => widget.onOpenProvider?.call({'kind': kind, 'id': id}),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(copy('কাছাকাছি সেবাদাতা', 'Nearby service providers')),
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(
            copy('আপনার কাছাকাছি সেবা', 'Services near you'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 4),
          Text(
            copy(
              'সক্রিয় ও যোগ্য সেবাদাতাদের আনুমানিক অবস্থান দেখুন।',
              'See eligible active providers near your selected area.',
            ),
          ),
          const SizedBox(height: 12),
          if (latitude != null && longitude != null)
            _NearbyMap(
              latitude: latitude!,
              longitude: longitude!,
              providers: providers,
              loading: loading || locating,
              onMove: scheduleRefresh,
              onRecenter: locateAndSearch,
              onOpenProvider: widget.onOpenProvider,
              english: english,
              userLatitude: userLatitude,
              userLongitude: userLongitude,
            ),
          const SizedBox(height: 8),
          if (permissionDenied || (latitude != null && error != null))
            Card(
              child: ListTile(
                leading: const Icon(Icons.push_pin_outlined),
                title: Text(
                  copy(
                    'ম্যাপের পিন সরিয়ে এলাকা বাছুন',
                    'Move the map pin to choose an area',
                  ),
                ),
                subtitle: Text(
                  copy(
                    'লোকেশন শেয়ার না করেও কাছাকাছি সেবা খুঁজতে পারবেন।',
                    'Find nearby services without sharing device location.',
                  ),
                ),
              ),
            ),
          if (error != null) ...[
            Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: locateAndSearch,
              icon: const Icon(Icons.my_location),
              label: Text(copy('আবার অবস্থান নিন', 'Use my location again')),
            ),
          ],
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: Text(
                  copy(
                    '${providers.length}টি ফলাফল',
                    '${providers.length} results',
                  ),
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              SegmentedButton<bool>(
                segments: [
                  ButtonSegment(
                    value: true,
                    label: Text(copy('মানচিত্র', 'Map')),
                    icon: const Icon(Icons.map_outlined),
                  ),
                  ButtonSegment(
                    value: false,
                    label: Text(copy('তালিকা', 'List')),
                    icon: const Icon(Icons.list),
                  ),
                ],
                selected: {mapMode},
                onSelectionChanged: (v) => setState(() => mapMode = v.first),
              ),
            ],
          ),
          if (refreshedAt != null)
            Text(
              copy('সর্বশেষ আপডেট: এখন', 'Updated just now'),
              style: Theme.of(context).textTheme.bodySmall,
            ),
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed: locateAndSearch,
            icon: const Icon(Icons.my_location_outlined),
            label: Text(copy('আবার অবস্থান নিন', 'Recenter and refresh')),
          ),
          if (!mapMode) ...providers.map(providerCard),
          if (hasMoreProviders)
            OutlinedButton.icon(
              onPressed: loading ? null : loadMore,
              icon: const Icon(Icons.expand_more),
              label: Text(copy('আরও সেবাদাতা লোড করুন', 'Load more providers')),
            ),
          if (!loading && providers.isEmpty && error == null)
            Text(
              copy(
                'এই এলাকায় যোগ্য সক্রিয় সেবাদাতা পাওয়া যায়নি।',
                'No eligible active providers found in this area.',
              ),
            ),
        ],
      ),
    ),
  );
}

class _NearbyMap extends StatefulWidget {
  const _NearbyMap({
    required this.latitude,
    required this.longitude,
    required this.providers,
    required this.loading,
    required this.onMove,
    required this.onRecenter,
    required this.onOpenProvider,
    required this.english,
    this.userLatitude,
    this.userLongitude,
  });
  final double latitude;
  final double longitude;
  final List<Map<String, dynamic>> providers;
  final bool loading;
  final void Function(
    double lat,
    double lng,
    double north,
    double south,
    double east,
    double west,
  )
  onMove;
  final VoidCallback onRecenter;
  final ValueChanged<Map<String, dynamic>>? onOpenProvider;
  final bool english;
  final double? userLatitude;
  final double? userLongitude;
  @override
  State<_NearbyMap> createState() => _NearbyMapState();
}

class _NearbyMapState extends State<_NearbyMap> {
  _NearbyMapState();
  final _transform = TransformationController();
  late double _mapLat = widget.latitude;
  late double _mapLng = widget.longitude;
  static const _zoom = 13;
  static const _tileSize = 256.0;
  double _worldX(double lng) => (lng + 180) / 360 * (1 << _zoom) * _tileSize;
  double _worldY(double lat) {
    final radians = lat * math.pi / 180;
    return (1 - math.log(math.tan(radians) + 1 / math.cos(radians)) / math.pi) /
        2 *
        (1 << _zoom) *
        _tileSize;
  }

  double _latFromY(double y) {
    final n = math.pi - 2 * math.pi * y / ((1 << _zoom) * _tileSize);
    return 180 / math.pi * math.atan((math.exp(n) - math.exp(-n)) / 2);
  }

  double _lngFromX(double x) => x / ((1 << _zoom) * _tileSize) * 360 - 180;

  @override
  void dispose() {
    _transform.dispose();
    super.dispose();
  }

  void moved(Size size) {
    final scene = _transform.toScene(Offset(size.width / 2, 215));
    final targetX = _worldX(_mapLng) + scene.dx - size.width / 2;
    final targetY = _worldY(_mapLat) + scene.dy - 215;
    final topLeft = _transform.toScene(const Offset(0, 0));
    final bottomRight = _transform.toScene(Offset(size.width, 430));
    final west = _lngFromX(_worldX(_mapLng) + topLeft.dx - size.width / 2);
    final east = _lngFromX(_worldX(_mapLng) + bottomRight.dx - size.width / 2);
    final north = _latFromY(_worldY(_mapLat) + topLeft.dy - 215);
    final south = _latFromY(_worldY(_mapLat) + bottomRight.dy - 215);
    widget.onMove(
      _latFromY(targetY),
      _lngFromX(targetX),
      north,
      south,
      east,
      west,
    );
  }

  @override
  void didUpdateWidget(covariant _NearbyMap oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.latitude != widget.latitude ||
        oldWidget.longitude != widget.longitude) {
      _mapLat = widget.latitude;
      _mapLng = widget.longitude;
      _transform.value = Matrix4.identity();
    }
  }

  void recenter() {
    final lat = widget.userLatitude ?? widget.latitude;
    final lng = widget.userLongitude ?? widget.longitude;
    setState(() {
      _mapLat = lat;
      _mapLng = lng;
      _transform.value = Matrix4.identity();
    });
    widget.onRecenter();
  }

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 430,
    child: LayoutBuilder(
      builder: (context, constraints) {
        final cx = _worldX(_mapLng), cy = _worldY(_mapLat);
        final tx = cx ~/ _tileSize, ty = cy ~/ _tileSize;
        final tiles = <Widget>[];
        for (var y = ty - 2; y <= ty + 2; y++) {
          for (var x = tx - 2; x <= tx + 2; x++) {
            final max = 1 << _zoom, wx = ((x % max) + max) % max;
            tiles.add(
              Positioned(
                left: x * _tileSize - cx + constraints.maxWidth / 2,
                top: y * _tileSize - cy + 215,
                width: _tileSize,
                height: _tileSize,
                child: Image.network(
                  'https://tile.openstreetmap.org/$_zoom/$wx/$y.png',
                  headers: const {
                    'User-Agent': 'PraniDoctor/1.0 (OpenStreetMap tiles; contact project owner)',
                  },
                  fit: BoxFit.cover,
                  errorBuilder: (_, _, _) => ColoredBox(
                    color: Theme.of(context)
                        .colorScheme
                        .surfaceContainerHighest,
                  ),
                ),
              ),
            );
          }
        }
        final markers = <Widget>[];
        final groups = <String, List<Map<String, dynamic>>>{};
        for (final item in widget.providers) {
          final lat = double.tryParse('${item['mapLat']}');
          final lng = double.tryParse('${item['mapLng']}');
          if (lat == null || lng == null) continue;
          final key = '${(lat * 100).round()}:${(lng * 100).round()}';
          (groups[key] ??= []).add(item);
        }
        for (final group in groups.values) {
          final item = group.first;
          final lat = double.parse('${item['mapLat']}');
          final lng = double.parse('${item['mapLng']}');
          final name =
              item['name']?.toString() ??
              (widget.english ? 'Provider' : 'সেবাদাতা');
          final id = item['id']?.toString();
          final kind = item['kind']?.toString() ?? 'DOCTOR';
          markers.add(
            Positioned(
              left: _worldX(lng) - cx + constraints.maxWidth / 2 - 20,
              top: _worldY(lat) - cy + 195,
              child: Semantics(
                label: group.length > 1 ? '${group.length} providers' : name,
                button: true,
                child: IconButton(
                  tooltip: group.length > 1
                      ? '${group.length} providers'
                      : name,
                  onPressed: id == null
                      ? null
                      : () {
                          if (group.length == 1) {
                            widget.onOpenProvider?.call({
                              'kind': kind,
                              'id': id,
                            });
                            return;
                          }
                          showModalBottomSheet<void>(
                            context: context,
                            builder: (context) => SafeArea(
                              child: ListView(
                                shrinkWrap: true,
                                children: [
                                  ListTile(
                                    title: Text(
                                      widget.english
                                          ? '${group.length} providers'
                                          : '${group.length} সেবাদাতা',
                                    ),
                                  ),
                                  ...group.map((provider) {
                                    final providerId = provider['id']
                                        ?.toString();
                                    final providerKind =
                                        provider['kind']?.toString() ??
                                        'DOCTOR';
                                    return ListTile(
                                      title: Text(
                                        provider['name']?.toString() ??
                                            (widget.english
                                                ? 'Provider'
                                                : 'সেবাদাতা'),
                                      ),
                                      subtitle: Text(
                                        '${provider['distanceKm'] ?? '-'} km',
                                      ),
                                      onTap: providerId == null
                                          ? null
                                          : () {
                                              Navigator.pop(context);
                                              widget.onOpenProvider?.call({
                                                'kind': providerKind,
                                                'id': providerId,
                                              });
                                            },
                                    );
                                  }),
                                ],
                              ),
                            ),
                          );
                        },
                  icon: Badge(
                    isLabelVisible: group.length > 1,
                    label: Text('${group.length}'),
                    child: Icon(
                      Icons.location_on,
                      size: 40,
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
              ),
            ),
          );
        }
        return ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: Stack(
            children: [
              InteractiveViewer(
                transformationController: _transform,
                minScale: 1,
                maxScale: 4,
                boundaryMargin: const EdgeInsets.all(240),
                onInteractionUpdate: (_) => moved(constraints.biggest),
                onInteractionEnd: (_) => moved(constraints.biggest),
                child: SizedBox(
                  width: constraints.maxWidth,
                  height: 430,
                  child: Stack(
                    children: [
                      ...tiles,
                      ...markers,
                      Positioned(
                        left: constraints.maxWidth / 2 - 10,
                        top: 205,
                        child: Icon(
                          Icons.my_location,
                          color: Theme.of(context).colorScheme.secondary,
                          size: 24,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Positioned(
                right: 8,
                top: 8,
                child: FloatingActionButton.small(
                  heroTag: 'nearby-recenter',
                  onPressed: recenter,
                  tooltip: widget.english ? 'Recenter' : 'আবার কেন্দ্রে আনুন',
                  child: const Icon(Icons.my_location),
                ),
              ),
              if (widget.loading)
                const Positioned(
                  left: 0,
                  right: 0,
                  top: 0,
                  child: LinearProgressIndicator(),
                ),
              const Positioned(
                left: 8,
                bottom: 8,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: Color(0xEFFFFFFF),
                    borderRadius: BorderRadius.all(Radius.circular(4)),
                  ),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                    child: Text(
                      '© OpenStreetMap contributors',
                      style: TextStyle(fontSize: 10, color: Colors.black87),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
      },
    ),
  );
}

class DoctorDirectory extends StatefulWidget {
  const DoctorDirectory({required this.language, required this.api, super.key});
  final AppLanguage language;
  final AuthApi api;
  @override
  State<DoctorDirectory> createState() => _DoctorDirectoryState();
}

class _DoctorDirectoryState extends State<DoctorDirectory> {
  static const _pageSize = 20;
  final _filters = _DoctorFilters();
  List<Map<String, dynamic>> doctors = [];
  List<Map<String, dynamic>> categories = [];
  int total = 0;
  bool loading = false;
  bool failed = false;
  bool more = false;
  int requestId = 0;

  bool get english => widget.language == AppLanguage.english;
  String copy(String bn, String en) => _authCopy(widget.language, bn, en);

  @override
  void initState() {
    super.initState();
    load();
    loadCategories();
  }

  Future<void> loadCategories() async {
    try {
      final data = await widget.api.serviceCategories();
      if (!mounted) return;
      setState(() => categories = _doctorMaps(data['categories']));
    } catch (_) {
      // Specialty chips are optional; the list still works without them.
    }
  }

  Future<void> load({bool next = false}) async {
    final id = ++requestId;
    final f = _filters;
    setState(() {
      loading = true;
      failed = false;
      if (!next) doctors = [];
    });
    try {
      final data = await widget.api.doctorDirectory(
        offset: next ? doctors.length : 0,
        limit: _pageSize,
        areaId: f.area?['id'] as String?,
        animalType: f.animalType,
        serviceCategoryId: f.category?['id'] as String?,
        homeVisit: f.homeVisit ? true : null,
        emergency: f.emergency ? true : null,
        onlineConsultation: f.online ? true : null,
      );
      final list = data['doctors'];
      final pagination = data['pagination'];
      if (list is! List ||
          pagination is! Map ||
          pagination['hasMore'] is! bool) {
        throw const FormatException('Invalid directory.');
      }
      final parsed = _doctorMaps(list);
      if (!mounted || id != requestId) return;
      setState(() {
        doctors = next ? [...doctors, ...parsed] : parsed;
        total = pagination['total'] is int
            ? pagination['total'] as int
            : doctors.length;
        more = pagination['hasMore'] as bool;
        loading = false;
      });
    } catch (_) {
      if (mounted && id == requestId) {
        setState(() {
          loading = false;
          failed = true;
        });
      }
    }
  }

  void applyFilters(_DoctorFilters next) {
    setState(() {
      _filters
        ..area = next.area
        ..animalType = next.animalType
        ..category = next.category
        ..homeVisit = next.homeVisit
        ..emergency = next.emergency
        ..online = next.online;
    });
    load();
  }

  void resetFilters() => applyFilters(_DoctorFilters());

  Future<void> openFilters() async {
    final result = await showModalBottomSheet<_DoctorFilters>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _DoctorFilterSheet(
        language: widget.language,
        api: widget.api,
        initial: _filters.clone(),
        categories: categories,
      ),
    );
    if (result != null) applyFilters(result);
  }

  List<Widget> activeChips() {
    final f = _filters;
    final chips = <Widget>[];
    void add(String label, _DoctorFilters Function() without) {
      chips.add(
        InputChip(label: Text(label), onDeleted: () => applyFilters(without())),
      );
    }

    if (f.area != null) {
      add(_areaName(f.area!, english), () => f.clone()..area = null);
    }
    if (f.animalType != null) {
      add(
        _doctorAnimalLabel(f.animalType!, english),
        () => f.clone()..animalType = null,
      );
    }
    if (f.category != null) {
      add('${f.category!['name'] ?? ''}', () => f.clone()..category = null);
    }
    if (f.homeVisit) {
      add(
        copy('বাড়িতে সেবা', 'Home visit'),
        () => f.clone()..homeVisit = false,
      );
    }
    if (f.emergency) {
      add(copy('জরুরি সেবা', 'Emergency'), () => f.clone()..emergency = false);
    }
    if (f.online) {
      add(
        copy('অনলাইন পরামর্শ', 'Online consultation'),
        () => f.clone()..online = false,
      );
    }
    return chips;
  }

  Widget doctorCard(Map<String, dynamic> doctor) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final badges = <String>[
      if (doctor['homeVisit'] == true) copy('বাড়িতে সেবা', 'Home visit'),
      if (doctor['emergency'] == true) copy('জরুরি', 'Emergency'),
      if (doctor['onlineConsultation'] == true) copy('অনলাইন', 'Online'),
    ];
    final fee = doctor['fee']?.toString();
    final areaText = doctor['areaText']?.toString() ?? '';
    final degree = doctor['degreeOrQualification']?.toString();
    final serviceType = doctor['serviceType']?.toString();
    return _DashboardPanel(
      onTap: doctor['id'] is String
          ? () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => DoctorProfileScreen(
                  api: widget.api,
                  language: widget.language,
                  doctorId: doctor['id'] as String,
                ),
              ),
            )
          : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  doctor['name'] is String
                      ? doctor['name'] as String
                      : T.of(widget.language, 'doctor'),
                  style: theme.textTheme.titleMedium,
                ),
              ),
              const Icon(Icons.chevron_right),
            ],
          ),
          if (degree != null && degree.isNotEmpty) ...[
            const SizedBox(height: 4),
            Text(degree, style: theme.textTheme.bodyMedium),
          ],
          if (serviceType != null && serviceType.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              serviceType,
              style: theme.textTheme.bodySmall?.copyWith(
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
          if (areaText.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(
              children: [
                Icon(
                  Icons.location_on_outlined,
                  size: 18,
                  color: scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(areaText, style: theme.textTheme.bodySmall),
                ),
              ],
            ),
          ],
          if (badges.isNotEmpty || (fee != null && fee.isNotEmpty)) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                for (final badge in badges)
                  Chip(
                    label: Text(badge),
                    visualDensity: VisualDensity.compact,
                  ),
                if (fee != null && fee.isNotEmpty)
                  Text(
                    copy('ভিজিট ফি ৳$fee', 'Visit fee ৳$fee'),
                    style: theme.textTheme.labelMedium,
                  ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final f = _filters;
    final count = f.activeCount;
    return Scaffold(
      appBar: AppBar(title: Text(T.of(widget.language, 'vet'))),
      body: RefreshIndicator(
        onRefresh: () => load(),
        child: _DashboardScroll(
          children: [
            Text(
              copy('ডাক্তারদের তালিকা', 'Doctor directory'),
              style: theme.textTheme.headlineSmall,
            ),
            const SizedBox(height: 4),
            Text(
              copy(
                'মোট ${_numLabel(total, false)} জন ডাক্তার',
                '${_numLabel(total, true)} doctors',
              ),
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: openFilters,
              icon: const Icon(Icons.tune),
              label: Text(
                count == 0
                    ? copy('ফিল্টার', 'Filters')
                    : copy(
                        'ফিল্টার · ${_numLabel(count, false)}',
                        'Filters · ${_numLabel(count, true)}',
                      ),
              ),
            ),
            if (count > 0) ...[
              const SizedBox(height: 10),
              Wrap(spacing: 6, runSpacing: 6, children: activeChips()),
              TextButton(
                onPressed: resetFilters,
                child: Text(copy('সব ফিল্টার মুছুন', 'Clear all filters')),
              ),
            ],
            const SizedBox(height: 12),
            if (loading && doctors.isEmpty)
              const Center(child: CircularProgressIndicator()),
            if (failed)
              _DashboardError(
                language: widget.language,
                onRetry: () => load(next: doctors.isNotEmpty),
              ),
            if (!loading && !failed && doctors.isEmpty)
              _DashboardPanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      copy(
                        'এই ফিল্টারে কোনো ডাক্তার পাওয়া যায়নি।',
                        'No doctors match these filters.',
                      ),
                    ),
                    if (count > 0) ...[
                      const SizedBox(height: 8),
                      OutlinedButton(
                        onPressed: resetFilters,
                        child: Text(copy('ফিল্টার রিসেট', 'Reset filters')),
                      ),
                    ],
                  ],
                ),
              ),
            for (final doctor in doctors) ...[
              doctorCard(doctor),
              const SizedBox(height: 12),
            ],
            if (more)
              OutlinedButton(
                onPressed: loading ? null : () => load(next: true),
                child: Text(copy('আরও দেখুন', 'Load more')),
              ),
            if (loading && doctors.isNotEmpty)
              const Center(child: CircularProgressIndicator()),
          ],
        ),
      ),
    );
  }
}

String _areaName(Map<String, dynamic> area, bool english) {
  final name = english
      ? '${area['name'] ?? ''}'
      : '${area['nameBn'] ?? area['name'] ?? ''}';
  return name;
}

class _DoctorFilterSheet extends StatefulWidget {
  const _DoctorFilterSheet({
    required this.language,
    required this.api,
    required this.initial,
    required this.categories,
  });
  final AppLanguage language;
  final AuthApi api;
  final _DoctorFilters initial;
  final List<Map<String, dynamic>> categories;
  @override
  State<_DoctorFilterSheet> createState() => _DoctorFilterSheetState();
}

class _DoctorFilterSheetState extends State<_DoctorFilterSheet> {
  late final _DoctorFilters draft = widget.initial;
  final areaController = TextEditingController();
  Timer? debounce;
  int searchId = 0;
  bool searching = false;
  String? areaMessage;
  List<Map<String, dynamic>> areaResults = [];

  bool get english => widget.language == AppLanguage.english;
  String copy(String bn, String en) => _authCopy(widget.language, bn, en);

  @override
  void dispose() {
    debounce?.cancel();
    areaController.dispose();
    super.dispose();
  }

  void onAreaChanged(String value) {
    debounce?.cancel();
    debounce = Timer(
      const Duration(milliseconds: 350),
      () => searchAreas(value),
    );
  }

  Future<void> searchAreas(String value) async {
    final q = value.trim();
    final id = ++searchId;
    if (q.length < 2) {
      setState(() {
        areaResults = [];
        areaMessage = null;
        searching = false;
      });
      return;
    }
    setState(() {
      searching = true;
      areaMessage = null;
    });
    try {
      final data = await widget.api.discoveryAreas(q);
      if (!mounted || id != searchId) return;
      setState(() {
        areaResults = _doctorMaps(data['items']);
        searching = false;
      });
    } catch (_) {
      if (!mounted || id != searchId) return;
      setState(() {
        searching = false;
        areaMessage = copy(
          'এলাকা খোঁজা যায়নি। আবার চেষ্টা করুন।',
          'Could not search areas. Try again.',
        );
      });
    }
  }

  void reset() {
    setState(() {
      draft
        ..area = null
        ..animalType = null
        ..category = null
        ..homeVisit = false
        ..emergency = false
        ..online = false;
    });
  }

  String animalLabel(String code) => _doctorAnimalLabel(code, english);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    Widget section(String label) => Padding(
      padding: const EdgeInsets.only(top: 18, bottom: 8),
      child: Text(label, style: theme.textTheme.titleSmall),
    );
    return Padding(
      padding: EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: MediaQuery.viewInsetsOf(context).bottom + 8,
      ),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxHeight: MediaQuery.sizeOf(context).height * 0.85,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              copy('ডাক্তার খুঁজুন', 'Filter doctors'),
              style: theme.textTheme.titleLarge,
            ),
            Flexible(
              child: ListView(
                shrinkWrap: true,
                children: [
                  section(copy('এলাকা', 'Location')),
                  if (draft.area != null)
                    Card(
                      margin: EdgeInsets.zero,
                      child: ListTile(
                        leading: const Icon(Icons.location_on_outlined),
                        title: Text(_areaName(draft.area!, english)),
                        subtitle: Text(
                          copy('নির্বাচিত এলাকা', 'Selected area'),
                        ),
                        trailing: IconButton(
                          tooltip: copy('মুছুন', 'Remove'),
                          icon: const Icon(Icons.close),
                          onPressed: () => setState(() => draft.area = null),
                        ),
                      ),
                    )
                  else
                    TextField(
                      controller: areaController,
                      onChanged: onAreaChanged,
                      decoration: InputDecoration(
                        prefixIcon: const Icon(Icons.search),
                        labelText: copy(
                          'উপজেলা বা এলাকার নাম লিখুন',
                          'Type an upazila or area name',
                        ),
                        border: const OutlineInputBorder(),
                      ),
                    ),
                  if (searching)
                    const Padding(
                      padding: EdgeInsets.all(12),
                      child: LinearProgressIndicator(),
                    ),
                  if (areaMessage != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 8),
                      child: Text(
                        areaMessage!,
                        style: TextStyle(color: scheme.error),
                      ),
                    ),
                  if (draft.area == null)
                    for (final area in areaResults)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        title: Text(_areaName(area, english)),
                        subtitle: area['parent'] is Map
                            ? Text(
                                _areaName(
                                  Map<String, dynamic>.from(
                                    area['parent'] as Map,
                                  ),
                                  english,
                                ),
                              )
                            : null,
                        onTap: () {
                          setState(() {
                            draft.area = area;
                            areaResults = [];
                            areaController.clear();
                          });
                        },
                      ),
                  section(copy('প্রাণীর ধরন', 'Animal type')),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      ChoiceChip(
                        label: Text(copy('সব', 'All')),
                        selected: draft.animalType == null,
                        onSelected: (_) =>
                            setState(() => draft.animalType = null),
                      ),
                      for (final code in _doctorAnimalCodes)
                        ChoiceChip(
                          label: Text(animalLabel(code)),
                          selected: draft.animalType == code,
                          onSelected: (_) =>
                              setState(() => draft.animalType = code),
                        ),
                    ],
                  ),
                  section(copy('ডাক্তারের বিশেষত্ব', 'Specialty')),
                  if (widget.categories.isEmpty)
                    Text(
                      copy(
                        'বিশেষত্বের তালিকা এখন পাওয়া যায়নি।',
                        'Specialties are unavailable right now.',
                      ),
                      style: theme.textTheme.bodySmall,
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        ChoiceChip(
                          label: Text(copy('সব', 'All')),
                          selected: draft.category == null,
                          onSelected: (_) =>
                              setState(() => draft.category = null),
                        ),
                        for (final category in widget.categories)
                          ChoiceChip(
                            label: Text('${category['name'] ?? ''}'),
                            selected: draft.category?['id'] == category['id'],
                            onSelected: (_) =>
                                setState(() => draft.category = category),
                          ),
                      ],
                    ),
                  section(copy('সেবার ধরন', 'Service type')),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilterChip(
                        label: Text(copy('বাড়িতে সেবা', 'Home visit')),
                        selected: draft.homeVisit,
                        onSelected: (on) =>
                            setState(() => draft.homeVisit = on),
                      ),
                      FilterChip(
                        label: Text(copy('জরুরি সেবা', 'Emergency')),
                        selected: draft.emergency,
                        onSelected: (on) =>
                            setState(() => draft.emergency = on),
                      ),
                      FilterChip(
                        label: Text(
                          copy('অনলাইন পরামর্শ', 'Online consultation'),
                        ),
                        selected: draft.online,
                        onSelected: (on) => setState(() => draft.online = on),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: reset,
                    child: Text(copy('রিসেট', 'Reset')),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: FilledButton(
                    onPressed: () => Navigator.of(context).pop(draft),
                    child: Text(copy('ফলাফল দেখুন', 'Show results')),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
