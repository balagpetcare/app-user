part of '../../main.dart';

// The farm's feed library (design pages 33-35). Every feed a ration may use is
// saved here first; `/feed/farm-list` keeps the choice, `/feed/store` the stock
// and price. Nothing else in the app writes the library.

const _farmRoughageGroups = {'GREEN_FODDER', 'DRY_ROUGHAGE', 'SILAGE'};

List<String> _farmStrings(Object? value) => value is List
    ? <String>[
        for (final item in value)
          if (item is String && item.isNotEmpty) item,
      ]
    : const <String>[];

/// The prices map arrives as `{code: tk}`.
Map<String, double> _farmPriceMap(Object? value) {
  if (value is! Map) return const {};
  return {
    for (final entry in value.entries)
      if (entry.key is String && entry.value is num && (entry.value as num) > 0)
        entry.key as String: (entry.value as num).toDouble(),
  };
}

String _farmFeedClassLabel(String group, FarmCopy copy) =>
    _farmRoughageGroups.contains(group)
    ? copy('ঘাস ও খড়', 'Grass & straw')
    : switch (group) {
        'COMPOUND_FEED' => copy('কোম্পানির তৈরি খাবার', 'Company feed'),
        'MINERAL' => copy('মিনারেল ও ভিটামিন', 'Minerals & vitamins'),
        'COMMERCIAL' => copy('কোম্পানির ফিড', 'Company feed'),
        'OTHER' => copy('অন্য খাবার', 'Other feed'),
        _ => copy('দানাদার', 'Concentrates'),
      };

/// One feed as the library shows it: the catalogue's own row, the farm's price
/// and what is in the store. A custom feed carries its own numbers.
class _FarmFeedEntry {
  const _FarmFeedEntry({
    required this.code,
    required this.name,
    required this.group,
    required this.own,
    this.price,
    this.marketPrice,
    this.stock,
    this.custom = const {},
  });
  final String code, name, group;
  final bool own;
  final double? price, marketPrice, stock;
  final Map<String, dynamic> custom;

  bool get roughage => _farmRoughageGroups.contains(group);
}

// ---------------------------------------------------------------- page 33

/// The library: search, my feeds or all feeds, add a missing one, save.
class FarmFeedLibraryPage extends StatefulWidget {
  const FarmFeedLibraryPage({required this.scope, super.key});
  final FarmScope scope;

  @override
  State<FarmFeedLibraryPage> createState() => _FarmFeedLibraryPageState();
}

class _FarmFeedLibraryPageState extends State<FarmFeedLibraryPage> {
  bool loading = true;
  bool saving = false;
  String? error;
  Map<String, dynamic> list = const {};
  List<Map<String, dynamic>> catalogue = const [];
  final codes = <String>{};
  final own = <String>{};
  final prices = <String, double>{};
  final custom = <Map<String, dynamic>>[];
  final stock = <String, double>{};
  String query = '';
  bool mineOnly = true;

  /// True while the catalogue on screen is the copy kept on the phone.
  bool stale = false;

