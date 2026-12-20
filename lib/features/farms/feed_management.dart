part of '../../main.dart';

double? _feedNumber(String input) {
  final normalized = input
      .trim()
      .runes
      .map(
        (r) => r >= 0x09e6 && r <= 0x09ef
            ? String.fromCharCode(48 + r - 0x09e6)
            : String.fromCharCode(r),
      )
      .join();
  return double.tryParse(normalized);
}

Map<String, dynamic> _feedMap(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

List<Map<String, dynamic>> _feedRows(dynamic value) => value is List
    ? value.whereType<Map>().map((v) => Map<String, dynamic>.from(v)).toList()
    : <Map<String, dynamic>>[];

String _feedName(Map<String, dynamic> row, AppLanguage language) =>
    (language == AppLanguage.english
            ? row['nameEn'] ?? row['nameBn']
            : row['nameBn'] ?? row['nameEn'])
        ?.toString() ??
    row['code']?.toString() ??
    '';

class FeedManagementScreen extends StatefulWidget {
  const FeedManagementScreen({required this.controller, super.key});
  final AppController controller;
  @override
  State<FeedManagementScreen> createState() => _FeedManagementScreenState();
}

class _FeedManagementScreenState extends State<FeedManagementScreen> {
  List<Map<String, dynamic>> farms = [];
  String? farmId;
  bool loading = false;
  bool failed = false;
  int generation = 0;
  String? ownerId;
  AppLanguage get lang => widget.controller.language;
  String tr(String bn, String en) => _authCopy(lang, bn, en);

  @override
  void initState() {
    super.initState();
    ownerId = widget.controller.user?.id;
    widget.controller.addListener(authChanged);
    load();
  }

  void authChanged() {
    final id = widget.controller.user?.id;
    if (id == ownerId || !mounted) return;
    ownerId = id;
    generation++;
    setState(() {
      farms = [];
      farmId = null;
      loading = false;
      failed = false;
    });
    if (id != null) load();
  }

  @override
  void dispose() {
    widget.controller.removeListener(authChanged);
    super.dispose();
  }

  Future<void> load() async {
    final user = widget.controller.user?.id;
    if (user == null) return;
    final request = ++generation;
    setState(() {
      loading = true;
      failed = false;
    });
    try {
      final data = await widget.controller.authApi.registryGet('/farms');
      if (!mounted ||
          request != generation ||
          widget.controller.user?.id != user) {
        return;
      }
      final rows = _feedRows(data['farms']);
      setState(() {
        farms = rows;
        farmId = rows.any((f) => f['id'] == farmId)
            ? farmId
            : rows.isEmpty
            ? null
            : rows.first['id'] as String?;
        loading = false;
      });
    } catch (error) {
      await widget.controller.expireSessionFor(user, error);
      if (mounted && request == generation) {
        setState(() {
          loading = false;
          failed = true;
          farms = [];
          farmId = null;
        });
      }
    }
  }

  Future<void> open(String page) async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => FeedWorkspace(
          controller: widget.controller,
          page: page,
          farmId: farmId,
        ),
      ),
    );
    if (mounted && widget.controller.user == null) {
      setState(() {
        farms = [];
        farmId = null;
      });
    }
  }

  Future<void> manageFarms() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => FarmPlanningHome(controller: widget.controller),
      ),
    );
    if (mounted) await load();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(tr('খাদ্য ও রেশন', 'Feed and rations'))),
    body: _DashboardScroll(
      children: [
        Text(
          tr('খামারের খাদ্য ব্যবস্থাপনা', 'Farm feeding management'),
          style: Theme.of(context).textTheme.headlineSmall,
        ),
        const SizedBox(height: 8),
        Text(
          tr(
            'খাদ্য তালিকা তৈরি করুন, রেশন যাচাই করুন এবং দৈনিক খাবার দেখুন।',
            'Manage feed lists, review rations and view daily feeding.',
          ),
        ),
        const SizedBox(height: 24),
        if (widget.controller.user == null)
          FilledButton(
            onPressed: () async {
              await Navigator.of(context).push<AuthUser>(
                MaterialPageRoute(
                  builder: (_) => AuthScreen(controller: widget.controller),
                ),
              );
              if (mounted) await load();
            },
            child: Text(tr('লগইন করুন', 'Sign in')),
          )
        else if (loading)
          const Center(child: CircularProgressIndicator())
        else if (failed)
          _DashboardError(language: lang, onRetry: load)
        else ...[
          if (farms.isEmpty)
            _DashboardPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr(
                      'আগে একটি খামার নিবন্ধন করুন।',
                      'Register a farm first.',
                    ),
                  ),
                  TextButton(
                    onPressed: manageFarms,
                    child: Text(tr('খামার নিবন্ধন', 'Register farm')),
                  ),
                ],
              ),
            )
          else ...[
            DropdownButtonFormField<String>(
              key: ValueKey(farmId),
              initialValue: farmId,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: tr('খামার সেকশন', 'Farm section'),
              ),
              items: [
                for (final f in farms)
                  DropdownMenuItem(
                    value: f['id'] as String,
                    child: Text((f['name'] ?? f['id']).toString()),
                  ),
              ],
              onChanged: (v) => setState(() => farmId = v),
            ),
            TextButton(
              onPressed: manageFarms,
              child: Text(tr('খামার পরিচালনা', 'Manage farm sections')),
            ),
            const SizedBox(height: 16),
          ],
          _DashboardPanel(
            child: Column(
              children: [
                _DashboardAction(
                  icon: Icons.restaurant_menu_outlined,
                  title: tr('নতুন রেশন তৈরি', 'Create a ration'),
                  subtitle: tr(
                    'প্রাণীর তথ্য দিয়ে রেশন বেছে সংরক্ষণ করুন',
                    'Choose and save a ration for an animal',
                  ),
                  onTap: farmId == null
                      ? null
                      : () => Navigator.of(context).push<void>(
                          MaterialPageRoute(
                            builder: (_) => RationFlow(
                              api: RationApi(widget.controller.authApi),
                              session: widget.controller,
                              userId: () => widget.controller.user?.id,
                              tr: (bn, en) =>
                                  _authCopy(widget.controller.language, bn, en),
                              farmId: farmId,
                            ),
                          ),
                        ),
                ),
                const Divider(height: 24),
                _DashboardAction(
                  icon: Icons.inventory_2_outlined,
                  title: tr('খাদ্য ভাণ্ডার', 'Feed library'),
                  subtitle: tr(
                    'খাবার, দাম ও পছন্দ সেট করুন',
                    'Set feeds, prices and preferences',
                  ),
                  onTap: () => open('library'),
                ),
                const Divider(height: 24),
                _DashboardAction(
                  icon: Icons.analytics_outlined,
                  title: tr('বর্তমান রেশন বিশ্লেষণ', 'Analyze current ration'),
                  subtitle: tr(
                    'প্রাণীর খাবার যাচাই ও বিকল্প দেখুন',
                    'Review an animal’s feed and alternatives',
                  ),
                  onTap: farmId == null ? null : () => open('analyze'),
                ),
                const Divider(height: 24),
                _DashboardAction(
                  icon: Icons.warehouse_outlined,
                  title: tr('খাদ্য মজুত', 'Feed stock'),
                  subtitle: tr(
                    'মজুত ও ক্রয়ের হিসাব দেখুন',
                    'Review stock and purchases',
                  ),
                  onTap: () => open('stock'),
                ),
                if (farmId != null) ...[
                  const Divider(height: 24),
                  _DashboardAction(
                    icon: Icons.tune,
                    title: tr('সেকশনের রেশন', 'Section ration'),
                    subtitle: tr(
                      'তিন স্তরের রেশন তুলনা ও সংরক্ষণ',
                      'Compare and save a ration tier',
                    ),
                    onTap: () => open('formula'),
                  ),
                  const Divider(height: 24),
                  _DashboardAction(
                    icon: Icons.today_outlined,
                    title: tr('আজকের ফিডিং', 'Today’s feeding'),
                    subtitle: tr(
                      'খাবারের বেলা ও প্রাণীভিত্তিক পরিমাণ',
                      'Feeding slots and amounts per animal',
                    ),
                    onTap: () => open('today'),
                  ),
                ],
              ],
            ),
          ),
        ],
      ],
    ),
  );
}

