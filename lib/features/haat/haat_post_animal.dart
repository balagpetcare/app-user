part of '../../main.dart';

/// What the two steps of an animal ad share.
class HaatPostDraft {
  HaatPostDraft({required this.category});
  Map<String, dynamic> category;
  Map<String, dynamic>? animal;
  List<String> photoAssetIds = [];
  String title = '';
  String description = '';
  bool shareHealth = false;
  bool medicineGivenRecently = false;
  DateTime? meatWithdrawalUntil;
  DateTime? milkWithdrawalUntil;
  double? price;
  bool negotiable = true;
  String? areaId;
  String? areaLabel;
  int ttlDays = 30;
  _HaatSender? sender;

  void fill(HaatCopy copy, Map<String, dynamic> row) {
    title = _haatText(row['title']);
    description = _haatText(row['description']);
    shareHealth = row['shareHealth'] == true;
    medicineGivenRecently = row['medicineGivenRecently'] == true;
    meatWithdrawalUntil = _haatDay(row['withdrawalMeatUntil']);
    milkWithdrawalUntil = _haatDay(row['withdrawalMilkUntil']);
    price = _haatNum(row['priceBdt']);
    negotiable = row['negotiable'] == true;
    final area = _haatText(row['areaId']);
    if (area.isNotEmpty) {
      areaId = area;
      areaLabel = _haatArea(copy, row['area']);
    }
    photoAssetIds = [
      for (final p in _haatMaps(row['photos'])) _haatText(p['assetId']),
    ];
  }
}

const _haatWeightDays = 30;

/// A confirmed weight: an owner's rough estimate does not count, the same as on the server.
({double kg, int daysAgo})? _haatWeight(Map<String, dynamic> animal) {
  final m = _haatMap(animal['latestMeasurement']);
  final kg = _haatNum(m['weightKg']);
  final day = _haatDay(m['measuredAt']);
  if (kg == null || kg <= 0 || day == null) return null;
  if (_haatText(m['source']) == 'ESTIMATE') return null;
  return (kg: kg, daysAgo: math.max(0, _haatToday().difference(day).inDays));
}

String _haatSpecies(Map<String, dynamic> animal) =>
    _haatText(_haatMap(animal['species'])['code']).toUpperCase();

/// "শাহিওয়াল গরু"
String _haatKindOf(HaatCopy copy, Map<String, dynamic> animal) => [
  _haatLabel(copy, animal['breed']),
  _haatLabel(copy, animal['species']),
].where((s) => s.isNotEmpty).join(' ');

class HaatPostAnimalPage extends StatefulWidget {
  const HaatPostAnimalPage({
    required this.scope,
    required this.category,
    required this.draft,
    this.editing,
    this.categories,
    super.key,
  });
  final HaatScope scope;
  final Map<String, dynamic> category;
  final HaatPostDraft draft;
  final Map<String, dynamic>? editing;

  /// Open categories, so a goat goes under goats whichever card was tapped.
  final List<Map<String, dynamic>>? categories;

  @override
  State<HaatPostAnimalPage> createState() => _HaatPostAnimalPageState();
}

class _HaatPostAnimalPageState extends State<HaatPostAnimalPage> {
  static const _statusLine = 'দুধ বা গাভিন অবস্থা: ';
  static const _statusLineEn = 'Milk or pregnancy: ';

  HaatCopy get copy => widget.scope.copy;
  HaatPostDraft get draft => widget.draft;
  List<Map<String, dynamic>> animals = const [];
  List<Map<String, dynamic>> categories = const [];
  bool loading = true;
  bool showAll = false;
  Object? failure;
  final title = TextEditingController();
  final milk = TextEditingController();
  final note = TextEditingController();

  /// The title this page wrote itself; replaced on a new choice, unlike one the seller typed.
  String autoTitle = '';

  @override
  void initState() {
    super.initState();
    final editing = widget.editing;
    if (editing != null) draft.fill(copy, editing);
    draft.sender ??= _HaatSender(widget.scope, editing);
    title.text = draft.title;
    final lines = draft.description.split('\n');
    for (final prefix in const [_statusLine, _statusLineEn]) {
      if (lines.first.startsWith(prefix)) {
        milk.text = lines.removeAt(0).substring(prefix.length);
        break;
      }
    }
    note.text = lines.join('\n');
    _load();
  }

