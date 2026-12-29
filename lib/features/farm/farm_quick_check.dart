part of '../../main.dart';

// The checker's other half: a ration for an animal the farm does not keep — a
// neighbour's cow, one being bought, or one whose details are simply being
// tried out. Nothing is stored about the animal: its weight, purpose and age go
// with the request, the feeds come from the whole catalogue, and
// `POST /feed/quick-check` does the same arithmetic as `/feed/analyze`.

/// The purposes `/feed/analyze` accepts, in the order the checker asks them.
const _farmQuickPurposes = [
  'DAIRY',
  'DRY_OPEN',
  'DRY_PREGNANT',
  'HEIFER',
  'CALF',
  'GROWING',
  'FATTENING',
];

String _farmPurposeLabel(String purpose, FarmCopy copy) => switch (purpose) {
  'DAIRY' => copy('দুধের গাই', 'Milking cow'),
  'DRY_OPEN' => copy('দুধ বন্ধ', 'Dried off'),
  'DRY_PREGNANT' => copy('বাচ্চা হবে', 'Calf due'),
  'HEIFER' => copy('বকনা', 'Heifer'),
  'CALF' => copy('বাছুর', 'Calf'),
  'GROWING' => copy('বাড়ন্ত এঁড়ে', 'Growing bull'),
  'FATTENING' => copy('মোটাতাজা', 'Fattening'),
  _ => purpose,
};

String _farmPurposeDesc(String purpose, FarmCopy copy) => switch (purpose) {
  'DAIRY' => copy('প্রতিদিন দুধ দেয়', 'Gives milk every day'),
  'DRY_OPEN' => copy('দুধ বন্ধ, বাচ্চা হয়নি', 'No milk, not pregnant'),
  'DRY_PREGNANT' => copy('দুধ বন্ধ, বাচ্চা আসছে', 'No milk, in calf'),
  'HEIFER' => copy('বাচ্চা দেয়নি', 'No calf yet'),
  'CALF' => copy('৩ মাসের মধ্যে', 'Under 3 months'),
  'GROWING' => copy('বড় হচ্ছে, মোটাতাজা নয়', 'Growing, not fattening'),
  'FATTENING' => copy('মাংস বা কোরবানির', 'Meat or Qurbani'),
  _ => '',
};

/// How the checker says an animal that is not on the farm: only what was typed.
Map<String, dynamic> _farmQuickDisplay(
  String name,
  String purpose,
  String breed,
  String sex,
  double weightKg,
  int? ageMonths,
  FarmCopy copy,
) => {
  'name': name.trim().isEmpty
      ? copy('বাইরের প্রাণী', 'Outside animal')
      : name.trim(),
  'sex': sex,
  'stage': switch (purpose) {
    'DAIRY' => 'DAIRY_MILKING',
    'DRY_OPEN' => 'DRY',
    'DRY_PREGNANT' => 'CLOSE_UP',
    _ => purpose,
  },
  'breedBn': breed == 'EXOTIC'
      ? copy('বিদেশি জাত', 'Exotic')
      : copy('ক্রসব্রিড', 'Crossbred'),
  'weightKg': weightKg,
  'ageMonths': ?ageMonths,
};

class FarmQuickCheckPage extends StatefulWidget {
  const FarmQuickCheckPage({required this.scope, super.key});
  final FarmScope scope;

  @override
  State<FarmQuickCheckPage> createState() => _FarmQuickCheckPageState();
}

class _FarmQuickCheckPageState extends State<FarmQuickCheckPage> {
  final name = TextEditingController();
  final age = TextEditingController();
  final weight = TextEditingController();
  final milk = TextEditingController();
  final fat = TextEditingController();
  String purpose = 'DAIRY';
  String breed = 'CROSSBRED';
  String sex = 'FEMALE';
  bool loading = true;
  String? error;
  bool busy = false;
  bool grams = false;

  /// True while the list on screen is the copy kept on the phone.
  bool stale = false;
  String query = '';
  List<Map<String, dynamic>> catalogue = const [];
  final Map<String, double> amounts = {};

  FarmScope get scope => widget.scope;
  FarmCopy get copy => scope.copy;

