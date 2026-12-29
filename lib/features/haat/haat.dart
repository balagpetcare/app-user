part of '../../main.dart';

// ---------------------------------------------------------------- palette
// Light values are the exact design tokens (haat-2026-12-28 design/*.html).
// Dark values are tuned equivalents so every Haat screen stays readable.

const _kHaatGreen = Color(0xFF087F5B);
const _kHaatHeaderGreen = Color(0xFF064E3B);
const _kHaatGold = Color(0xFFEABF42);
const _kHaatGoldInk = Color(0xFF2B2100);
const _kHaatWhite = Color(0xFFFFFFFF);
const _kHaatBg = Color(0xFFF4F6F3);
const _kHaatInk = Color(0xFF14211C);
const _kHaatMuted = Color(0xFF46554E);
const _kHaatLine = Color(0xFFCBD5CF);
const _kHaatGreenSoft = Color(0xFFE8F3EC);
const _kHaatWarnInk = Color(0xFF7A2E0E);
const _kHaatPhotoBg = Color(0xFFDDE5DF);
const _kHaatProducePhotoBg = Color(0xFFE9E2C8);
const _kHaatHeaderSub = Color(0xFFD5EADF);

const _kHaatDarkBg = Color(0xFF101A16);
const _kHaatDarkCard = Color(0xFF1C2A25);
const _kHaatDarkInk = Color(0xFFE6EDE9);
const _kHaatDarkMuted = Color(0xFF9FB2AA);
const _kHaatDarkLine = Color(0xFF33504A);
const _kHaatDarkGreen = Color(0xFF6BD6A7);
const _kHaatDarkGreenSoft = Color(0xFF164D3C);
const _kHaatDarkGold = Color(0xFFECCB69);
const _kHaatDarkWarn = Color(0xFFFFB4AB);
const _kHaatDarkPhotoBg = Color(0xFF24332E);
const _kHaatDarkHeader = Color(0xFF04271F);
const _kHaatSoft = Color(0xFFEDF1EF);
const _kHaatDarkSoft = Color(0xFF26352F);

bool _haatDark(BuildContext context) =>
    Theme.of(context).brightness == Brightness.dark;

class HaatColors {
  static Color bg(BuildContext c) => _haatDark(c) ? _kHaatDarkBg : _kHaatBg;
  static Color card(BuildContext c) =>
      _haatDark(c) ? _kHaatDarkCard : _kHaatWhite;
  static Color ink(BuildContext c) => _haatDark(c) ? _kHaatDarkInk : _kHaatInk;
  static Color muted(BuildContext c) =>
      _haatDark(c) ? _kHaatDarkMuted : _kHaatMuted;
  static Color line(BuildContext c) =>
      _haatDark(c) ? _kHaatDarkLine : _kHaatLine;
  static Color soft(BuildContext c) =>
      _haatDark(c) ? _kHaatDarkSoft : _kHaatSoft;
  static Color green(BuildContext c) =>
      _haatDark(c) ? _kHaatDarkGreen : _kHaatGreen;
  static Color greenSoft(BuildContext c) =>
      _haatDark(c) ? _kHaatDarkGreenSoft : _kHaatGreenSoft;
  static Color gold(BuildContext c) =>
      _haatDark(c) ? _kHaatDarkGold : _kHaatGold;
  static Color goldInk(BuildContext c) => _kHaatGoldInk;

  /// Text on a [green] surface: the dark theme's green is light, so white would not be readable there.
  static Color onGreen(BuildContext c) =>
      _haatDark(c) ? const Color(0xFF06251B) : _kHaatWhite;
  static Color pending(BuildContext c) =>
      _haatDark(c) ? _kHaatDarkGold : const Color(0xFF7A5200);
  static Color warn(BuildContext c) =>
      _haatDark(c) ? _kHaatDarkWarn : _kHaatWarnInk;
  static Color header(BuildContext c) =>
      _haatDark(c) ? _kHaatDarkHeader : _kHaatHeaderGreen;
  static Color photoBg(BuildContext c, {bool produce = false}) => _haatDark(c)
      ? _kHaatDarkPhotoBg
      : (produce ? _kHaatProducePhotoBg : _kHaatPhotoBg);
  static Color bubbleIn(BuildContext c) =>
      _haatDark(c) ? const Color(0xFF24332E) : const Color(0xFFEEF1EE);
  static Color bubbleOut(BuildContext c) =>
      _haatDark(c) ? _kHaatDarkGreenSoft : const Color(0xFFD9EEE3);
}