  FarmScope get scope => widget.scope;
  FarmCopy get copy => scope.copy;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      // The catalogue comes from the phone first, so this page still lists the
      // feeds with no connection; the saved list and the stock are the farm's
      // own and have to come from the server.
      final catalogueFuture = scope.api.feedCatalogue();
      final results = await Future.wait([
        scope.api.route('GET', '/feed/farm-list'),
        scope.api
            .route('GET', '/feed/store?horizon=7')
            .catchError((_) => <String, dynamic>{}),
      ]);
      final (catalogueItems, fromCache) = await catalogueFuture;
      if (!mounted) return;
      final raw = results[0];
      setState(() {
        catalogue = catalogueItems;
        stale = fromCache;
        list = raw;
        codes
          ..clear()
          ..addAll(_farmStrings(raw['codes']));
        own
          ..clear()
          ..addAll(_farmStrings(raw['own']));
        prices
          ..clear()
          ..addAll(_farmPriceMap(raw['prices']));
        custom
          ..clear()
          ..addAll(FarmJson.rows(raw, 'custom'));
        for (final entry in custom) {
          codes.add(FarmJson.text(entry['code']));
        }
        stock.clear();
        for (final row in FarmJson.rows(results[1], 'items')) {
          final code = FarmJson.text(row['feedCode']);
          final onHand = FarmJson.number(row['onHandKg']);
          if (code.isNotEmpty && onHand != null) stock[code] = onHand;
        }
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loading = false;
        error = _farmFail(e, copy);
      });
    }
  }

  _FarmFeedEntry _entry(Map<String, dynamic> raw) {
    final code = FarmJson.text(raw['code']);
    return _FarmFeedEntry(
      code: code,
      name: FarmJson.text(raw['nameBn'], code),
      group: FarmJson.text(raw['group']),
      own: own.contains(code),
      price: prices[code] ?? FarmJson.number(raw['mainPriceBdtPerKg']),
      marketPrice: FarmJson.number(raw['mainPriceBdtPerKg']),
      stock: stock[code],
    );
  }

  List<_FarmFeedEntry> get _mine => [
    for (final raw in catalogue)
      if (codes.contains(FarmJson.text(raw['code']))) _entry(raw),
    for (final raw in custom)
      _FarmFeedEntry(
        code: FarmJson.text(raw['code']),
        name: FarmJson.text(raw['nameBn'], FarmJson.text(raw['code'])),
        group: FarmJson.text(raw['kind'], 'OTHER'),
        own: own.contains(FarmJson.text(raw['code'])),
        price: FarmJson.number(raw['priceTkPerKg']),
        stock: stock[FarmJson.text(raw['code'])],
        custom: raw,
      ),
  ];

  bool _matches(_FarmFeedEntry entry) {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return true;
    return '${entry.name} ${entry.code}'.toLowerCase().contains(needle);
  }

  /// Company products still missing from the farm; the third section's rows.
  List<_FarmFeedEntry> get _addable => [
    for (final raw in catalogue)
      if (FarmJson.text(raw['group']) == 'COMPOUND_FEED' &&
          !codes.contains(FarmJson.text(raw['code'])))
        _entry(raw),
  ].where(_matches).toList();

  @override
  Widget build(BuildContext context) => PdPage(
    title: copy('খাবারের ভাণ্ডার', 'Feed library'),
    subtitle: copy(
      'রেশন শুধু এই খাবার দিয়েই হবে',
      'Rations use only these feeds',
    ),
    onBack: () => Navigator.of(context).pop(),
    footer: PdButton(
      label: copy('ভাণ্ডার সংরক্ষণ করুন', 'Save the library'),
      icon: Icons.save_rounded,
      busy: saving,
      onPressed: saving ? null : _save,
    ),
    children: loading
        ? const [PdLoading()]
        : error != null
        ? [
            PdError(
              message: error!,
              onRetry: _load,
              retryLabel: copy('আবার চেষ্টা করুন', 'Try again'),
            ),
          ]
        : _body(),
  );

  List<Widget> _body() {
    final entries =
        (mineOnly ? _mine : [for (final raw in catalogue) _entry(raw)])
            .where(_matches)
            .toList();
    final roughage = [
      for (final entry in entries)
        if (entry.roughage) entry,
    ];
    final concentrate = [
      for (final entry in entries)
        if (!entry.roughage) entry,
    ];
    final addable = mineOnly ? _addable : const <_FarmFeedEntry>[];
    return [
      PdSearchField(
        hint: copy('খাবারের নাম লিখুন', 'Type a feed name'),
        onChanged: (value) => setState(() => query = value),
      ),
      Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          PdChoiceChip(
            label: copy(
              'আমার খাবার ${copy.digits('${codes.length}')}',
              'My feeds ${codes.length}',
            ),
            selected: mineOnly,
            onTap: () => setState(() => mineOnly = true),
          ),
          PdChoiceChip(
            label: copy(
              'সব খাবার ${copy.digits('${catalogue.length + custom.length}')}',
              'All feeds ${catalogue.length + custom.length}',
            ),
            selected: !mineOnly,
            onTap: () => setState(() => mineOnly = false),
          ),
        ],
      ),
      if (stale)
        PdNotice(
          title: copy('ফোনে রাখা তালিকা', 'The list on your phone'),
          body: copy(
            'ইন্টারনেট নেই, তাই খাবারের তালিকা ফোনে রাখা কপি থেকে দেখানো হচ্ছে।',
            'No connection, so the feeds come from the copy kept on this phone.',
          ),
          tone: PdTone.info,
          icon: Icons.cloud_off_rounded,
        ),
      if (entries.isEmpty)
        PdEmpty(
          title: copy('কোনো খাবার নেই', 'No feeds'),
          body: copy(
            'খাবার যোগ করলে রেশন বানানো যাবে।',
            'Add feeds to build a ration.',
          ),
          icon: Icons.inventory_2_rounded,
        ),
      if (roughage.isNotEmpty)
        ..._section(copy('ঘাস ও খড়', 'Grass & straw'), roughage),
      if (concentrate.isNotEmpty)
        ..._section(copy('দানাদার', 'Concentrates'), concentrate),
      if (addable.isNotEmpty) ...[
        PdSectionTitle(copy('কোম্পানির তৈরি খাবার', 'Company feed')),
        PdCard(
          flush: true,
          child: Column(
            children: [
              for (final entry in addable)
                _FarmLibraryRow(
                  copy: copy,
                  entry: entry,
                  selected: false,
                  note: copy('যোগ করুন', 'Add'),
                  onToggle: () => setState(() => codes.add(entry.code)),
                  onTap: () => setState(() => codes.add(entry.code)),
                ),
            ],
          ),
        ),
      ],
      PdButton(
        label: copy(
          'তালিকায় নেই? নিজে যোগ করুন',
          'Not listed? Add it yourself',
        ),
        icon: Icons.add_rounded,
        kind: PdButtonKind.ghost,
        onPressed: _addCustom,
      ),
    ];
  }

  List<Widget> _section(String title, List<_FarmFeedEntry> entries) => [
    PdSectionTitle(title),
    PdCard(
      flush: true,
      child: Column(
        children: [
          for (final entry in entries)
            _FarmLibraryRow(
              copy: copy,
              entry: entry,
              selected: mineOnly,
              onToggle: () => _toggle(entry.code),
              onTap: () => _edit(entry),
            ),
        ],
      ),
    ),
  ];

  void _toggle(String code) => setState(() {
    if (!codes.remove(code)) {
      codes.add(code);
      own.remove(code);
    }
  });

  Future<void> _edit(_FarmFeedEntry entry) async {
    final result =
        await showPdSheet<({bool own, double? price, double? stock})>(
          context: context,
          builder: (_) => _FarmFeedSheet(scope: scope, entry: entry),
        );
    if (result == null || !mounted) return;
    setState(() {
      if (result.own) {
        own.add(entry.code);
      } else {
        own.remove(entry.code);
      }
      final price = result.price;
      if (price != null) {
        prices[entry.code] = price;
        final index = custom.indexWhere(
          (raw) => FarmJson.text(raw['code']) == entry.code,
        );
        if (index >= 0) {
          custom[index] = {...custom[index], 'priceTkPerKg': price};
        }
      }
    });
    final counted = result.stock;
    if (counted != null && counted != entry.stock) {
      await _saveStock(entry, counted);
    }
  }

  Future<void> _saveStock(_FarmFeedEntry entry, double kg) async {
    try {
      await scope.api.route('POST', '/feed/store/ledger', {
        'feedCode': entry.code,
        'nameBn': entry.name,
        'kind': 'ADJUST',
        'countedKg': kg,
        'date': _planToday(),
        'idempotencyKey': _planUuid(),
        if (scope.section != null) 'farmId': scope.section!.id,
      });
      if (!mounted) return;
      setState(() => stock[entry.code] = kg);
      _farmToast(context, copy('মজুদ সংরক্ষণ হয়েছে', 'Stock saved'));
    } catch (e) {
      if (!mounted) return;
      _farmToast(context, _farmFail(e, copy));
    }
  }

  Future<void> _addCustom() async {
    final made = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute<Map<String, dynamic>>(
        builder: (_) => FarmCustomFeedPage(scope: scope),
      ),
    );
    if (made == null || !mounted) return;
    setState(() {
      custom.add(made);
      codes.add(FarmJson.text(made['code']));
    });
    await _save();
  }

  Future<void> _save() async {
    if (saving) return;
    setState(() => saving = true);
    try {
      await scope.api.route('PUT', '/feed/farm-list', {
        'codes': [...codes],
        'custom': custom,
        'prices': {
          for (final entry in prices.entries)
            if (codes.contains(entry.key) && !_isCustomCode(entry.key))
              entry.key: entry.value,
        },
        'own': [
          for (final code in codes)
            if (own.contains(code)) code,
        ],
        'buy': [
          for (final code in codes)
            if (!own.contains(code)) code,
        ],
        'preferred': [
          for (final code in _farmStrings(list['preferred']))
            if (codes.contains(code)) code,
        ],
        'limited': [
          for (final code in _farmStrings(list['limited']))
            if (codes.contains(code)) code,
        ],
        'unavailable': [
          for (final code in _farmStrings(list['unavailable']))
            if (codes.contains(code)) code,
        ],
      });
      if (!mounted) return;
      setState(() => saving = false);
      _farmToast(context, copy('ভাণ্ডার সংরক্ষণ হয়েছে', 'Library saved'));
    } catch (e) {
      if (!mounted) return;
      setState(() => saving = false);
      _farmToast(context, _farmFail(e, copy));
    }
  }

  bool _isCustomCode(String code) =>
      custom.any((raw) => FarmJson.text(raw['code']) == code);
}

