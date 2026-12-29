part of '../../main.dart';

/// The doctor directory and the nearby provider list. Both are the same screen over one server
/// search: every filter, the sorting and the paging run in the database, so the app holds only the
/// rows the customer has scrolled to, however many providers are registered.

const _providerKinds = ['DOCTOR', 'AI_TECHNICIAN', 'HEALTH_WORKER'];
const _providerSpecies = ['cattle_goat', 'poultry_duck', 'pet'];
const _providerRadii = [30, 50, 100];
const _providerFeeCaps = [300, 500, 1000, 2000];

enum _ProviderSort {
  recommended('recommended'),
  distance('distance'),
  rating('rating'),
  experience('experience'),
  feeLow('fee_low'),
  feeHigh('fee_high'),
  name('name');

  const _ProviderSort(this.key);
  final String key;

  String label(bool english) => switch (this) {
    recommended => english ? 'Recommended' : 'সেরা মিল',
    distance => english ? 'Nearest first' : 'কাছের আগে',
    rating => english ? 'Highest rated' : 'রেটিং বেশি',
    experience => english ? 'Most experienced' : 'অভিজ্ঞতা বেশি',
    feeLow => english ? 'Lowest fee' : 'ফি কম',
    feeHigh => english ? 'Highest fee' : 'ফি বেশি',
    name => english ? 'Name (A–Z)' : 'নাম অনুযায়ী',
  };
}

/// Title of the provider list: breeding workers get their own heading.
String _providerListTitle(List<String> kinds, bool english) =>
    kinds.length == 1 && kinds.first == 'AI_TECHNICIAN'
    ? (english ? 'Artificial breeding workers' : 'কৃত্রিম প্রজনন কর্মীর তালিকা')
    : (english ? 'Doctor directory' : 'ডাক্তারদের তালিকা');

String _providerSpeciesLabel(String key, bool english) => switch (key) {
  'cattle_goat' => english ? 'Cattle & goat' : 'গরু-ছাগল',
  'poultry_duck' => english ? 'Poultry & duck' : 'হাঁস-মুরগি',
  _ => english ? 'Pets' : 'পোষা প্রাণী',
};

/// What the customer asked for. The screen keeps one; the filter page edits a copy.
class _ProviderQuery {
  _ProviderQuery({this.sort = _ProviderSort.recommended});

  String text = '';
  String? kind;
  Map<String, dynamic>? area;
  int? radiusKm;
  String? species;
  Map<String, dynamic>? category;
  bool homeVisit = false;
  bool emergency = false;
  bool online = false;
  bool availableNow = false;
  int? minExperience;
  double? minRating;
  int? maxFee;
  _ProviderSort sort;

  _ProviderQuery copy() => _ProviderQuery(sort: sort)
    ..text = text
    ..kind = kind
    ..area = area
    ..radiusKm = radiusKm
    ..species = species
    ..category = category
    ..homeVisit = homeVisit
    ..emergency = emergency
    ..online = online
    ..availableNow = availableNow
    ..minExperience = minExperience
    ..minRating = minRating
    ..maxFee = maxFee;

  /// Clears the filters; the typed name, the chosen kind and the order stay.
  void clearFilters() {
    area = null;
    radiusKm = null;
    species = null;
    category = null;
    homeVisit = false;
    emergency = false;
    online = false;
    availableNow = false;
    minExperience = null;
    minRating = null;
    maxFee = null;
  }

  /// Species, specialty and online advice describe doctors; another kind would match nothing.
  void keepShared() {
    if (kind == 'DOCTOR') return;
    species = null;
    category = null;
    online = false;
  }

  int get activeCount => [
    area != null,
    radiusKm != null,
    species != null,
    category != null,
    homeVisit,
    emergency,
    online,
    availableNow,
    minExperience != null,
    minRating != null,
    maxFee != null,
  ].where((on) => on).length;

  Map<String, String> toParameters({
    required List<String> kinds,
    required ({double lat, double lng})? origin,
    required int page,
    required int limit,
  }) => {
    'kinds': kinds.join(','),
    'page': '$page',
    'limit': '$limit',
    'sort':
        (sort == _ProviderSort.distance && origin == null
                ? _ProviderSort.recommended
                : sort)
            .key,
    'q': ?(text.trim().isEmpty ? null : text.trim()),
    'kind': ?(kinds.contains(kind) ? kind : null),
    'areaId': ?(area?['id'] as String?),
    if (origin != null) ...{
      'lat': origin.lat.toStringAsFixed(5),
      'lng': origin.lng.toStringAsFixed(5),
      'radiusKm': ?radiusKm?.toString(),
    },
    'species': ?species,
    'serviceCategoryId': ?(category?['id'] as String?),
    if (homeVisit) 'homeVisit': 'true',
    if (emergency) 'emergency': 'true',
    if (online) 'onlineConsultation': 'true',
    if (availableNow) 'availableNow': 'true',
    'minExperience': ?minExperience?.toString(),
    'minRating': ?minRating?.toString(),
    'maxFee': ?maxFee?.toString(),
  };
}

enum _PlaceProblem { denied, disabled, unavailable, abroad }

/// The phone's position, or the reason there is none. The list never waits longer than this.
Future<(({double lat, double lng})?, _PlaceProblem?)>
_readProviderPlace() async {
  try {
    final value = await const MethodChannel('pranidoctor/service-location')
        .invokeMethod<dynamic>('current')
        .timeout(const Duration(seconds: 12));
    final point = value is Map ? value : const <String, dynamic>{};
    final lat = (point['lat'] as num?)?.toDouble();
    final lng = (point['lng'] as num?)?.toDouble();
    if (lat == null || lng == null || !lat.isFinite || !lng.isFinite) {
      return (null, _PlaceProblem.unavailable);
    }
    // Providers work in Bangladesh only; a distance from anywhere else says nothing.
    if (lat < 20.3 || lat > 26.8 || lng < 87.9 || lng > 92.8) {
      return (null, _PlaceProblem.abroad);
    }
    return ((lat: lat, lng: lng), null);
  } on PlatformException catch (error) {
    return (
      null,
      switch (error.code) {
        'LOCATION_DENIED' => _PlaceProblem.denied,
        'LOCATION_DISABLED' => _PlaceProblem.disabled,
        _ => _PlaceProblem.unavailable,
      },
    );
  } catch (_) {
    return (null, _PlaceProblem.unavailable);
  }
}