// ---------------------------------------------------------------- copy

class HaatCopy {
  const HaatCopy(this.language);
  final AppLanguage language;
  bool get bengali => language == AppLanguage.bengali;
  String tr(String bn, String en) => bengali ? bn : en;
  String digits(Object value) => pdDigits(value.toString(), bengali: bengali);
  String taka(num value) => _haatTaka(value, bengali: bengali);
  String date(String iso) => pdDate(iso, bengali: bengali);
  String age(int days) => _haatAge(days, bengali: bengali);
  String km(double km) {
    final s = math.max(1, km.round());
    return tr('প্রায় ${digits(s)} কিমি', 'about $s km');
  }

  /// "285", "2.5": no needless decimals.
  String number(num value) => digits(
    value == value.roundToDouble()
        ? value.round()
        : value.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), ''),
  );

  /// A past day as people say it: today, 6 days ago, 1 month ago.
  String ago(dynamic iso) {
    final day = _haatDay(iso);
    if (day == null) return '';
    final days = _haatToday().difference(day).inDays;
    if (days <= 0) return tr('আজ', 'today');
    if (days < 30) return tr('${digits(days)} দিন আগে', '$days days ago');
    if (days < 365) {
      final m = days ~/ 30;
      return tr('${digits(m)} মাস আগে', '$m months ago');
    }
    final y = days ~/ 365;
    return tr('${digits(y)} বছর আগে', '$y years ago');
  }
}

String _haatTaka(num value, {required bool bengali}) {
  final whole = value.floor();
  final sign = whole < 0 ? '-' : '';
  final digits = whole.abs().toString();
  if (digits.length <= 3) {
    final rendered = bengali ? pdDigits(digits, bengali: true) : digits;
    return '$sign৳$rendered';
  }

  // Bangladesh price displays use the Indian grouping convention: 1,35,000.
  final lastThree = digits.substring(digits.length - 3);
  var prefix = digits.substring(0, digits.length - 3);
  final groups = <String>[];
  while (prefix.length > 2) {
    groups.insert(0, prefix.substring(prefix.length - 2));
    prefix = prefix.substring(0, prefix.length - 2);
  }
  groups.insert(0, prefix);
  var grouped = '${groups.join(',')},$lastThree';
  if (bengali) grouped = pdDigits(grouped, bengali: true);
  return '$sign৳$grouped';
}

String _haatAge(int days, {required bool bengali}) {
  final y = days ~/ 365;
  final m = math.min(11, (days % 365) ~/ 30);
  final d = days % 30;
  String n(Object v) => pdDigits(v.toString(), bengali: bengali);
  if (bengali) {
    if (y > 0 && m > 0) return '${n(y)} বছর ${n(m)} মাস';
    if (y > 0) return '${n(y)} বছর';
    if (m > 0 && d > 0) return '${n(m)} মাস ${n(d)} দিন';
    if (m > 0) return '${n(m)} মাস';
    return '${n(d)} দিন';
  }
  if (y > 0 && m > 0) return '$y yr $m mo';
  if (y > 0) return '$y yr';
  if (m > 0 && d > 0) return '$m mo $d d';
  if (m > 0) return '$m mo';
  return '$d d';
}

// ---------------------------------------------------------------- data helpers