  @override
  void initState() {
    super.initState();
    // The check button follows the weight box, so typing a weight has to redraw it.
    weight.addListener(_refresh);
    _load();
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    weight.removeListener(_refresh);
    name.dispose();
    age.dispose();
    weight.dispose();
    milk.dispose();
    fat.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      // The phone's own copy answers first; the network refreshes it after.
      final cached = await FarmFeedCache.read();
      if (!mounted) return;
      if (cached.isNotEmpty) {
        setState(() {
          catalogue = cached;
          stale = true;
          loading = false;
        });
      }
      final (items, fromCache) = await scope.api.feedCatalogue();
      if (!mounted) return;
      setState(() {
        catalogue = items;
        stale = fromCache;
        loading = false;
        error = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loading = false;
        if (catalogue.isEmpty) error = _farmLoadFail(e, copy);
      });
    }
  }

  /// Name or code, in either language — what the search box filters on.
  bool _matches(Map<String, dynamic> raw) {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return true;
    final local = raw['localNamesBn'];
    final names = [
      FarmJson.text(raw['nameBn']),
      FarmJson.text(raw['nameEn']),
      FarmJson.text(raw['code']),
      if (local is List) ...local.map((v) => '$v'),
    ];
    return names.join(' ').toLowerCase().contains(needle);
  }

  List<Map<String, dynamic>> get _shown => [
    for (final raw in catalogue)
      if (_matches(raw)) raw,
  ];

  /// Roughages first, the rest as concentrate — the same split the farm's own
  /// checker uses, taken from the server's own ingredient class.
  List<Map<String, dynamic>> get _roughage => [
    for (final raw in _shown)
      if (_farmRoughageGroups.contains(FarmJson.text(raw['group']))) raw,
  ];

  List<Map<String, dynamic>> get _concentrate => [
    for (final raw in _shown)
      if (!_roughage.contains(raw)) raw,
  ];

  double get _totalKg => amounts.values.fold(0, (sum, kg) => sum + kg);

  double? get _weightKg => _feedNumber(weight.text);

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: PdColors.bg,
    body: Column(
      children: [
        PdHeader(
          title: copy('বাইরের প্রাণী চেক', 'Check an outside animal'),
          subtitle: copy(
            'খামারে না থাকা প্রাণীর রেশন',
            'A ration for an animal not on the farm',
          ),
          onBack: () => Navigator.of(context).pop(),
        ),
        Expanded(
          child: loading
              ? const PdLoading()
              : error != null
              ? PdError(message: error!, onRetry: _load)
              : _body(),
        ),
        PdStickyFooter(
          top: Row(
            children: [
              Expanded(
                child: Text(
                  copy(
                    '${copy.digits('${amounts.length}')}টি খাবার',
                    '${amounts.length} feeds',
                  ),
                  style: const TextStyle(fontSize: 14, color: PdColors.muted),
                ),
              ),
              Text(
                pdAmount(_totalKg, bengali: copy.bengali),
                style: const TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: PdColors.ink,
                ),
              ),
            ],
          ),
          child: PdButton(
            label: copy('মিলিয়ে দেখুন', 'Check it'),
            icon: Icons.fact_check_rounded,
            busy: busy,
            onPressed: busy || amounts.isEmpty || _weightKg == null
                ? null
                : _analyze,
          ),
        ),
      ],
    ),
  );

  Widget _body() => PdBody(
    children: [
      PdCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const PdIconTile(
              icon: Icons.travel_explore_rounded,
              tone: PdTone.info,
            ),
            const SizedBox(height: 8),
            Text(
              copy('যেকোনো গরুর রেশন মিলিয়ে দেখুন', 'Check any cattle ration'),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 19,
                height: 27 / 19,
                fontWeight: FontWeight.w700,
                color: PdColors.ink,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              copy(
                'খামারে প্রাণীটি না থাকলেও ওজন, উদ্দেশ্য ও বয়স লিখে দিলেই সিস্টেমের সব খাবার দিয়ে তার রেশন মেলা যাবে।',
                'The animal does not have to be on your farm. Give its weight, purpose and age, then pick from every feed in the system.',
              ),
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 14,
                height: 21 / 14,
                color: PdColors.muted,
              ),
            ),
          ],
        ),
      ),
      PdSectionTitle(copy('প্রাণীর তথ্য', 'The animal')),
      PdCard(
        flush: true,
        child: Column(
          children: [
            _QuickField(
              label: copy('নাম (ইচ্ছা হলে)', 'Name (optional)'),
              controller: name,
              hint: copy('যেমন: লাল গরু', 'e.g. the red cow'),
            ),
            PdLineRow(
              leading: const PdIconTile(
                icon: Icons.flag_rounded,
                tone: PdTone.warn,
                size: 36,
              ),
              label: copy('প্রাণীর উদ্দেশ্য', 'Purpose'),
              note: _farmPurposeDesc(purpose, copy),
              value: _farmPurposeLabel(purpose, copy),
              onTap: _pickPurpose,
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    copy('জাত', 'Breed'),
                    style: const TextStyle(
                      fontSize: 13.5,
                      height: 20 / 13.5,
                      fontWeight: FontWeight.w600,
                      color: PdColors.softInk,
                    ),
                  ),
                  const SizedBox(height: 8),
                  PdSegmented(
                    values: [
                      copy('ক্রসব্রিড', 'Crossbred'),
                      copy('বিদেশি', 'Exotic'),
                    ],
                    index: breed == 'EXOTIC' ? 1 : 0,
                    onChanged: (i) =>
                        setState(() => breed = i == 0 ? 'CROSSBRED' : 'EXOTIC'),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 0),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    copy('লিঙ্গ', 'Sex'),
                    style: const TextStyle(
                      fontSize: 13.5,
                      height: 20 / 13.5,
                      fontWeight: FontWeight.w600,
                      color: PdColors.softInk,
                    ),
                  ),
                  const SizedBox(height: 8),
                  PdSegmented(
                    values: [copy('গাই', 'Female'), copy('ষাঁড়', 'Male')],
                    index: sex == 'MALE' ? 1 : 0,
                    onChanged: (i) =>
                        setState(() => sex = i == 0 ? 'FEMALE' : 'MALE'),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
              child: Column(
                children: [
                  _QuickField(
                    label: copy('ওজন', 'Weight'),
                    controller: weight,
                    unit: copy('কেজি', 'kg'),
                    hint: '250',
                    number: true,
                  ),
                  const SizedBox(height: 12),
                  _QuickField(
                    label: copy('বয়স (ইচ্ছা হলে)', 'Age (optional)'),
                    controller: age,
                    unit: copy('মাস', 'months'),
                    hint: '36',
                    number: true,
                  ),
                  if (purpose == 'DAIRY') ...[
                    const SizedBox(height: 12),
                    _QuickField(
                      label: copy(
                        'দিনে দুধ (ইচ্ছা হলে)',
                        'Milk a day (optional)',
                      ),
                      controller: milk,
                      unit: copy('কেজি', 'kg'),
                      hint: '10',
                      number: true,
                    ),
                    const SizedBox(height: 12),
                    _QuickField(
                      label: copy(
                        'দুধের ফ্যাট % (ইচ্ছা হলে)',
                        'Milk fat % (optional)',
                      ),
                      controller: fat,
                      hint: '4.5',
                      number: true,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
      PdSectionTitle(copy('সারা দিনে কী দেন', 'What it gets in a day')),
      PdSearchField(
        hint: copy('খাবার খুঁজুন — নাম বা কোড', 'Find a feed — name or code'),
        onChanged: (value) => setState(() => query = value),
      ),
      if (stale)
        PdNotice(
          title: copy('ফোনে রাখা তালিকা', 'The list on your phone'),
          body: copy(
            'ইন্টারনেট নেই, তাই খাবারের তালিকা ফোনে রাখা কপি থেকে দেখানো হচ্ছে। হিসাব একই হবে।',
            'No connection, so the feeds come from the copy kept on this phone. The arithmetic is the same.',
          ),
          tone: PdTone.info,
          icon: Icons.cloud_off_rounded,
        ),
      PdSegmented(
        values: [copy('কেজি', 'Kilos'), copy('গ্রাম', 'Grams')],
        index: grams ? 1 : 0,
        onChanged: (i) => setState(() => grams = i == 1),
      ),
      if (catalogue.isEmpty)
        PdEmpty(
          title: copy('খাবারের তালিকা নেই', 'No feeds yet'),
          body: copy(
            'সিস্টেমের খাবার এখন পাওয়া যাচ্ছে না।',
            'The feed catalogue is empty right now.',
          ),
          icon: Icons.inventory_2_rounded,
          actionLabel: copy('আবার চেষ্টা করুন', 'Try again'),
          onAction: _load,
        )
      else ...[
        PdSectionTitle(
          copy(
            'সব খাবার (${copy.digits('${_shown.length}')}/${copy.digits('${catalogue.length}')})',
            'Every feed (${_shown.length}/${catalogue.length})',
          ),
        ),
        if (_shown.isEmpty)
          PdEmpty(
            title: copy('এই নামে খাবার নেই', 'No feed by that name'),
            body: copy(
              'অন্য নাম বা কোড দিয়ে খুঁজুন।',
              'Try another name or the feed code.',
            ),
            icon: Icons.search_off_rounded,
          ),
        if (_roughage.isNotEmpty) ...[
          PdSectionTitle(copy('ঘাস ও খড়', 'Grass & straw')),
          PdCard(
            flush: true,
            child: Column(
              children: [
                for (final raw in _roughage)
                  _FarmAmountRow(
                    copy: copy,
                    raw: raw,
                    detail: _quickNutrition(raw, copy),
                    kg: amounts[FarmJson.text(raw['code'])] ?? 0,
                    grams: grams,
                    onChanged: (kg) => _set(raw, kg),
                    onTyped: () => _type(raw),
                  ),
              ],
            ),
          ),
        ],
        if (_concentrate.isNotEmpty) ...[
          PdSectionTitle(copy('দানাদার ও অন্যান্য', 'Concentrates & others')),
          PdCard(
            flush: true,
            child: Column(
              children: [
                for (final raw in _concentrate)
                  _FarmAmountRow(
                    copy: copy,
                    raw: raw,
                    detail: _quickNutrition(raw, copy),
                    kg: amounts[FarmJson.text(raw['code'])] ?? 0,
                    grams: grams,
                    onChanged: (kg) => _set(raw, kg),
                    onTyped: () => _type(raw),
                  ),
              ],
            ),
          ),
        ],
      ],
      _FarmNoDiagnosisNotice(copy: copy),
    ],
  );

  Future<void> _pickPurpose() async {
    final picked = await showDialog<String>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: Text(copy('প্রাণীর উদ্দেশ্য?', 'What is the animal for?')),
        children: [
          for (final value in _farmQuickPurposes)
            SimpleDialogOption(
              onPressed: () => Navigator.of(dialog).pop(value),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(_farmPurposeLabel(value, copy)),
                  Text(
                    _farmPurposeDesc(value, copy),
                    style: const TextStyle(fontSize: 13, color: PdColors.muted),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      purpose = picked;
      if (picked != 'DAIRY') {
        milk.clear();
        fat.clear();
      }
      if (const {
        'DAIRY',
        'DRY_OPEN',
        'DRY_PREGNANT',
        'HEIFER',
      }.contains(picked)) {
        sex = 'FEMALE';
      }
    });
  }

  void _set(Map<String, dynamic> raw, double kg) {
    final code = FarmJson.text(raw['code']);
    setState(() {
      if (kg <= 0) {
        amounts.remove(code);
      } else {
        amounts[code] = (kg * 100).round() / 100;
      }
    });
  }

  Future<void> _type(Map<String, dynamic> raw) async {
    final code = FarmJson.text(raw['code']);
    final typed = await showDialog<double>(
      context: context,
      builder: (dialog) => _FarmNumberDialog(
        title: FarmJson.text(raw['nameBn'], code),
        initial: amounts[code] ?? 0,
        grams: grams,
        copy: copy,
      ),
    );
    if (typed == null || !mounted) return;
    _set(raw, typed);
  }

  Map<String, dynamic>? get _animalBody {
    final kg = _weightKg;
    if (kg == null || kg <= 0 || kg > 2000) return null;
    final months = int.tryParse(age.text.trim());
    final milkKg = double.tryParse(milk.text.trim());
    final fatPct = double.tryParse(fat.text.trim());
    return {
      'purpose': purpose,
      'breedGroup': breed,
      'bodyWeightKg': kg,
      if (months != null && months >= 0 && months <= 300) 'ageMonths': months,
      if (purpose == 'DAIRY' && milkKg != null && milkKg > 0)
        'milkKgPerDay': milkKg,
      if (purpose == 'DAIRY' && fatPct != null && fatPct > 0 && fatPct < 12)
        'milkFatPercent': fatPct,
    };
  }

  Future<void> _analyze() async {
    final animal = _animalBody;
    if (animal == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            copy(
              'ওজন ঠিক করে লিখুন (১–২০০০ কেজি)।',
              'Write a weight between 1 and 2000 kg.',
            ),
          ),
        ),
      );
      return;
    }
    setState(() => busy = true);
    try {
      final data = await scope.api.route('POST', '/feed/quick-check', {
        'animal': animal,
        'amounts': [
          for (final entry in amounts.entries)
            {'code': entry.key, 'asFedKgPerDay': entry.value},
        ],
        'includeSuggestions': true,
        'suggestFrom': 'LIBRARY',
      });
      if (!mounted) return;
      setState(() => busy = false);
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => _FarmCheckResultPage(
            scope: scope,
            animal: _farmQuickDisplay(
              name.text,
              purpose,
              breed,
              sex,
              animal['bodyWeightKg'] as double,
              animal['ageMonths'] as int?,
              copy,
            ),
            result: data,
            amounts: Map<String, double>.from(amounts),
            purpose: purpose,
            quick: true,
            quickAnimal: animal,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _farmErrorText(
              e,
              copy,
              'মিলিয়ে দেখা যায়নি। ইন্টারনেট দেখে আবার চেষ্টা করুন।',
              'The check could not be made. Check the connection and try again.',
            ),
          ),
        ),
      );
    }
  }
}