  @override
  void dispose() {
    title.dispose();
    milk.dispose();
    note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      failure = null;
    });
    try {
      final api = widget.scope.api;
      final data = await api.registryGet('/animals');
      final open =
          widget.categories ??
          _haatMaps((await api.haatRequest('GET', '/categories'))['items']);
      if (!mounted) return;
      final wanted = _haatText(
        draft.animal?['id'] ?? widget.editing?['animalId'],
      );
      setState(() {
        categories = open;
        animals = [
          for (final row in _haatMaps(data['animals']))
            if (_category(row) != null &&
                const ['', 'ACTIVE'].contains(_haatText(row['status'])))
              row,
        ];
        loading = false;
        draft.animal = null;
        for (final row in animals) {
          if (wanted.isNotEmpty && _haatText(row['id']) == wanted) {
            draft.animal = row;
            draft.category = _category(row) ?? draft.category;
          }
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        loading = false;
        failure = error;
      });
    }
  }

  /// Null when this species is not sold in the Haat, or its category is closed.
  Map<String, dynamic>? _category(Map<String, dynamic> animal) {
    final code = switch (_haatSpecies(animal)) {
      'COW' || 'BUFFALO' || 'CATTLE' => 'CATTLE',
      'GOAT' || 'SHEEP' => 'GOAT',
      _ => '',
    };
    for (final row in categories) {
      if (_haatText(row['code']) == code && row['enabled'] != false) return row;
    }
    return _haatText(widget.category['code']) == code ? widget.category : null;
  }

  Future<void> _choose(Map<String, dynamic> row) async {
    final weight = _haatWeight(row);
    if (weight == null || weight.daysAgo > _haatWeightDays) {
      final saved = await showDialog<bool>(
        context: context,
        builder: (_) => _HaatWeightDialog(
          scope: widget.scope,
          animalId: _haatText(row['id']),
          name: _name(row),
        ),
      );
      if (saved != true || !mounted) return;
      draft.animal = row;
      await _load();
      if (!mounted) return;
    }
    setState(() {
      draft.animal = animals.firstWhere(
        (a) => a['id'] == row['id'],
        orElse: () => row,
      );
      draft.category = _category(row) ?? draft.category;
      if (title.text.trim().isEmpty || title.text == autoTitle) {
        autoTitle = _haatKindOf(copy, row);
        title.text = autoTitle;
      }
      if (_haatText(row['sex']) == 'MALE') {
        milk.clear();
        draft.milkWithdrawalUntil = null;
      }
    });
  }

  Future<void> _addAnimal() async {
    await widget.scope.onAddAnimal?.call('');
  }

  String _name(Map<String, dynamic> row) {
    final name = _haatText(row['name']).trim();
    final own = name.isNotEmpty ? name : _haatText(row['tagNumber']).trim();
    final kind = _haatKindOf(copy, row);
    return [if (own.isNotEmpty) own, if (kind.isNotEmpty) kind].join(' · ');
  }

  Future<void> _date({required bool meat}) async {
    final today = _haatToday();
    final current = meat
        ? draft.meatWithdrawalUntil
        : draft.milkWithdrawalUntil;
    final picked = await showDatePicker(
      context: context,
      firstDate: today,
      lastDate: today.add(const Duration(days: 365)),
      initialDate: current == null || current.isBefore(today) ? today : current,
    );
    if (picked == null || !mounted) return;
    setState(() {
      if (meat) {
        draft.meatWithdrawalUntil = picked;
      } else {
        draft.milkWithdrawalUntil = picked;
      }
    });
  }

  void _next() {
    final animal = draft.animal;
    final problem = animal == null
        ? copy.tr('আগে একটি প্রাণী বেছে নিন', 'Choose an animal first')
        : title.text.trim().isEmpty
        ? copy.tr('বিজ্ঞাপনের শিরোনাম দিন', 'Add a title')
        : draft.medicineGivenRecently && draft.meatWithdrawalUntil == null
        ? copy.tr(
            'কত তারিখ পর্যন্ত মাংস খাওয়া যাবে না, তা দিন',
            'Give the date until which meat must not be eaten',
          )
        : null;
    if (problem != null) return _haatSnack(context, problem);
    final status = milk.text.trim();
    draft
      ..title = title.text.trim()
      ..description = [
        if (status.isNotEmpty) '${copy.tr(_statusLine, _statusLineEn)}$status',
        if (note.text.trim().isNotEmpty) note.text.trim(),
      ].join('\n');
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => HaatPostPricePage(
          scope: widget.scope,
          draft: draft,
          editing: widget.editing,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: HaatColors.bg(context),
    appBar: HaatHeaderBar(
      title: copy.tr('ধাপ ১/২: প্রাণী বাছুন', 'Step 1/2: Choose the animal'),
      copy: copy,
    ),
    bottomNavigationBar: HaatBottomBar(
      children: [
        HaatButton(
          label: copy.tr('পরের ধাপ: দাম', 'Next: price'),
          onPressed: loading ? null : _next,
        ),
      ],
    ),
    body: ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        ..._animalCards(context),
        const SizedBox(height: 4),
        Text(
          copy.tr('ছবি', 'Photos'),
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w700,
            color: HaatColors.ink(context),
          ),
        ),
        const SizedBox(height: 8),
        HaatPhotoPicker(
          scope: widget.scope,
          ids: draft.photoAssetIds,
          hints: [
            copy.tr('সামনে', 'Front'),
            copy.tr('পেছনে', 'Back'),
            copy.tr('বাঁ', 'Left'),
            copy.tr('ডান', 'Right'),
          ],
          onChanged: (ids) => setState(() => draft.photoAssetIds = ids),
        ),
        const SizedBox(height: 12),
        HaatField(
          label: copy.tr('বিজ্ঞাপনের শিরোনাম', 'Listing title'),
          controller: title,
          maxLength: 180,
          hint: copy.tr(
            'যেমন: শাহিওয়াল ক্রস ষাঁড়',
            'e.g. Sahiwal cross bull',
          ),
        ),
        const SizedBox(height: 10),
        if (_haatText(draft.animal?['sex']) != 'MALE') ...[
          HaatField(
            label: copy.tr(
              'দুধ বা গাভিন অবস্থা (থাকলে)',
              'Milk or pregnancy (if any)',
            ),
            controller: milk,
            maxLength: 120,
            hint: copy.tr('যেমন: দিনে ১০ লিটার দুধ', 'e.g. 10 litres a day'),
          ),
          const SizedBox(height: 10),
        ],
        HaatField(
          label: copy.tr('ক্রেতার জন্য দু-এক কথা', 'A few words for buyers'),
          controller: note,
          maxLines: 4,
          maxLength: 2500,
          hint: copy.tr(
            'যেমন: সুস্থ, খড় ও দানাদার খায়',
            'e.g. Healthy, eats straw and feed',
          ),
          caption: copy.tr(
            'ফোন নম্বর লিখবেন না',
            'Do not write a phone number',
          ),
        ),
        const SizedBox(height: 12),
        HaatSwitch(
          label: copy.tr('স্বাস্থ্য রেকর্ড দেখাব', 'Show health record'),
          caption: copy.tr(
            'ক্রেতা টিকার সংখ্যা ও শেষ কৃমিনাশকের তারিখ দেখবেন',
            'Buyers see the vaccine count and last deworming',
          ),
          value: draft.shareHealth,
          onChanged: (v) => setState(() => draft.shareHealth = v),
        ),
        const SizedBox(height: 8),
        HaatSwitch(
          label: copy.tr(
            'সম্প্রতি ওষুধ দেওয়া হয়েছে',
            'Medicine was given recently',
          ),
          caption: copy.tr(
            'মাংস ও দুধের নিরাপত্তার জন্য ক্রেতাকে জানানো হবে',
            'Buyers are told, to keep meat and milk safe',
          ),
          value: draft.medicineGivenRecently,
          onChanged: (v) => setState(() => draft.medicineGivenRecently = v),
        ),
        if (draft.medicineGivenRecently) ...[
          const SizedBox(height: 10),
          HaatField(
            label: copy.tr(
              'কত তারিখ পর্যন্ত মাংস খাওয়া যাবে না',
              'Meat must not be eaten until',
            ),
            value: _dateText(draft.meatWithdrawalUntil),
            hint: copy.tr('তারিখ বেছে নিন', 'Choose a date'),
            caption: copy.tr(
              'ওষুধের গায়ে লেখা থাকে, অথবা ডাক্তারের কাছে জেনে নিন',
              'It is on the medicine label, or ask the vet',
            ),
            onTap: () => _date(meat: true),
          ),
          if (_haatText(draft.animal?['sex']) != 'MALE') ...[
            const SizedBox(height: 10),
            HaatField(
              label: copy.tr(
                'কত তারিখ পর্যন্ত দুধ খাওয়া যাবে না',
                'Milk must not be used until',
              ),
              value: _dateText(draft.milkWithdrawalUntil),
              hint: copy.tr(
                'দুধ দিলে তারিখ বেছে নিন',
                'Choose a date if milking',
              ),
              onTap: () => _date(meat: false),
            ),
          ],
        ],
      ],
    ),
  );

  String _dateText(DateTime? day) =>
      day == null ? '' : copy.date(_haatIsoDay(day));

  List<Widget> _animalCards(BuildContext context) {
    if (loading) return const [HaatLoading()];
    final error = failure;
    if (error != null)
      return [HaatError(onRetry: _load, copy: copy, error: error)];
    final chosen = _haatText(draft.animal?['id']);
    final ordered = [
      for (final a in animals)
        if (_haatText(a['id']) == chosen) a,
      for (final a in animals)
        if (_haatText(a['id']) != chosen) a,
    ];
    const few = 4;
    final shown = showAll ? ordered : ordered.take(few).toList();
    return [
      if (animals.isEmpty)
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(
            copy.tr(
              'বিক্রির মতো কোনো নিবন্ধিত গরু, মহিষ, ছাগল বা ভেড়া নেই। আগে প্রাণী যোগ করুন।',
              'You have no registered cattle, buffalo, goat or sheep to sell. Add an animal first.',
            ),
            style: TextStyle(fontSize: 14, color: HaatColors.muted(context)),
          ),
        ),
      for (final row in shown)
        _animalCard(context, row, _haatText(row['id']) == chosen),
      if (ordered.length > shown.length)
        Center(
          child: HaatLink(
            label: copy.tr(
              'আরও ${copy.digits(ordered.length - shown.length)}টি প্রাণী দেখুন',
              'Show ${ordered.length - shown.length} more',
            ),
            color: HaatColors.green(context),
            onPressed: () => setState(() => showAll = true),
          ),
        ),
      if (widget.scope.onAddAnimal != null) ...[
        _card(
          context,
          title: copy.tr('নতুন প্রাণী যোগ করুন', 'Add a new animal'),
          subtitle: copy.tr(
            'নিবন্ধন করে ফিরে আসুন',
            'Register it, then come back',
          ),
          onTap: _addAnimal,
        ),
        Align(
          alignment: Alignment.centerRight,
          child: HaatLink(
            label: copy.tr('তালিকা আবার আনুন', 'Refresh the list'),
            onPressed: _load,
          ),
        ),
      ],
    ];
  }

  Widget _animalCard(
    BuildContext context,
    Map<String, dynamic> row,
    bool selected,
  ) {
    final weight = _haatWeight(row);
    final stale = weight == null || weight.daysAgo > _haatWeightDays;
    final months = _haatNum(row['ageMonths'])?.toInt();
    return _card(
      context,
      title: _name(row),
      subtitle: weight == null
          ? copy.tr('ওজন মাপা নেই', 'Not weighed yet')
          : stale
          ? copy.tr(
              'ওজন মাপা ${copy.digits(weight.daysAgo)} দিন আগে',
              'Weighed ${weight.daysAgo} days ago',
            )
          : [
              if (months != null && months > 0)
                copy.age((months * 365 / 12).ceil()),
              copy.tr(
                '${copy.digits(weight.kg.round())} কেজি',
                '${weight.kg.round()} kg',
              ),
            ].join(' · '),
      trailing: stale
          ? copy.tr('ওজন মাপুন', 'Weigh it')
          : selected
          ? copy.tr('বাছাই করা', 'Selected')
          : '',
      trailingColor: stale ? HaatColors.warn(context) : null,
      selected: selected && !stale,
      onTap: () => _choose(row),
    );
  }

  Widget _card(
    BuildContext context, {
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    String trailing = '',
    Color? trailingColor,
    bool selected = false,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 10),
    child: Material(
      color: selected
          ? HaatColors.greenSoft(context)
          : HaatColors.card(context),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: selected
              ? HaatColors.green(context)
              : HaatColors.line(context),
          width: selected ? 2 : 1,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: HaatColors.ink(context),
                      ),
                    ),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 13,
                        color: HaatColors.muted(context),
                      ),
                    ),
                  ],
                ),
              ),
              if (trailing.isNotEmpty) ...[
                const SizedBox(width: 8),
                Text(
                  trailing,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: trailingColor ?? HaatColors.ink(context),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}

/// Records a weight the farmer has really measured, through the same API as the farm pages.
class _HaatWeightDialog extends StatefulWidget {
  const _HaatWeightDialog({
    required this.scope,
    required this.animalId,
    required this.name,
  });
  final HaatScope scope;
  final String animalId;
  final String name;

  @override
  State<_HaatWeightDialog> createState() => _HaatWeightDialogState();
}

class _HaatWeightDialogState extends State<_HaatWeightDialog> {
  HaatCopy get copy => widget.scope.copy;
  final weight = TextEditingController();
  bool busy = false;

  /// Set when the server finds the change too large; the next press confirms it.
  bool confirmJump = false;
  String? error;

  @override
  void dispose() {
    weight.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    final kg = _haatParse(weight.text);
    if (kg == null || kg <= 0) {
      setState(() => error = copy.tr('সঠিক ওজন লিখুন', 'Enter a valid weight'));
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final api = widget.scope.api;
      if (confirmJump) {
        await api.confirmAnimalWeight(widget.animalId, kg);
      } else {
        await api.animalWeight(widget.animalId, knownKg: kg);
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      final jump = e is ApiException && e.code == 'WEIGHT_JUMP';
      setState(() {
        busy = false;
        confirmJump = jump;
        error = jump
            ? copy.tr(
                'আগের ওজনের চেয়ে অনেক আলাদা। ঠিক থাকলে আবার চাপুন।',
                'Very different from the last weight. Press again if it is right.',
              )
            : _haatErrorText(copy, e);
      });
    }
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    backgroundColor: HaatColors.bg(context),
    title: Text(copy.tr('ওজন মাপুন', 'Weigh the animal')),
    content: SingleChildScrollView(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            copy.tr(
              '${widget.name}: আজ মেপে পাওয়া ওজন লিখুন। আন্দাজে লিখবেন না।',
              '${widget.name}: enter the weight you measured today, not a guess.',
            ),
            style: TextStyle(fontSize: 14, color: HaatColors.muted(context)),
          ),
          const SizedBox(height: 12),
          HaatField(
            label: copy.tr('ওজন (কেজি)', 'Weight (kg)'),
            controller: weight,
            number: true,
            onChanged: (_) {
              if (confirmJump || error != null) {
                setState(() {
                  confirmJump = false;
                  error = null;
                });
              }
            },
          ),
          if (error != null) ...[
            const SizedBox(height: 8),
            Text(
              error!,
              style: TextStyle(fontSize: 13, color: HaatColors.warn(context)),
            ),
          ],
        ],
      ),
    ),
    actions: [
      TextButton(
        onPressed: busy ? null : () => Navigator.pop(context, false),
        child: Text(copy.tr('বাতিল', 'Cancel')),
      ),
      FilledButton(
        onPressed: busy ? null : _save,
        child: Text(
          confirmJump
              ? copy.tr('হ্যাঁ, ঠিক আছে', 'Yes, it is right')
              : copy.tr('সংরক্ষণ', 'Save'),
        ),
      ),
    ],
  );
}