Map<String, dynamic> _haatMap(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : const {};

List<Map<String, dynamic>> _haatMaps(dynamic value) =>
    (value is List ? value : const [])
        .whereType<Map>()
        .map(Map<String, dynamic>.from)
        .toList();

String _haatText(dynamic value, [String fallback = '']) =>
    value?.toString() ?? fallback;

double? _haatNum(dynamic value) =>
    value is num ? value.toDouble() : double.tryParse(_haatText(value));

/// Farmers type Bengali digits, commas and the taka sign: "১,৩৫,০০০" is 135000.
double? _haatParse(String text) {
  const bn = '০১২৩৪৫৬৭৮৯';
  final ascii = text
      .replaceAllMapped(RegExp('[০-৯]'), (m) => '${bn.indexOf(m[0]!)}')
      .replaceAll(RegExp(r'[,\s৳]'), '');
  final value = double.tryParse(ascii);
  return value != null && value.isFinite ? value : null;
}

DateTime _haatToday() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

/// The calendar day of an ISO text, without any time-zone shift for date-only values.
DateTime? _haatDay(dynamic iso) {
  final text = _haatText(iso);
  if (text.length < 10) return null;
  if (text.length == 10 || text.contains('T00:00:00')) {
    return DateTime.tryParse(text.substring(0, 10));
  }
  final at = DateTime.tryParse(text)?.toLocal();
  return at == null ? null : DateTime(at.year, at.month, at.day);
}

/// `2027-01-12`, what the server stores as a plain day.
String _haatIsoDay(DateTime day) =>
    '${day.year.toString().padLeft(4, '0')}-'
    '${day.month.toString().padLeft(2, '0')}-'
    '${day.day.toString().padLeft(2, '0')}';

/// "কোটালীপাড়া, গোপালগঞ্জ"
String _haatArea(HaatCopy copy, dynamic area) {
  final map = _haatMap(area);
  final bn = _haatText(map['nameBn']);
  final en = _haatText(map['name']);
  if (copy.bengali) return bn.isNotEmpty ? bn : en;
  return en.isNotEmpty ? en : bn;
}

String _haatLabel(HaatCopy copy, dynamic value) {
  final map = _haatMap(value);
  final bn = _haatText(map['labelBn']);
  final en = _haatText(map['labelEn']);
  if (copy.bengali) return bn.isNotEmpty ? bn : en;
  return en.isNotEmpty ? en : bn;
}

/// "২ বছর ৪ মাস · ২৮৫ কেজি": the one line under an ad's title.
String _haatFacts(HaatCopy copy, Map<String, dynamic> listing) {
  final parts = <String>[];
  final age = _haatNum(listing['ageDays']);
  final weight = _haatNum(listing['weightKg']);
  final count = _haatNum(listing['count']);
  final average = _haatNum(listing['avgWeightKg']);
  final quantity = _haatNum(listing['quantity']);
  final land = _haatNum(listing['landDecimal']);
  if (count != null) {
    parts.add(
      copy.tr('${copy.number(count)}টি', '${copy.number(count)} birds'),
    );
  }
  if (age != null && age > 0) parts.add(copy.age(age.toInt()));
  if (weight != null) {
    parts.add(
      copy.tr('${copy.digits(weight.round())} কেজি', '${weight.round()} kg'),
    );
  }
  if (average != null) {
    parts.add(
      copy.tr(
        'গড়ে ${copy.number(average)} কেজি',
        '${copy.number(average)} kg each',
      ),
    );
  }
  if (_haatText(listing['produceForm']) == 'STANDING') {
    if (land != null) {
      parts.add(
        copy.tr('${copy.number(land)} শতক', '${copy.number(land)} decimal'),
      );
    }
    final day = _haatDay(listing['harvestDate']);
    if (day != null) {
      final left = day.difference(_haatToday()).inDays;
      parts.add(
        left > 0
            ? copy.tr(
                '${copy.digits(left)} দিন পরে কাটা',
                'harvest in $left days',
              )
            : copy.tr('কাটার উপযোগী', 'ready to harvest'),
      );
    }
  } else if (quantity != null) {
    parts.add(
      '${copy.number(quantity)} '
      '${_haatProduceUnitLabel(copy, _haatText(listing['unit']))}',
    );
  }
  return parts.join(' · ');
}

String _haatType(Map<String, dynamic> category) =>
    _haatText(category['type']).toUpperCase();

String _haatProduceKindCode(String value) {
  switch (value.trim().toUpperCase()) {
    case 'STRAW':
    case 'খড়':
    case 'খড়':
    case 'STRAW & GRASS':
      return 'STRAW';
    case 'GREEN_GRASS':
    case 'GREEN GRASS':
    case 'কাঁচা ঘাস':
      return 'GREEN_GRASS';
    case 'MAIZE':
    case 'ভুট্টা':
      return 'MAIZE';
    case 'SILAGE':
    case 'সাইলেজ':
      return 'SILAGE';
    default:
      return value.trim();
  }
}

String _haatProduceKindLabel(HaatCopy copy, String value) {
  return switch (_haatProduceKindCode(value)) {
    'STRAW' => copy.tr('খড়', 'Straw'),
    'GREEN_GRASS' => copy.tr('কাঁচা ঘাস', 'Green grass'),
    'MAIZE' => copy.tr('ভুট্টা', 'Maize'),
    'SILAGE' => copy.tr('সাইলেজ', 'Silage'),
    _ => value,
  };
}

const _haatUnits = ['BUNDLE', 'MAUND', 'KG', 'TRUCK', 'TROLLEY', 'PIECE'];
const _haatKinds = ['STRAW', 'GREEN_GRASS', 'MAIZE', 'SILAGE'];

String _haatProduceUnitCode(String value) {
  switch (value.trim().toUpperCase()) {
    case 'KG':
    case 'কেজি':
    case 'KILOGRAM':
      return 'KG';
    case 'MAUND':
    case 'মন':
    case 'মণ':
      return 'MAUND';
    case 'BUNDLE':
    case 'আঁটি':
      return 'BUNDLE';
    case 'TRUCK':
    case 'ট্রাক':
      return 'TRUCK';
    case 'TROLLEY':
    case 'ট্রলি':
      return 'TROLLEY';
    case 'PIECE':
    case 'পিস':
      return 'PIECE';
    default:
      return value.trim();
  }
}

String _haatProduceUnitLabel(HaatCopy copy, String value) {
  return switch (_haatProduceUnitCode(value)) {
    'KG' => copy.tr('কেজি', 'kg'),
    'MAUND' => copy.tr('মণ', 'maund'),
    'BUNDLE' => copy.tr('আঁটি', 'bundle'),
    'TRUCK' => copy.tr('ট্রাক', 'truck'),
    'TROLLEY' => copy.tr('ট্রলি', 'trolley'),
    'PIECE' => copy.tr('পিস', 'piece'),
    _ => value,
  };
}

String _haatHarvestByCode(String value) {
  switch (value.trim().toUpperCase()) {
    case 'BUYER':
    case 'ক্রেতা':
      return 'BUYER';
    case 'SELLER':
    case 'বিক্রেতা':
      return 'SELLER';
    default:
      return value.trim();
  }
}

String _haatHarvestByLabel(HaatCopy copy, String value) {
  return switch (_haatHarvestByCode(value)) {
    'BUYER' => copy.tr('ক্রেতা', 'Buyer'),
    'SELLER' => copy.tr('বিক্রেতা', 'Seller'),
    _ => value,
  };
}

// ---------------------------------------------------------------- scope

class HaatScope {
  const HaatScope({
    required this.api,
    required this.language,
    this.userId,
    this.onAddAnimal,
  });
  final AuthApi api;
  final AppLanguage language;
  final String? userId;

  /// Opens the animal registry (for adding/weighing an animal). Returns true
  /// when a screen was opened.
  final Future<bool> Function(String animalId)? onAddAnimal;
  HaatCopy get copy => HaatCopy(language);
}

// ---------------------------------------------------------------- session

/// The buyer's position, kept only while the app is open and sent only to work out distances.
({double lat, double lng})? _haatPoint;

/// Where "done" returns to: the Haat home, not the app's own first page.
Route<dynamic>? _haatHomeRoute;

Future<bool> _haatLocate(BuildContext context, HaatCopy copy) async {
  try {
    final point = await const MethodChannel('pranidoctor/service-location')
        .invokeMapMethod<String, dynamic>('current');
    final lat = double.tryParse('${point?['lat']}');
    final lng = double.tryParse('${point?['lng']}');
    if (lat != null && lng != null) {
      _haatPoint = (lat: lat, lng: lng);
      return true;
    }
  } catch (_) {
    // Permission refused or location switched off: say so below.
  }
  if (context.mounted) {
    _haatSnack(
      context,
      copy.tr(
        'অবস্থান পাওয়া যায়নি। ফোনের লোকেশন ও অনুমতি চালু করুন।',
        'Location unavailable. Turn on location and allow access.',
      ),
    );
  }
  return false;
}

Map<String, String> _haatPointQuery() {
  final point = _haatPoint;
  return point == null
      ? const {}
      : {'lat': '${point.lat}', 'lng': '${point.lng}'};
}

// ---------------------------------------------------------------- paged feed

/// Loading, paging and failure for a list of ads; the home and the list page share it.
mixin _HaatFeed<T extends StatefulWidget> on State<T> {
  HaatScope get scope;
  Map<String, String> feedQuery();

  List<Map<String, dynamic>> items = const [];
  List<Map<String, dynamic>> breeds = const [];
  int total = 0;
  int _page = 0;
  int _run = 0;
  bool loading = true;
  bool loadingMore = false;
  Object? failure;

  bool get hasMore => items.length < total;

  Future<void> load({bool more = false}) async {
    if (more && (loadingMore || loading || !hasMore)) return;
    final run = ++_run;
    final page = more ? _page + 1 : 1;
    setState(() {
      failure = null;
      loadingMore = more;
      if (!more) loading = true;
    });
    try {
      final data = await scope.api.haatRequest(
        'GET',
        '/listings',
        query: {...feedQuery(), ..._haatPointQuery(), 'page': '$page'},
      );
      // A newer filter may have started meanwhile; its answer wins.
      if (!mounted || run != _run) return;
      final rows = _haatMaps(data['items']);
      setState(() {
        items = more ? [...items, ...rows] : rows;
        total = _haatNum(data['total'])?.toInt() ?? items.length;
        breeds = _haatMaps(data['breeds']);
        _page = page;
        loading = false;
        loadingMore = false;
      });
    } catch (error) {
      if (!mounted || run != _run) return;
      setState(() {
        failure = more ? null : error;
        loading = false;
        loadingMore = false;
      });
      if (more) _haatSnack(context, _haatErrorText(scope.copy, error));
    }
  }

  Future<void> openListing(Map<String, dynamic> listing) async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HaatListingPage(scope: scope, listing: listing),
      ),
    );
  }
}