class _FarmLibraryRow extends StatelessWidget {
  const _FarmLibraryRow({
    required this.copy,
    required this.entry,
    required this.selected,
    required this.onToggle,
    required this.onTap,
    this.note,
  });
  final FarmCopy copy;
  final _FarmFeedEntry entry;
  final bool selected;
  final VoidCallback onToggle;
  final VoidCallback onTap;
  final String? note;

  @override
  Widget build(BuildContext context) {
    final stock = entry.stock;
    final meta =
        note ??
        (entry.own
            ? copy('জমিতে আছে', 'from the field')
            : stock == null || stock <= 0
            ? copy('শেষ', 'out')
            : copy(
                '${copy.digits(_farmFigure(stock))} কেজি আছে',
                '${_farmFigure(stock)} kg',
              ));
    final price = entry.price;
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: PdColors.rowLine)),
        ),
        child: Row(
          children: [
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onToggle,
              child: Padding(
                padding: const EdgeInsets.only(right: 12),
                child: _FarmTick(on: selected),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    entry.name,
                    style: const TextStyle(
                      fontSize: 16,
                      height: 23 / 16,
                      fontWeight: FontWeight.w600,
                      color: PdColors.ink,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      PdStatusChip(
                        note != null
                            ? _farmFeedClassLabel(entry.group, copy)
                            : entry.own
                            ? copy('নিজের', 'own')
                            : copy('কিনি', 'bought'),
                        tone: entry.own ? PdTone.ok : PdTone.info,
                      ),
                      Text(
                        meta,
                        style: const TextStyle(
                          fontSize: 13.5,
                          height: 20 / 13.5,
                          color: PdColors.muted,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (price != null) ...[
              const SizedBox(width: 8),
              Text(
                copy.digits('৳ ${_farmFigure(price)}'),
                style: const TextStyle(
                  fontSize: 15,
                  height: 22 / 15,
                  fontWeight: FontWeight.w700,
                  color: PdColors.ink,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

// ---------------------------------------------------------------- page 34

/// One feed's own sheet: where it comes from, what it costs, how much is left.
class _FarmFeedSheet extends StatefulWidget {
  const _FarmFeedSheet({required this.scope, required this.entry});
  final FarmScope scope;
  final _FarmFeedEntry entry;

  @override
  State<_FarmFeedSheet> createState() => _FarmFeedSheetState();
}

class _FarmFeedSheetState extends State<_FarmFeedSheet> {
  late bool own = widget.entry.own;
  late final price = TextEditingController(
    text: widget.entry.price == null ? '' : _farmFigure(widget.entry.price!),
  );
  late final stock = TextEditingController(
    text: widget.entry.stock == null ? '' : _farmFigure(widget.entry.stock!),
  );

  FarmCopy get copy => widget.scope.copy;

  @override
  void dispose() {
    price.dispose();
    stock.dispose();
    super.dispose();
  }

  void _submit() {
    final typedPrice = price.text.trim().isEmpty
        ? widget.entry.price
        : _feedNumber(price.text);
    final typedStock = stock.text.trim().isEmpty
        ? widget.entry.stock
        : _feedNumber(stock.text);
    if (typedPrice != null && (typedPrice <= 0 || typedPrice > 2000)) {
      _farmToast(
        context,
        copy('দাম ১ থেকে ২০০০ টাকার মধ্যে দিন।', 'Price must be 1–2000 Tk.'),
      );
      return;
    }
    if (typedStock != null && (typedStock < 0 || typedStock > 1000000)) {
      _farmToast(
        context,
        copy('কেজি ঠিক নেই।', 'That kilo figure is not right.'),
      );
      return;
    }
    Navigator.of(context).pop((own: own, price: typedPrice, stock: typedStock));
  }

  @override
  Widget build(BuildContext context) {
    final market = widget.entry.marketPrice;
    return SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              PdIconTile(
                icon: widget.entry.roughage
                    ? Icons.grass_rounded
                    : Icons.grain_rounded,
                tone: PdTone.ok,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.entry.name,
                      style: const TextStyle(
                        fontSize: 19,
                        height: 27 / 19,
                        fontWeight: FontWeight.w700,
                        color: PdColors.ink,
                      ),
                    ),
                    Text(
                      _farmFeedClassLabel(widget.entry.group, copy),
                      style: const TextStyle(
                        fontSize: 13.5,
                        height: 20 / 13.5,
                        color: PdColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Text(
            copy('কোথা থেকে পান?', 'Where does it come from?'),
            style: const TextStyle(
              fontSize: 13.5,
              height: 20 / 13.5,
              fontWeight: FontWeight.w600,
              color: PdColors.softInk,
            ),
          ),
          const SizedBox(height: 6),
          PdSegmented(
            values: [
              copy('নিজের আছে', 'Own stock'),
              copy('কিনতে হয়', 'To buy'),
            ],
            index: own ? 0 : 1,
            onChanged: (index) => setState(() => own = index == 0),
          ),
          const SizedBox(height: 16),
          Text(
            copy('কত দামে কেনেন?', 'What does it cost?'),
            style: const TextStyle(
              fontSize: 13.5,
              height: 20 / 13.5,
              fontWeight: FontWeight.w600,
              color: PdColors.softInk,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: price,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              suffixText: copy('টাকা / কেজি', 'Tk / kg'),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: PdColors.fieldBorder,
                  width: 1.5,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: PdColors.fieldBorder,
                  width: 1.5,
                ),
              ),
            ),
          ),
          if (market != null)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Text(
                copy(
                  'বাজারদর প্রায় ৳ ${copy.digits(_farmFigure(market))}। না লিখলে এটাই ধরা হবে।',
                  'Market price is about ${_farmFigure(market)} Tk. Left empty, that is used.',
                ),
                style: const TextStyle(
                  fontSize: 13,
                  height: 19 / 13,
                  color: PdColors.muted,
                ),
              ),
            ),
          const SizedBox(height: 16),
          Text(
            copy('এখন কত কেজি আছে?', 'How much is in the store?'),
            style: const TextStyle(
              fontSize: 13.5,
              height: 20 / 13.5,
              fontWeight: FontWeight.w600,
              color: PdColors.softInk,
            ),
          ),
          const SizedBox(height: 6),
          TextField(
            controller: stock,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(
              suffixText: copy('কেজি', 'kg'),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: PdColors.fieldBorder,
                  width: 1.5,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: PdColors.fieldBorder,
                  width: 1.5,
                ),
              ),
            ),
          ),
          const SizedBox(height: 18),
          Row(
            children: [
              SizedBox(
                width: 112,
                child: PdButton(
                  label: copy('বাতিল', 'Cancel'),
                  kind: PdButtonKind.outline,
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: PdButton(
                  label: copy('ঠিক আছে', 'That is right'),
                  icon: Icons.check_rounded,
                  onPressed: _submit,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- page 35

/// A feed the catalogue does not have (design 35). It is saved into the farm's
/// own library, so a ration may use it.
class FarmCustomFeedPage extends StatefulWidget {
  const FarmCustomFeedPage({required this.scope, super.key});
  final FarmScope scope;

  @override
  State<FarmCustomFeedPage> createState() => _FarmCustomFeedPageState();
}

class _FarmCustomFeedPageState extends State<FarmCustomFeedPage> {
  final name = TextEditingController();
  final price = TextEditingController();
  final protein = TextEditingController();
  final moisture = TextEditingController();
  final calcium = TextEditingController();
  final phosphorus = TextEditingController();
  bool company = true;

  FarmScope get scope => widget.scope;
  FarmCopy get copy => scope.copy;

  @override
  void dispose() {
    for (final field in [name, price, protein, moisture, calcium, phosphorus]) {
      field.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => PdPage(
    title: copy('নতুন খাবার যোগ করুন', 'Add a new feed'),
    onBack: () => Navigator.of(context).pop(),
    footer: PdButton(
      label: copy('ভাণ্ডারে যোগ করুন', 'Add to the library'),
      icon: Icons.save_rounded,
      onPressed: _submit,
    ),
    children: [
      _field(
        copy('খাবারের নাম', 'Feed name'),
        name,
        hint: copy('যেমন: মাসকলাইয়ের ভুসি', 'e.g. lentil husk'),
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _label(copy('কী ধরনের খাবার?', 'What kind of feed?')),
          PdSegmented(
            values: [
              copy('কোম্পানির ফিড', 'Company feed'),
              copy('অন্য খাবার', 'Other feed'),
            ],
            index: company ? 0 : 1,
            onChanged: (index) => setState(() => company = index == 0),
          ),
        ],
      ),
      _field(
        copy('প্রতি কেজির দাম', 'Price per kilo'),
        price,
        unit: copy('টাকা', 'Tk'),
      ),
      PdSectionTitle(copy('বস্তার গায়ে যা লেখা আছে', 'What the bag says')),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _field(copy('প্রোটিন', 'Protein'), protein, unit: '%'),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _field(copy('আর্দ্রতা', 'Moisture'), moisture, unit: '%'),
          ),
        ],
      ),
      Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: _field(
              copy('ক্যালসিয়াম', 'Calcium'),
              calcium,
              unit: '%',
              hint: copy('না থাকলে খালি', 'leave empty'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _field(
              copy('ফসফরাস', 'Phosphorus'),
              phosphorus,
              unit: '%',
              hint: copy('না থাকলে খালি', 'leave empty'),
            ),
          ),
        ],
      ),
      PdNotice(
        title: copy(
          'প্রোটিন ও আর্দ্রতা লাগবেই',
          'Protein and moisture are needed',
        ),
        body: copy(
          'এই দুটি ছাড়া রেশনের হিসাব হয় না। বস্তার গায়ে না পেলে বিক্রেতাকে জিজ্ঞাসা করুন।',
          'A ration cannot be worked out without them. Ask the seller if the bag does not say.',
        ),
        tone: PdTone.warn,
        icon: Icons.warning_amber_rounded,
      ),
    ],
  );

  Widget _label(String text) => Padding(
    padding: const EdgeInsets.only(bottom: 6),
    child: Text(
      text,
      style: const TextStyle(
        fontSize: 13.5,
        height: 20 / 13.5,
        fontWeight: FontWeight.w600,
        color: PdColors.softInk,
      ),
    ),
  );

  Widget _field(
    String label,
    TextEditingController controller, {
    String? unit,
    String? hint,
  }) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      _label(label),
      TextField(
        controller: controller,
        keyboardType: unit == null
            ? TextInputType.text
            : const TextInputType.numberWithOptions(decimal: true),
        decoration: InputDecoration(
          hintText: hint,
          suffixText: unit,
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(
              color: PdColors.fieldBorder,
              width: 1.5,
            ),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(
              color: PdColors.fieldBorder,
              width: 1.5,
            ),
          ),
        ),
      ),
    ],
  );

  void _submit() {
    final feedName = name.text.trim();
    final cost = _feedNumber(price.text);
    final cp = _feedNumber(protein.text);
    final water = _feedNumber(moisture.text);
    final ca = _feedNumber(calcium.text);
    final p = _feedNumber(phosphorus.text);
    if (feedName.isEmpty ||
        cost == null ||
        cost <= 0 ||
        cost > 2000 ||
        cp == null ||
        cp < 0 ||
        cp > 70 ||
        water == null ||
        water < 0 ||
        water > 40) {
      _farmToast(
        context,
        copy(
          'নাম, দাম, প্রোটিন ও আর্দ্রতা ঠিক করে দিন।',
          'Fill in the name, price, protein and moisture.',
        ),
      );
      return;
    }
    if ((ca != null && (ca < 0 || ca > 20)) ||
        (p != null && (p < 0 || p > 20))) {
      _farmToast(
        context,
        copy(
          'ক্যালসিয়াম বা ফসফরাস ঠিক নেই।',
          'Calcium or phosphorus is not right.',
        ),
      );
      return;
    }
    // `dmPercent` is the only client-side conversion here: the bag prints
    // moisture, the engine wants dry matter (100 - moisture).
    Navigator.of(context).pop({
      'code': 'CUSTOM_${DateTime.now().microsecondsSinceEpoch}',
      'nameBn': feedName,
      'kind': company ? 'COMMERCIAL' : 'OTHER',
      'dmPercent': 100 - water,
      'cpPercent': cp,
      'caPercent': ?ca,
      'pPercent': ?p,
      'priceTkPerKg': cost,
    });
  }
}