class FeedWorkspace extends StatefulWidget {
  const FeedWorkspace({
    required this.controller,
    required this.page,
    this.farmId,
    this.initialAnimalId,
    super.key,
  });
  final AppController controller;
  final String page;
  final String? farmId;
  final String? initialAnimalId;
  @override
  State<FeedWorkspace> createState() => _FeedWorkspaceState();
}

class _FeedWorkspaceState extends State<FeedWorkspace> {
  Map<String, dynamic> data = {};
  List<Map<String, dynamic>> catalogue = [];
  List<Map<String, dynamic>> animals = [];
  final selected = <String>{};
  final flags = <String, String>{};
  final prices = <String, double>{};
  final own = <String>{};
  final buy = <String>{};
  final amounts = <String, double>{};
  String? animalId;
  Map<String, dynamic> weight = {};
  String purpose = 'DAIRY';
  String breed = 'CROSSBRED';
  String group = 'DAIRY';
  String tier = 'BALANCED';
  int selectedSlot = 0;
  double? milk;
  double? batchDays;
  bool loading = true;
  bool busy = false;
  bool failed = false;
  String search = '';
  int generation = 0;
  String? ownerId;
  AppLanguage get lang => widget.controller.language;
  String tr(String bn, String en) => _authCopy(lang, bn, en);
  Future<Map<String, dynamic>> req(
    String method,
    String path, {
    Map<String, String> query = const {},
    Map<String, dynamic>? body,
  }) async {
    final user = widget.controller.user?.id;
    if (user == null) {
      throw const ApiException('Session expired.', statusCode: 401);
    }
    final result = await widget.controller.authApi.feedRequest(
      method,
      path,
      query: query,
      body: body,
    );
    if (!mounted || widget.controller.user?.id != user) {
      throw const ApiException('Session changed.', statusCode: 401);
    }
    return result;
  }

  @override
  void initState() {
    super.initState();
    ownerId = widget.controller.user?.id;
    widget.controller.addListener(authChanged);
    load();
  }

  void authChanged() {
    final id = widget.controller.user?.id;
    if (id == ownerId || !mounted) return;
    ownerId = id;
    generation++;
    setState(() {
      data = {};
      catalogue = [];
      animals = [];
      selected.clear();
      flags.clear();
      prices.clear();
      own.clear();
      buy.clear();
      amounts.clear();
      analysisResult = null;
      animalId = null;
      weight = {};
      loading = false;
      busy = false;
      failed = false;
    });
    if (id != null) load();
  }

  @override
  void dispose() {
    widget.controller.removeListener(authChanged);
    super.dispose();
  }

  Future<void> load() async {
    final user = widget.controller.user?.id;
    if (user == null) return;
    final request = ++generation;
    setState(() {
      loading = true;
      failed = false;
    });
    try {
      Map<String, dynamic> result;
      List<Map<String, dynamic>> feeds = [];
      List<Map<String, dynamic>> animalRows = [];
      if (widget.page == 'library' || widget.page == 'analyze') {
        result = await req('GET', '/feed/farm-list');
        feeds = _feedRows((await req('GET', '/feed/ingredients'))['items']);
        if (widget.page == 'analyze') {
          animalRows =
              _feedRows(
                    (await widget.controller.authApi.registryGet(
                      '/animals',
                    ))['animals'],
                  )
                  .where(
                    (a) =>
                        a['farmId'] == widget.farmId ||
                        _feedMap(a['farm'])['id'] == widget.farmId,
                  )
                  .toList();
        }
      } else if (widget.page == 'stock') {
        result = await req('GET', '/feed/store');
      } else if (widget.page == 'today') {
        result = await req(
          'GET',
          '/feed/today',
          query: {'farmId': widget.farmId!},
        );
      } else {
        result = await req(
          'GET',
          '/feed/section-formula',
          query: {'farmId': widget.farmId!, 'group': group},
        );
      }
      if (!mounted ||
          request != generation ||
          widget.controller.user?.id != user) {
        return;
      }
      setState(() {
        data = result;
        catalogue = feeds;
        animals = animalRows;
        if (widget.page == 'analyze' &&
            animalId == null &&
            animalRows.any((a) => a['id'] == widget.initialAnimalId)) {
          animalId = widget.initialAnimalId;
        }
        loading = false;
        if (widget.page == 'library') {
          selected
            ..clear()
            ..addAll((result['codes'] as List? ?? []).whereType<String>());
          flags.clear();
          prices.clear();
          own
            ..clear()
            ..addAll((result['own'] as List? ?? []).whereType<String>());
          buy
            ..clear()
            ..addAll((result['buy'] as List? ?? []).whereType<String>());
          for (final flag in ['preferred', 'limited', 'unavailable']) {
            for (final c in (result[flag] as List? ?? []).whereType<String>()) {
              flags[c] = flag;
            }
          }
          for (final e in _feedMap(result['prices']).entries) {
            if (e.value is num) prices[e.key] = (e.value as num).toDouble();
          }
        }
        if (widget.page == 'formula') {
          final saved = _feedMap(result['saved']);
          final savedTier = saved['tier'];
          if (savedTier is String &&
              ['ECONOMY', 'BALANCED', 'HIGH'].contains(savedTier)) {
            tier = savedTier;
          }
          final savedBreed = _feedMap(saved['params'])['breedGroup'];
          if (savedBreed is String &&
              ['CROSSBRED', 'EXOTIC'].contains(savedBreed)) {
            breed = savedBreed;
          }
        }
      });
      if (widget.page == 'analyze' && animalId != null) await readWeight();
    } catch (error) {
      await widget.controller.expireSessionFor(user, error);
      if (mounted && request == generation) {
        setState(() {
          loading = false;
          failed = true;
          data = {};
        });
      }
    }
  }

