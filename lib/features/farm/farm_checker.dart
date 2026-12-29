part of '../../main.dart';

// The ration checker (design pages 27-32). It only compares what the farmer
// writes down with the animal's own requirement — `/feed/analyze` and
// `/feed/section-formula/check` do the maths; the app shows the result and the
// server's own wording. Nothing here diagnoses a disease.

/// The purpose `/feed/analyze` needs, from the animal's stage. The same mapping
/// the server uses for a stage; nothing is guessed when the stage is unknown.
String? _farmPurposeOfStage(String stage) => switch (stage) {
  'CALF' => 'CALF',
  'HEIFER' => 'HEIFER',
  'GROWING' => 'GROWING',
  'FATTENING' => 'FATTENING',
  'DAIRY_MILKING' => 'DAIRY',
  'DRY' => 'DRY_OPEN',
  'CLOSE_UP' => 'DRY_PREGNANT',
  _ => null,
};

String _farmStagePurposeLabel(String stage, FarmCopy copy) =>
    switch (_farmPurposeOfStage(stage)) {
      'CALF' => copy('বাছুর', 'Calf'),
      'HEIFER' => copy('বকনা', 'Heifer'),
      'GROWING' => copy('বাড়ন্ত এঁড়ে', 'Growing bull'),
      'FATTENING' => copy('মোটাতাজা', 'Fattening'),
      'DAIRY' => copy('দুধের গাই', 'Milking cow'),
      'DRY_OPEN' => copy('দুধ বন্ধ', 'Dried off'),
      'DRY_PREGNANT' => copy('বাচ্চা হবে', 'Calf due'),
      _ => copy('উদ্দেশ্য জানা নেই', 'Purpose unknown'),
    };

/// The server's own message when it sent one, else the app's wording. The
/// server writes Bengali with ASCII digits, so they are localised here.
String _farmErrorText(Object error, FarmCopy copy, String bn, String en) =>
    error is ApiException && error.message.trim().isNotEmpty
    ? pdDigits(error.message.trim(), bengali: copy.bengali)
    : copy(bn, en);

/// A nutrient's own reading: 0-100 along the bar, the standard's floor as a mark.
({double? value, double? mark}) _farmNutrientScale(
  double? achieved,
  double? min,
  double? max,
) {
  final scale = max ?? (min == null ? null : min * 1.5);
  if (scale == null || scale <= 0) return (value: null, mark: null);
  return (
    value: achieved == null
        ? null
        : (achieved / scale * 100).clamp(0, 100).toDouble(),
    mark: min == null ? null : (min / scale * 100).clamp(0, 100).toDouble(),
  );
}

/// `BELOW_MIN` = কম, `ABOVE_MAX` = বেশি, `UNKNOWN` = তথ্য নেই.
PdTone _farmCheckTone(String status) => switch (status) {
  'BELOW_MIN' || 'LOW' => PdTone.error,
  'ABOVE_MAX' || 'HIGH' => PdTone.warn,
  'UNKNOWN' || 'NOT_CHECKED' => PdTone.neutral,
  _ => PdTone.ok,
};

String _farmCheckStatusText(String status, FarmCopy copy) => switch (status) {
  'BELOW_MIN' || 'LOW' => copy('কম', 'Low'),
  'ABOVE_MAX' || 'HIGH' => copy('বেশি', 'High'),
  'UNKNOWN' || 'NOT_CHECKED' => copy('তথ্য নেই', 'No data'),
  _ => copy('ঠিক আছে', 'Fine'),
};

// ---------------------------------------------------------------- pages 27

/// The checker's first page: one animal or a whole group, plus the checks
/// already saved for this farm (`GET /feed/analyze`).
class FarmRationCheckerPage extends StatefulWidget {
  const FarmRationCheckerPage({required this.scope, this.animalId, super.key});
  final FarmScope scope;
  final String? animalId;

  @override
  State<FarmRationCheckerPage> createState() => _FarmRationCheckerPageState();
}

class _FarmRationCheckerPageState extends State<FarmRationCheckerPage> {
  bool loading = true;
  String? error;
  List<Map<String, dynamic>> animals = const [];
  List<Map<String, dynamic>> history = const [];
  bool herd = false;
  bool outside = false;
  String? picked;

  FarmScope get scope => widget.scope;
  FarmCopy get copy => scope.copy;

  /// No section means no per-animal route to ask, but the outside-animal half
  /// needs no farm: it only needs the feed catalogue.
  bool get _hasFarm => scope.farmId.isNotEmpty;