/// One decimal for whole numbers and above, two below — so 15.8 stays 15.8 and
/// 0.14 keeps both of its digits.
String _quickValue(double n, FarmCopy copy) => copy.digits(
  n == n.roundToDouble()
      ? n.toStringAsFixed(0)
      : n.abs() >= 1
      ? n.toStringAsFixed(1)
      : n.toStringAsFixed(2),
);

/// The catalogue's own numbers for one feed: dry matter, protein, energy,
/// fibre and the two minerals. Only what the server sent, never a guess.
String _quickNutrition(Map<String, dynamic> raw, FarmCopy copy) {
  String pct(String label, Object? value) {
    final n = FarmJson.number(value);
    return n == null ? '' : '$label ${_quickValue(n, copy)}%';
  }

  final parts = [
    pct(copy('শুকনো', 'DM'), raw['dmPercent']),
    pct(copy('প্রোটিন', 'Protein'), raw['cpPercent']),
    pct('TDN', raw['tdnPercent']),
    pct(copy('আঁশ', 'NDF'), raw['ndfPercent']),
    pct(copy('ক্যালসিয়াম', 'Ca'), raw['caPercent']),
    pct(copy('ফসফরাস', 'P'), raw['pPercent']),
  ].where((s) => s.isNotEmpty).toList();
  final me = FarmJson.number(raw['meValueMjPerKg']);
  if (me != null) parts.add('${_quickValue(me, copy)} MJ/kg');
  final price = FarmJson.number(raw['mainPriceBdtPerKg']);
  if (price != null)
    parts.add('৳${_quickValue(price, copy)}/${copy('কেজি', 'kg')}');
  if (raw['verified'] == false) parts.add(copy('যাচাই বাকি', 'not graded yet'));
  return parts.join(' · ');
}

/// A labelled box, in the same shape the feed library uses for its own fields.
class _QuickField extends StatelessWidget {
  const _QuickField({
    required this.label,
    required this.controller,
    this.unit,
    this.hint,
    this.number = false,
  });
  final String label;
  final TextEditingController controller;
  final String? unit;
  final String? hint;
  final bool number;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: const TextStyle(
          fontSize: 13.5,
          height: 20 / 13.5,
          fontWeight: FontWeight.w600,
          color: PdColors.softInk,
        ),
      ),
      const SizedBox(height: 6),
      TextField(
        controller: controller,
        keyboardType: number
            ? const TextInputType.numberWithOptions(decimal: true)
            : TextInputType.text,
        decoration: InputDecoration(
          hintText: hint,
          suffixText: unit,
          isDense: true,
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
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: PdColors.primary, width: 1.5),
          ),
        ),
      ),
    ],
  );
}