  Future<void> action(Future<void> Function() work) async {
    if (busy) return;
    final user = widget.controller.user?.id;
    setState(() => busy = true);
    try {
      await work();
    } catch (error) {
      await widget.controller.expireSessionFor(user, error);
      if (mounted && widget.controller.user?.id == user) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is ApiException &&
                      lang == AppLanguage.bengali &&
                      {409, 422, 503}.contains(error.statusCode)
                  ? error.message
                  : tr(
                      'কাজটি সম্পন্ন হয়নি। তথ্য যাচাই করে আবার চেষ্টা করুন।',
                      'Could not complete the request. Check the inputs and retry.',
                    ),
            ),
          ),
        );
      }
    } finally {
      if (mounted && widget.controller.user?.id == user) {
        setState(() => busy = false);
      }
    }
  }

  Future<bool> confirm(String title, String message) async =>
      await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          title: Text(title),
          content: Text(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(tr('বাতিল', 'Cancel')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(tr('নিশ্চিত করুন', 'Confirm')),
            ),
          ],
        ),
      ) ??
      false;

  void success() {
    if (mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(tr('সংরক্ষিত হয়েছে।', 'Saved.'))));
    }
  }

  Future<void> saveLibrary() => action(() async {
    final custom = _feedRows(data['custom']);
    final allowed = {...selected, ...custom.map((c) => c['code'].toString())};
    await req(
      'PUT',
      '/feed/farm-list',
      body: {
        'codes': selected.toList(),
        'custom': custom,
        'prices': {
          for (final e in prices.entries)
            if (selected.contains(e.key)) e.key: e.value,
        },
        'own': own.where(allowed.contains).toList(),
        'buy': buy.where(allowed.contains).toList(),
        for (final f in ['preferred', 'limited', 'unavailable'])
          f: [
            for (final e in flags.entries)
              if (e.value == f && allowed.contains(e.key)) e.key,
          ],
      },
    );
    success();
    await load();
  });

  Future<void> editPrice(String code) async {
    final field = TextEditingController(text: prices[code]?.toString());
    final value = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('প্রতি কেজির দাম', 'Price per kg')),
        content: TextField(
          controller: field,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(labelText: tr('টাকা', 'BDT')),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, 0),
            child: Text(tr('দাম সরান', 'Clear price')),
          ),
          FilledButton(
            onPressed: () {
              final n = _feedNumber(field.text);
              if (n != null && n > 0 && n <= 2000) Navigator.pop(context, n);
            },
            child: Text(tr('ঠিক আছে', 'OK')),
          ),
        ],
      ),
    );
    field.dispose();
    if (mounted && value != null) {
      setState(() {
        if (value == 0) {
          prices.remove(code);
        } else {
          prices[code] = value;
        }
      });
    }
  }

  Future<void> addCustom() async {
    final name = TextEditingController();
    final dm = TextEditingController();
    final cp = TextEditingController();
    final tdn = TextEditingController();
    final price = TextEditingController();
    String kind = 'COMMERCIAL';
    final item = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text(tr('নিজস্ব খাবার যোগ করুন', 'Add custom feed')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: name,
                  decoration: InputDecoration(
                    labelText: tr('খাবারের নাম', 'Feed name'),
                  ),
                ),
                DropdownButton<String>(
                  value: kind,
                  isExpanded: true,
                  items: [
                    DropdownMenuItem(
                      value: 'COMMERCIAL',
                      child: Text(tr('বাণিজ্যিক ফিড', 'Commercial feed')),
                    ),
                    DropdownMenuItem(
                      value: 'OTHER',
                      child: Text(tr('অন্যান্য', 'Other')),
                    ),
                  ],
                  onChanged: (v) {
                    if (v != null) update(() => kind = v);
                  },
                ),
                for (final entry in {
                  dm: 'DM %',
                  cp: 'CP %',
                  tdn: 'TDN %',
                  price: tr('দাম/কেজি', 'Price/kg'),
                }.entries)
                  TextField(
                    controller: entry.key,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(labelText: entry.value),
                  ),
                if (invalidCustom)
                  Text(
                    tr(
                      'নাম ও সঠিক পুষ্টিমান এবং দাম দিন।',
                      'Enter a name, valid nutrients and price.',
                    ),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(tr('বাতিল', 'Cancel')),
            ),
            FilledButton(
              onPressed: () {
                final d = _feedNumber(dm.text), p = _feedNumber(cp.text);
                final t = _feedNumber(tdn.text), cost = _feedNumber(price.text);
                if (name.text.trim().isEmpty ||
                    name.text.trim().length > 80 ||
                    d == null ||
                    d < 10 ||
                    d > 100 ||
                    p == null ||
                    p < 0 ||
                    p > 70 ||
                    t == null ||
                    t < 20 ||
                    t > 95 ||
                    cost == null ||
                    cost <= 0 ||
                    cost > 2000 ||
                    !d.isFinite ||
                    !p.isFinite ||
                    !t.isFinite ||
                    !cost.isFinite) {
                  update(() => invalidCustom = true);
                  return;
                }
                Navigator.pop(context, {
                  'code': 'CUSTOM_${DateTime.now().microsecondsSinceEpoch}',
                  'nameBn': name.text.trim(),
                  'kind': kind,
                  'dmPercent': d,
                  'cpPercent': p,
                  'tdnPercent': t,
                  'priceTkPerKg': cost,
                });
              },
              child: Text(tr('যোগ করুন', 'Add')),
            ),
          ],
        ),
      ),
    );
    name.dispose();
    dm.dispose();
    cp.dispose();
    tdn.dispose();
    price.dispose();
    if (mounted && item != null) {
      setState(() {
        data['custom'] = [..._feedRows(data['custom']), item];
      });
    }
  }

  bool invalidCustom = false;

  Widget sourceChoice(String code) => DropdownButton<String>(
    value: own.contains(code)
        ? (buy.contains(code) ? 'both' : 'own')
        : (buy.contains(code) ? 'buy' : 'unset'),
    items: [
      for (final e in {
        'unset': tr('উৎস নির্ধারিত নয়', 'Source unset'),
        'own': tr('নিজস্ব', 'Own'),
        'buy': tr('কিনতে হবে', 'Purchase'),
        'both': tr('নিজস্ব ও ক্রয়', 'Both'),
      }.entries)
        DropdownMenuItem(value: e.key, child: Text(e.value)),
    ],
    onChanged: busy
        ? null
        : (v) => setState(() {
            own.remove(code);
            buy.remove(code);
            if (v == 'own' || v == 'both') own.add(code);
            if (v == 'buy' || v == 'both') buy.add(code);
          }),
  );

  Widget libraryView() {
    final visible = catalogue
        .where(
          (r) =>
              _feedName(r, lang).toLowerCase().contains(search.toLowerCase()) ||
              (r['code'] ?? '').toString().toLowerCase().contains(
                search.toLowerCase(),
              ),
        )
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          tr(
            'ভাণ্ডারটি আপনার অ্যাকাউন্টের সব সেকশনে ব্যবহৃত হয়।',
            'This library is shared across your account’s sections.',
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          decoration: InputDecoration(
            labelText: tr('খাবার খুঁজুন', 'Search feeds'),
            prefixIcon: const Icon(Icons.search),
          ),
          onChanged: (v) => setState(() => search = v),
        ),
        for (final r in visible) ...[
          CheckboxListTile(
            value: selected.contains(r['code']),
            title: Text(_feedName(r, lang)),
            onChanged: busy
                ? null
                : (v) => setState(() {
                    final code = r['code'] as String;
                    if (v == true) {
                      selected.add(code);
                    } else {
                      selected.remove(code);
                      flags.remove(code);
                      prices.remove(code);
                    }
                  }),
          ),
          if (selected.contains(r['code']))
            Wrap(
              spacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                DropdownButton<String>(
                  value: flags[r['code']] ?? 'normal',
                  items: [
                    for (final e in {
                      'normal': tr('সাধারণ', 'Normal'),
                      'preferred': tr('বেশি ব্যবহার', 'Prefer'),
                      'limited': tr('কম ব্যবহার', 'Limit'),
                      'unavailable': tr('অনুপলব্ধ', 'Unavailable'),
                    }.entries)
                      DropdownMenuItem(value: e.key, child: Text(e.value)),
                  ],
                  onChanged: busy
                      ? null
                      : (v) => setState(() => flags[r['code'] as String] = v!),
                ),
                TextButton(
                  onPressed: () => editPrice(r['code'] as String),
                  child: Text(
                    prices[r['code']]?.toString() ?? tr('দাম দিন', 'Set price'),
                  ),
                ),
                sourceChoice(r['code'] as String),
              ],
            ),
        ],
        if (visible.isEmpty)
          Text(tr('কোনো খাবার পাওয়া যায়নি।', 'No feeds found.')),
        for (final c in _feedRows(data['custom'])) ...[
          Text(
            _feedName(c, lang),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          Wrap(
            spacing: 8,
            children: [
              sourceChoice(c['code'] as String),
              DropdownButton<String>(
                value: flags[c['code']] ?? 'normal',
                items: [
                  for (final e in {
                    'normal': tr('সাধারণ', 'Normal'),
                    'preferred': tr('বেশি ব্যবহার', 'Prefer'),
                    'limited': tr('কম ব্যবহার', 'Limit'),
                    'unavailable': tr('অনুপলব্ধ', 'Unavailable'),
                  }.entries)
                    DropdownMenuItem(value: e.key, child: Text(e.value)),
                ],
                onChanged: (v) {
                  if (v != null) setState(() => flags[c['code'] as String] = v);
                },
              ),
              TextButton(
                onPressed: () async {
                  if (await confirm(
                        tr('খাবার সরান', 'Remove feed'),
                        tr('তালিকা থেকে সরাবেন?', 'Remove from the library?'),
                      ) &&
                      mounted) {
                    setState(() {
                      data['custom'] = _feedRows(data['custom'])
                          .where((r) => r['code'] != c['code'])
                          .toList();
                    });
                  }
                },
                child: Text(tr('সরান', 'Remove')),
              ),
            ],
          ),
        ],
        OutlinedButton.icon(
          onPressed: () {
            invalidCustom = false;
            addCustom();
          },
          icon: const Icon(Icons.add),
          label: Text(tr('নিজস্ব খাবার যোগ', 'Add custom feed')),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: busy ? null : saveLibrary,
          child: Text(tr('খাদ্য তালিকা সংরক্ষণ', 'Save feed library')),
        ),
      ],
    );
  }

  String groupLabel(String value) => switch (value) {
    'DAIRY' => tr('দুধেল ও গর্ভবতী গাভী', 'Dairy and pregnant cows'),
    'HEIFER' => tr('বাড়ন্ত বকনা', 'Heifers'),
    'GROWING' => tr('বাড়ন্ত পুরুষ', 'Growing males'),
    'CALF' => tr('বাছুর', 'Calves'),
    'FATTENING' => tr('ফ্যাটেনিং', 'Fattening'),
    'DRY_PREGNANT' => tr('গর্ভবতী শুকনা গাভী', 'Dry pregnant cow'),
    'DRY_OPEN' => tr('খালি শুকনা গাভী', 'Dry open cow'),
    _ => value,
  };

  String tierLabel(String value) => switch (value) {
    'ECONOMY' => tr('নিম্ন খরচ', 'Economy'),
    'BALANCED' => tr('সুষম', 'Balanced'),
    'HIGH' => tr('উচ্চ পুষ্টি', 'High'),
    _ => value,
  };

  Widget choice(
    String label,
    String value,
    Map<String, String> options,
    ValueChanged<String> change,
  ) => DropdownButtonFormField<String>(
    key: ValueKey('$label:$value'),
    initialValue: value,
    isExpanded: true,
    decoration: InputDecoration(labelText: label),
    items: [
      for (final e in options.entries)
        DropdownMenuItem(value: e.key, child: Text(e.value)),
    ],
    onChanged: busy
        ? null
        : (v) {
            if (v != null) change(v);
          },
  );

  Widget numberField(
    String label,
    ValueChanged<double?> change, {
    String? initial,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: Theme.of(context).textTheme.bodyMedium),
      const SizedBox(height: 4),
      Semantics(
        label: label,
        child: TextFormField(
          initialValue: initial,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: const InputDecoration(),
          onChanged: (v) => change(_feedNumber(v)),
        ),
      ),
    ],
  );

  List<Map<String, dynamic>> get usableFeeds {
    final codes = (data['codes'] as List? ?? []).whereType<String>().toSet();
    final unavailable = (data['unavailable'] as List? ?? [])
        .whereType<String>()
        .toSet();
    return [
      ...catalogue.where(
        (r) => codes.contains(r['code']) && !unavailable.contains(r['code']),
      ),
      ..._feedRows(data['custom'])
          .where((r) => !unavailable.contains(r['code'])),
    ];
  }

  Future<void> analyze() => action(() async {
    if (animalId == null ||
        amounts.isEmpty ||
        amounts.values.any((v) => !v.isFinite || v <= 0) ||
        (purpose == 'DAIRY' &&
            (milk == null || !milk!.isFinite || milk! < 0 || milk! > 60))) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(
                'প্রাণী, দুধের পরিমাণ এবং খাবারের সঠিক পরিমাণ দিন।',
                'Enter an animal, valid milk yield and feed amounts.',
              ),
            ),
          ),
        );
      }
      return;
    }
    final result = await req(
      'POST',
      '/feed/analyze',
      body: {
        'livestockId': animalId,
        'animal': {
          'purpose': purpose,
          'breedGroup': breed,
          if (purpose == 'DAIRY') 'milkKgPerDay': milk,
        },
        'amounts': [
          for (final e in amounts.entries)
            {'code': e.key, 'asFedKgPerDay': e.value},
        ],
        'includeSuggestions': true,
      },
    );
    if (mounted) setState(() => analysisResult = result);
  });

  Map<String, dynamic>? analysisResult;

  Future<void> saveIndividual(String tier) async {
    if (animalId == null || analysisResult == null) return;
    if (!await confirm(
      tr('প্রাণীর রেশন সংরক্ষণ', 'Save animal ration'),
      tr(
        'এই প্রাণীর সক্রিয় রেশন পরিবর্তন হবে। সেকশনের মিশ্রণ থাকলে সেটি প্রাধান্য পাবে।',
        'This replaces the animal’s active ration. A saved section mix takes priority.',
      ),
    )) {
      return;
    }
    if (!mounted) return;
    await action(() async {
      await req(
        'POST',
        '/feed/plan',
        body: {
          'livestockId': animalId,
          'tier': tier,
          'animal': {
            'purpose': purpose,
            'breedGroup': breed,
            if (purpose == 'DAIRY') 'milkKgPerDay': milk,
          },
        },
      );
      success();
    });
  }

  Future<void> readWeight() async {
    final id = animalId;
    if (id == null) return;
    try {
      final value = await widget.controller.authApi.animalWeight(
        id,
        fattening: purpose == 'FATTENING',
      );
      if (mounted && animalId == id && widget.controller.user?.id == ownerId) {
        setState(() => weight = _feedMap(value['current']));
      }
    } catch (_) {
      if (mounted && animalId == id) setState(() => weight = {});
    }
  }

  Future<void> recordWeight() async {
    final id = animalId;
    if (id == null) return;
    final field = TextEditingController();
    final kg = await showDialog<double>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('মাপা ওজন লিখুন', 'Record measured weight')),
        content: TextField(
          controller: field,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          decoration: InputDecoration(
            labelText: tr('ওজন (কেজি)', 'Weight (kg)'),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(tr('বাতিল', 'Cancel')),
          ),
          FilledButton(
            onPressed: () {
              final value = _feedNumber(field.text);
              if (value != null && value.isFinite && value > 0) {
                Navigator.pop(context, value);
              }
            },
            child: Text(tr('নিশ্চিত করে সংরক্ষণ', 'Confirm and save')),
          ),
        ],
      ),
    );
    field.dispose();
    if (!mounted || kg == null || animalId != id) return;
    await action(() async {
      final value = await widget.controller.authApi.animalWeight(
        id,
        knownKg: kg,
      );
      if (mounted && animalId == id && widget.controller.user?.id == ownerId) {
        setState(() {
          weight = _feedMap(value['current']);
          analysisResult = null;
        });
        success();
      }
    });
  }

  Widget analyzeView() {
    final feeds = usableFeeds;
    final result = _feedMap(analysisResult?['analysis']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (animals.isEmpty)
          Text(
            tr(
              'এই সেকশনে নিবন্ধিত প্রাণী নেই।',
              'No registered animals in this section.',
            ),
          )
        else
          choice(
            tr('প্রাণী', 'Animal'),
            animalId ?? '',
            {
              '': tr('প্রাণী বাছাই করুন', 'Select an animal'),
              for (final a in animals)
                if (a['id'] is String)
                  a['id'] as String: (a['name'] ?? a['tagNumber'] ?? a['id'])
                      .toString(),
            },
            (v) {
              setState(() {
                animalId = v.isEmpty ? null : v;
                analysisResult = null;
                weight = {};
              });
              readWeight();
            },
          ),
        if (animalId != null) ...[
          if (weight['kg'] != null)
            Text(
              tr(
                'শেষ ওজন: ${weight['kg']} কেজি',
                'Last weight: ${weight['kg']} kg',
              ),
            ),
          if (weight['status'] == 'MISSING' || weight['status'] == 'STALE')
            Text(tr('নতুন ওজন মাপুন।', 'A current weight is required.')),
          TextButton(
            onPressed: busy ? null : recordWeight,
            child: Text(tr('ওজন লিখুন', 'Record weight')),
          ),
        ],
        const SizedBox(height: 12),
        choice(
          tr('খাদ্য দেওয়ার উদ্দেশ্য', 'Feeding purpose'),
          purpose,
          {
            for (final p in [
              'DAIRY',
              'FATTENING',
              'GROWING',
              'CALF',
              'HEIFER',
              'DRY_PREGNANT',
              'DRY_OPEN',
            ])
              p: groupLabel(p),
          },
          (v) {
            setState(() {
              purpose = v;
              analysisResult = null;
            });
            readWeight();
          },
        ),
        const SizedBox(height: 12),
        choice(
          tr('জাতের শ্রেণি', 'Breed group'),
          breed,
          {
            'CROSSBRED': tr('সংকর', 'Crossbred'),
            'EXOTIC': tr('বিদেশি', 'Exotic'),
          },
          (v) => setState(() {
            breed = v;
            analysisResult = null;
          }),
        ),
        if (purpose == 'DAIRY') ...[
          const SizedBox(height: 12),
          numberField(tr('দুধ (কেজি/দিন)', 'Milk (kg/day)'), (v) {
            milk = v;
            if (analysisResult != null) setState(() => analysisResult = null);
          }, initial: milk?.toString()),
        ],
        const SizedBox(height: 16),
        Text(
          tr('বর্তমানে দেওয়া খাবার', 'Current daily feed'),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        if (feeds.isEmpty)
          Text(
            tr(
              'আগে খাদ্য ভাণ্ডারে খাবার যোগ করুন।',
              'Add feeds to the library first.',
            ),
          ),
        for (final f in feeds) ...[
          if (!amounts.containsKey(f['code']))
            TextButton.icon(
              onPressed: busy
                  ? null
                  : () => setState(() {
                      amounts[f['code'] as String] = 0;
                      analysisResult = null;
                    }),
              icon: const Icon(Icons.add),
              label: Text(_feedName(f, lang)),
            )
          else ...[
            numberField('${_feedName(f, lang)} (kg/day)', (v) {
              amounts[f['code'] as String] = v ?? 0;
              if (analysisResult != null) setState(() => analysisResult = null);
            }, initial: amounts[f['code'] as String]?.toString()),
            TextButton(
              onPressed: () => setState(() {
                amounts.remove(f['code']);
                analysisResult = null;
              }),
              child: Text(tr('সরান', 'Remove')),
            ),
          ],
        ],
        FilledButton(
          onPressed: busy || animals.isEmpty || feeds.isEmpty ? null : analyze,
          child: Text(tr('রেশন বিশ্লেষণ করুন', 'Analyze ration')),
        ),
        if (result.isNotEmpty) ...[
          const SizedBox(height: 24),
          Text(
            tr('বিশ্লেষণের ফল', 'Analysis results'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text(
            tr(
              'শুষ্ক পদার্থ: ${result['dmKgPerDay']} কেজি/দিন',
              'Dry matter: ${result['dmKgPerDay']} kg/day',
            ),
          ),
          Text(
            tr(
              'লক্ষ্য: ${result['targetDmKgPerDay']} কেজি/দিন',
              'Target: ${result['targetDmKgPerDay']} kg/day',
            ),
          ),
          Text(
            tr(
              'আনুমানিক দৈনিক মূল্য: ${result['marketCostTkPerDay'] ?? '—'} টাকা',
              'Daily market value: ${result['marketCostTkPerDay'] ?? '—'} BDT',
            ),
          ),
          for (final n in _feedRows(result['nutrients']))
            _DashboardPanel(
              child: Text(
                "${n['nutrient']}: ${n['achieved'] ?? '—'} · ${nutrientStatus(n['status'].toString())}",
              ),
            ),
          if (result['roughageBelowMin'] == true ||
              result['concentrateAboveMax'] == true)
            Text(
              tr(
                'ঘাস-খড় বা দানাদারের সীমা যাচাই করুন।',
                'Review the roughage and concentrate limits.',
              ),
            ),
          for (final l in _feedRows(result['lines']))
            if (l['exceedsLimit'] == true)
              Text(
                tr(
                  '${l['nameBn']}: ব্যবহারের সীমা ছাড়িয়েছে।',
                  "${l['code']}: inclusion limit exceeded.",
                ),
              ),
          if (_feedRows(analysisResult?['changes']).isEmpty)
            Text(
              tr(
                'কোনো যোগ্য বিকল্প পাওয়া যায়নি। খাদ্য তালিকা ও তথ্য যাচাই করুন।',
                'No qualified alternative was returned. Review the feed library and inputs.',
              ),
            ),
          if (_feedRows(analysisResult?['changes']).isNotEmpty)
            Text(
              tr(
                'যোগ্য বিকল্পের পরিবর্তন',
                'Changes for qualified alternatives',
              ),
              style: Theme.of(context).textTheme.titleLarge,
            ),
          for (final c in _feedRows(analysisResult?['changes'])) ...[
            Text(
              tierLabel(c['tier'].toString()),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            for (final l in _feedRows(c['lines']))
              Text(
                "${_feedName(usableFeeds.where((f) => f['code'] == l['code']).firstOrNull ?? l, lang)}: ${l['fromKgPerDay']} → ${l['toKgPerDay']} kg/day",
              ),
            OutlinedButton(
              onPressed: busy
                  ? null
                  : () => saveIndividual(c['tier'].toString()),
              child: Text(tr('এই রেশন সংরক্ষণ', 'Save this ration')),
            ),
          ],
        ],
      ],
    );
  }

  String nutrientStatus(String status) => switch (status) {
    'BELOW_MIN' => tr('কম', 'Below minimum'),
    'ABOVE_MAX' => tr('বেশি', 'Above maximum'),
    'WITHIN_RANGE' => tr('সীমার মধ্যে', 'Within range'),
    _ => tr('তথ্য নেই', 'Unknown'),
  };

  Future<void> formula({bool save = false}) async {
    if ((batchDays != null &&
            (!batchDays!.isFinite || batchDays! <= 0 || batchDays! > 366)) ||
        (group == 'DAIRY' &&
            milk != null &&
            (!milk!.isFinite || milk! < 0 || milk! > 60))) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(
                'দিন বা দুধের পরিমাণ সঠিক নয়।',
                'Enter valid days and milk yield.',
              ),
            ),
          ),
        );
      }
      return;
    }
    if (save &&
        !await confirm(
          tr('রেশন সংরক্ষণ', 'Save ration'),
          tr(
            'এই সেকশনের বর্তমান রেশন পরিবর্তন হবে। নিশ্চিত করবেন?',
            'This replaces the current section ration. Continue?',
          ),
        )) {
      return;
    }
    if (!mounted) return;
    await action(() async {
      final result = await req(
        'POST',
        '/feed/section-formula',
        body: {
          'farmId': widget.farmId,
          'group': group,
          'tier': tier,
          'breedGroup': breed,
          'save': save,
          if (group == 'DAIRY' && milk != null) 'milkKgPerDay': milk,
          if (batchDays != null) 'batchDays': batchDays,
        },
      );
      if (mounted) setState(() => data = result);
      if (save) success();
    });
  }

  Widget formulaView() {
    final f = _feedMap(data['formula'] ?? _feedMap(data['saved'])['formula']);
    final tiers = _feedRows(data['tiers'] ?? _feedMap(data['saved'])['tiers']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        choice(
          tr('প্রাণীর দল', 'Animal group'),
          group,
          {
            for (final g in ['DAIRY', 'HEIFER', 'GROWING', 'CALF', 'FATTENING'])
              g: groupLabel(g),
          },
          (v) {
            setState(() {
              group = v;
              data = {};
            });
            load();
          },
        ),
        const SizedBox(height: 12),
        choice(
          tr('জাতের শ্রেণি', 'Breed group'),
          breed,
          {
            'CROSSBRED': tr('সংকর', 'Crossbred'),
            'EXOTIC': tr('বিদেশি', 'Exotic'),
          },
          (v) => setState(() {
            breed = v;
            data = {};
          }),
        ),
        if (group == 'DAIRY') ...[
          const SizedBox(height: 12),
          numberField(
            tr(
              'দলের গড় দুধ (ঐচ্ছিক, কেজি/দিন)',
              'Group milk (optional, kg/day)',
            ),
            (v) {
              milk = v;
              if (data['formula'] != null) setState(() => data = {});
            },
            initial: milk?.toString(),
          ),
        ],
        const SizedBox(height: 12),
        numberField(tr('মিশ্রণ কত দিনের (ঐচ্ছিক)', 'Mix for days (optional)'), (
          v,
        ) {
          batchDays = v;
          if (data['formula'] != null) setState(() => data = {});
        }, initial: batchDays?.toString()),
        const SizedBox(height: 12),
        choice(
          tr('রেশনের স্তর', 'Ration tier'),
          tier,
          {
            for (final t in ['ECONOMY', 'BALANCED', 'HIGH']) t: tierLabel(t),
          },
          (v) => setState(() {
            tier = v;
            data = {};
          }),
        ),
        const SizedBox(height: 16),
        FilledButton(
          onPressed: busy ? null : () => formula(),
          child: Text(tr('বিকল্প হিসাব করুন', 'Calculate options')),
        ),
        for (final t in tiers)
          Text(
            t['ok'] == false
                ? '${tierLabel(t['tier'].toString())} · ${tr('পাওয়া যায়নি', 'Unavailable')}'
                : '${tierLabel(t['tier'].toString())} · ${t['costPerDayTk']} BDT/day',
          ),
        if (f.isNotEmpty) ...[
          const SizedBox(height: 16),
          Text(
            tr('দানাদার মিশ্রণ', 'Concentrate mix'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          for (final m in _feedRows(f['mix']))
            _DashboardPanel(
              child: Text(
                '${_feedName(m, lang)} · ${m['kgPerDay']} kg/day · ${m['sharePercent']}%',
              ),
            ),
          for (final a in _feedRows(f['animals']))
            _DashboardPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '${a['label'] ?? a['animalId']} · ${a['mixKgPerDay']} kg/day',
                  ),
                  for (final r in _feedRows(a['roughage']))
                    Text('${_feedName(r, lang)} · ${r['asFedKg']} kg/day'),
                ],
              ),
            ),
          for (final warning
              in (f['warningsBn'] as List? ?? []).whereType<String>())
            Text(
              lang == AppLanguage.bengali
                  ? warning
                  : tr('সতর্কতা যাচাই করুন।', 'Review the ration warnings.'),
            ),
          if (_feedMap(data['chart']).isNotEmpty) ...[
            Text(
              tr('মিশ্রণ তৈরির পরিমাণ', 'Batch weighing chart'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            for (final line in _feedRows(_feedMap(data['chart'])['lines']))
              Text('${_feedName(line, lang)} · ${line['kg']} kg'),
          ],
          if (data['formula'] != null &&
              f['animals'] is List &&
              (f['animals'] as List).isNotEmpty)
            OutlinedButton(
              onPressed: busy ? null : () => formula(save: true),
              child: Text(tr('এই স্তর সংরক্ষণ করুন', 'Save this tier')),
            ),
        ],
        if (data['needsReview'] == true)
          Text(
            tr(
              'আগের রেশন পুনরায় হিসাব করুন।',
              'Recalculate the previous ration.',
            ),
          ),
      ],
    );
  }

  Future<void> markFed(int slot, bool fed) async {
    if (!await confirm(
      tr('ফিডিং নিশ্চিত করুন', 'Confirm feeding'),
      fed
          ? tr(
              'পুরো খামারের এই বেলার খাবার দেওয়া হয়েছে? মজুত থেকে বাদ যাবে।',
              'Confirm this feeding for the farm. Stock will be deducted.',
            )
          : tr(
              'এই বেলার ফিডিং চিহ্ন ফিরিয়ে নেবেন?',
              'Undo this feeding confirmation?',
            ),
    )) {
      return;
    }
    if (!mounted) return;
    await action(() async {
      final response = await req(
        'POST',
        '/feed/today',
        body: {'farmId': widget.farmId, 'slot': slot, 'fed': fed},
      );
      if (mounted &&
          _feedRows(_feedMap(response['stock'])['short']).isNotEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr(
                'কিছু খাবারের মজুত কম ছিল। মজুতের হিসাব যাচাই করুন।',
                'Some feeds had insufficient stock. Review the stock ledger.',
              ),
            ),
          ),
        );
      } else {
        success();
      }
      await load();
    });
  }

  Widget todayView() {
    final slots = _feedRows(data['slots']);
    final slot = slots.where((s) => s['index'] == selectedSlot).firstOrNull;
    final fraction = (slot?['percent'] as num? ?? 100) / 100;
    String quantity(dynamic n) =>
        ((n as num? ?? 0) * fraction).toStringAsFixed(2);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          '${data['date'] ?? ''}',
          style: Theme.of(context).textTheme.titleLarge,
        ),
        for (final s in slots)
          _DashboardPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("${s['name']} · ${s['time']} · ${s['percent']}%"),
                TextButton(
                  onPressed: () =>
                      setState(() => selectedSlot = s['index'] as int),
                  child: Text(
                    selectedSlot == s['index']
                        ? tr('নির্বাচিত বেলা', 'Selected slot')
                        : tr('এই বেলা দেখুন', 'View this slot'),
                  ),
                ),
                OutlinedButton(
                  onPressed: busy
                      ? null
                      : () => markFed(s['index'] as int, s['fed'] != true),
                  child: Text(
                    s['fed'] == true
                        ? tr('দেওয়া হয়েছে · ফিরিয়ে নিন', 'Fed · Undo')
                        : tr('খাবার দেওয়া হয়েছে', 'Mark as fed'),
                  ),
                ),
              ],
            ),
          ),
        for (final g in _feedRows(data['groups'])) ...[
          const SizedBox(height: 12),
          Text(
            tr(
              g['labelBn']?.toString() ?? '',
              groupLabel(g['group'].toString()),
            ),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text(tr('নির্বাচিত বেলার পরিমাণ', 'Amounts for the selected slot')),
          if ((g['leftOut'] as num? ?? 0) > 0)
            Text(
              tr(
                'কিছু প্রাণীর রেশন পুনরায় হিসাব করতে হবে।',
                'Some animals need a new ration.',
              ),
            ),
          for (final m in _feedRows(g['mix']))
            Text('${_feedName(m, lang)} · ${quantity(m['kgPerDay'])} kg'),
          for (final a in _feedRows(g['animals']))
            _DashboardPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text("${a['label']} · ${quantity(a['mixKgPerDay'])} kg"),
                  for (final r in _feedRows(a['roughage']))
                    Text(
                      "${_feedName(r, lang)} · ${quantity(r['kgPerDay'])} kg",
                    ),
                ],
              ),
            ),
        ],
        for (final c in _feedRows(data['milkCalves']))
          _DashboardPanel(
            child: Text(
              "${c['label']} · ${(c['litersBySlot'] as List? ?? []).length > selectedSlot ? (c['litersBySlot'] as List)[selectedSlot] : '—'} L",
            ),
          ),
      ],
    );
  }

  Future<void> recordStock(String code, String name) async {
    String kind = 'PURCHASE';
    final quantity = TextEditingController();
    final price = TextEditingController();
    bool invalid = false;
    final key = 'mobile-${DateTime.now().microsecondsSinceEpoch}';
    final entry = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: Text(tr('মজুতের হিসাব', 'Record stock movement')),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(name),
                DropdownButton<String>(
                  value: kind,
                  isExpanded: true,
                  items: [
                    for (final e in {
                      'PURCHASE': tr('ক্রয়', 'Purchase'),
                      'USE': tr('ব্যবহার', 'Use'),
                      'WASTE': tr('অপচয়', 'Waste'),
                      'ADJUST': tr('গুনে সমন্বয়', 'Count adjustment'),
                      'OPENING': tr('প্রারম্ভিক মজুত', 'Opening stock'),
                    }.entries)
                      DropdownMenuItem(value: e.key, child: Text(e.value)),
                  ],
                  onChanged: (v) {
                    if (v != null) update(() => kind = v);
                  },
                ),
                TextField(
                  controller: quantity,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: InputDecoration(
                    labelText: tr('পরিমাণ (কেজি)', 'Quantity (kg)'),
                  ),
                ),
                if (kind == 'PURCHASE' || kind == 'OPENING')
                  TextField(
                    controller: price,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: tr(
                        'প্রতি কেজির দাম (ঐচ্ছিক)',
                        'Price/kg (optional)',
                      ),
                    ),
                  ),
                if (invalid)
                  Text(
                    tr(
                      'সঠিক পরিমাণ ও দাম দিন।',
                      'Enter a valid quantity and price.',
                    ),
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(tr('বাতিল', 'Cancel')),
            ),
            FilledButton(
              onPressed: () {
                final q = _feedNumber(quantity.text);
                final p = price.text.isEmpty ? null : _feedNumber(price.text);
                if (q == null ||
                    !q.isFinite ||
                    q < 0 ||
                    (q == 0 && kind != 'ADJUST') ||
                    q > 1000000 ||
                    (price.text.isNotEmpty &&
                        (p == null || !p.isFinite || p < 0 || p > 100000))) {
                  update(() => invalid = true);
                  return;
                }
                Navigator.pop(context, {
                  'feedCode': code,
                  'nameBn': name,
                  'kind': kind,
                  if (kind == 'ADJUST') 'countedKg': q else 'qtyKg': q,
                  if ((kind == 'PURCHASE' || kind == 'OPENING') && p != null)
                    'unitPriceTk': p,
                  if (widget.farmId != null) 'farmId': widget.farmId,
                  'idempotencyKey': key,
                });
              },
              child: Text(tr('সংরক্ষণ', 'Save')),
            ),
          ],
        ),
      ),
    );
    quantity.dispose();
    price.dispose();
    if (!mounted || entry == null) return;
    await action(() async {
      await req('POST', '/feed/store/ledger', body: entry);
      success();
      await load();
    });
  }

  Widget stockView() => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Text(
        tr('অ্যাকাউন্টের খাদ্য মজুত', 'Account feed stock'),
        style: Theme.of(context).textTheme.titleLarge,
      ),
      if (_feedRows(data['items']).isEmpty)
        Text(
          tr(
            'মজুত তালিকা খালি। আগে খাবার যোগ করুন।',
            'No stock items. Add feeds to the library first.',
          ),
        ),
      for (final item in _feedRows(data['items']))
        _DashboardPanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                _feedName(item, lang),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              Text(
                tr(
                  'মজুত ${item['onHandKg']} কেজি · দৈনিক চাহিদা ${item['dailyNeedKg']} কেজি',
                  'On hand ${item['onHandKg']} kg · Daily need ${item['dailyNeedKg']} kg',
                ),
              ),
              if (item['daysLeft'] != null)
                Text(
                  tr(
                    'অবশিষ্ট দিন ${item['daysLeft']}',
                    'Days left: ${item['daysLeft']}',
                  ),
                ),
              OutlinedButton(
                onPressed: busy
                    ? null
                    : () => recordStock(
                        item['code'] as String,
                        _feedName(item, lang),
                      ),
                child: Text(tr('হিসাব যোগ করুন', 'Record movement')),
              ),
            ],
          ),
        ),
      if (_feedRows(data['shopping']).isNotEmpty) ...[
        Text(
          tr('কেনাকাটার তালিকা', 'Shopping list'),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        for (final s in _feedRows(data['shopping']))
          Text('${_feedName(s, lang)} · ${s['buyKg']} kg'),
      ],
    ],
  );

  @override
  Widget build(BuildContext context) {
    final title = switch (widget.page) {
      'library' => tr('খাদ্য ভাণ্ডার', 'Feed library'),
      'analyze' => tr('বর্তমান রেশন বিশ্লেষণ', 'Analyze current ration'),
      'formula' => tr('সেকশনের রেশন', 'Section ration'),
      'stock' => tr('খাদ্য মজুত', 'Feed stock'),
      _ => tr('আজকের ফিডিং', 'Today’s feeding'),
    };
    return Scaffold(
      appBar: AppBar(
        toolbarHeight:
            MediaQuery.sizeOf(context).width < 400 &&
                MediaQuery.textScalerOf(context).scale(16) > 18
            ? 88
            : null,
        title: Text(title, maxLines: 2, overflow: TextOverflow.visible),
        actions: [
          IconButton(
            tooltip: tr('রিফ্রেশ', 'Refresh'),
            onPressed: busy ? null : load,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: widget.controller.user == null
          ? Center(child: Text(tr('আবার লগইন করুন।', 'Please sign in again.')))
          : loading
          ? const Center(child: CircularProgressIndicator())
          : failed
          ? _DashboardError(language: lang, onRetry: load)
          : _DashboardScroll(
              children: [
                if (busy) const LinearProgressIndicator(),
                switch (widget.page) {
                  'library' => libraryView(),
                  'analyze' => analyzeView(),
                  'formula' => formulaView(),
                  'stock' => stockView(),
                  _ => todayView(),
                },
              ],
            ),
    );
  }
}