  @override
  void initState() {
    super.initState();
    picked = widget.animalId;
    outside = !_hasFarm;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      // With no section there is no per-animal route to ask, and no farm animal
      // to pick: the outside-animal half works without one.
      final animals = _hasFarm
          ? FarmJson.rows(
              await scope.api.farm(scope.farmId, 'animals'),
              'animals',
            )
          : const <Map<String, dynamic>>[];
      // The last checks are only a convenience: a failed call must not blank
      // the screen the choosing happens on.
      final history = await _history();
      if (!mounted) return;
      setState(() {
        this.animals = animals;
        this.history = history;
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loading = false;
        error = _farmLoadFail(e, copy);
      });
    }
  }

  Future<List<Map<String, dynamic>>> _history() async {
    try {
      return FarmJson.rows(
        await scope.api.route('GET', '/feed/analyze?limit=10'),
        'items',
      );
    } catch (_) {
      return const [];
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: PdColors.bg,
    body: Column(
      children: [
        PdHeader(
          title: copy('রেশন চেকার', 'Ration checker'),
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
          top: picked == null && !herd && !outside
              ? Text(
                  copy('আগে বাছুন', 'Pick one first'),
                  style: const TextStyle(fontSize: 14, color: PdColors.muted),
                )
              : null,
          child: PdButton(
            label: outside
                ? copy('তথ্য দিয়ে শুরু করুন', 'Start with its details')
                : copy('পরের ধাপ', 'Next step'),
            icon: Icons.arrow_forward_rounded,
            onPressed: outside
                ? _openOutside
                : (picked == null && !herd)
                ? null
                : _next,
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
            const PdIconTile(icon: Icons.fact_check_rounded, tone: PdTone.warn),
            const SizedBox(height: 8),
            Text(
              copy(
                'এখন যা খাওয়াচ্ছেন, তাতে চলছে তো?',
                'Is what you feed now enough?',
              ),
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
                'খাবারের পরিমাণ লিখুন। শক্তি, প্রোটিন, আঁশ, ক্যালসিয়াম ও ফসফরাস ঠিক আছে কি না, অ্যাপ মিলিয়ে বলবে।',
                'Write the amounts. The app shows whether energy, protein, fibre, calcium and phosphorus are right.',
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
      PdSectionTitle(copy('কার খাবার দেখবেন?', 'Whose feed will you check?')),
      if (_hasFarm) ...[
        PdChoiceCard(
          leading: const PdIconTile(icon: Icons.pets_rounded, tone: PdTone.ok),
          title: copy('একটি প্রাণী', 'One animal'),
          subtitle: copy('নাম বা ট্যাগ দিয়ে বাছুন', 'Pick by name or tag'),
          selected: !herd && !outside,
          onTap: () => setState(() => outside = false),
        ),
        PdChoiceCard(
          leading: const PdIconTile(icon: Icons.groups_rounded),
          title: copy('পুরো একটি দল', 'A whole group'),
          subtitle: copy('একবারে সবার অবস্থা', 'Every animal at once'),
          selected: herd,
          onTap: () => setState(() {
            herd = true;
            outside = false;
            picked = null;
          }),
        ),
      ],
      PdChoiceCard(
        leading: const PdIconTile(
          icon: Icons.travel_explore_rounded,
          tone: PdTone.info,
        ),
        title: copy('বাইরের প্রাণী', 'An outside animal'),
        subtitle: copy(
          'খামারে না থাকলেও চেক করুন',
          'Check one that is not on the farm',
        ),
        selected: outside,
        onTap: () => setState(() {
          outside = true;
          herd = false;
          picked = null;
        }),
      ),
      if (outside)
        PdCard(
          onTap: _openOutside,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const PdIconTile(icon: Icons.edit_note_rounded, tone: PdTone.ok),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      copy('তথ্য দিয়ে শুরু করুন', 'Start with its details'),
                      style: const TextStyle(
                        fontSize: 16,
                        height: 23 / 16,
                        fontWeight: FontWeight.w700,
                        color: PdColors.ink,
                      ),
                    ),
                    Text(
                      copy(
                        'ওজন, উদ্দেশ্য ও বয়স লিখে সিস্টেমের সব খাবার থেকে রেশন মিলিয়ে দেখুন।',
                        'Give its weight, purpose and age, then check a ration from every feed in the system.',
                      ),
                      style: const TextStyle(
                        fontSize: 13.5,
                        height: 20 / 13.5,
                        color: PdColors.muted,
                      ),
                    ),
                  ],
                ),
              ),
              const Icon(
                Icons.chevron_right_rounded,
                size: 20,
                color: PdColors.muted,
              ),
            ],
          ),
        ),
      if (!outside && !herd) ...[
        PdSectionTitle(copy('প্রাণী বাছুন', 'Pick the animal')),
        if (animals.isEmpty)
          PdEmpty(
            title: copy('খামারে প্রাণী নেই', 'No animals yet'),
            body: copy('আগে প্রাণী যোগ করুন।', 'Add an animal first.'),
            icon: Icons.pets_rounded,
            actionLabel: copy('প্রাণী যোগ করুন', 'Add an animal'),
            onAction: () => FarmNav.open(context, scope, FarmPage.addAnimal),
          )
        else
          for (final raw in animals)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: PdCard(
                selected: picked == FarmJson.text(raw['id']),
                onTap: () => setState(() => picked = FarmJson.text(raw['id'])),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    PdAvatar(
                      photoUrl: FarmJson.optional(raw['photoUrl']),
                      loader: scope.controller.authApi.animalPhoto,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [
                              Text(
                                FarmJson.text(
                                  raw['name'],
                                  copy('নামহীন', 'Unnamed'),
                                ),
                                style: const TextStyle(
                                  fontSize: 16,
                                  height: 23 / 16,
                                  fontWeight: FontWeight.w700,
                                  color: PdColors.ink,
                                ),
                              ),
                              if (FarmJson.text(raw['tagNumber']).isNotEmpty)
                                PdTagChip(FarmJson.text(raw['tagNumber'])),
                            ],
                          ),
                          Text(
                            _farmAnimalMeta(raw, copy),
                            style: const TextStyle(
                              fontSize: 13.5,
                              height: 20 / 13.5,
                              color: PdColors.muted,
                            ),
                          ),
                          Text(
                            _farmWeightLine(raw, copy),
                            style: const TextStyle(
                              fontSize: 13.5,
                              height: 20 / 13.5,
                              color: PdColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    _FarmTick(on: picked == FarmJson.text(raw['id'])),
                  ],
                ),
              ),
            ),
      ] else ...[
        PdSectionTitle(copy('দল বাছুন', 'Pick the group')),
        PdCard(
          flush: true,
          child: Column(
            children: [
              for (final group in _farmGroups)
                PdLineRow(
                  leading: PdIconTile(
                    icon: _farmGroupStyle(group).$1,
                    tone: _farmGroupStyle(group).$2,
                    size: 36,
                  ),
                  label: _farmGroupLabel(group, copy),
                  note: _farmGroupDesc(group, copy),
                  onTap: () => FarmNav.open(
                    context,
                    scope,
                    FarmPage.groupCheck,
                    group: group,
                  ),
                ),
            ],
          ),
        ),
      ],
      if (history.isNotEmpty) ...[
        PdSectionTitle(copy('আগের চেক', 'Earlier checks')),
        PdCard(
          flush: true,
          child: Column(
            children: [
              for (final raw in history)
                PdLineRow(
                  leading: PdIconTile(
                    icon: _farmCheckTone(_historyStatus(raw)) == PdTone.ok
                        ? Icons.check_rounded
                        : Icons.priority_high_rounded,
                    tone: _farmCheckTone(_historyStatus(raw)),
                    size: 36,
                  ),
                  label: _historyLabel(raw),
                  note: pdDate(FarmJson.text(raw['at']), bengali: copy.bengali),
                  value: _historyNote(raw),
                ),
            ],
          ),
        ),
      ],
      _FarmNoDiagnosisNotice(copy: copy),
    ],
  );

  String _historyStatus(Map<String, dynamic> raw) {
    final below = FarmJson.integer(raw['belowCount']) ?? 0;
    final above = FarmJson.integer(raw['aboveCount']) ?? 0;
    if (below > 0) return 'BELOW_MIN';
    if (above > 0) return 'ABOVE_MAX';
    return 'WITHIN_RANGE';
  }

  String _historyNote(Map<String, dynamic> raw) {
    final below = FarmJson.integer(raw['belowCount']) ?? 0;
    final above = FarmJson.integer(raw['aboveCount']) ?? 0;
    if (below > 0) {
      return copy('${copy.digits('$below')}টি কম', '$below low');
    }
    if (above > 0) {
      return copy('${copy.digits('$above')}টি বেশি', '$above high');
    }
    return copy('সব ঠিক', 'All fine');
  }

  /// The history keeps the animal's id; its name comes from the farm's own list.
  String _historyLabel(Map<String, dynamic> raw) {
    final id = FarmJson.text(raw['livestockId']);
    for (final animal in animals) {
      if (FarmJson.text(animal['id']) == id)
        return _farmMemberName(animal, copy);
    }
    return copy('প্রাণী', 'Animal');
  }

  Future<void> _openOutside() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => FarmQuickCheckPage(scope: scope)),
    );
    await _load();
  }

  Future<void> _next() async {
    if (herd) {
      final pickedGroup = await _farmPickGroup(context, copy);
      if (pickedGroup == null || !mounted) return;
      await FarmNav.open(
        context,
        scope,
        FarmPage.groupCheck,
        group: pickedGroup,
      );
      return;
    }
    if (picked == null) return;
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            FarmRationCheckInputPage(scope: scope, animalId: picked!),
      ),
    );
    await _load();
  }
}

/// The five groups, asked before the group check opens.
Future<String?> _farmPickGroup(BuildContext context, FarmCopy copy) =>
    showDialog<String>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: Text(copy('কোন দল?', 'Which group?')),
        children: [
          for (final group in _farmGroups)
            SimpleDialogOption(
              onPressed: () => Navigator.of(dialog).pop(group),
              child: Text(_farmGroupLabel(group, copy)),
            ),
        ],
      ),
    );

class _FarmNoDiagnosisNotice extends StatelessWidget {
  const _FarmNoDiagnosisNotice({required this.copy});
  final FarmCopy copy;

  @override
  Widget build(BuildContext context) => PdNotice(
    title: copy('এটি রোগ নির্ণয় নয়', 'This is not a diagnosis'),
    body: copy(
      'এটি খাবারের হিসাব, রোগ নির্ণয় নয়। গরু কম খেলে, শুকিয়ে গেলে বা অসুস্থ হলে ডাক্তার দেখান।',
      'This is feed arithmetic, not a diagnosis. If the animal eats less, dries up or looks ill, call a vet.',
    ),
    tone: PdTone.neutral,
    icon: Icons.info_outline_rounded,
  );
}

// ---------------------------------------------------------------- page 28