// ---------------------------------------------------------------- photo view

/// A photo by its uploaded file id. Works for a photo taken a moment ago as well as for a published ad.
class HaatPhotoView extends StatefulWidget {
  const HaatPhotoView({
    required this.api,
    required this.assetId,
    this.decodeWidth = 320,
    super.key,
  });
  final AuthApi api;
  final String assetId;
  final int decodeWidth;

  @override
  State<HaatPhotoView> createState() => _HaatPhotoViewState();
}

class _HaatPhotoViewState extends State<HaatPhotoView> {
  /// The last few photos, so scrolling back does not download them again.
  static final Map<String, Uint8List> _recent = {};
  static const _keep = 40;

  Uint8List? bytes;
  bool failed = false;

  @override
  void initState() {
    super.initState();
    _read();
  }

  @override
  void didUpdateWidget(HaatPhotoView old) {
    super.didUpdateWidget(old);
    if (old.assetId != widget.assetId) {
      bytes = null;
      failed = false;
      _read();
    }
  }

  Future<void> _read() async {
    final id = widget.assetId;
    final known = _recent[id];
    if (known != null) {
      bytes = known;
      return;
    }
    Uint8List? value;
    try {
      value = await widget.api.animalPhoto(
        '/api/mobile/uploads/${Uri.encodeComponent(id)}',
      );
    } catch (_) {
      value = null;
    }
    if (value != null) {
      if (_recent.length >= _keep) _recent.remove(_recent.keys.first);
      _recent[id] = value;
    }
    if (!mounted || id != widget.assetId) return;
    setState(() {
      bytes = value;
      failed = value == null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final data = bytes;
    return ColoredBox(
      color: HaatColors.photoBg(context),
      child: data == null
          ? Center(
              child: Icon(
                failed ? Icons.broken_image_outlined : Icons.image_outlined,
                size: 28,
                color: HaatColors.muted(context),
              ),
            )
          : SizedBox.expand(
              child: Image.memory(
                data,
                fit: BoxFit.cover,
                cacheWidth: widget.decodeWidth,
                gaplessPlayback: true,
                errorBuilder: (context, _, _) => Icon(
                  Icons.broken_image_outlined,
                  color: HaatColors.muted(context),
                ),
              ),
            ),
    );
  }
}

// ---------------------------------------------------------------- home

class HaatHomePage extends StatefulWidget {
  const HaatHomePage({required this.scope, super.key});
  final HaatScope scope;
  @override
  State<HaatHomePage> createState() => _HaatHomePageState();
}

class _HaatHomePageState extends State<HaatHomePage>
    with _HaatFeed<HaatHomePage> {
  @override
  HaatScope get scope => widget.scope;
  HaatCopy get copy => widget.scope.copy;

  /// Null until the server answers: then a category it does not list is switched off.
  List<Map<String, dynamic>>? categories;
  final search = TextEditingController();
  double? distanceKm = 50;
  bool locating = false;

  @override
  void initState() {
    super.initState();
    load();
    _loadCategories();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _haatHomeRoute = ModalRoute.of(context);
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Map<String, String> feedQuery() => {
    if (search.text.trim().isNotEmpty) 'search': search.text.trim(),
    if (_haatPoint != null && distanceKm != null) ...{
      'distanceKm': '${distanceKm!.round()}',
      'sort': 'distance',
    },
  };

  Future<void> _loadCategories() async {
    try {
      final data = await widget.scope.api.haatRequest('GET', '/categories');
      if (mounted) setState(() => categories = _haatMaps(data['items']));
    } catch (_) {
      // The tiles stay as designed; opening one shows its own error with retry.
    }
  }

  Future<void> _reload() async {
    await Future.wait([load(), _loadCategories()]);
  }

  Future<void> _locationTapped() async {
    if (locating) return;
    if (_haatPoint == null) {
      setState(() => locating = true);
      final found = await _haatLocate(context, copy);
      if (!mounted) return;
      setState(() => locating = false);
      if (found) await load();
      return;
    }
    final picked = await _haatPickDistance(context, copy, distanceKm);
    if (picked == null || !mounted) return;
    setState(() => distanceKm = picked.km);
    await load();
  }

  Future<void> _open(Widget page) async {
    await Navigator.of(context)
        .push(MaterialPageRoute<void>(builder: (_) => page));
    if (mounted) await _reload();
  }

  bool _enabled(String code, {required bool fallback}) {
    final rows = categories;
    if (rows == null) return fallback;
    return rows.any(
      (r) => _haatText(r['code']) == code && r['enabled'] != false,
    );
  }

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.light,
    child: Scaffold(
      backgroundColor: HaatColors.bg(context),
      body: Column(
        children: [
          _header(context),
          Expanded(
            child: RefreshIndicator(
              onRefresh: _reload,
              child: NotificationListener<ScrollNotification>(
                onNotification: (n) {
                  if (n.metrics.extentAfter < 400) load(more: true);
                  return false;
                },
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
                  children: [
                    _categories(context),
                    const SizedBox(height: 14),
                    Text(
                      search.text.trim().isNotEmpty
                          ? copy.tr('খোঁজার ফল', 'Search results')
                          : _haatPoint == null
                          ? copy.tr('নতুন বিজ্ঞাপন', 'New listings')
                          : copy.tr('কাছাকাছি নতুন', 'New nearby'),
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: HaatColors.ink(context),
                      ),
                    ),
                    const SizedBox(height: 10),
                    ..._feed(context),
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 16),
              child: HaatButton(
                label: copy.tr(
                  'বিক্রি করতে পোস্ট দিন',
                  'Post something to sell',
                ),
                onPressed: () => _open(HaatSellPage(scope: widget.scope)),
                gold: true,
                height: 52,
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _header(BuildContext context) => Container(
    color: HaatColors.header(context),
    padding: EdgeInsets.fromLTRB(
      16,
      MediaQuery.paddingOf(context).top + 6,
      16,
      12,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            if (Navigator.of(context).canPop())
              Transform.translate(
                offset: const Offset(-12, 0),
                child: IconButton(
                  onPressed: () => Navigator.of(context).maybePop(),
                  tooltip: copy.tr('পেছনে', 'Back'),
                  icon: const Icon(
                    Icons.arrow_back_ios_new_rounded,
                    size: 20,
                    color: Colors.white,
                  ),
                ),
              ),
            Expanded(
              child: Text(
                copy.tr('হাট', 'Haat'),
                style: const TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.w700,
                  color: Colors.white,
                ),
              ),
            ),
            TextButton(
              onPressed: () => _open(HaatMyAdsPage(scope: widget.scope)),
              style: TextButton.styleFrom(
                foregroundColor: Colors.white,
                padding: EdgeInsets.zero,
                minimumSize: const Size(44, 44),
              ),
              child: Text(
                copy.tr('আমার বিজ্ঞাপন', 'My ads'),
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        TextField(
          controller: search,
          textInputAction: TextInputAction.search,
          onChanged: (_) => setState(() {}),
          onSubmitted: (_) => load(),
          style: TextStyle(fontSize: 15, color: HaatColors.ink(context)),
          decoration: InputDecoration(
            isDense: true,
            hintText: copy.tr(
              'গরু, ছাগল, খড়, ভুট্টা খুঁজুন',
              'Search cattle, goat, straw, maize',
            ),
            hintMaxLines: 1,
            hintStyle: TextStyle(
              fontSize: 15,
              color: HaatColors.muted(context),
            ),
            suffixIcon: search.text.isEmpty
                ? Icon(Icons.search, color: HaatColors.muted(context))
                : IconButton(
                    tooltip: copy.tr('মুছুন', 'Clear'),
                    onPressed: () {
                      search.clear();
                      load();
                    },
                    icon: Icon(Icons.close, color: HaatColors.muted(context)),
                  ),
            filled: true,
            fillColor: HaatColors.card(context),
            contentPadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 13,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        InkWell(
          onTap: _locationTapped,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40),
            child: Row(
              children: [
                const Icon(Icons.my_location, size: 14, color: _kHaatHeaderSub),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    _locationText(),
                    style: const TextStyle(
                      fontSize: 13,
                      color: _kHaatHeaderSub,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );

  String _locationText() {
    if (locating)
      return copy.tr('অবস্থান দেখা হচ্ছে…', 'Finding your location…');
    if (_haatPoint == null) {
      return copy.tr(
        'কাছের বিজ্ঞাপন দেখতে অবস্থান চালু করুন',
        'Turn on location to see nearby ads',
      );
    }
    final km = distanceKm;
    if (km == null)
      return copy.tr('সব দূরত্বের বিজ্ঞাপন', 'Ads at any distance');
    return copy.tr(
      'আপনার কাছ থেকে ${copy.digits(km.round())} কিমির মধ্যে',
      'Within ${km.round()} km of you',
    );
  }

  Widget _categories(BuildContext context) {
    HaatListPage page(
      String code,
      String title, {
      bool produce = false,
      Map<String, String> extra = const {},
    }) => HaatListPage(
      scope: widget.scope,
      code: code,
      title: title,
      produce: produce,
      extraQuery: extra,
    );
    final straw = copy.tr('খড় ও ঘাস', 'Straw & grass');
    final field = copy.tr('ভুট্টা ও ক্ষেত', 'Maize & fields');
    final cattle = copy.tr('গরু', 'Cattle');
    final goat = copy.tr('ছাগল', 'Goat');
    final poultry = copy.tr('হাঁস-মুরগি', 'Poultry');
    final equipment = copy.tr('সরঞ্জাম', 'Equipment');
    final tiles = [
      (cattle, 'CATTLE', true, page('CATTLE', cattle)),
      (goat, 'GOAT', true, page('GOAT', goat)),
      (
        straw,
        'PRODUCE',
        true,
        page(
          'PRODUCE',
          straw,
          produce: true,
          extra: const {'kinds': 'STRAW,GREEN_GRASS', 'harvestedOnly': 'true'},
        ),
      ),
      (
        field,
        'PRODUCE',
        true,
        page(
          'PRODUCE',
          field,
          produce: true,
          extra: const {'kinds': 'MAIZE,SILAGE', 'form': 'STANDING'},
        ),
      ),
      (poultry, 'POULTRY', false, page('POULTRY', poultry)),
      (equipment, 'EQUIPMENT', false, page('EQUIPMENT', equipment)),
    ];
    Widget row(int from) => IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = from; i < from + 3; i++) ...[
            if (i > from) const SizedBox(width: 8),
            Expanded(
              child: _CategoryTile(
                label: tiles[i].$1,
                soon: _enabled(tiles[i].$2, fallback: tiles[i].$3)
                    ? null
                    : copy.tr('শিগগিরই', 'Soon'),
                onTap: () {
                  if (_enabled(tiles[i].$2, fallback: tiles[i].$3)) {
                    _open(tiles[i].$4);
                  } else {
                    _haatSnack(
                      context,
                      copy.tr(
                        'এই বিভাগটি শিগগিরই আসছে।',
                        'This category is coming soon.',
                      ),
                    );
                  }
                },
              ),
            ),
          ],
        ],
      ),
    );
    return Column(children: [row(0), const SizedBox(height: 8), row(3)]);
  }

  List<Widget> _feed(BuildContext context) {
    if (loading) return const [HaatLoading()];
    final error = failure;
    if (error != null) {
      return [HaatError(onRetry: _reload, copy: copy, error: error)];
    }
    if (items.isEmpty) {
      final near = _haatPoint != null && distanceKm != null;
      return [
        HaatEmpty(
          title: copy.tr('কোনো বিজ্ঞাপন নেই', 'No listings yet'),
          body: near
              ? copy.tr(
                  'এই দূরত্বের মধ্যে কিছু পাওয়া যায়নি।',
                  'Nothing was found within this distance.',
                )
              : copy.tr(
                  'নতুন বিজ্ঞাপন এলে এখানে দেখা যাবে।',
                  'New listings will appear here.',
                ),
          actionLabel: near
              ? copy.tr('সব দূরত্বের বিজ্ঞাপন দেখুন', 'Show any distance')
              : null,
          onAction: () {
            setState(() => distanceKm = null);
            load();
          },
        ),
      ];
    }
    return [
      for (final item in items)
        Padding(
          padding: const EdgeInsets.only(bottom: 14),
          child: HaatFeedCard(
            listing: item,
            scope: widget.scope,
            onTap: () => openListing(item),
          ),
        ),
      if (loadingMore) const HaatLoading(),
    ];
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.label, required this.onTap, this.soon});
  final String label;
  final String? soon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Material(
    color: HaatColors.card(context),
    borderRadius: BorderRadius.circular(12),
    child: InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 10),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 15,
                  height: 1.3,
                  fontWeight: FontWeight.w700,
                  color: soon == null
                      ? HaatColors.ink(context)
                      : HaatColors.muted(context),
                ),
              ),
              if (soon != null)
                Text(
                  soon!,
                  style: TextStyle(
                    fontSize: 11,
                    color: HaatColors.muted(context),
                  ),
                ),
            ],
          ),
        ),
      ),
    ),
  );
}