/// All doctors, searched by name, place, animal, service, fee and experience.
class DoctorDirectory extends StatelessWidget {
  const DoctorDirectory({required this.language, required this.api, super.key});
  final AppLanguage language;
  final AuthApi api;

  @override
  Widget build(BuildContext context) => _ProviderListScreen(
    api: api,
    language: language,
    kinds: const ['DOCTOR'],
    nearby: false,
    onOpen: (item) => Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => DoctorProfileScreen(
          api: api,
          language: language,
          doctorId: item['id'].toString(),
        ),
      ),
    ),
  );
}

/// Doctors, AI technicians and health workers as one list, nearest first.
class NearbyProviderScreen extends StatelessWidget {
  const NearbyProviderScreen({
    required this.language,
    required this.api,
    this.onOpenProvider,
    this.animalId,
    super.key,
  });
  final AppLanguage language;
  final AuthApi api;
  final ValueChanged<Map<String, dynamic>>? onOpenProvider;
  final String? animalId;

  @override
  Widget build(BuildContext context) => _ProviderListScreen(
    api: api,
    language: language,
    kinds: _providerKinds,
    nearby: true,
    onOpen: (item) {
      final kind = item['kind']?.toString() ?? 'DOCTOR';
      final id = item['id'].toString();
      final open = onOpenProvider;
      if (open != null) {
        open({'kind': kind, 'id': id, 'animalId': ?animalId});
        return;
      }
      Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => NearbyProviderDetailsScreen(
            api: api,
            language: language,
            kind: kind,
            providerId: id,
            animalId: animalId,
          ),
        ),
      );
    },
  );
}

class _ProviderListScreen extends StatefulWidget {
  const _ProviderListScreen({
    required this.api,
    required this.language,
    required this.kinds,
    required this.nearby,
    required this.onOpen,
  });
  final AuthApi api;
  final AppLanguage language;
  final List<String> kinds;
  final bool nearby;
  final ValueChanged<Map<String, dynamic>> onOpen;

  @override
  State<_ProviderListScreen> createState() => _ProviderListScreenState();
}

class _ProviderListScreenState extends State<_ProviderListScreen> {
  static const _pageSize = 20;

  late _ProviderQuery query = _ProviderQuery(
    sort: widget.nearby ? _ProviderSort.distance : _ProviderSort.recommended,
  );
  final searchController = TextEditingController();
  final scroll = ScrollController();
  Timer? debounce;

  List<Map<String, dynamic>> categories = [];
  List<Map<String, dynamic>> items = [];
  Map<String, int> counts = {};
  int total = 0;
  int page = 0;
  bool hasMore = false;
  bool loading = true;
  bool failed = false;
  int request = 0;

  bool locating = false;
  ({double lat, double lng})? origin;
  _PlaceProblem? placeProblem;

  bool get english => widget.language == AppLanguage.english;
  String t(String bn, String en) => _authCopy(widget.language, bn, en);

  @override
  void initState() {
    super.initState();
    scroll.addListener(_onScroll);
    if (widget.nearby) {
      _locateAndLoad();
    } else {
      load();
    }
    _loadCategories();
  }

  @override
  void dispose() {
    debounce?.cancel();
    searchController.dispose();
    scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (scroll.position.extentAfter < 600) _loadNext();
  }

  Future<void> _loadCategories() async {
    try {
      final data = await widget.api.serviceCategories();
      if (mounted) setState(() => categories = _doctorMaps(data['categories']));
    } catch (_) {
      // Specialties are one optional filter; the list works without them.
    }
  }

  Future<void> _locate() async {
    setState(() => locating = true);
    final (point, problem) = await _readProviderPlace();
    if (!mounted) return;
    setState(() {
      locating = false;
      origin = point ?? origin;
      placeProblem = point == null ? problem : null;
    });
  }

  Future<void> _locateAndLoad() async {
    await _locate();
    if (mounted) await load();
  }

  Future<void> load({bool next = false}) async {
    final id = ++request;
    final wanted = next ? page + 1 : 1;
    setState(() {
      loading = true;
      failed = false;
      if (!next) items = [];
    });
    try {
      final data = await widget.api.searchProviders(
        query.toParameters(
          kinds: widget.kinds,
          origin: origin,
          page: wanted,
          limit: _pageSize,
        ),
      );
      final list = data['items'];
      final meta = data['meta'];
      if (list is! List || meta is! Map) {
        throw const FormatException('Invalid provider list.');
      }
      if (!mounted || id != request) return;
      setState(() {
        // A provider can move between pages while the customer scrolls; show each one once.
        final seen = {
          for (final item in items) '${item['kind']}:${item['id']}',
        };
        items = [
          ...items,
          for (final item in _doctorMaps(list))
            if (seen.add('${item['kind']}:${item['id']}')) item,
        ];
        page = wanted;
        total = (meta['total'] as num?)?.toInt() ?? items.length;
        hasMore = meta['hasMore'] == true;
        counts = {
          if (meta['counts'] is Map)
            for (final entry in (meta['counts'] as Map).entries)
              entry.key.toString(): (entry.value as num?)?.toInt() ?? 0,
        };
        loading = false;
      });
      _fillScreen();
    } catch (_) {
      if (mounted && id == request) {
        setState(() {
          loading = false;
          failed = true;
        });
      }
    }
  }

  void _loadNext() {
    if (loading || failed || !hasMore) return;
    load(next: true);
  }