/// What the animal really gets in a day (design 28): the farm's own feeds with a
/// stepper each, in kilos or grams.
class FarmRationCheckInputPage extends StatefulWidget {
  const FarmRationCheckInputPage({
    required this.scope,
    required this.animalId,
    super.key,
  });
  final FarmScope scope;
  final String animalId;

  @override
  State<FarmRationCheckInputPage> createState() =>
      _FarmRationCheckInputPageState();
}

class _FarmRationCheckInputPageState extends State<FarmRationCheckInputPage> {
  bool loading = true;
  String? error;
  Map<String, dynamic> animal = const {};
  List<Map<String, dynamic>> feeds = const [];
  final Map<String, double> amounts = {};
  bool grams = false;
  bool busy = false;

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
      final catalogueFuture = scope.api.feedCatalogue();
      final results = await Future.wait([
        scope.api.farm(scope.farmId, 'animals'),
        scope.api.route('GET', '/feed/farm-list'),
        scope.api.route(
          'GET',
          '/feed/analyze?limit=10&livestockId=${Uri.encodeComponent(widget.animalId)}',
        ),
      ]);
      final (catalogueItems, _) = await catalogueFuture;
      if (!mounted) return;
      final rows = FarmJson.rows(results[0], 'animals');
      final mine = rows.firstWhere(
        (r) => FarmJson.text(r['id']) == widget.animalId,
        orElse: () => const {},
      );
      final list = results[1];
      final known = <String>{};
      for (final key in const ['codes']) {
        final raw = list[key];
        if (raw is List) known.addAll(raw.map((v) => '$v'));
      }
      for (final raw in FarmJson.rows(list, 'custom')) {
        known.add(FarmJson.text(raw['code']));
      }
      final catalogue = {
        for (final raw in catalogueItems) FarmJson.text(raw['code']): raw,
      };
      final previous = FarmJson.rows(results[2], 'items');
      setState(() {
        animal = mine;
        feeds = [
          for (final code in known)
            if (catalogue.containsKey(code)) catalogue[code]!,
        ];
        amounts.clear();
        // The last check for this animal fills the boxes back in.
        if (previous.isNotEmpty) {
          for (final raw in FarmJson.rows(previous.first, 'amounts')) {
            final kg = FarmJson.number(raw['asFedKgPerDay']);
            final code = FarmJson.text(raw['code']);
            if (kg != null && code.isNotEmpty) amounts[code] = kg;
          }
        }
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loading = false;
        error = _farmLoadFail(e, copy);
      });
    }
  }

  List<Map<String, dynamic>> get _roughage => [
    for (final raw in feeds)
      if (_farmRoughageGroups.contains(FarmJson.text(raw['group']))) raw,
  ];

  List<Map<String, dynamic>> get _concentrate => [
    for (final raw in feeds)
      if (!_roughage.contains(raw)) raw,
  ];

  double get _totalKg => amounts.values.fold(0, (sum, kg) => sum + kg);

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: PdColors.bg,
    body: Column(
      children: [
        PdHeader(
          title: copy('রেশন চেকার', 'Ration checker'),
          subtitle: copy('কী কী খাওয়াচ্ছেন?', 'What are you feeding?'),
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
            onPressed: busy || amounts.isEmpty ? null : _analyze,
          ),
        ),
      ],
    ),
  );

  Widget _body() => Column(
    children: [
      Expanded(
        child: PdBody(
          children: [
            PdCard(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  PdAvatar(
                    photoUrl: FarmJson.optional(animal['photoUrl']),
                    loader: scope.controller.authApi.animalPhoto,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Wrap(
                          spacing: 8,
                          runSpacing: 4,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            Text(
                              FarmJson.text(
                                animal['name'],
                                copy('নামহীন', 'Unnamed'),
                              ),
                              style: const TextStyle(
                                fontSize: 16,
                                height: 23 / 16,
                                fontWeight: FontWeight.w700,
                                color: PdColors.ink,
                              ),
                            ),
                            if (FarmJson.text(animal['tagNumber']).isNotEmpty)
                              PdTagChip(FarmJson.text(animal['tagNumber'])),
                          ],
                        ),
                        Text(
                          _farmAnimalMeta(animal, copy),
                          style: const TextStyle(
                            fontSize: 13.5,
                            height: 20 / 13.5,
                            color: PdColors.muted,
                          ),
                        ),
                        Text(
                          _farmWeightLine(animal, copy),
                          style: const TextStyle(
                            fontSize: 13.5,
                            height: 20 / 13.5,
                            color: PdColors.muted,
                          ),
                        ),
                        Text(
                          _farmStagePurposeLabel(
                            FarmJson.text(animal['stage']),
                            copy,
                          ),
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
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                copy(
                  'সারা দিনে মোট কত কেজি দেন, সেটাই লিখুন।',
                  'Write how much the animal gets in the whole day.',
                ),
                style: const TextStyle(
                  fontSize: 14,
                  height: 21 / 14,
                  color: PdColors.muted,
                ),
              ),
            ),
            PdSegmented(
              values: [copy('কেজি', 'Kilos'), copy('গ্রাম', 'Grams')],
              index: grams ? 1 : 0,
              onChanged: (i) => setState(() => grams = i == 1),
            ),
            if (feeds.isEmpty)
              PdEmpty(
                title: copy('ভাণ্ডারে খাবার নেই', 'No feeds in the store'),
                body: copy(
                  'আগে খাবারের ভাণ্ডারে খাবার যোগ করুন।',
                  'Add feeds to the store first.',
                ),
                icon: Icons.inventory_2_rounded,
                actionLabel: copy('ভাণ্ডার খুলুন', 'Open the store'),
                onAction: () =>
                    FarmNav.open(context, scope, FarmPage.feedStock),
              )
            else ...[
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
                PdSectionTitle(copy('দানাদার', 'Concentrates')),
                PdCard(
                  flush: true,
                  child: Column(
                    children: [
                      for (final raw in _concentrate)
                        _FarmAmountRow(
                          copy: copy,
                          raw: raw,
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
        ),
      ),
    ],
  );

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
    final name = FarmJson.text(raw['nameBn'], code);
    final typed = await showDialog<double>(
      context: context,
      builder: (dialog) => _FarmNumberDialog(
        title: name,
        initial: amounts[code] ?? 0,
        grams: grams,
        copy: copy,
      ),
    );
    if (typed == null || !mounted) return;
    _set(raw, typed);
  }

  Future<void> _analyze() async {
    final purpose = _farmPurposeOfStage(FarmJson.text(animal['stage']));
    if (purpose == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            copy(
              'প্রাণীর উদ্দেশ্য ঠিক নেই। আগে প্রাণীর পাতায় সেটি দিন।',
              'The animal has no purpose yet. Set it on the animal’s page first.',
            ),
          ),
          action: SnackBarAction(
            label: copy('প্রাণী', 'Animal'),
            onPressed: () => FarmNav.open(
              context,
              scope,
              FarmPage.animalProfile,
              animalId: widget.animalId,
            ),
          ),
        ),
      );
      return;
    }
    setState(() => busy = true);
    try {
      final data = await scope.api.route('POST', '/feed/analyze', {
        'livestockId': widget.animalId,
        'animal': {
          'purpose': purpose,
          'breedGroup': 'CROSSBRED',
          if (FarmJson.integer(animal['ageMonths']) != null)
            'ageMonths': FarmJson.integer(animal['ageMonths']),
        },
        'amounts': [
          for (final entry in amounts.entries)
            {'code': entry.key, 'asFedKgPerDay': entry.value},
        ],
        'includeSuggestions': true,
        'suggestFrom': 'LIBRARY',
        'record': true,
      });
      if (!mounted) return;
      setState(() => busy = false);
      await Navigator.of(context).push(
        MaterialPageRoute<void>(
          builder: (_) => _FarmCheckResultPage(
            scope: scope,
            animal: animal,
            result: data,
            amounts: Map<String, double>.from(amounts),
            purpose: purpose,
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => busy = false);
      final needsWeight = e is ApiException && e.code == 'WEIGHT_REQUIRED';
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
          action: needsWeight
              ? SnackBarAction(
                  label: copy('ওজন মাপুন', 'Weigh it'),
                  onPressed: () => FarmNav.open(
                    context,
                    scope,
                    FarmPage.weightEntry,
                    animalId: widget.animalId,
                  ),
                )
              : null,
        ),
      );
    }
  }
}

class _FarmAmountRow extends StatelessWidget {
  const _FarmAmountRow({
    required this.copy,
    required this.raw,
    required this.kg,
    required this.grams,
    required this.onChanged,
    required this.onTyped,
    this.detail,
  });
  final FarmCopy copy;
  final Map<String, dynamic> raw;
  final double kg;
  final bool grams;
  final ValueChanged<double> onChanged;
  final VoidCallback onTyped;

  /// What this feed is made of, when the screen has the catalogue numbers.
  final String? detail;

  @override
  Widget build(BuildContext context) {
    // A kilo step in kilos, a 50-gram step in grams — half a kilo per tap is
    // useless when the farmer switched to grams to fine-tune a mineral.
    final step = grams ? 0.05 : 0.5;
    final name = FarmJson.text(raw['nameBn'], FarmJson.text(raw['code']));
    final value = grams
        ? pdDigits('${(kg * 1000).round()}', bengali: copy.bengali)
        : pdDigits(_farmFigure(kg), bengali: copy.bengali);
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: PdColors.rowLine)),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    fontSize: 16,
                    height: 23 / 16,
                    fontWeight: FontWeight.w600,
                    color: PdColors.ink,
                  ),
                ),
                Text(
                  grams
                      ? copy('গ্রাম / দিন', 'g / day')
                      : copy('কেজি / দিন', 'kg / day'),
                  style: const TextStyle(
                    fontSize: 13.5,
                    height: 20 / 13.5,
                    color: PdColors.muted,
                  ),
                ),
                if (detail != null && detail!.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      detail!,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 17 / 12,
                        color: PdColors.muted,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            decoration: BoxDecoration(
              border: Border.all(color: PdColors.fieldBorder, width: 1.5),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                _FarmStepButton(
                  icon: Icons.remove_rounded,
                  onTap: () => onChanged(kg <= 0 ? 0 : kg - step),
                ),
                InkWell(
                  onTap: onTyped,
                  child: Container(
                    constraints: const BoxConstraints(minWidth: 58),
                    height: 46,
                    alignment: Alignment.center,
                    child: Text(
                      value,
                      style: const TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w700,
                        color: PdColors.ink,
                      ),
                    ),
                  ),
                ),
                _FarmStepButton(
                  icon: Icons.add_rounded,
                  onTap: () => onChanged(kg + step),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _FarmStepButton extends StatelessWidget {
  const _FarmStepButton({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
    onTap: onTap,
    child: Container(
      width: 44,
      height: 46,
      alignment: Alignment.center,
      color: PdColors.softBg,
      child: Icon(icon, size: 20, color: PdColors.ink),
    ),
  );
}

class _FarmNumberDialog extends StatefulWidget {
  const _FarmNumberDialog({
    required this.title,
    required this.initial,
    required this.grams,
    required this.copy,
  });
  final String title;
  final double initial;
  final bool grams;
  final FarmCopy copy;

  @override
  State<_FarmNumberDialog> createState() => _FarmNumberDialogState();
}

class _FarmNumberDialogState extends State<_FarmNumberDialog> {
  late final TextEditingController controller = TextEditingController(
    text: widget.grams
        ? '${(widget.initial * 1000).round()}'
        : _farmFigure(widget.initial),
  );

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  void _submit() {
    final typed = double.tryParse(controller.text.trim());
    if (typed == null || typed < 0) return;
    Navigator.of(context).pop(widget.grams ? typed / 1000 : typed);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: controller,
      autofocus: true,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: InputDecoration(
        suffixText: widget.grams
            ? widget.copy('গ্রাম', 'g')
            : widget.copy('কেজি', 'kg'),
      ),
      onSubmitted: (_) => _submit(),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(widget.copy('বাতিল', 'Cancel')),
      ),
      TextButton(onPressed: _submit, child: Text(widget.copy('রাখুন', 'Set'))),
    ],
  );
}

// ------------------------------------------------------------- pages 29-31

/// What the check found (29 when something is short, 31 when everything is
/// fine). The same page shows both, because only the numbers differ.
class _FarmCheckResultPage extends StatelessWidget {
  const _FarmCheckResultPage({
    required this.scope,
    required this.animal,
    required this.result,
    required this.amounts,
    required this.purpose,
    this.quick = false,
    this.quickAnimal,
  });
  final FarmScope scope;
  final Map<String, dynamic> animal;
  final Map<String, dynamic> result;
  final Map<String, double> amounts;
  final String purpose;

  /// True for an animal that is not on the farm: nothing about it is stored, so
  /// the fix cannot be saved as its ration — it can only be kept as a feed list
  /// and the animal added to the farm afterwards.
  final bool quick;
  final Map<String, dynamic>? quickAnimal;

  FarmCopy get copy => scope.copy;

  @override
  Widget build(BuildContext context) {
    final analysis = FarmJson.map(result['analysis']);
    final nutrients = FarmJson.rows(analysis, 'nutrients');
    final lines = FarmJson.rows(analysis, 'lines');
    final below = FarmJson.integer(result['belowCount']) ?? 0;
    final above = FarmJson.integer(result['aboveCount']) ?? 0;
    final unknown = nutrients
        .where((n) => FarmJson.text(n['status']) == 'UNKNOWN')
        .length;
    final limits = lines.where((l) => FarmJson.flag(l['exceedsLimit']));
    final allFine =
        below == 0 &&
        above == 0 &&
        unknown == 0 &&
        limits.isEmpty &&
        !FarmJson.flag(analysis['roughageBelowMin']) &&
        !FarmJson.flag(analysis['concentrateAboveMax']);
    final dm = FarmJson.number(analysis['dmKgPerDay']);
    final targetDm = FarmJson.number(analysis['targetDmKgPerDay']);
    final roughagePercent = FarmJson.number(analysis['roughagePercentDm']);
    final cost = FarmJson.number(analysis['marketCostTkPerDay']);
    final right = nutrients.length - below - above - unknown;
    return Scaffold(
      backgroundColor: PdColors.bg,
      body: Column(
        children: [
          PdHeader(
            title: copy('চেকারের ফল', 'What the check found'),
            subtitle: _farmMemberName(animal, copy),
            onBack: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: PdBody(
              children: [
                PdCard(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      PdAvatar(
                        photoUrl: FarmJson.optional(animal['photoUrl']),
                        loader: scope.controller.authApi.animalPhoto,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Wrap(
                              spacing: 8,
                              runSpacing: 4,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              children: [
                                Text(
                                  FarmJson.text(
                                    animal['name'],
                                    copy('নামহীন', 'Unnamed'),
                                  ),
                                  style: const TextStyle(
                                    fontSize: 16,
                                    height: 23 / 16,
                                    fontWeight: FontWeight.w700,
                                    color: PdColors.ink,
                                  ),
                                ),
                                if (FarmJson.text(animal['tagNumber'])
                                    .isNotEmpty)
                                  PdTagChip(FarmJson.text(animal['tagNumber'])),
                              ],
                            ),
                            Text(
                              _farmAnimalMeta(animal, copy),
                              style: const TextStyle(
                                fontSize: 13.5,
                                height: 20 / 13.5,
                                color: PdColors.muted,
                              ),
                            ),
                            Text(
                              _farmWeightLine(animal, copy),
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
                ),
                PdCard(
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      PdIconTile(
                        icon: allFine
                            ? Icons.check_rounded
                            : Icons.priority_high_rounded,
                        tone: allFine ? PdTone.ok : PdTone.error,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              allFine
                                  ? copy('সব ঠিক আছে', 'Everything is fine')
                                  : copy(
                                      'খাবারে ঘাটতি আছে',
                                      'The feed is short',
                                    ),
                              style: const TextStyle(
                                fontSize: 19,
                                height: 27 / 19,
                                fontWeight: FontWeight.w700,
                                color: PdColors.ink,
                              ),
                            ),
                            Text(
                              allFine
                                  ? copy(
                                      'এখনকার খাবারে চাহিদা মিটছে।',
                                      'What you feed now meets the need.',
                                    )
                                  : copy(
                                      '${copy.digits('${nutrients.length}')}টির মধ্যে '
                                          '${copy.digits('$right')}টি ঠিক'
                                          '${below > 0 ? ', ${copy.digits('$below')}টি কম' : ''}'
                                          '${above > 0 ? ', ${copy.digits('$above')}টি বেশি' : ''}'
                                          '${unknown > 0 ? ', ${copy.digits('$unknown')}টির তথ্য নেই' : ''}',
                                      '$right of ${nutrients.length} fine'
                                          '${below > 0 ? ', $below low' : ''}'
                                          '${above > 0 ? ', $above high' : ''}'
                                          '${unknown > 0 ? ', $unknown unknown' : ''}',
                                    ),
                              style: const TextStyle(
                                fontSize: 14,
                                height: 21 / 14,
                                color: PdColors.muted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                PdSectionTitle(copy('কোনটা কেমন', 'How each one is')),
                PdCard(
                  flush: true,
                  child: Column(
                    children: [
                      for (final raw in nutrients)
                        Builder(
                          builder: (context) {
                            final scale = _farmNutrientScale(
                              FarmJson.number(raw['achieved']),
                              FarmJson.number(raw['min']),
                              FarmJson.number(raw['max']),
                            );
                            return PdNutrientBar(
                              label: _farmNutrientLabel(
                                FarmJson.text(raw['nutrient']),
                                '',
                                copy,
                              ),
                              code: _farmNutrientCode(
                                FarmJson.text(raw['nutrient']),
                              ),
                              tone: _farmCheckTone(
                                FarmJson.text(raw['status']),
                              ),
                              valuePercent: scale.value,
                              minPercent: scale.mark,
                              toneLabel: _farmCheckStatusText(
                                FarmJson.text(raw['status']),
                                copy,
                              ),
                            );
                          },
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(
                    copy(
                      'কালো দাগ পর্যন্ত থাকা দরকার।',
                      'The bar has to reach the black mark.',
                    ),
                    style: const TextStyle(
                      fontSize: 13,
                      height: 19 / 13,
                      color: PdColors.muted,
                    ),
                  ),
                ),
                PdSectionTitle(copy('মোট খাওয়া', 'What it eats in all')),
                PdCard(
                  flush: true,
                  child: Column(
                    children: [
                      PdLineRow(
                        label: copy('শুকনো হিসেবে খাচ্ছে', 'Dry matter eaten'),
                        note: targetDm == null
                            ? null
                            : copy(
                                'দরকার ${pdAmount(targetDm, bengali: copy.bengali)}',
                                'needs ${pdAmount(targetDm, bengali: false)}',
                              ),
                        value: dm == null
                            ? copy.text(null)
                            : pdAmount(dm, bengali: copy.bengali),
                      ),
                      PdLineRow(
                        label: copy('ঘাস-খড় / দানাদার', 'Grass / concentrate'),
                        note: FarmJson.flag(analysis['roughageBelowMin'])
                            ? copy('ঘাস-খড় কম', 'Too little grass')
                            : FarmJson.flag(analysis['concentrateAboveMax'])
                            ? copy('দানাদার বেশি', 'Too much concentrate')
                            : copy('এটা ঠিক আছে', 'That is fine'),
                        value: roughagePercent == null
                            ? copy.text(null)
                            : copy.digits(
                                '${_farmFigure(roughagePercent)} / '
                                '${_farmFigure(100 - roughagePercent)}',
                              ),
                      ),
                      if (cost != null)
                        PdLineRow(
                          label: copy('দিনের খরচ', 'Cost a day'),
                          note: copy('বাজারদর ধরে', 'at market price'),
                          value: copy.digits('৳${_farmFigure(cost)}'),
                        ),
                    ],
                  ),
                ),
                for (final raw in limits)
                  PdNotice(
                    title: copy('সীমার বেশি', 'Over the limit'),
                    body: copy(
                      '${FarmJson.text(raw['nameBn'])} বেশি দিচ্ছেন।',
                      '${FarmJson.text(raw['nameBn'])} is too much.',
                    ),
                    tone: PdTone.warn,
                    icon: Icons.warning_amber_rounded,
                  ),
                for (final text in (result['assumedBn'] as List?) ?? const [])
                  PdNotice(
                    title: copy('অনুমান', 'Assumed'),
                    body: text.toString(),
                    tone: PdTone.neutral,
                    icon: Icons.help_outline_rounded,
                  ),
                if (allFine)
                  PdNotice(
                    title: copy('আবার দেখবেন কবে?', 'When to check again?'),
                    body: copy(
                      'ওজন বদলালে বা নতুন খাবার শুরু করলে আবার চেক করুন।',
                      'Check again when the weight changes or you start a new feed.',
                    ),
                    tone: PdTone.neutral,
                    icon: Icons.schedule_rounded,
                  ),
                _FarmNoDiagnosisNotice(copy: copy),
              ],
            ),
          ),
          PdStickyFooter(
            child: allFine
                ? PdButton(
                    label: copy('শেষ', 'Done'),
                    icon: Icons.done_rounded,
                    onPressed: () => Navigator.of(context).pop(),
                  )
                : PdButton(
                    label: copy('কী বদলাব, দেখান', 'Show what to change'),
                    icon: Icons.tune_rounded,
                    onPressed: () async {
                      await Navigator.of(context).push(
                        MaterialPageRoute<void>(
                          builder: (_) => _FarmCheckFixPage(
                            scope: scope,
                            animal: animal,
                            result: result,
                            amounts: amounts,
                            purpose: purpose,
                            quick: quick,
                            quickAnimal: quickAnimal,
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- page 30

/// The changes the server proposes (design 30): the same feeds, moved to the
/// right amounts, and what that does to the day's cost.
class _FarmCheckFixPage extends StatefulWidget {
  const _FarmCheckFixPage({
    required this.scope,
    required this.animal,
    required this.result,
    required this.amounts,
    required this.purpose,
    this.quick = false,
    this.quickAnimal,
  });
  final FarmScope scope;
  final Map<String, dynamic> animal;
  final Map<String, dynamic> result;
  final Map<String, double> amounts;
  final String purpose;
  final bool quick;
  final Map<String, dynamic>? quickAnimal;

  @override
  State<_FarmCheckFixPage> createState() => _FarmCheckFixPageState();
}

class _FarmCheckFixPageState extends State<_FarmCheckFixPage> {
  String source = 'CURRENT';
  String? tier;
  bool busy = false;
  Map<String, dynamic>? rerun;
  bool switched = false;

  FarmScope get scope => widget.scope;
  FarmCopy get copy => scope.copy;

  @override
  void initState() {
    super.initState();
    // The "same feeds" answer can come back without a complete ration (a feed
    // that is missing cannot be invented). Rather than park the farmer on an
    // empty page, the screen works out the ration again from the whole library
    // by itself; the tabs still let them go back.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || switched) return;
      final anyComplete = FarmJson.rows(
        widget.result,
        'changes',
      ).any((raw) => FarmJson.flag(raw['qualified']));
      if (anyComplete) return;
      switched = true;
      _switch('LIBRARY');
    });
  }

  List<Map<String, dynamic>> get _changes =>
      FarmJson.rows(rerun ?? widget.result, 'changes');

  Map<String, dynamic>? get _chosen {
    final rows = _changes;
    if (rows.isEmpty) return null;
    final wanted = tier;
    if (wanted != null) {
      for (final raw in rows) {
        if (FarmJson.text(raw['tier']) == wanted) return raw;
      }
    }
    // The server sends the complete rations first, so the default pick is one
    // that really meets every requirement whenever one exists.
    return rows.first;
  }

  /// Why the chosen ration still falls short; empty when it is complete.
  List<String> get _unmet => [
    for (final reason in (_chosen?['unmetBn'] as List?) ?? const [])
      if ('$reason'.trim().isNotEmpty)
        pdDigits('$reason', bengali: copy.bengali),
  ];

  /// How many nutrients miss their band, as one short sentence.
  String _gapLabel(int low, int high) => low + high == 0
      ? copy('সব ঠিক', 'All fine')
      : copy(
          '${copy.digits('${low + high}')}টি মিলছে না',
          '${low + high} not met',
        );

  @override
  Widget build(BuildContext context) {
    final analysis = FarmJson.map(widget.result['analysis']);
    final below = FarmJson.integer(widget.result['belowCount']) ?? 0;
    final above = FarmJson.integer(widget.result['aboveCount']) ?? 0;
    final costNow = FarmJson.number(analysis['marketCostTkPerDay']);
    final chosen = _chosen;
    final costThen = FarmJson.number(chosen?['costTkPerDay']);
    final belowThen = FarmJson.integer(chosen?['belowCount']) ?? 0;
    final aboveThen = FarmJson.integer(chosen?['aboveCount']) ?? 0;
    final lines = [
      for (final raw in FarmJson.rows(chosen, 'lines'))
        if ((FarmJson.number(raw['changeKgPerDay']) ?? 0).abs() > 0.0001) raw,
    ];
    return Scaffold(
      backgroundColor: PdColors.bg,
      body: Column(
        children: [
          PdHeader(
            title: copy('কী বদলাবেন', 'What to change'),
            subtitle: _farmMemberName(widget.animal, copy),
            onBack: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: PdBody(
              children: [
                PdCard(
                  child: Row(
                    children: [
                      PdAvatar(
                        photoUrl: FarmJson.optional(widget.animal['photoUrl']),
                        loader: scope.controller.authApi.animalPhoto,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _farmMemberName(widget.animal, copy),
                              style: const TextStyle(
                                fontSize: 16,
                                height: 23 / 16,
                                fontWeight: FontWeight.w700,
                                color: PdColors.ink,
                              ),
                            ),
                            Text(
                              _farmAnimalMeta(widget.animal, copy),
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
                ),
                PdSegmented(
                  values: [
                    copy('আছে এমন খাবারে', 'With the feeds you have'),
                    copy('নতুন করে রেশন', 'A fresh ration'),
                  ],
                  index: source == 'CURRENT' ? 0 : 1,
                  onChanged: (i) => _switch(i == 0 ? 'CURRENT' : 'LIBRARY'),
                ),
                if (_changes.length > 1)
                  Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final raw in _changes)
                          PdChoiceChip(
                            label: _farmTierLabel(
                              FarmJson.text(raw['tier']),
                              copy,
                            ),
                            selected:
                                FarmJson.text(chosen?['tier']) ==
                                FarmJson.text(raw['tier']),
                            onTap: () => setState(
                              () => tier = FarmJson.text(raw['tier']),
                            ),
                          ),
                      ],
                    ),
                  ),
                PdSectionTitle(copy('এভাবে বদলান', 'Change it like this')),
                if (lines.isEmpty)
                  PdEmpty(
                    title: chosen == null
                        ? copy('রেশন বানানো যায়নি', 'No ration could be built')
                        : copy('বদলানোর কিছু নেই', 'Nothing to change'),
                    body: chosen == null
                        ? copy(
                            'এই খাবার ও সীমা দিয়ে কোনো রেশন তৈরি হয়নি। খাবারের ভাণ্ডারে আরও খাবার যোগ করে আবার চেক করুন।',
                            'No ration could be built from these feeds and limits. Add more feeds to the store and check again.',
                          )
                        : copy(
                            'এই খাবারগুলোই যথেষ্ট, শুধু পরিমাণ ঠিক করুন।',
                            'These feeds are enough; only the amounts need fixing.',
                          ),
                    icon: chosen == null
                        ? Icons.inventory_2_rounded
                        : Icons.check_rounded,
                  )
                else
                  PdCard(
                    flush: true,
                    child: Column(
                      children: [
                        for (final raw in lines)
                          _FarmFixLine(copy: copy, raw: raw),
                      ],
                    ),
                  ),
                if (_unmet.isNotEmpty)
                  PdNotice(
                    title: copy(
                      'এই রেশনেও সব মিলছে না',
                      'This ration still does not meet everything',
                    ),
                    body: _unmet.join(' · '),
                    tone: PdTone.warn,
                    icon: Icons.warning_amber_rounded,
                  ),
                PdSectionTitle(copy('বদলালে যা হবে', 'What the change does')),
                PdCard(
                  flush: true,
                  child: Column(
                    children: [
                      Padding(
                        padding: const EdgeInsets.all(14),
                        child: Row(
                          children: [
                            Expanded(
                              child: _FarmFigure(
                                value: _gapLabel(below, above),
                                label: copy('এখন', 'Now'),
                              ),
                            ),
                            const Icon(
                              Icons.arrow_forward_rounded,
                              color: PdColors.muted,
                            ),
                            Expanded(
                              child: _FarmFigure(
                                value: _gapLabel(belowThen, aboveThen),
                                label: copy('বদলানোর পর', 'After'),
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (costNow != null && costThen != null)
                        PdLineRow(
                          label: copy('দিনের খরচ', 'Cost a day'),
                          value: copy.digits(
                            '৳${_farmFigure(costNow)} → ৳${_farmFigure(costThen)}',
                          ),
                        ),
                    ],
                  ),
                ),
                PdNotice(
                  title: copy(
                    'একদিনে সব বদলাবেন না',
                    'Do not change it all at once',
                  ),
                  body: copy(
                    '৭ দিনে ধীরে ধীরে নতুন পরিমাণে যান। হঠাৎ দানাদার বাড়ালে পেট ফাঁপতে পারে।',
                    'Move to the new amounts over about 7 days. A sudden rise in concentrate can bloat the animal.',
                  ),
                  tone: PdTone.warn,
                  icon: Icons.info_outline_rounded,
                ),
                if (widget.quick)
                  PdNotice(
                    title: copy(
                      'এই রেশন কীভাবে রাখবেন',
                      'How to keep this ration',
                    ),
                    body: copy(
                      'প্রাণীটি এখনো খামারে নেই, তাই সরাসরি তার নামে রেশন চালু করা যাবে না। খাবারের তালিকায় রেখে দিলে পরে প্রাণীটি যোগ করে ওই রেশন চালু করতে পারবেন।',
                      'The animal is not on the farm yet, so the ration cannot be started in its name. Keep the feeds in your list, then add the animal and start it there.',
                    ),
                    tone: PdTone.info,
                    icon: Icons.info_outline_rounded,
                  ),
                _FarmNoDiagnosisNotice(copy: copy),
              ],
            ),
          ),
          PdStickyFooter(
            child: widget.quick
                ? Row(
                    children: [
                      SizedBox(
                        width: 132,
                        child: PdButton(
                          label: copy('প্রাণী যোগ করুন', 'Add the animal'),
                          kind: PdButtonKind.outline,
                          onPressed: () =>
                              FarmNav.open(context, scope, FarmPage.addAnimal),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: PdButton(
                          label: copy(
                            'খাবারের তালিকায় রাখুন',
                            'Keep these feeds',
                          ),
                          icon: Icons.playlist_add_rounded,
                          busy: busy,
                          onPressed: busy || chosen == null ? null : _keepFeeds,
                        ),
                      ),
                    ],
                  )
                : Row(
                    children: [
                      SizedBox(
                        width: 112,
                        child: PdButton(
                          label: copy('ফিরে যান', 'Back'),
                          kind: PdButtonKind.outline,
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: PdButton(
                          label: copy('এই রেশন চালু করুন', 'Start this ration'),
                          icon: Icons.play_arrow_rounded,
                          busy: busy,
                          onPressed: busy || chosen == null ? null : _start,
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  /// The server works the numbers out again for the other side of the tab; the
  /// same body is what `/feed/plan` will keep.
  Future<void> _switch(String from) async {
    if (source == from && rerun != null) return;
    setState(() => source = from);
    try {
      final data = await scope.api.route(
        'POST',
        widget.quick ? '/feed/quick-check' : '/feed/analyze',
        {
          if (!widget.quick) 'livestockId': FarmJson.text(widget.animal['id']),
          'animal': widget.quick
              ? widget.quickAnimal ?? const <String, dynamic>{}
              : {
                  'purpose': widget.purpose,
                  'breedGroup': 'CROSSBRED',
                  if (FarmJson.integer(widget.animal['ageMonths']) != null)
                    'ageMonths': FarmJson.integer(widget.animal['ageMonths']),
                },
          'amounts': [
            for (final entry in widget.amounts.entries)
              {'code': entry.key, 'asFedKgPerDay': entry.value},
          ],
          'includeSuggestions': true,
          'suggestFrom': from,
        },
      );
      if (!mounted) return;
      setState(() {
        rerun = data;
        tier = null;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            _farmErrorText(
              e,
              copy,
              'নতুন হিসাব আনা যায়নি। আবার চেষ্টা করুন।',
              'The new figures could not be loaded. Try again.',
            ),
          ),
        ),
      );
    }
  }

  /// The quick check's own form of saving: the feeds of the chosen ration go
  /// into the farm's feed list, so the same mix can be picked again once the
  /// animal itself is added.
  Future<void> _keepFeeds() async {
    final chosen = _chosen;
    if (chosen == null) return;
    final codes = [
      for (final raw in FarmJson.rows(chosen, 'lines'))
        if ((FarmJson.number(raw['toKgPerDay']) ?? 0) > 0)
          FarmJson.text(raw['code']),
    ].where((code) => code.isNotEmpty).toList();
    if (codes.isEmpty) return;
    setState(() => busy = true);
    try {
      await scope.api.route('POST', '/feed/farm-list/add', {'codes': codes});
      if (!mounted) return;
      setState(() => busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            copy('খাবারের তালিকায় রাখা হয়েছে', 'Kept in your feed list'),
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
              'খাবারের তালিকায় রাখা যায়নি। আবার চেষ্টা করুন।',
              'The feeds could not be kept. Try again.',
            ),
          ),
        ),
      );
    }
  }

  Future<void> _start() async {
    final chosen = _chosen;
    final tierWire = FarmJson.text(chosen?['tier']);
    if (chosen == null || tierWire.isEmpty) return;
    setState(() => busy = true);
    try {
      await scope.api.route('POST', '/feed/plan', {
        'livestockId': FarmJson.text(widget.animal['id']),
        'animal': {
          'purpose': widget.purpose,
          'breedGroup': 'CROSSBRED',
          if (FarmJson.integer(widget.animal['ageMonths']) != null)
            'ageMonths': FarmJson.integer(widget.animal['ageMonths']),
        },
        'ingredientCodes': [
          for (final raw in FarmJson.rows(chosen, 'lines'))
            FarmJson.text(raw['code']),
        ],
        'tier': tierWire,
      });
      if (!mounted) return;
      setState(() => busy = false);
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(copy('রেশন চালু হয়েছে', 'The ration is running')),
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
              'রেশন চালু করা যায়নি। আবার চেষ্টা করুন।',
              'The ration could not be started. Try again.',
            ),
          ),
        ),
      );
    }
  }
}

class _FarmFixLine extends StatelessWidget {
  const _FarmFixLine({required this.copy, required this.raw});
  final FarmCopy copy;
  final Map<String, dynamic> raw;

  @override
  Widget build(BuildContext context) {
    final from = FarmJson.number(raw['fromKgPerDay']) ?? 0;
    final to = FarmJson.number(raw['toKgPerDay']) ?? 0;
    final change = FarmJson.number(raw['changeKgPerDay']) ?? 0;
    final more = change > 0;
    return Container(
      padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: PdColors.rowLine)),
      ),
      child: Row(
        children: [
          PdIconTile(
            icon: more ? Icons.add_rounded : Icons.remove_rounded,
            tone: more ? PdTone.ok : PdTone.error,
            size: 32,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  FarmJson.text(raw['nameBn'], FarmJson.text(raw['code'])),
                  style: const TextStyle(
                    fontSize: 16,
                    height: 23 / 16,
                    fontWeight: FontWeight.w600,
                    color: PdColors.ink,
                  ),
                ),
                Text(
                  from <= 0
                      ? copy(
                          'দেন না → ${pdAmount(to, bengali: copy.bengali)}',
                          'nothing → ${pdAmount(to, bengali: false)}',
                        )
                      : to <= 0
                      ? copy(
                          '${pdAmount(from, bengali: copy.bengali)} → বন্ধ করে দিন',
                          '${pdAmount(from, bengali: false)} → stop it',
                        )
                      : copy(
                          '${pdAmount(from, bengali: copy.bengali)} → ${pdAmount(to, bengali: copy.bengali)}',
                          '${pdAmount(from, bengali: false)} → ${pdAmount(to, bengali: false)}',
                        ),
                  style: const TextStyle(
                    fontSize: 13.5,
                    height: 20 / 13.5,
                    color: PdColors.muted,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${more ? '+' : '−'}${pdAmount(change.abs(), bengali: copy.bengali)}',
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w700,
              color: more ? PdColors.primary : PdColors.errorInk,
            ),
          ),
        ],
      ),
    );
  }
}

// ---------------------------------------------------------------- page 32

/// The whole group at once (design 32): every animal's own feeding judged with
/// the same maths, the ones with a problem first.
class FarmGroupCheckPage extends StatefulWidget {
  const FarmGroupCheckPage({
    required this.scope,
    required this.group,
    super.key,
  });
  final FarmScope scope;
  final String group;

  @override
  State<FarmGroupCheckPage> createState() => _FarmGroupCheckPageState();
}

class _FarmGroupCheckPageState extends State<FarmGroupCheckPage> {
  bool loading = true;
  String? error;
  String? noMix;
  Map<String, dynamic>? data;
  bool problemsOnly = false;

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
      noMix = null;
    });
    try {
      final result = await scope.api.route(
        'GET',
        '/feed/section-formula/check?farmId=${Uri.encodeComponent(scope.farmId)}'
            '&group=${Uri.encodeComponent(widget.group)}',
      );
      if (!mounted) return;
      setState(() {
        data = result;
        loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        loading = false;
        if (e is ApiException && e.code == 'MIX_NOT_SET') {
          noMix = e.message;
        } else {
          error = _farmLoadFail(e, copy);
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: PdColors.bg,
    body: Column(
      children: [
        PdHeader(
          title: copy('দল চেকার', 'Group checker'),
          subtitle: copy(
            '${_farmGroupLabel(widget.group, copy)} দল',
            '${_farmGroupLabel(widget.group, copy)} group',
          ),
          onBack: () => Navigator.of(context).pop(),
        ),
        Expanded(
          child: loading
              ? const PdLoading()
              : error != null
              ? PdError(message: error!, onRetry: _load)
              : noMix != null
              ? PdEmpty(
                  title: copy('মিশ্রণ বানানো হয়নি', 'No mix yet'),
                  body: noMix,
                  icon: Icons.blender_rounded,
                  actionLabel: copy('মিশ্রণ বানান', 'Build the mix'),
                  onAction: () async {
                    await FarmNav.open(
                      context,
                      scope,
                      FarmPage.groupMixCreate,
                      group: widget.group,
                    );
                    await _load();
                  },
                )
              : _body(),
        ),
        if (data != null && noMix == null)
          PdStickyFooter(
            child: PdButton(
              label: copy('মিশ্রণ আবার হিসাব করুন', 'Work the mix out again'),
              icon: Icons.refresh_rounded,
              onPressed: () async {
                await FarmNav.open(
                  context,
                  scope,
                  FarmPage.groupMixCreate,
                  group: widget.group,
                );
                await _load();
              },
            ),
          ),
      ],
    ),
  );

  Widget _body() {
    final summary = FarmJson.map(data?['summary']);
    final animals = FarmJson.rows(data, 'animals');
    final average = FarmJson.rows(data, 'groupAvg');
    final ok = FarmJson.integer(summary['ok']) ?? 0;
    final low =
        (FarmJson.integer(summary['low']) ?? 0) +
        (FarmJson.integer(summary['high']) ?? 0);
    final notChecked = FarmJson.integer(summary['notChecked']) ?? 0;
    final shown = problemsOnly
        ? [
            for (final raw in animals)
              if (FarmJson.text(raw['status']) != 'OK') raw,
          ]
        : animals;
    return PdBody(
      children: [
        PdCard(
          flush: true,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Expanded(
                  child: _FarmFigure(
                    value: copy.digits('$ok'),
                    label: copy('সব ঠিক', 'All fine'),
                  ),
                ),
                Expanded(
                  child: _FarmFigure(
                    value: copy.digits('$low'),
                    label: copy('কম আছে', 'Short'),
                  ),
                ),
                Expanded(
                  child: _FarmFigure(
                    value: copy.digits('$notChecked'),
                    label: copy('হিসাব হয়নি', 'Not checked'),
                  ),
                ),
              ],
            ),
          ),
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            PdChoiceChip(
              label: copy(
                'সব ${copy.digits('${animals.length}')}',
                'All ${animals.length}',
              ),
              selected: !problemsOnly,
              onTap: () => setState(() => problemsOnly = false),
            ),
            PdChoiceChip(
              label: copy(
                'সমস্যা আছে ${copy.digits('${low + notChecked}')}',
                'Problems: ${low + notChecked}',
              ),
              selected: problemsOnly,
              onTap: () => setState(() => problemsOnly = true),
            ),
          ],
        ),
        if (shown.isEmpty)
          PdEmpty(
            title: copy('কোনো সমস্যা নেই', 'No problems'),
            body: copy(
              'সব প্রাণীর খাবার ঠিক আছে।',
              'Every animal’s feed is fine.',
            ),
            icon: Icons.check_rounded,
          )
        else
          for (final raw in shown)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: PdCard(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    raw['notChecked'] == true ||
                            FarmJson.text(raw['status']) == 'NOT_CHECKED'
                        ? const PdIconTile(
                            icon: Icons.help_outline_rounded,
                            tone: PdTone.neutral,
                          )
                        : PdAvatar(
                            photoUrl: FarmJson.optional(raw['photoUrl']),
                            loader: scope.controller.authApi.animalPhoto,
                          ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            FarmJson.text(
                              raw['label'],
                              copy('প্রাণী', 'Animal'),
                            ),
                            style: const TextStyle(
                              fontSize: 16,
                              height: 23 / 16,
                              fontWeight: FontWeight.w700,
                              color: PdColors.ink,
                            ),
                          ),
                          if (FarmJson.text(raw['reasonBn']).isNotEmpty)
                            Text(
                              FarmJson.text(raw['reasonBn']),
                              style: const TextStyle(
                                fontSize: 13.5,
                                height: 20 / 13.5,
                                color: PdColors.muted,
                              ),
                            ),
                          Text(
                            copy(
                              'মিশ্রণ ${pdAmount(FarmJson.number(raw['mixKgPerDay']), bengali: true)} · '
                                  'ঘাস-খড় ${pdAmount(FarmJson.number(raw['roughageKgPerDay']), bengali: true)}',
                              'mix ${pdAmount(FarmJson.number(raw['mixKgPerDay']), bengali: false)} · '
                                  'grass ${pdAmount(FarmJson.number(raw['roughageKgPerDay']), bengali: false)}',
                            ),
                            style: const TextStyle(
                              fontSize: 13.5,
                              height: 20 / 13.5,
                              color: PdColors.muted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    PdStatusChip(
                      _statusLabel(FarmJson.text(raw['status']), raw),
                      tone: _farmCheckTone(FarmJson.text(raw['status'])),
                    ),
                  ],
                ),
              ),
            ),
        if (average.isNotEmpty) ...[
          PdSectionTitle(copy('দলের গড়', 'The group average')),
          PdCard(
            flush: true,
            child: Column(
              children: [
                for (final raw in average)
                  Builder(
                    builder: (context) {
                      final scale = _farmNutrientScale(
                        FarmJson.number(raw['avg']),
                        FarmJson.number(raw['min']),
                        FarmJson.number(raw['max']),
                      );
                      final lowCount = FarmJson.integer(raw['lowCount']) ?? 0;
                      final highCount = FarmJson.integer(raw['highCount']) ?? 0;
                      final unknown =
                          FarmJson.integer(raw['unknownCount']) ?? 0;
                      return PdNutrientBar(
                        label: _farmNutrientLabel(
                          FarmJson.text(raw['nutrient']),
                          FarmJson.text(raw['nameBn']),
                          copy,
                        ),
                        code: _farmNutrientCode(FarmJson.text(raw['nutrient'])),
                        tone: lowCount > 0
                            ? PdTone.error
                            : highCount > 0
                            ? PdTone.warn
                            : unknown > 0
                            ? PdTone.neutral
                            : PdTone.ok,
                        valuePercent: scale.value,
                        minPercent: scale.mark,
                        toneLabel: lowCount > 0
                            ? copy(
                                '${copy.digits('$lowCount')}টি কম',
                                '$lowCount low',
                              )
                            : highCount > 0
                            ? copy(
                                '${copy.digits('$highCount')}টি বেশি',
                                '$highCount high',
                              )
                            : unknown > 0
                            ? copy('তথ্য নেই', 'No data')
                            : copy('ঠিক আছে', 'Fine'),
                      );
                    },
                  ),
              ],
            ),
          ),
        ],
        if (FarmJson.text(data?['noticeBn']).isNotEmpty)
          PdNotice(
            title: copy('মনে রাখুন', 'Keep in mind'),
            body: FarmJson.text(data?['noticeBn']),
            tone: PdTone.neutral,
            icon: Icons.info_outline_rounded,
          ),
        _FarmNoDiagnosisNotice(copy: copy),
      ],
    );
  }

  String _statusLabel(String status, Map<String, dynamic> raw) {
    final below = FarmJson.integer(raw['belowCount']) ?? 0;
    final above = FarmJson.integer(raw['aboveCount']) ?? 0;
    return switch (status) {
      'OK' => copy('সব ঠিক', 'All fine'),
      'NOT_CHECKED' => copy('হিসাব হয়নি', 'Not checked'),
      'HIGH' => copy('${copy.digits('$above')}টি বেশি', '$above high'),
      _ => copy('${copy.digits('$below')}টি কম', '$below low'),
    };
  }
}