  /// A tall screen can show the whole first page, and then nothing ever scrolls.
  void _fillScreen() => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (mounted && scroll.hasClients) _onScroll();
  });

  void _apply(_ProviderQuery next) {
    debounce?.cancel();
    setState(() => query = next);
    if (scroll.hasClients) scroll.jumpTo(0);
    load();
  }

  void _change(void Function(_ProviderQuery query) edit) {
    final next = query.copy();
    edit(next);
    _apply(next);
  }

  void _onSearch(String value) {
    debounce?.cancel();
    debounce = Timer(const Duration(milliseconds: 400), () {
      if (value.trim() != query.text.trim()) _change((q) => q.text = value);
    });
    setState(() {});
  }

  Future<void> _openFilters() async {
    FocusScope.of(context).unfocus();
    final result = await Navigator.of(context).push<_ProviderQuery>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (_) => _ProviderFilterPage(
          api: widget.api,
          language: widget.language,
          kinds: widget.kinds,
          initial: query.copy(),
          categories: categories,
          origin: origin,
        ),
      ),
    );
    if (result != null && mounted) _apply(result);
  }

  Future<void> _openSort() async {
    FocusScope.of(context).unfocus();
    final picked = await showModalBottomSheet<_ProviderSort>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheet) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.only(bottom: 8),
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                t('কোনটি আগে দেখবেন?', 'Sort by'),
                style: Theme.of(sheet).textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w700),
              ),
            ),
            for (final sort in _ProviderSort.values)
              ListTile(
                contentPadding: const EdgeInsets.symmetric(horizontal: 20),
                title: Text(sort.label(english)),
                selected: sort == query.sort,
                trailing: sort == query.sort
                    ? Icon(
                        Icons.check,
                        color: Theme.of(sheet).colorScheme.primary,
                      )
                    : null,
                onTap: () => Navigator.of(sheet).pop(sort),
              ),
          ],
        ),
      ),
    );
    if (picked == null || !mounted || picked == query.sort) return;
    // The directory asks for the position only when the customer wants distances.
    if (picked == _ProviderSort.distance && origin == null) {
      await _locate();
      if (!mounted) return;
      if (origin == null) return;
    }
    _change((q) => q.sort = picked);
  }

  String _placeText() => switch (placeProblem) {
    _PlaceProblem.denied => t(
      'অবস্থানের অনুমতি নেই, তাই দূরত্ব দেখানো যাচ্ছে না।',
      'Location permission is off, so distances are not shown.',
    ),
    _PlaceProblem.disabled => t(
      'ফোনের লোকেশন বন্ধ আছে। চালু করলে দূরত্ব দেখাবে।',
      'Location is off on this phone. Turn it on to see distances.',
    ),
    _PlaceProblem.abroad => t(
      'ফোনের অবস্থান বাংলাদেশের বাইরে দেখাচ্ছে, তাই দূরত্ব দেখানো যাচ্ছে না।',
      'This phone reports a place outside Bangladesh, so distances are not shown.',
    ),
    _ => t(
      'আপনার অবস্থান পাওয়া যায়নি, তাই দূরত্ব দেখানো যাচ্ছে না।',
      'Your location was not found, so distances are not shown.',
    ),
  };

  String _countText() {
    final n = shopNumber(total, bengali: !english);
    if (!widget.nearby || query.kind == 'DOCTOR') {
      return t('$n জন ডাক্তার', '$n doctors');
    }
    return t('$n জন সেবাদাতা', '$n providers');
  }

  Widget _header(ThemeData theme) {
    final scheme = theme.colorScheme;
    final active = query.activeCount;
    return Material(
      color: scheme.surface,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: searchController,
                    onChanged: _onSearch,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (value) {
                      if (value.trim() != query.text.trim()) {
                        _change((q) => q.text = value);
                      }
                    },
                    decoration: InputDecoration(
                      isDense: true,
                      hintText: t('নাম বা বিশেষত্ব লিখুন', 'Name or specialty'),
                      prefixIcon: Icon(Icons.search, color: scheme.primary),
                      suffixIcon: searchController.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: t('মুছুন', 'Clear'),
                              icon: const Icon(Icons.close, size: 20),
                              onPressed: () {
                                searchController.clear();
                                _change((q) => q.text = '');
                              },
                            ),
                      filled: true,
                      fillColor: scheme.surface,
                      contentPadding: const EdgeInsets.symmetric(vertical: 13),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: scheme.outline),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: scheme.primary, width: 2),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Badge(
                  isLabelVisible: active > 0,
                  label: Text(_numLabel(active, english)),
                  child: IconButton.filled(
                    onPressed: _openFilters,
                    tooltip: t('ফিল্টার', 'Filters'),
                    style: IconButton.styleFrom(
                      minimumSize: const Size(48, 48),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: const Icon(Icons.tune),
                  ),
                ),
              ],
            ),
          ),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
            child: Row(
              children: [
                if (widget.nearby) ...[
                  for (final kind in <String?>[null, ...widget.kinds]) ...[
                    ChoiceChip(
                      label: Text(
                        kind == null
                            ? t('সবাই', 'All')
                            : _providerKindLabel(kind, english),
                      ),
                      showCheckmark: false,
                      selected: query.kind == kind,
                      onSelected: (_) => _change((q) {
                        q.kind = kind;
                        q.keepShared();
                      }),
                    ),
                    const SizedBox(width: 8),
                  ],
                ],
                for (final (label, on, edit) in _quickFilters()) ...[
                  FilterChip(
                    label: Text(label),
                    showCheckmark: false,
                    selected: on,
                    onSelected: (_) => _change(edit),
                  ),
                  const SizedBox(width: 8),
                ],
              ],
            ),
          ),
          Divider(height: 1, color: scheme.outlineVariant),
        ],
      ),
    );
  }

  List<(String, bool, void Function(_ProviderQuery))> _quickFilters() => [
    (
      t('এখন আছেন', 'Available now'),
      query.availableNow,
      (q) => q.availableNow = !q.availableNow,
    ),
    (
      t('বাড়িতে সেবা', 'Home visit'),
      query.homeVisit,
      (q) => q.homeVisit = !q.homeVisit,
    ),
    (
      t('জরুরি', 'Emergency'),
      query.emergency,
      (q) => q.emergency = !q.emergency,
    ),
    if (!widget.nearby || query.kind == 'DOCTOR')
      (
        t('অনলাইন পরামর্শ', 'Online advice'),
        query.online,
        (q) => q.online = !q.online,
      ),
  ];

  /// The filters that have no chip of their own in the header, each removable.
  List<Widget> _activeFilters() {
    final chips = <(String, void Function(_ProviderQuery))>[
      if (query.area != null)
        (_areaName(query.area!, english), (q) => q.area = null),
      if (query.radiusKm != null)
        (
          t(
            '${_numLabel(query.radiusKm!, false)} কিমির মধ্যে',
            'Within ${query.radiusKm} km',
          ),
          (q) => q.radiusKm = null,
        ),
      if (query.species != null)
        (
          _providerSpeciesLabel(query.species!, english),
          (q) => q.species = null,
        ),
      if (query.category != null)
        ('${query.category!['name'] ?? ''}', (q) => q.category = null),
      if (query.maxFee != null)
        (
          t(
            'ফি ৳${_numLabel(query.maxFee!, false)} পর্যন্ত',
            'Up to ৳${query.maxFee}',
          ),
          (q) => q.maxFee = null,
        ),
      if (query.minExperience != null)
        (
          t(
            'অভিজ্ঞতা ${_numLabel(query.minExperience!, false)}+ বছর',
            '${query.minExperience}+ years',
          ),
          (q) => q.minExperience = null,
        ),
      if (query.minRating != null)
        (
          t(
            'রেটিং ${_numLabel(query.minRating!, false)}+',
            'Rated ${query.minRating}+',
          ),
          (q) => q.minRating = null,
        ),
    ];
    return [
      for (final (label, remove) in chips)
        InputChip(
          label: Text(label),
          onDeleted: () => _change(remove),
          deleteButtonTooltipMessage: t('সরান', 'Remove'),
        ),
    ];
  }

  Widget _summary(ThemeData theme) {
    final scheme = theme.colorScheme;
    final chips = _activeFilters();
    final first = loading && items.isEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (placeProblem != null && (widget.nearby || origin == null))
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: _ProviderNotice(
              icon: Icons.location_off_outlined,
              text: _placeText(),
              actions: [
                (
                  t('আবার চেষ্টা করুন', 'Try again'),
                  locating ? null : _locateAndLoad,
                ),
                (t('এলাকা বেছে নিন', 'Choose an area'), _openFilters),
              ],
            ),
          ),
        if (chips.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Wrap(spacing: 8, runSpacing: 4, children: chips),
          ),
        Padding(
          padding: const EdgeInsets.only(top: 4, bottom: 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  locating
                      ? t('আপনার অবস্থান দেখা হচ্ছে…', 'Finding your location…')
                      : first
                      ? t('খোঁজা হচ্ছে…', 'Searching…')
                      : failed && items.isEmpty
                      ? ''
                      : _countText(),
                  style: theme.textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: _openSort,
                icon: const Icon(Icons.swap_vert, size: 20),
                label: Text(
                  (query.sort == _ProviderSort.distance && origin == null
                          ? _ProviderSort.recommended
                          : query.sort)
                      .label(english),
                ),
                style: TextButton.styleFrom(foregroundColor: scheme.primary),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _tail(ThemeData theme) {
    if (loading) {
      return items.isEmpty
          ? const _ProviderSkeleton()
          : const Padding(
              padding: EdgeInsets.all(20),
              child: Center(child: CircularProgressIndicator()),
            );
    }
    if (failed) {
      return _ProviderState(
        icon: Icons.cloud_off_outlined,
        title: t('তালিকা আনা যায়নি', 'The list could not be loaded'),
        body: t(
          'ইন্টারনেট সংযোগ দেখে আবার চেষ্টা করুন।',
          'Check your internet connection and try again.',
        ),
        action: t('আবার চেষ্টা করুন', 'Try again'),
        onAction: () => load(next: items.isNotEmpty),
      );
    }
    if (items.isEmpty) {
      final filtered = query.activeCount > 0 || query.text.trim().isNotEmpty;
      return _ProviderState(
        icon: Icons.person_search_outlined,
        title: filtered
            ? t('এই ফিল্টারে কেউ নেই', 'Nobody matches these filters')
            : t('এখনো কেউ যুক্ত হননি', 'Nobody has joined yet'),
        body: filtered
            ? t(
                'ফিল্টার কমিয়ে বা অন্য নাম দিয়ে খুঁজুন।',
                'Remove a filter or search another name.',
              )
            : t(
                'নতুন সেবাদাতা যুক্ত হলে এখানে দেখা যাবে।',
                'New providers will appear here.',
              ),
        action: filtered ? t('সব ফিল্টার মুছুন', 'Clear all filters') : null,
        onAction: () {
          searchController.clear();
          _change(
            (q) => q
              ..clearFilters()
              ..text = '',
          );
        },
      );
    }
    if (hasMore) return const SizedBox(height: 40);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Text(
        t('তালিকা শেষ', 'End of the list'),
        textAlign: TextAlign.center,
        style: theme.textTheme.bodySmall?.copyWith(
          color: theme.colorScheme.onSurfaceVariant,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        titleSpacing: 0,
        title: Text(
          widget.nearby
              ? t('কাছাকাছি সেবাদাতা', 'Nearby service providers')
              : _providerListTitle(widget.kinds, english),
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: SafeArea(
        child: Column(
          children: [
            _header(theme),
            Expanded(
              child: RefreshIndicator(
                onRefresh: widget.nearby ? _locateAndLoad : load,
                child: LayoutBuilder(
                  builder: (context, constraints) {
                    final side = constraints.maxWidth > 752
                        ? (constraints.maxWidth - 720) / 2
                        : 16.0;
                    return ListView.builder(
                      controller: scroll,
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(side, 0, side, 24),
                      itemCount: items.length + 2,
                      itemBuilder: (context, index) {
                        if (index == 0) return _summary(theme);
                        if (index == items.length + 1) return _tail(theme);
                        final item = items[index - 1];
                        return Padding(
                          key: ValueKey('${item['kind']}:${item['id']}'),
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _SeenProvider(
                            api: widget.api,
                            kind: item['kind']?.toString() ?? 'DOCTOR',
                            id: item['id']?.toString(),
                            child: _ProviderCard(
                              item: item,
                              english: english,
                              baseUrl: widget.api.baseUrl,
                              showKind: widget.nearby,
                              showDistance: origin != null,
                              onTap: () => widget.onOpen(item),
                            ),
                          ),
                        );
                      },
                    );
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// One provider: who, how far, how good, what it costs. The whole card opens the profile.
class _ProviderCard extends StatelessWidget {
  const _ProviderCard({
    required this.item,
    required this.english,
    required this.baseUrl,
    required this.showKind,
    required this.showDistance,
    required this.onTap,
  });
  final Map<String, dynamic> item;
  final bool english;
  final String baseUrl;
  final bool showKind;
  final bool showDistance;
  final VoidCallback onTap;

  String t(String bn, String en) => english ? en : bn;

  String get _name {
    final name = item['name']?.toString().trim() ?? '';
    return name.isEmpty ? t('সেবাদাতা', 'Service provider') : name;
  }

  /// Degree first, then the specialty when it says something new.
  String get _qualification {
    final subtitle = item['subtitle']?.toString().trim() ?? '';
    final specialization = item['specialization']?.toString().trim() ?? '';
    return {subtitle, specialization}.where((v) => v.isNotEmpty).join(' · ');
  }

  String? get _distance {
    final exact = item['distanceKm'];
    if (exact is num) {
      final km = exact < 10 ? exact.toStringAsFixed(1) : '${exact.round()}';
      return t('${_numLabel(km, false)} কিমি দূরে', '$km km away');
    }
    final within = item['withinKm'];
    if (within is num) {
      return t(
        '${_numLabel(within.round(), false)} কিমির মধ্যে',
        'Within ${within.round()} km',
      );
    }
    return null;
  }

  String get _areas {
    final names = [
      for (final area in _doctorMaps(item['areas'])) _areaName(area, english),
    ].where((name) => name.trim().isNotEmpty).toList();
    final more = ((item['areaCount'] as num?)?.toInt() ?? 0) - names.length;
    if (names.isEmpty) return '';
    return more > 0
        ? t(
            '${names.join(', ')} ও আরও ${_numLabel(more, false)}টি',
            '${names.join(', ')} +$more more',
          )
        : names.join(', ');
  }

  /// The fee with the name of the service it belongs to, so a call price never looks like a visit.
  (String, String)? get _fee {
    final fees = item['fees'];
    if (fees is! Map) return null;
    for (final (key, bn, en) in const [
      ('visit', 'ভিজিট ফি', 'Visit fee'),
      ('service', 'সেবার ফি', 'Service fee'),
      ('online', 'অনলাইন ফি', 'Online fee'),
    ]) {
      final value = fees[key];
      if (value is num && value > 0) {
        return (t(bn, en), '৳\u00a0${shopNumber(value, bengali: !english)}');
      }
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final muted = theme.textTheme.bodySmall?.copyWith(
      color: scheme.onSurfaceVariant,
    );
    final kind = item['kind']?.toString() ?? 'DOCTOR';
    final online = item['isOnline'] == true;
    final rating = item['rating'] is Map ? item['rating'] as Map : const {};
    final average = (rating['avg'] as num?)?.toDouble() ?? 0;
    final reviews = (rating['count'] as num?)?.toInt() ?? 0;
    final years = (item['experienceYears'] as num?)?.toInt() ?? 0;
    final distance = showDistance ? _distance : null;
    final areas = _areas;
    final fee = _fee;
    final qualification = _qualification;
    final services = [
      if (item['acceptsHomeVisit'] == true)
        (Icons.home_outlined, t('বাড়িতে সেবা', 'Home visit')),
      if (item['acceptsOnline'] == true)
        (Icons.videocam_outlined, t('অনলাইন', 'Online')),
      if (item['acceptsEmergency'] == true)
        (Icons.bolt_outlined, t('জরুরি', 'Emergency')),
    ];
    return Material(
      color: scheme.surface,
      shape: RoundedRectangleBorder(
        side: BorderSide(color: scheme.outlineVariant),
        borderRadius: BorderRadius.circular(16),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  _ProviderPhoto(
                    name: _name,
                    kind: kind,
                    url: item['photoUrl']?.toString(),
                    baseUrl: baseUrl,
                    online: online,
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          _name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (item['verified'] == true) ...[
                        const SizedBox(width: 6),
                        Icon(
                          Icons.verified,
                          size: 18,
                          color: scheme.primary,
                          semanticLabel: t('যাচাই করা', 'Verified'),
                        ),
                      ],
                    ],
                  ),
                  if (showKind || qualification.isNotEmpty)
                    Text(
                      [
                        if (showKind) _providerKindLabel(kind, english),
                        if (qualification.isNotEmpty) qualification,
                      ].join(' · '),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: muted,
                    ),
                  const SizedBox(height: 6),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      if (online)
                        _ProviderFact(
                          icon: Icons.circle,
                          iconSize: 10,
                          label: t('এখন আছেন', 'Available now'),
                          color: scheme.primary,
                        ),
                      if (distance != null)
                        _ProviderFact(
                          icon: Icons.location_on_outlined,
                          label: distance,
                          color: scheme.primary,
                        ),
                      if (average > 0)
                        _ProviderFact(
                          icon: Icons.star_rounded,
                          iconColor: _gold,
                          label: reviews > 0
                              ? '${shopRating(average, bengali: !english)} (${_numLabel(reviews, english)})'
                              : shopRating(average, bengali: !english),
                        ),
                      if (years > 0)
                        _ProviderFact(
                          icon: Icons.work_outline,
                          label: t(
                            '${_numLabel(years, false)} বছরের অভিজ্ঞতা',
                            '$years yrs experience',
                          ),
                        ),
                    ],
                  ),
                  if (areas.isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Text(
                      areas,
                      textAlign: TextAlign.center,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: muted,
                    ),
                  ],
                ],
              ),
              const SizedBox(height: 10),
              Divider(height: 1, color: scheme.outlineVariant),
              const SizedBox(height: 10),
              Row(
                children: [
                  Expanded(
                    child: Wrap(
                      spacing: 12,
                      runSpacing: 4,
                      children: [
                        for (final (icon, label) in services)
                          _ProviderFact(icon: icon, label: label),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  if (fee != null)
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(fee.$1, style: muted),
                        Text(
                          fee.$2,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  Icon(Icons.chevron_right, color: scheme.onSurfaceVariant),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ProviderFact extends StatelessWidget {
  const _ProviderFact({
    required this.icon,
    required this.label,
    this.iconSize = 16,
    this.iconColor,
    this.color,
  });
  final IconData icon;
  final String label;
  final double iconSize;
  final Color? iconColor;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final text = color ?? theme.colorScheme.onSurfaceVariant;
    return Text.rich(
      TextSpan(
        children: [
          WidgetSpan(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: const EdgeInsetsDirectional.only(end: 4),
              child: Icon(icon, size: iconSize, color: iconColor ?? text),
            ),
          ),
          TextSpan(text: label),
        ],
      ),
      style: theme.textTheme.bodySmall?.copyWith(
        color: text,
        fontWeight: color == null ? null : FontWeight.w700,
      ),
    );
  }
}

class _ProviderPhoto extends StatelessWidget {
  const _ProviderPhoto({
    required this.name,
    required this.kind,
    required this.url,
    required this.baseUrl,
    required this.online,
  });
  final String name;
  final String kind;
  final String? url;
  final String baseUrl;
  final bool online;

  String? get _address {
    final value = url?.trim() ?? '';
    if (value.startsWith('https://') || value.startsWith('http://')) {
      return value;
    }
    return value.startsWith('/') && baseUrl.isNotEmpty
        ? '$baseUrl$value'
        : null;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final fallback = ColoredBox(
      color: scheme.primaryContainer,
      child: Center(
        child: Icon(
          _providerKindIcon(kind),
          size: 28,
          color: scheme.onPrimaryContainer,
        ),
      ),
    );
    final address = _address;
    return SizedBox(
      width: 60,
      height: 60,
      child: Stack(
        children: [
          Positioned.fill(
            child: ClipRRect(
              borderRadius: BorderRadius.circular(14),
              child: address == null
                  ? fallback
                  : Image.network(
                      address,
                      fit: BoxFit.cover,
                      cacheWidth: 180,
                      excludeFromSemantics: true,
                      errorBuilder: (_, _, _) => fallback,
                    ),
            ),
          ),
          if (online)
            PositionedDirectional(
              end: 0,
              bottom: 0,
              child: Container(
                width: 14,
                height: 14,
                decoration: BoxDecoration(
                  color: scheme.primary,
                  shape: BoxShape.circle,
                  border: Border.all(color: scheme.surface, width: 2),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ProviderNotice extends StatelessWidget {
  const _ProviderNotice({
    required this.icon,
    required this.text,
    required this.actions,
  });
  final IconData icon;
  final String text;
  final List<(String, VoidCallback?)> actions;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 4),
      decoration: BoxDecoration(
        color: scheme.primaryContainer,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 22, color: scheme.onPrimaryContainer),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  text,
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: scheme.onPrimaryContainer,
                  ),
                ),
                Wrap(
                  spacing: 16,
                  children: [
                    for (final (label, onPressed) in actions)
                      TextButton(
                        onPressed: onPressed,
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.zero,
                          foregroundColor: scheme.onPrimaryContainer,
                          textStyle: theme.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        child: Text(label),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// Empty and error states share one shape: what happened, and the one thing to do next.
class _ProviderState extends StatelessWidget {
  const _ProviderState({
    required this.icon,
    required this.title,
    required this.body,
    this.action,
    this.onAction,
  });
  final IconData icon;
  final String title;
  final String body;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 36),
      child: Column(
        children: [
          CircleAvatar(
            radius: 34,
            backgroundColor: scheme.primaryContainer,
            foregroundColor: scheme.onPrimaryContainer,
            child: Icon(icon, size: 34),
          ),
          const SizedBox(height: 16),
          Text(
            title,
            textAlign: TextAlign.center,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            body,
            textAlign: TextAlign.center,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: scheme.onSurfaceVariant,
            ),
          ),
          if (action != null) ...[
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onAction,
              icon: const Icon(Icons.refresh),
              label: Text(action!),
            ),
          ],
        ],
      ),
    );
  }
}

class _ProviderSkeleton extends StatelessWidget {
  const _ProviderSkeleton();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget bar(double width, double height) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(6),
      ),
    );
    return Semantics(
      label: 'Loading',
      child: Column(
        children: [
          for (var i = 0; i < 4; i++)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: scheme.surface,
                border: Border.all(color: scheme.outlineVariant),
                borderRadius: BorderRadius.circular(16),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  bar(60, 60),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        bar(150, 16),
                        const SizedBox(height: 10),
                        bar(210, 12),
                        const SizedBox(height: 10),
                        bar(110, 12),
                        const SizedBox(height: 22),
                      ],
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// Every filter on one page. The button at the bottom says how many providers are left, so nobody
/// has to go back to find out that a combination is empty.
class _ProviderFilterPage extends StatefulWidget {
  const _ProviderFilterPage({
    required this.api,
    required this.language,
    required this.kinds,
    required this.initial,
    required this.categories,
    required this.origin,
  });
  final AuthApi api;
  final AppLanguage language;
  final List<String> kinds;
  final _ProviderQuery initial;
  final List<Map<String, dynamic>> categories;
  final ({double lat, double lng})? origin;

  @override
  State<_ProviderFilterPage> createState() => _ProviderFilterPageState();
}

class _ProviderFilterPageState extends State<_ProviderFilterPage> {
  late final _ProviderQuery draft = widget.initial;
  final areaController = TextEditingController();
  Timer? countTimer;
  Timer? areaTimer;
  int countRequest = 0;
  int areaRequest = 0;
  int? count;
  bool searchingArea = false;
  bool areaFailed = false;
  bool allCategories = false;
  List<Map<String, dynamic>>? areas;

  bool get english => widget.language == AppLanguage.english;
  String t(String bn, String en) => _authCopy(widget.language, bn, en);

  /// Species, specialty and online advice describe doctors.
  bool get forDoctors => widget.kinds.length == 1 || draft.kind == 'DOCTOR';

  @override
  void initState() {
    super.initState();
    _recount();
  }

  @override
  void dispose() {
    countTimer?.cancel();
    areaTimer?.cancel();
    areaController.dispose();
    super.dispose();
  }

  void _edit(VoidCallback change) {
    setState(() {
      change();
      count = null;
    });
    countTimer?.cancel();
    countTimer = Timer(const Duration(milliseconds: 350), _recount);
  }

  Future<void> _recount() async {
    final id = ++countRequest;
    try {
      final data = await widget.api.searchProviders(
        draft.toParameters(
          kinds: widget.kinds,
          origin: widget.origin,
          page: 1,
          limit: 0,
        ),
      );
      final meta = data['meta'];
      if (!mounted || id != countRequest || meta is! Map) return;
      setState(() => count = (meta['total'] as num?)?.toInt());
    } catch (_) {
      // Without the number the button still works; it only says "show".
    }
  }

  void _onArea(String value) {
    areaTimer?.cancel();
    areaTimer = Timer(
      const Duration(milliseconds: 350),
      () => _searchArea(value),
    );
  }

  Future<void> _searchArea(String value) async {
    final text = value.trim();
    final id = ++areaRequest;
    if (text.length < 2) {
      setState(() {
        areas = null;
        searchingArea = false;
        areaFailed = false;
      });
      return;
    }
    setState(() {
      searchingArea = true;
      areaFailed = false;
    });
    try {
      final data = await widget.api.discoveryAreas(text);
      if (!mounted || id != areaRequest) return;
      setState(() {
        areas = _doctorMaps(data['items']);
        searchingArea = false;
      });
    } catch (_) {
      if (!mounted || id != areaRequest) return;
      setState(() {
        searchingArea = false;
        areaFailed = true;
      });
    }
  }

  Widget _section(String title, List<Widget> children) => Padding(
    padding: const EdgeInsets.only(top: 22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: Theme.of(context).textTheme.titleSmall
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        ...children,
      ],
    ),
  );

  /// One answer or none: tapping the chosen chip again clears it.
  Widget _single<V extends Object>({
    required List<(V?, String)> options,
    required V? value,
    required ValueChanged<V?> onChanged,
  }) => Wrap(
    spacing: 8,
    runSpacing: 4,
    children: [
      for (final (option, label) in options)
        ChoiceChip(
          label: Text(label),
          showCheckmark: false,
          selected: value == option,
          onSelected: (on) => _edit(() => onChanged(on ? option : null)),
        ),
    ],
  );

  List<Widget> _areaFields(ThemeData theme) {
    final scheme = theme.colorScheme;
    final area = draft.area;
    if (area != null) {
      final parent = area['parent'];
      return [
        ListTile(
          contentPadding: const EdgeInsetsDirectional.only(start: 14, end: 4),
          shape: RoundedRectangleBorder(
            side: BorderSide(color: scheme.primary, width: 1.5),
            borderRadius: BorderRadius.circular(14),
          ),
          leading: Icon(Icons.location_on_outlined, color: scheme.primary),
          title: Text(_areaName(area, english)),
          subtitle: parent is Map
              ? Text(_areaName(Map<String, dynamic>.from(parent), english))
              : null,
          trailing: IconButton(
            tooltip: t('সরান', 'Remove'),
            icon: const Icon(Icons.close),
            onPressed: () => _edit(() => draft.area = null),
          ),
        ),
      ];
    }
    final found = areas;
    return [
      TextField(
        controller: areaController,
        onChanged: _onArea,
        decoration: InputDecoration(
          prefixIcon: const Icon(Icons.search),
          hintText: t(
            'জেলা বা উপজেলার নাম লিখুন',
            'Type a district or upazila',
          ),
          border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        ),
      ),
      if (searchingArea)
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: LinearProgressIndicator(),
        ),
      if (areaFailed)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            t(
              'এলাকা খোঁজা যায়নি। আবার চেষ্টা করুন।',
              'Could not search areas. Try again.',
            ),
            style: TextStyle(color: scheme.error),
          ),
        ),
      if (found != null && found.isEmpty && !searchingArea && !areaFailed)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(
            t(
              'এই নামে এলাকা নেই। বানান দেখে আবার লিখুন।',
              'No area with this name. Check the spelling.',
            ),
          ),
        ),
      for (final option in found ?? const <Map<String, dynamic>>[])
        ListTile(
          dense: true,
          contentPadding: const EdgeInsets.symmetric(horizontal: 14),
          title: Text(_areaName(option, english)),
          subtitle: option['parent'] is Map
              ? Text(
                  _areaName(
                    Map<String, dynamic>.from(option['parent'] as Map),
                    english,
                  ),
                )
              : null,
          onTap: () {
            FocusScope.of(context).unfocus();
            areaController.clear();
            _edit(() {
              draft.area = option;
              areas = null;
            });
          },
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final categories = allCategories
        ? widget.categories
        : widget.categories.take(8).toList();
    final chosen = draft.category;
    final any = t('সব', 'Any');
    final n = count;
    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        titleSpacing: 0,
        title: Text(
          t('ফিল্টার', 'Filters'),
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          TextButton(
            onPressed: draft.activeCount == 0
                ? null
                : () => _edit(draft.clearFilters),
            child: Text(t('সব মুছুন', 'Clear all')),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
              children: [
                _section(t('এলাকা', 'Area'), _areaFields(theme)),
                if (widget.origin != null)
                  _section(t('আপনার থেকে দূরত্ব', 'Distance from you'), [
                    _single<int>(
                      options: [
                        (null, t('সারা দেশ', 'Whole country')),
                        for (final km in _providerRadii)
                          (
                            km,
                            t(
                              '${_numLabel(km, false)} কিমির মধ্যে',
                              'Within $km km',
                            ),
                          ),
                      ],
                      value: draft.radiusKm,
                      onChanged: (v) => draft.radiusKm = v,
                    ),
                  ]),
                if (widget.kinds.length > 1)
                  _section(t('কাকে দরকার?', 'Who do you need?'), [
                    _single<String>(
                      options: [
                        (null, t('সবাই', 'All')),
                        for (final kind in widget.kinds)
                          (kind, _providerKindLabel(kind, english)),
                      ],
                      value: draft.kind,
                      onChanged: (v) {
                        draft.kind = v;
                        draft.keepShared();
                      },
                    ),
                  ]),
                if (forDoctors)
                  _section(t('কোন প্রাণীর জন্য?', 'For which animal?'), [
                    _single<String>(
                      options: [
                        (null, any),
                        for (final key in _providerSpecies)
                          (key, _providerSpeciesLabel(key, english)),
                      ],
                      value: draft.species,
                      onChanged: (v) => draft.species = v,
                    ),
                  ]),
                _section(t('কেমন সেবা চান?', 'Type of service'), [
                  Wrap(
                    spacing: 8,
                    runSpacing: 4,
                    children: [
                      FilterChip(
                        label: Text(t('এখন আছেন', 'Available now')),
                        selected: draft.availableNow,
                        onSelected: (on) =>
                            _edit(() => draft.availableNow = on),
                      ),
                      FilterChip(
                        label: Text(t('বাড়িতে সেবা', 'Home visit')),
                        selected: draft.homeVisit,
                        onSelected: (on) => _edit(() => draft.homeVisit = on),
                      ),
                      FilterChip(
                        label: Text(t('জরুরি', 'Emergency')),
                        selected: draft.emergency,
                        onSelected: (on) => _edit(() => draft.emergency = on),
                      ),
                      if (forDoctors)
                        FilterChip(
                          label: Text(t('অনলাইন পরামর্শ', 'Online advice')),
                          selected: draft.online,
                          onSelected: (on) => _edit(() => draft.online = on),
                        ),
                    ],
                  ),
                ]),
                if (forDoctors && widget.categories.isNotEmpty)
                  _section(t('কোন কাজে?', 'Specialty'), [
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: [
                        for (final category in [
                          ...categories,
                          if (chosen != null &&
                              categories.every((c) => c['id'] != chosen['id']))
                            chosen,
                        ])
                          ChoiceChip(
                            label: Text('${category['name'] ?? ''}'),
                            showCheckmark: false,
                            selected: chosen?['id'] == category['id'],
                            onSelected: (on) => _edit(
                              () => draft.category = on ? category : null,
                            ),
                          ),
                      ],
                    ),
                    if (widget.categories.length > 8)
                      TextButton(
                        onPressed: () =>
                            setState(() => allCategories = !allCategories),
                        child: Text(
                          allCategories
                              ? t('কম দেখুন', 'Show fewer')
                              : t(
                                  'আরও ${_numLabel(widget.categories.length - 8, false)}টি দেখুন',
                                  'Show ${widget.categories.length - 8} more',
                                ),
                        ),
                      ),
                  ]),
                _section(t('সর্বোচ্চ ফি', 'Highest fee'), [
                  _single<int>(
                    options: [
                      (null, t('যেকোনো', 'Any')),
                      for (final fee in _providerFeeCaps)
                        (fee, '৳\u00a0${shopNumber(fee, bengali: !english)}'),
                    ],
                    value: draft.maxFee,
                    onChanged: (v) => draft.maxFee = v,
                  ),
                ]),
                _section(t('অভিজ্ঞতা', 'Experience'), [
                  _single<int>(
                    options: [
                      (null, t('যেকোনো', 'Any')),
                      for (final years in const [3, 5, 10])
                        (
                          years,
                          t(
                            '${_numLabel(years, false)} বছরের বেশি',
                            '$years+ years',
                          ),
                        ),
                    ],
                    value: draft.minExperience,
                    onChanged: (v) => draft.minExperience = v,
                  ),
                ]),
                _section(t('রেটিং', 'Rating'), [
                  _single<double>(
                    options: [
                      (null, t('যেকোনো', 'Any')),
                      for (final rating in const [4.0, 4.5])
                        (
                          rating,
                          t(
                            '★ ${shopRating(rating, bengali: true)} বা বেশি',
                            '★ ${shopRating(rating, bengali: false)} or more',
                          ),
                        ),
                    ],
                    value: draft.minRating,
                    onChanged: (v) => draft.minRating = v,
                  ),
                ]),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: _ProviderFooter(
        child: FilledButton(
          onPressed: () => Navigator.of(context).pop(draft),
          child: Text(
            n == null
                ? t('ফলাফল দেখুন', 'Show results')
                : n == 0
                ? t('কেউ নেই, ফিল্টার কমান', 'Nobody found, remove a filter')
                : t(
                    '${shopNumber(n, bengali: true)} জনকে দেখুন',
                    'Show ${shopNumber(n, bengali: false)} results',
                  ),
          ),
        ),
      ),
    );
  }
}

/// The main button of a page, always in reach of the thumb.
class _ProviderFooter extends StatelessWidget {
  const _ProviderFooter({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surface,
        border: Border(top: BorderSide(color: scheme.outlineVariant)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                maxWidth: 688,
                minWidth: 688,
                minHeight: 52,
              ),
              child: child,
            ),
          ),
        ),
      ),
    );
  }
}
