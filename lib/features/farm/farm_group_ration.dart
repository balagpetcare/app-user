part of '../../main.dart';

// Group rations (design pages 17-26 and 40-43). Every figure here comes from
// `/feed/farm-plan`, `/feed/section-formula` and `/feed/mix`; the app only
// changes the display (kg → g, Bengali digits, bar widths).

/// The line under a group's name in the design.
String _farmGroupDesc(String group, FarmCopy copy) => switch (group) {
  'CALF' => copy('৩ মাসের বেশি বয়স', 'Older than 3 months'),
  'HEIFER' => copy('এখনো বাচ্চা দেয়নি', 'No calf yet'),
  'GROWING' => copy(
    'বড় হচ্ছে, মোটাতাজা শুরু হয়নি',
    'Growing, not fattening yet',
  ),
  'FATTENING' => copy('মাংস বা কোরবানির গরু', 'Meat or Qurbani cattle'),
  'DAIRY' => copy('দুধ দিচ্ছে বা বাচ্চা হবে', 'Milking or pregnant'),
  _ => '',
};

/// sex · age · breed — only what the server actually sent.
String _farmAnimalMeta(Map<String, dynamic> raw, FarmCopy copy) {
  final sex = FarmJson.text(raw['sex']);
  final age = FarmJson.integer(raw['ageMonths']);
  final breed = FarmJson.text(raw['breedBn']);
  return [
    if (sex == 'MALE')
      copy('ষাঁড়', 'Male')
    else if (sex == 'FEMALE')
      copy('গাই', 'Female'),
    if (age != null) copy('${copy.digits('$age')} মাস', '$age months'),
    if (breed.isNotEmpty) breed,
  ].join(' · ');
}

/// "ওজন ২৯৮ কেজি · ২৪ ডিসেম্বর", or the server's own reason when there is no weight.
String _farmWeightLine(
  Map<String, dynamic> raw,
  FarmCopy copy, {
  String? reason,
}) {
  if (reason != null && reason.isNotEmpty) return reason;
  final kg = FarmJson.number(raw['weightKg']);
  if (kg == null) return copy('ওজন মাপা হয়নি', 'No weight yet');
  final on = FarmJson.text(raw['weightOn']);
  final when = on.isEmpty ? '' : ' · ${pdDate(on, bengali: copy.bengali)}';
  return '${copy('ওজন', 'Weight')} ${pdAmount(kg, bengali: copy.bengali)}$when';
}

Future<Map<String, dynamic>> _farmSectionFormula(
  FarmScope scope,
  String group, {
  Map<String, String> query = const {},
}) {
  final params = {'farmId': scope.farmId, 'group': group, ...query};
  final qs = params.entries
      .map((e) => '${e.key}=${Uri.encodeComponent(e.value)}')
      .join('&');
  return scope.api.route('GET', '/feed/section-formula?$qs');
}

/// Animals the server counted but no group covers (design 17's last card).
int _farmUncovered(Map<String, dynamic> data) {
  final totals = FarmJson.map(data['totals']);
  final animals = FarmJson.integer(totals['animals']) ?? 0;
  final covered = FarmJson.integer(totals['coveredAnimals']) ?? 0;
  final rest = animals - covered;
  return rest > 0 ? rest : 0;
}

/// The five group cards (design 17).
class FarmGroupRationListPage extends StatelessWidget {
  const FarmGroupRationListPage({required this.scope, super.key});
  final FarmScope scope;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    return Scaffold(
      backgroundColor: PdColors.bg,
      body: Column(
        children: [
          PdHeader(
            title: copy('দলের রেশন', 'Group rations'),
            subtitle: copy(
              'কোন দলের মিশ্রণ বানাবেন?',
              'Which group’s mix will you build?',
            ),
            onBack: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: FarmAsync<Map<String, dynamic>>(
              copy: copy,
              load: () => scope.api.route(
                'GET',
                '/feed/farm-plan?farmId=${Uri.encodeComponent(scope.farmId)}',
              ),
              builder: (data, reload) {
                final rows = {
                  for (final raw in FarmJson.rows(data, 'groups'))
                    FarmJson.text(raw['group']): raw,
                };
                return PdBody(
                  children: [
                    Text(
                      copy(
                        'একই রকম প্রাণীর জন্য একবার মিশ্রণ বানান। কে কত কেজি খাবে, অ্যাপ আলাদা করে বলে দেবে।',
                        'Build one mix for similar animals. The app works out how much each one eats.',
                      ),
                      style: const TextStyle(
                        fontSize: 14,
                        height: 21 / 14,
                        color: PdColors.muted,
                      ),
                    ),
                    for (final group in _farmGroups)
                      _FarmGroupCard(
                        scope: scope,
                        group: group,
                        raw: rows[group] ?? const {},
                        onDone: reload,
                      ),
                    if (_farmUncovered(data) > 0)
                      PdCard(
                        child: InkWell(
                          onTap: () =>
                              FarmNav.open(context, scope, FarmPage.animalList),
                          child: Row(
                            children: [
                              PdIconTile(
                                icon: Icons.help_outline_rounded,
                                tone: PdTone.neutral,
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      copy(
                                        '${copy.digits('${_farmUncovered(data)}')}টি প্রাণী কোনো দলে নেই',
                                        '${_farmUncovered(data)} animals in no group',
                                      ),
                                      style: const TextStyle(
                                        fontSize: 15.5,
                                        height: 22 / 15.5,
                                        fontWeight: FontWeight.w700,
                                        color: PdColors.ink,
                                      ),
                                    ),
                                    Text(
                                      copy(
                                        'দল ঠিক করলে রেশনে আসবে',
                                        'Set the group and they join a ration',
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
                                color: PdColors.muted,
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}

class _FarmGroupCard extends StatelessWidget {
  const _FarmGroupCard({
    required this.scope,
    required this.group,
    required this.raw,
    required this.onDone,
  });
  final FarmScope scope;
  final String group;
  final Map<String, dynamic> raw;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final head = FarmJson.integer(raw['headCount']) ?? 0;
    final saved = FarmJson.flag(raw['saved']);
    final mixKg = FarmJson.number(raw['mixKgPerDay']);
    final (icon, tone) = _farmGroupStyle(group);
    final detail = head == 0
        ? copy('এই দলে প্রাণী নেই', 'No animals in this group')
        : [
            copy('${copy.digits('$head')}টি প্রাণী', '$head animals'),
            if (saved && mixKg != null && mixKg > 0)
              copy(
                'দিনে ${pdAmount(mixKg, bengali: copy.bengali)}',
                '${pdAmount(mixKg, bengali: false)} a day',
              )
            else
              copy('মিশ্রণ বানানো হয়নি', 'No mix yet'),
          ].join(' · ');
    return PdCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PdIconTile(icon: icon, tone: tone),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            _farmGroupLabel(group, copy),
                            style: const TextStyle(
                              fontSize: 17,
                              height: 24 / 17,
                              fontWeight: FontWeight.w700,
                              color: PdColors.ink,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        PdStatusChip(
                          saved
                              ? copy('চলছে', 'Running')
                              : copy('বানানো হয়নি', 'Not built'),
                          tone: saved ? PdTone.ok : PdTone.warn,
                        ),
                      ],
                    ),
                    Text(
                      _farmGroupDesc(group, copy),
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
          const SizedBox(height: 12),
          Text(
            detail,
            style: const TextStyle(
              fontSize: 13.5,
              height: 20 / 13.5,
              color: PdColors.muted,
            ),
          ),
          const SizedBox(height: 10),
          if (head == 0)
            PdButton(
              label: copy('প্রাণী যোগ করুন', 'Add animals'),
              icon: Icons.person_add_alt_1_rounded,
              kind: PdButtonKind.outline,
              small: true,
              onPressed: () async {
                await FarmNav.open(
                  context,
                  scope,
                  FarmPage.groupAddAnimals,
                  group: group,
                );
                onDone();
              },
            )
          else if (saved)
            PdButton(
              label: copy('মিশ্রণ দেখুন', 'See the mix'),
              icon: Icons.visibility_rounded,
              kind: PdButtonKind.outline,
              small: true,
              onPressed: () async {
                await FarmNav.open(
                  context,
                  scope,
                  FarmPage.groupHome,
                  group: group,
                );
                onDone();
              },
            )
          else
            PdButton(
              label: copy('মিশ্রণ বানান', 'Build the mix'),
              icon: Icons.blender_rounded,
              small: true,
              onPressed: () async {
                await FarmNav.open(
                  context,
                  scope,
                  FarmPage.groupMixCreate,
                  group: group,
                );
                onDone();
              },
            ),
        ],
      ),
    );
  }
}

/// The four steps of one group's mix (design 18/40-43 → 21 → 22 → 23).
class FarmGroupMixCreatePage extends StatefulWidget {
  const FarmGroupMixCreatePage({
    required this.scope,
    required this.group,
    this.startStep = 0,
    super.key,
  });
  final FarmScope scope;
  final String group;
  final int startStep;

  @override
  State<FarmGroupMixCreatePage> createState() => _FarmGroupMixCreatePageState();
}

class _FarmGroupMixCreatePageState extends State<FarmGroupMixCreatePage> {
  int step = 0;
  bool loading = true;
  String? error;
  List<Map<String, dynamic>> members = const [];
  List<Map<String, dynamic>> milkCalves = const [];
  int head = 0;
  final Set<String> excludedAnimals = <String>{};
  final Set<String> excludedCodes = <String>{};
  List<Map<String, dynamic>> library = const [];
  final Map<String, Map<String, dynamic>> stock = {};
  bool libraryLoaded = false;
  bool byDays = true;
  int days = 7;
  double batchKg = 50;
  String tier = 'BALANCED';
  Map<String, dynamic>? preview;

  /// Why the last working-out failed; shown on step 3, which stays open.
  String? previewError;

  /// The three kinds with the server's own yes / no, kept when one kind fails
  /// so the farmer can still pick another.
  List<Map<String, dynamic>> tiers = const [
    {'tier': 'ECONOMY', 'ok': true},
    {'tier': 'BALANCED', 'ok': true},
    {'tier': 'HIGH', 'ok': true},
  ];
  bool busy = false;
  int _request = 0;
  Timer? _debounce;

  FarmScope get scope => widget.scope;
  FarmCopy get copy => scope.copy;

  @override
  void initState() {
    super.initState();
    step = widget.startStep;
    _loadMembers();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    super.dispose();
  }

  Future<void> _loadMembers() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final data = await _farmSectionFormula(
        scope,
        widget.group,
        query: const {'members': '1'},
      );
      if (!mounted) return;
      final rows = FarmJson.rows(data, 'members');
      setState(() {
        members = rows;
        milkCalves = FarmJson.rows(data, 'milkCalves');
        head = FarmJson.integer(data['headCount']) ?? rows.length;
        excludedAnimals.removeWhere(
          (id) => !rows.any((r) => FarmJson.text(r['animalId']) == id),
        );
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

  /// The store is edited on its own page, so its feeds are read again after.
  Future<void> _openStore() async {
    await FarmNav.open(context, scope, FarmPage.feedStock);
    if (!mounted) return;
    setState(() => libraryLoaded = false);
    await _loadLibrary();
  }

  Future<void> _loadLibrary() async {
    if (libraryLoaded) return;
    try {
      final results = await Future.wait([
        _farmSectionFormula(scope, widget.group, query: const {'library': '1'}),
        scope.api.route('GET', '/feed/store'),
      ]);
      if (!mounted) return;
      final rows = FarmJson.rows(results[0], 'library');
      final items = FarmJson.rows(results[1], 'items');
      setState(() {
        library = rows;
        stock.clear();
        for (final item in items) {
          stock[FarmJson.text(item['code'])] = item;
        }
        libraryLoaded = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => error = _farmLoadFail(e, copy));
    }
  }

  List<String> get _chosen => [
    for (final raw in members)
      if (FarmJson.flag(raw['ready']) &&
          !excludedAnimals.contains(FarmJson.text(raw['animalId'])))
        FarmJson.text(raw['animalId']),
  ];

  Map<String, dynamic> _body({required bool save}) => {
    'farmId': scope.farmId,
    'group': widget.group,
    'tier': tier,
    'breedGroup': 'CROSSBRED',
    if (excludedCodes.isNotEmpty) 'excludeCodes': excludedCodes.toList(),
    if (excludedAnimals.isNotEmpty)
      'excludeAnimalIds': excludedAnimals.toList(),
    if (byDays) 'batchDays': days else 'batchKg': batchKg,
    'save': save,
  };

  /// Works the mix out without saving it (the sizes and nutrients the farmer
  /// previews). Returns whether this request brought a mix.
  Future<bool> _preview() async {
    _debounce?.cancel();
    final request = ++_request;
    setState(() {
      busy = true;
      previewError = null;
    });
    try {
      final data = await scope.api.route(
        'POST',
        '/feed/section-formula',
        _body(save: false),
      );
      if (!mounted || request != _request) return false;
      final rows = FarmJson.rows(data, 'tiers');
      setState(() {
        preview = data;
        if (rows.isNotEmpty) tiers = rows;
        busy = false;
      });
      return true;
    } catch (e) {
      if (!mounted || request != _request) return false;
      final rows = e is ApiException
          ? FarmJson.rows(e.details, 'tiers')
          : const <Map<String, dynamic>>[];
      setState(() {
        // An old total must not stand beside a new choice that failed.
        preview = null;
        if (rows.isNotEmpty) tiers = rows;
        busy = false;
        previewError = _farmLoadFail(e, copy);
      });
      return false;
    }
  }

  void _laterPreview() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), _preview);
  }

  Future<void> _save() async {
    setState(() => busy = true);
    try {
      await scope.api.route('POST', '/feed/section-formula', _body(save: true));
      if (!mounted) return;
      setState(() => busy = false);
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      setState(() => busy = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_farmFail(e, copy))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final label = _farmGroupLabel(widget.group, copy);
    if (loading) {
      return _frame(
        title: copy('দলের মিশ্রণ বানান', 'Build the group mix'),
        subtitle: label,
        children: const [PdLoading()],
      );
    }
    if (error != null) {
      return _frame(
        title: copy('দলের মিশ্রণ বানান', 'Build the group mix'),
        subtitle: label,
        children: [
          PdError(
            message: error!,
            onRetry: () {
              setState(() => error = null);
              if (step == 0) {
                _loadMembers();
              } else {
                _loadLibrary();
              }
            },
          ),
        ],
      );
    }
    return switch (step) {
      0 => _stepMembers(label),
      1 => _stepFeeds(label),
      2 => _stepAmount(label),
      _ => _stepResult(label),
    };
  }

  Widget _frame({
    required String title,
    String? subtitle,
    required List<Widget> children,
    Widget? footer,
    VoidCallback? onBack,
    String? stepTitle,
    int? stepNo,
  }) => Scaffold(
    backgroundColor: PdColors.bg,
    body: Column(
      children: [
        PdHeader(
          title: title,
          subtitle: subtitle,
          onBack: onBack ?? () => Navigator.of(context).pop(),
        ),
        Expanded(
          child: PdBody(
            children: [
              if (stepTitle != null && stepNo != null) ...[
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        stepTitle,
                        style: const TextStyle(
                          fontSize: 16,
                          height: 23 / 16,
                          fontWeight: FontWeight.w700,
                          color: PdColors.ink,
                        ),
                      ),
                    ),
                    Text(
                      copy(
                        'ধাপ ${copy.digits('$stepNo')} / ${copy.digits('4')}',
                        'Step $stepNo / 4',
                      ),
                      style: const TextStyle(
                        fontSize: 13.5,
                        color: PdColors.muted,
                      ),
                    ),
                  ],
                ),
                PdSteps(current: stepNo, total: 4),
              ],
              ...children,
            ],
          ),
        ),
        ?footer,
      ],
    ),
  );

  // -------------------------------------------------------------- step 1

  Widget _stepMembers(String label) {
    final ready = [
      for (final raw in members)
        if (FarmJson.flag(raw['ready'])) raw,
    ];
    final waiting = [
      for (final raw in members)
        if (!FarmJson.flag(raw['ready'])) raw,
    ];
    final chosen = _chosen.length;
    return _frame(
      title: copy('দলের মিশ্রণ বানান', 'Build the group mix'),
      subtitle: label,
      stepTitle: copy('দলে কে কে থাকবে?', 'Who is in the group?'),
      stepNo: 1,
      footer: PdStickyFooter(
        top: Text(
          copy(
            '${copy.digits('$chosen')}টি প্রাণী নিয়ে হিসাব হবে',
            '$chosen animals will be counted',
          ),
          style: const TextStyle(fontSize: 14, color: PdColors.muted),
        ),
        child: PdButton(
          label: copy(
            'এই ${copy.digits('$chosen')}টি নিয়ে এগোন',
            'Continue with $chosen',
          ),
          icon: Icons.arrow_forward_rounded,
          onPressed: chosen == 0
              ? null
              : () async {
                  setState(() => step = 1);
                  await _loadLibrary();
                },
        ),
      ),
      children: [
        PdCard(
          child: Row(
            children: [
              PdIconTile(
                icon: _farmGroupStyle(widget.group).$1,
                tone: _farmGroupStyle(widget.group).$2,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      copy('$label দল', '$label group'),
                      style: const TextStyle(
                        fontSize: 16,
                        height: 23 / 16,
                        fontWeight: FontWeight.w700,
                        color: PdColors.ink,
                      ),
                    ),
                    Text(
                      [
                        copy(
                          '${copy.digits('$head')}টি প্রাণী',
                          '$head animals',
                        ),
                        copy(
                          '${copy.digits('${ready.length}')}টি তৈরি',
                          '${ready.length} ready',
                        ),
                        if (waiting.isNotEmpty)
                          copy(
                            '${copy.digits('${waiting.length}')}টির তথ্য বাকি',
                            '${waiting.length} need details',
                          ),
                      ].join(' · '),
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
        if (ready.isNotEmpty) ...[
          PdSectionTitle(
            copy(
              'তৈরি (${copy.digits('${ready.length}')})',
              'Ready (${ready.length})',
            ),
          ),
          for (final raw in ready)
            _FarmMemberCard(
              scope: scope,
              raw: raw,
              selected: !excludedAnimals.contains(
                FarmJson.text(raw['animalId']),
              ),
              onToggle: () {
                final id = FarmJson.text(raw['animalId']);
                setState(() {
                  if (!excludedAnimals.add(id)) excludedAnimals.remove(id);
                });
              },
              onFixed: _loadMembers,
            ),
        ],
        if (waiting.isNotEmpty) ...[
          PdSectionTitle(
            copy(
              'আগে তথ্য দিতে হবে (${copy.digits('${waiting.length}')})',
              'Need details first (${waiting.length})',
            ),
          ),
          for (final raw in waiting)
            _FarmMemberCard(
              scope: scope,
              raw: raw,
              selected: false,
              onToggle: null,
              onFixed: _loadMembers,
            ),
        ],
        PdButton(
          label: switch (widget.group) {
            'CALF' => copy('আরও বাছুর দলে আনুন', 'Bring more calves in'),
            _ => copy('আরও প্রাণী দলে আনুন', 'Bring more animals in'),
          },
          icon: Icons.person_add_alt_1_rounded,
          kind: PdButtonKind.outline,
          onPressed: () async {
            await FarmNav.open(
              context,
              scope,
              FarmPage.groupAddAnimals,
              group: widget.group,
            );
            await _loadMembers();
          },
        ),
        if (widget.group == 'CALF' && milkCalves.isNotEmpty)
          PdNotice(
            title: copy(
              'দুধ খাওয়া বাছুর এই দলে নয়',
              'Milk calves are not in this group',
            ),
            body: copy(
              '৩ মাসের কম বয়স বা ৭৫ কেজির কম ওজন হলে দুধ ও স্টার্টারের আলাদা তালিকা হবে।',
              'Under 3 months or under 75 kg, a calf gets milk and starter instead.',
            ),
            tone: PdTone.warn,
            icon: Icons.info_outline_rounded,
          ),
        if (widget.group == 'CALF' && milkCalves.isNotEmpty)
          PdButton(
            label: copy('দুধ খাওয়া বাছুরের খাবার', 'Milk calf feeding'),
            icon: Icons.child_care_rounded,
            kind: PdButtonKind.outline,
            small: true,
            onPressed: () => FarmNav.open(context, scope, FarmPage.milkCalves),
          ),
      ],
    );
  }

  // -------------------------------------------------------------- step 2

  Widget _stepFeeds(String label) {
    final roughage = <Map<String, dynamic>>[];
    final concentrate = <Map<String, dynamic>>[];
    for (final raw in library) {
      final code = FarmJson.text(raw['code']);
      // The formula's own class decides; the store row is only a fallback.
      final klass = FarmJson.text(
        raw['klass'],
        FarmJson.text(stock[code]?['klass']),
      );
      (_farmRoughageGroups.contains(klass) ? roughage : concentrate).add(raw);
    }
    final chosen = _chosen.length;
    return _frame(
      title: copy('দলের মিশ্রণ বানান', 'Build the group mix'),
      subtitle:
          '${_farmGroupLabel(widget.group, copy)} · ${copy('${copy.digits('$chosen')}টি প্রাণী', '$chosen animals')}',
      stepTitle: copy(
        'কোন খাবার দিয়ে মিশ্রণ হবে?',
        'Which feeds go in the mix?',
      ),
      stepNo: 2,
      onBack: () => setState(() => step = 0),
      footer: PdStickyFooter(
        child: Row(
          children: [
            SizedBox(
              width: 112,
              child: PdButton(
                label: copy('পেছনে', 'Back'),
                kind: PdButtonKind.outline,
                onPressed: () => setState(() => step = 0),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: PdButton(
                label: copy('পরের ধাপ', 'Next step'),
                icon: Icons.arrow_forward_rounded,
                onPressed: () {
                  setState(() => step = 2);
                  _laterPreview();
                },
              ),
            ),
          ],
        ),
      ),
      children: [
        if (!libraryLoaded)
          const PdLoading()
        else if (library.isEmpty)
          PdEmpty(
            title: copy('ভাণ্ডারে খাবার নেই', 'No feeds in the store'),
            body: copy(
              'আগে খাবারের ভাণ্ডারে খাবার যোগ করুন।',
              'Add feeds to the store first.',
            ),
            icon: Icons.inventory_2_rounded,
            actionLabel: copy('ভাণ্ডার খুলুন', 'Open the store'),
            onAction: _openStore,
          )
        else ...[
          PdBanner(
            message: copy(
              'মিশ্রণে শুধু দানাদার থাকে। ঘাস-খড় প্রতিটি প্রাণীর জন্য আলাদা দেখাবে।',
              'Only concentrates go in the mix. Grass and straw stay per animal.',
            ),
          ),
          PdSectionTitle(
            copy('দানাদার', 'Concentrates'),
            action: copy('ভাণ্ডার খুলুন', 'Open the store'),
            onAction: _openStore,
          ),
          PdCard(
            flush: true,
            child: Column(
              children: [
                for (final raw in concentrate)
                  _FarmFeedPickRow(
                    scope: scope,
                    raw: raw,
                    item: stock[FarmJson.text(raw['code'])],
                    selected: !excludedCodes.contains(
                      FarmJson.text(raw['code']),
                    ),
                    onToggle: () {
                      final code = FarmJson.text(raw['code']);
                      setState(() {
                        if (!excludedCodes.add(code)) {
                          excludedCodes.remove(code);
                        }
                      });
                    },
                  ),
              ],
            ),
          ),
          if (roughage.isNotEmpty) ...[
            PdSectionTitle(copy('ঘাস ও খড়', 'Grass & straw')),
            PdCard(
              flush: true,
              child: Column(
                children: [
                  for (final raw in roughage)
                    _FarmFeedPickRow(
                      scope: scope,
                      raw: raw,
                      item: stock[FarmJson.text(raw['code'])],
                      selected: !excludedCodes.contains(
                        FarmJson.text(raw['code']),
                      ),
                      onToggle: () {
                        final code = FarmJson.text(raw['code']);
                        setState(() {
                          if (!excludedCodes.add(code)) {
                            excludedCodes.remove(code);
                          }
                        });
                      },
                    ),
                ],
              ),
            ),
          ],
        ],
      ],
    );
  }

  // -------------------------------------------------------------- step 3

  Widget _stepAmount(String label) {
    final chart = FarmJson.map(preview?['chart']);
    final chosen = _chosen.length;
    final totalKg = FarmJson.number(chart['totalKg']);
    final chartDays = FarmJson.integer(chart['days']);
    return _frame(
      title: copy('দলের মিশ্রণ বানান', 'Build the group mix'),
      subtitle:
          '${_farmGroupLabel(widget.group, copy)} · ${copy('${copy.digits('$chosen')}টি প্রাণী', '$chosen animals')}',
      stepTitle: copy('কতদিনের মিশ্রণ বানাবেন?', 'How much mix do you need?'),
      stepNo: 3,
      onBack: () => setState(() => step = 1),
      footer: PdStickyFooter(
        child: Row(
          children: [
            SizedBox(
              width: 112,
              child: PdButton(
                label: copy('পেছনে', 'Back'),
                kind: PdButtonKind.outline,
                onPressed: () => setState(() => step = 1),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: PdButton(
                label: copy('মিশ্রণ হিসাব করুন', 'Work the mix out'),
                icon: Icons.calculate_rounded,
                busy: busy,
                onPressed: busy
                    ? null
                    : () async {
                        final ok = await _preview();
                        if (ok && mounted) setState(() => step = 3);
                      },
              ),
            ),
          ],
        ),
      ),
      children: [
        PdSegmented(
          values: [
            copy('দিন হিসাবে', 'By days'),
            copy('কেজি হিসাবে', 'By kilos'),
          ],
          index: byDays ? 0 : 1,
          icons: const [Icons.event_rounded, Icons.scale_rounded],
          onChanged: (i) {
            setState(() => byDays = i == 0);
            _laterPreview();
          },
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            if (byDays)
              for (final d in const [3, 7, 10, 15])
                PdChoiceChip(
                  label: copy('${copy.digits('$d')} দিন', '$d days'),
                  selected: days == d,
                  onTap: () {
                    setState(() => days = d);
                    _laterPreview();
                  },
                )
            else
              for (final kg in const [25.0, 50.0, 100.0, 200.0])
                PdChoiceChip(
                  label: pdAmount(kg, bengali: copy.bengali),
                  selected: batchKg == kg,
                  onTap: () {
                    setState(() => batchKg = kg);
                    _laterPreview();
                  },
                ),
          ],
        ),
        PdCard(
          child: Column(
            children: [
              Text(
                copy('মোট মিশ্রণ লাগবে', 'Mix needed in total'),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 14,
                  height: 20 / 14,
                  color: PdColors.muted,
                ),
              ),
              Text(
                totalKg == null
                    ? copy.text(null)
                    : copy.digits(_farmFigure(totalKg)),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 42,
                  height: 58 / 42,
                  fontWeight: FontWeight.w700,
                  color: PdColors.ink,
                ),
              ),
              Text(
                [
                  if (chosen > 0)
                    copy(
                      '${copy.digits('$chosen')}টি প্রাণী',
                      '$chosen animals',
                    ),
                  if (chartDays != null)
                    copy('${copy.digits('$chartDays')} দিন', '$chartDays days'),
                ].join(' · '),
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: 13.5,
                  height: 20 / 13.5,
                  color: PdColors.muted,
                ),
              ),
            ],
          ),
        ),
        if (busy)
          PdBanner(
            message: copy(
              'হিসাব হচ্ছে। প্রাণী বেশি হলে এক মিনিটের মতো লাগতে পারে।',
              'Working it out. A large group can take about a minute.',
            ),
          ),
        if (previewError != null)
          PdNotice(
            title: copy('মিশ্রণ হিসাব হয়নি', 'The mix was not worked out'),
            body: previewError!,
            tone: PdTone.warn,
            icon: Icons.error_outline_rounded,
          ),
        PdSectionTitle(copy('রেশনের ধরন', 'Ration type')),
        for (final raw in tiers)
          _FarmTierCard(
            copy: copy,
            raw: raw,
            selected: tier == FarmJson.text(raw['tier']),
            onTap: FarmJson.flag(raw['ok'])
                ? () {
                    setState(() => tier = FarmJson.text(raw['tier']));
                    _laterPreview();
                  }
                : null,
          ),
        PdNotice(
          title: copy('একবারে বেশি নয়', 'Not too much at once'),
          body: copy(
            'একবারে এমন পরিমাণ বানান, যা ভালো থাকতে থাকতে শেষ হবে। ভেজা জায়গায় রাখবেন না।',
            'Make only as much as the animals finish while it is still good. Never store it wet.',
          ),
          tone: PdTone.neutral,
          icon: Icons.info_outline_rounded,
        ),
      ],
    );
  }

  // -------------------------------------------------------------- step 4

  Widget _stepResult(String label) {
    final data = preview ?? const <String, dynamic>{};
    final formula = FarmJson.map(data['formula']);
    final mix = FarmJson.rows(formula, 'mix');
    final animals = FarmJson.rows(formula, 'animals');
    final roughage = FarmJson.rows(formula, 'roughageTotals');
    final analysis = FarmJson.rows(data, 'analysis');
    final skipped = FarmJson.rows(data, 'skipped');
    final chart = FarmJson.map(data['chart']);
    final chartLines = FarmJson.rows(chart, 'lines');
    final mixKg = FarmJson.number(formula['mixKgPerDay']);
    final tierRaw = [
      for (final raw in FarmJson.rows(data, 'tiers'))
        if (FarmJson.text(raw['tier']) == tier) raw,
    ];
    final tierRow = tierRaw.isEmpty ? const <String, dynamic>{} : tierRaw.first;
    final dayCost = FarmJson.number(tierRow['costPerDayTk']);
    return _frame(
      title: copy('দলের মিশ্রণ', 'The group mix'),
      subtitle:
          '${_farmGroupLabel(widget.group, copy)} · ${copy('${copy.digits('${animals.length}')}টি প্রাণী', '${animals.length} animals')}',
      stepTitle: copy('মিশ্রণ তৈরি, দেখে নিন', 'The mix is ready'),
      stepNo: 4,
      onBack: () => setState(() => step = 2),
      footer: PdStickyFooter(
        child: Row(
          children: [
            SizedBox(
              width: 112,
              child: PdButton(
                label: copy('বদলান', 'Change'),
                icon: Icons.tune_rounded,
                kind: PdButtonKind.outline,
                onPressed: () => setState(() => step = 2),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: PdButton(
                label: copy('দলের জন্য চালু করুন', 'Start it for the group'),
                icon: Icons.play_arrow_rounded,
                busy: busy,
                onPressed: busy || mix.isEmpty ? null : _save,
              ),
            ),
          ],
        ),
      ),
      children: [
        if (mix.isEmpty)
          PdEmpty(
            title: copy('মিশ্রণ তৈরি হয়নি', 'The mix could not be built'),
            body: copy(
              'খাবারের তালিকা বা প্রাণীর তথ্য বদলে আবার চেষ্টা করুন।',
              'Change the feeds or the animals’ details and try again.',
            ),
            icon: Icons.blender_rounded,
          )
        else ...[
          PdCard(
            child: Row(
              children: [
                Expanded(
                  child: _FarmFigure(
                    value: mixKg == null
                        ? copy.text(null)
                        : pdAmount(mixKg, bengali: copy.bengali),
                    label: copy('দিনে মিশ্রণ', 'Mix a day'),
                  ),
                ),
                Expanded(
                  child: _FarmFigure(
                    value: copy.digits('${animals.length}'),
                    label: copy('প্রাণী', 'Animals'),
                  ),
                ),
                if (dayCost != null)
                  Expanded(
                    child: _FarmFigure(
                      value: copy.digits('৳${_farmFigure(dayCost)}'),
                      label: copy('দিনে খরচ', 'Cost a day'),
                    ),
                  ),
              ],
            ),
          ),
          PdSectionTitle(copy('১০০ ভাগে কী কতটুকু', 'Share of the mix')),
          PdCard(
            flush: true,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.all(14),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: SizedBox(
                      height: 18,
                      child: Row(
                        children: [
                          for (var i = 0; i < mix.length; i++)
                            Expanded(
                              flex:
                                  (FarmJson.number(mix[i]['sharePercent']) ?? 1)
                                      .clamp(0.1, 100)
                                      .round(),
                              child: Container(
                                color:
                                    _farmMixColors[i % _farmMixColors.length],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
                for (var i = 0; i < mix.length; i++)
                  PdLineRow(
                    leading: Container(
                      width: 12,
                      height: 12,
                      decoration: BoxDecoration(
                        color: _farmMixColors[i % _farmMixColors.length],
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    label: FarmJson.text(
                      mix[i]['nameBn'],
                      FarmJson.text(mix[i]['code']),
                    ),
                    value: copy.digits(
                      '${_farmFigure(FarmJson.number(mix[i]['sharePercent']) ?? 0)}%',
                    ),
                  ),
              ],
            ),
          ),
          if (roughage.isNotEmpty) ...[
            PdSectionTitle(copy('ঘাস ও খড়', 'Grass & straw')),
            PdCard(
              flush: true,
              child: Column(
                children: [
                  for (final raw in roughage)
                    PdLineRow(
                      label: FarmJson.text(
                        raw['nameBn'],
                        FarmJson.text(raw['code']),
                      ),
                      value: pdAmount(
                        FarmJson.number(raw['asFedKg']),
                        bengali: copy.bengali,
                      ),
                    ),
                ],
              ),
            ),
          ],
          if (analysis.isNotEmpty) ...[
            PdSectionTitle(copy('চাহিদা মিটছে?', 'Does it meet the need?')),
            PdCard(
              flush: true,
              child: Column(
                children: [
                  for (final raw in analysis)
                    PdNutrientBar(
                      label: _farmNutrientLabel(
                        FarmJson.text(raw['nutrient']),
                        FarmJson.text(raw['nameBn']),
                        copy,
                      ),
                      code: _farmNutrientCode(FarmJson.text(raw['nutrient'])),
                      tone: _farmNutrientTone(raw),
                      valuePercent: _farmNutrientPercent(raw),
                      minPercent: _farmNutrientMarker(raw),
                      toneLabel: _farmNutrientStatusText(raw, copy),
                    ),
                ],
              ),
            ),
          ],
          PdSectionTitle(
            copy('কে কত কেজি পাবে', 'Who gets how much'),
            action: copy('সব দেখুন', 'See all'),
            onAction: () => FarmNav.open(
              context,
              scope,
              FarmPage.groupMixDetail,
              group: widget.group,
            ),
          ),
          PdCard(
            flush: true,
            child: Column(
              children: [
                for (final raw in animals)
                  PdLineRow(
                    label: _farmMemberName(raw, copy),
                    note: _farmPlanExtra(scope, raw),
                    value: pdAmount(
                      FarmJson.number(raw['mixKgPerDay']),
                      bengali: copy.bengali,
                    ),
                  ),
              ],
            ),
          ),
          if (chartLines.isNotEmpty) ...[
            PdSectionTitle(copy('একটা একটা করে মাপুন', 'Weigh it one by one')),
            PdCard(
              flush: true,
              child: Column(
                children: [
                  for (final raw in chartLines)
                    PdLineRow(
                      label: FarmJson.text(
                        raw['nameBn'],
                        FarmJson.text(raw['code']),
                      ),
                      value: pdAmount(
                        FarmJson.number(raw['kg']),
                        bengali: copy.bengali,
                      ),
                    ),
                ],
              ),
            ),
          ],
          if (skipped.isNotEmpty) ...[
            PdSectionTitle(
              copy('এই প্রাণীরা দলে নেই', 'Animals not in this mix'),
            ),
            for (final raw in skipped)
              PdNotice(
                title: _farmMemberName(raw, copy),
                body: FarmJson.text(raw['messageBn']),
                tone: PdTone.warn,
                icon: Icons.info_outline_rounded,
              ),
          ],
          for (final raw in FarmJson.rows(data, 'fixes'))
            PdNotice(
              title: _farmFixTitle(raw, copy),
              body: _farmFixBody(raw, copy),
              tone: PdTone.warn,
              icon: Icons.lightbulb_outline_rounded,
            ),
          for (final raw in FarmJson.rows(data, 'assumed'))
            PdNotice(
              title: FarmJson.text(raw['label'], copy('অনুমান', 'Assumed')),
              body: FarmJson.text(
                raw['messageBn'],
                FarmJson.text(raw['textBn']),
              ),
              tone: PdTone.neutral,
              icon: Icons.help_outline_rounded,
            ),
        ],
      ],
    );
  }
}

String _farmFixTitle(Map<String, dynamic> raw, FarmCopy copy) {
  final name = _farmNutrientLabel(
    FarmJson.text(raw['nutrient']),
    FarmJson.text(raw['nameBn']),
    copy,
  );
  return FarmJson.text(raw['status']) == 'low'
      ? copy('$name কম', '$name is low')
      : copy('$name বেশি', '$name is high');
}

String _farmFixBody(Map<String, dynamic> raw, FarmCopy copy) {
  String names(String key) => [
    for (final row in FarmJson.rows(raw, key))
      FarmJson.text(row['nameBn'], FarmJson.text(row['code'])),
  ].join(', ');
  final add = names('candidates');
  final cut = names('reduceBn');
  final warn = {
    for (final row in FarmJson.rows(raw, 'candidates'))
      if (FarmJson.text(row['warnBn']).isNotEmpty) FarmJson.text(row['warnBn']),
  }.join(' ');
  return [
    if (add.isNotEmpty)
      copy('যোগ করলে ঠিক হতে পারে: $add।', 'Adding may help: $add.'),
    if (cut.isNotEmpty) copy('কমিয়ে দেখতে পারেন: $cut।', 'Try less of: $cut.'),
    if (warn.isNotEmpty) warn,
    if (add.isEmpty && cut.isEmpty)
      copy(
        'খাবারের তালিকা বদলে আবার হিসাব করুন।',
        'Change the feeds and work it out again.',
      ),
  ].join(' ');
}

const _farmMixColors = [
  Color(0xFFF2A93B),
  Color(0xFFB8742A),
  Color(0xFFD9C08A),
  Color(0xFF7FA650),
  Color(0xFF0B6B57),
  Color(0xFF5B7FA8),
];

class _FarmFigure extends StatelessWidget {
  const _FarmFigure({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
    children: [
      Text(
        value,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 18,
          height: 26 / 18,
          fontWeight: FontWeight.w700,
          color: PdColors.ink,
        ),
      ),
      Text(
        label,
        textAlign: TextAlign.center,
        style: const TextStyle(
          fontSize: 12.5,
          height: 18 / 12.5,
          color: PdColors.muted,
        ),
      ),
    ],
  );
}

class _FarmMemberCard extends StatelessWidget {
  const _FarmMemberCard({
    required this.scope,
    required this.raw,
    required this.selected,
    required this.onToggle,
    required this.onFixed,
  });
  final FarmScope scope;
  final Map<String, dynamic> raw;
  final bool selected;
  final VoidCallback? onToggle;
  final Future<void> Function() onFixed;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final id = FarmJson.text(raw['animalId']);
    final ready = FarmJson.flag(raw['ready']);
    final action = FarmJson.text(raw['action']);
    final reason = FarmJson.text(raw['reasonBn']);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: PdCard(
        selected: selected,
        onTap: onToggle,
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
                        FarmJson.text(raw['name'], copy('নামহীন', 'Unnamed')),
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
                    _farmWeightLine(raw, copy, reason: ready ? null : reason),
                    style: TextStyle(
                      fontSize: 13.5,
                      height: 20 / 13.5,
                      color: ready ? PdColors.muted : PdColors.errorInk,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (ready)
              _FarmTick(on: selected)
            else if (action.isNotEmpty && action != 'null')
              PdButton(
                label: _farmActionLabel(action, copy),
                kind: PdButtonKind.outline,
                small: true,
                expand: false,
                onPressed: () async {
                  await FarmNav.open(context, scope, switch (action) {
                    'WEIGH' => FarmPage.weightEntry,
                    'PREGNANCY' => FarmPage.animalBreeding,
                    _ => FarmPage.animalProfile,
                  }, animalId: id);
                  await onFixed();
                },
              ),
          ],
        ),
      ),
    );
  }
}

String _farmActionLabel(String action, FarmCopy copy) => switch (action) {
  'WEIGH' => copy('মাপুন', 'Weigh'),
  'PREGNANCY' => copy('জানান', 'Tell us'),
  _ => copy('দেখুন', 'Open'),
};

class _FarmTick extends StatelessWidget {
  const _FarmTick({required this.on});
  final bool on;

  @override
  Widget build(BuildContext context) => Container(
    width: 28,
    height: 28,
    decoration: BoxDecoration(
      color: on ? PdColors.primary : Colors.white,
      borderRadius: BorderRadius.circular(9),
      border: Border.all(
        color: on ? PdColors.primary : PdColors.fieldBorder,
        width: 1.5,
      ),
    ),
    child: on
        ? const Icon(Icons.check_rounded, size: 20, color: Colors.white)
        : null,
  );
}

class _FarmFeedPickRow extends StatelessWidget {
  const _FarmFeedPickRow({
    required this.scope,
    required this.raw,
    required this.item,
    required this.selected,
    required this.onToggle,
  });
  final FarmScope scope;
  final Map<String, dynamic> raw;
  final Map<String, dynamic>? item;
  final bool selected;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final name = FarmJson.text(raw['nameBn'], FarmJson.text(raw['code']));
    final onHand = FarmJson.number(item?['onHandKg']);
    final price = FarmJson.number(item?['priceTkPerKg']);
    final own = FarmJson.flag(raw['own']);
    final stockLine = own && (onHand ?? 0) <= 0
        ? copy('নিজের আছে', 'Our own')
        : (onHand ?? 0) <= 0
        ? copy('মজুদ নেই, কিনতে হবে', 'None in store, buy it')
        : copy(
            'মজুদ ${pdAmount(onHand, bengali: copy.bengali)}',
            'In store: ${pdAmount(onHand, bengali: false)}',
          );
    return InkWell(
      onTap: onToggle,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: PdColors.rowLine)),
        ),
        child: Row(
          children: [
            _FarmTick(on: selected),
            const SizedBox(width: 12),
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
                    selected ? stockLine : copy('এবার দেব না', 'Not this time'),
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
            if (own)
              PdStatusChip(copy('নিজের', 'Own'), tone: PdTone.ok)
            else if (price != null)
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    copy.digits('৳${_farmFigure(price)}'),
                    style: const TextStyle(
                      fontSize: 16,
                      height: 23 / 16,
                      fontWeight: FontWeight.w700,
                      color: PdColors.ink,
                    ),
                  ),
                  Text(
                    copy('প্রতি কেজি', 'per kg'),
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
    );
  }
}

class _FarmTierCard extends StatelessWidget {
  const _FarmTierCard({
    required this.copy,
    required this.raw,
    required this.selected,
    required this.onTap,
  });
  final FarmCopy copy;
  final Map<String, dynamic> raw;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tier = FarmJson.text(raw['tier']);
    final ok = FarmJson.flag(raw['ok']);
    final cost = FarmJson.number(raw['costPerDayTk']);
    final unavailable = FarmJson.integer(raw['unavailable']) ?? 0;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Opacity(
        opacity: ok ? 1 : 0.55,
        child: PdCard(
          selected: selected,
          onTap: onTap,
          child: Row(
            children: [
              PdIconTile(
                icon: _farmTierIcon(tier),
                tone: selected ? PdTone.ok : PdTone.neutral,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      FarmJson.text(raw['labelBn'], _farmTierLabel(tier, copy)),
                      style: const TextStyle(
                        fontSize: 16,
                        height: 23 / 16,
                        fontWeight: FontWeight.w700,
                        color: PdColors.ink,
                      ),
                    ),
                    Text(
                      ok
                          ? [
                              _farmTierNote(tier, copy),
                              if (cost != null)
                                copy(
                                  'দিনে ${copy.digits('৳${_farmFigure(cost)}')}',
                                  '৳${_farmFigure(cost)} a day',
                                ),
                            ].join(' · ')
                          : copy(
                              'এই প্রাণীদের জন্য এই ধরন সম্ভব নয়',
                              'Not possible for these animals',
                            ),
                      style: const TextStyle(
                        fontSize: 13.5,
                        height: 20 / 13.5,
                        color: PdColors.muted,
                      ),
                    ),
                    if (ok && unavailable > 0)
                      Text(
                        copy(
                          '${copy.digits('$unavailable')}টি প্রাণীর জন্য হবে না',
                          'Not for $unavailable animals',
                        ),
                        style: const TextStyle(
                          fontSize: 13,
                          height: 19 / 13,
                          color: PdColors.warnInk,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? PdColors.primary : Colors.transparent,
                  border: Border.all(
                    color: selected ? PdColors.primary : PdColors.fieldBorder,
                    width: 1.5,
                  ),
                ),
                child: selected
                    ? const Icon(
                        Icons.check_rounded,
                        size: 16,
                        color: Colors.white,
                      )
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _farmTierNote(String tier, FarmCopy copy) => switch (tier) {
  'ECONOMY' => copy('চাহিদা মিটবে, খরচ কম', 'Meets the need, costs less'),
  'HIGH' => copy('দ্রুত ওজন বাড়াতে', 'For faster weight gain'),
  _ => copy('বেশির ভাগ খামারের জন্য ভালো', 'Good for most farms'),
};

IconData _farmTierIcon(String tier) => switch (tier) {
  'ECONOMY' => Icons.savings_rounded,
  'HIGH' => Icons.trending_up_rounded,
  _ => Icons.balance_rounded,
};

String _farmMemberName(Map<String, dynamic> raw, FarmCopy copy) {
  final name = FarmJson.text(raw['name']);
  final tag = FarmJson.text(raw['tagNumber']);
  if (name.isNotEmpty && tag.isNotEmpty) return '$name · $tag';
  if (name.isNotEmpty) return name;
  if (tag.isNotEmpty) return tag;
  return FarmJson.text(raw['label'], copy('প্রাণী', 'Animal'));
}

/// Only the server's own weight line; nothing is invented here.
String _farmPlanExtra(FarmScope scope, Map<String, dynamic> raw) {
  final kg = FarmJson.number(raw['weightKg']);
  return kg == null ? '' : pdAmount(kg, bengali: scope.copy.bengali);
}

String _farmNutrientLabel(String key, String serverBn, FarmCopy copy) =>
    switch (key) {
      'me' => copy('শক্তি', 'Energy'),
      'cp' => copy('প্রোটিন', 'Protein'),
      'ndf' => copy('আঁশ', 'Fibre'),
      'ca' => copy('ক্যালসিয়াম', 'Calcium'),
      'p' => copy('ফসফরাস', 'Phosphorus'),
      'tdn' => 'TDN',
      _ => serverBn.isEmpty ? key : serverBn,
    };

String _farmNutrientCode(String key) => switch (key) {
  'me' => 'ME',
  'cp' => 'CP',
  'ndf' => 'NDF',
  'ca' => 'Ca',
  'p' => 'P',
  'tdn' => 'TDN',
  _ => key.toUpperCase(),
};

/// Bar width as a share of the standard's ceiling (display only).
double? _farmNutrientPercent(Map<String, dynamic> raw) {
  final avg = FarmJson.number(raw['avg']);
  final max = FarmJson.number(raw['max']);
  final min = FarmJson.number(raw['min']);
  final scale = max ?? (min == null ? null : min * 1.5);
  if (avg == null || scale == null || scale <= 0) return null;
  return (avg / scale * 100).clamp(0, 100).toDouble();
}

double? _farmNutrientMarker(Map<String, dynamic> raw) {
  final min = FarmJson.number(raw['min']);
  final max = FarmJson.number(raw['max']);
  final scale = max ?? (min == null ? null : min * 1.5);
  if (min == null || scale == null || scale <= 0) return null;
  return (min / scale * 100).clamp(0, 100).toDouble();
}

PdTone _farmNutrientTone(Map<String, dynamic> raw) {
  final met = FarmJson.integer(raw['metCount']) ?? 0;
  final total = FarmJson.integer(raw['total']) ?? 0;
  final avg = FarmJson.number(raw['avg']);
  final min = FarmJson.number(raw['min']);
  final max = FarmJson.number(raw['max']);
  if (avg == null) return PdTone.neutral;
  if (min != null && avg < min) return PdTone.error;
  if (max != null && avg > max) return PdTone.warn;
  return met >= total ? PdTone.ok : PdTone.warn;
}

String _farmNutrientStatusText(Map<String, dynamic> raw, FarmCopy copy) {
  final met = FarmJson.integer(raw['metCount']) ?? 0;
  final total = FarmJson.integer(raw['total']) ?? 0;
  if (total == 0) return copy('তথ্য নেই', 'No data');
  if (met >= total) {
    return copy('${copy.digits('$total')}টিই ঠিক', 'All $total fine');
  }
  final short = total - met;
  return copy(
    '${copy.digits('$met')}টি ঠিক, ${copy.digits('$short')}টির ঠিক নেই',
    '$met fine, $short off',
  );
}

// --------------------------------------------------------------- page 26

/// The group while its mix is running: what is in store, today's feedings and
/// the way into every other group page. Numbers come from `/feed/mix` and
/// `/feed/today`; only the slot share (percent × the group's kg a day) is worked
/// out here.
class FarmGroupHomePage extends StatefulWidget {
  const FarmGroupHomePage({
    required this.scope,
    required this.group,
    super.key,
  });
  final FarmScope scope;
  final String group;

  @override
  State<FarmGroupHomePage> createState() => _FarmGroupHomePageState();
}

class _FarmGroupHomePageState extends State<FarmGroupHomePage> {
  Map<String, dynamic>? mix;
  Map<String, dynamic>? today;
  Map<String, dynamic>? plan;
  String? error;
  bool loading = true;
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
      final farm = Uri.encodeComponent(scope.farmId);
      final results = await Future.wait([
        scope.api.route('GET', '/feed/mix?farmId=$farm'),
        scope.api.route('GET', '/feed/today?farmId=$farm'),
        scope.api.route('GET', '/feed/farm-plan?farmId=$farm'),
      ]);
      if (!mounted) return;
      setState(() {
        mix = results[0];
        today = results[1];
        plan = results[2];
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

  Map<String, dynamic> get _mixRow => FarmJson.rows(mix, 'groups').firstWhere(
    (r) => FarmJson.text(r['group']) == widget.group,
    orElse: () => const {},
  );

  Map<String, dynamic> get _todayRow =>
      FarmJson.rows(today, 'groups').firstWhere(
        (r) => FarmJson.text(r['group']) == widget.group,
        orElse: () => const {},
      );

  Map<String, dynamic> get _planRow => FarmJson.rows(plan, 'groups').firstWhere(
    (r) => FarmJson.text(r['group']) == widget.group,
    orElse: () => const {},
  );

  @override
  Widget build(BuildContext context) {
    final label = _farmGroupLabel(widget.group, copy);
    return Scaffold(
      backgroundColor: PdColors.bg,
      body: Column(
        children: [
          PdHeader(title: label, onBack: () => Navigator.of(context).pop()),
          Expanded(
            child: loading
                ? const PdLoading()
                : error != null
                ? PdError(message: error!, onRetry: _load)
                : _body(label),
          ),
        ],
      ),
    );
  }

  Widget _body(String label) {
    final row = _mixRow;
    final prepared = FarmJson.number(row['preparedKg']) ?? 0;
    final daysLeft = FarmJson.number(row['daysLeft']);
    final head = FarmJson.integer(row['headCount']) ?? 0;
    final savedMix = FarmJson.flag(row['saved']);
    final status = FarmJson.text(row['status'], 'NONE');
    final review = FarmJson.flag(_planRow['needsReview']);
    final slots = FarmJson.rows(today, 'slots');
    final todayKg = FarmJson.number(_todayRow['mixKgPerDay']);
    return PdBody(
      children: [
        PdCard(
          child: Column(
            children: [
              Row(
                children: [
                  PdIconTile(
                    icon: _farmGroupStyle(widget.group).$1,
                    tone: _farmGroupStyle(widget.group).$2,
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          copy('$label দল', '$label group'),
                          style: const TextStyle(
                            fontSize: 18,
                            height: 26 / 18,
                            fontWeight: FontWeight.w700,
                            color: PdColors.ink,
                          ),
                        ),
                        Text(
                          [
                            copy(
                              '${copy.digits('$head')}টি প্রাণী',
                              '$head animals',
                            ),
                            if (savedMix &&
                                FarmJson.text(_planRow['savedAt']).isNotEmpty)
                              copy(
                                '${pdDate(FarmJson.text(_planRow['savedAt']), bengali: copy.bengali)} থেকে',
                                'since ${pdDate(FarmJson.text(_planRow['savedAt']), bengali: false)}',
                              ),
                          ].join(' · '),
                          style: const TextStyle(
                            fontSize: 13.5,
                            height: 20 / 13.5,
                            color: PdColors.muted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  PdStatusChip(
                    savedMix
                        ? copy('চলছে', 'Running')
                        : copy('বানানো হয়নি', 'Not built'),
                    tone: savedMix ? PdTone.ok : PdTone.warn,
                  ),
                ],
              ),
              if (savedMix) ...[
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        copy(
                          'মিশ্রণ আছে ${pdAmount(prepared, bengali: copy.bengali)}',
                          'In store: ${pdAmount(prepared, bengali: false)}',
                        ),
                        style: const TextStyle(
                          fontSize: 15,
                          height: 22 / 15,
                          fontWeight: FontWeight.w700,
                          color: PdColors.ink,
                        ),
                      ),
                    ),
                    if (daysLeft != null)
                      Text(
                        copy(
                          '${copy.digits(_farmFigure(daysLeft))} দিন চলবে',
                          '${_farmFigure(daysLeft)} days left',
                        ),
                        style: const TextStyle(
                          fontSize: 13.5,
                          height: 20 / 13.5,
                          color: PdColors.muted,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 6),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: SizedBox(
                    height: 12,
                    child: Stack(
                      children: [
                        Container(color: PdColors.line),
                        FractionallySizedBox(
                          widthFactor: daysLeft == null
                              ? 0
                              : (daysLeft / 7).clamp(0, 1).toDouble(),
                          child: Container(
                            color: switch (status) {
                              'RED' => PdColors.lowBar,
                              'YELLOW' => PdColors.accent,
                              _ => PdColors.okBar,
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                if (todayKg != null && todayKg > 0)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      copy(
                        'দিনে ${pdAmount(todayKg, bengali: copy.bengali)} · ${copy.digits('$head')}টি প্রাণী',
                        '${pdAmount(todayKg, bengali: false)} a day · $head animals',
                      ),
                      style: const TextStyle(
                        fontSize: 13.5,
                        height: 20 / 13.5,
                        color: PdColors.muted,
                      ),
                    ),
                  ),
              ],
            ],
          ),
        ),
        if (review)
          PdNotice(
            title: copy('দলে নতুন প্রাণী এসেছে', 'An animal joined the group'),
            body: copy(
              'মিশ্রণ আবার হিসাব করুন, না হলে তার পরিমাণ দেখানো যাবে না।',
              'Work the mix out again, or its amount cannot be shown.',
            ),
            tone: PdTone.warn,
            icon: Icons.refresh_rounded,
          ),
        if (review)
          PdButton(
            label: copy('আবার হিসাব করুন', 'Work it out again'),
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
        PdSectionTitle(copy('আজকের কাজ', 'Today’s feedings')),
        if (slots.isEmpty)
          PdEmpty(
            title: copy('খাওয়ানোর সময় নেই', 'No feeding times yet'),
            body: copy(
              'আগে খাওয়ানোর সময় ঠিক করুন।',
              'Set the feeding times first.',
            ),
            icon: Icons.schedule_rounded,
            actionLabel: copy('খাওয়ানোর পাতা', 'Feeding page'),
            onAction: () => FarmNav.open(context, scope, FarmPage.feeding),
          )
        else
          PdCard(
            flush: true,
            child: Column(
              children: [
                for (final raw in slots)
                  _FarmSlotRow(
                    copy: copy,
                    raw: raw,
                    kg: todayKg == null
                        ? null
                        : todayKg *
                              (FarmJson.number(raw['percent']) ?? 0) /
                              100,
                    onTap: savedMix && !busy
                        ? () => _tick(FarmJson.integer(raw['index']) ?? 0)
                        : null,
                  ),
              ],
            ),
          ),
        const SizedBox(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _FarmGroupTile(
                icon: Icons.groups_rounded,
                tone: PdTone.info,
                title: copy('দলের প্রাণী', 'The group’s animals'),
                meta: copy('যোগ বা বাদ দিন', 'Add or remove'),
                onTap: () async {
                  await FarmNav.open(
                    context,
                    scope,
                    FarmPage.groupAddAnimals,
                    group: widget.group,
                  );
                  await _load();
                },
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _FarmGroupTile(
                icon: Icons.checklist_rounded,
                tone: PdTone.neutral,
                title: copy('মাপার তালিকা', 'Weighing chart'),
                meta: copy('নতুন করে বানান', 'Make it again'),
                onTap: () => FarmNav.open(
                  context,
                  scope,
                  FarmPage.groupMixDetail,
                  group: widget.group,
                ),
              ),
            ),
          ],
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: _FarmGroupTile(
                icon: Icons.tune_rounded,
                tone: PdTone.neutral,
                title: copy('খাবার বদলান', 'Change the feeds'),
                meta: copy('খাবার যোগ বা বাদ', 'Add or remove feeds'),
                onTap: () async {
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
            const SizedBox(width: 10),
            Expanded(
              child: _FarmGroupTile(
                icon: Icons.fact_check_rounded,
                tone: PdTone.warn,
                title: copy('দল চেক করুন', 'Check the group'),
                meta: copy('সবার চাহিদা মিটছে?', 'Does it meet every need?'),
                onTap: () => FarmNav.open(
                  context,
                  scope,
                  FarmPage.groupCheck,
                  group: widget.group,
                ),
              ),
            ),
          ],
        ),
        PdButton(
          label: copy('খাওয়ানোর পাতা', 'Feeding page'),
          icon: Icons.restaurant_rounded,
          kind: PdButtonKind.outline,
          small: true,
          onPressed: () => FarmNav.open(context, scope, FarmPage.feeding),
        ),
      ],
    );
  }

  /// Feeding is recorded for the whole farm's slot, so the affected groups are
  /// shown first.
  Future<void> _tick(int index) async {
    final slots = FarmJson.rows(today, 'slots');
    final slot = slots.firstWhere(
      (r) => FarmJson.integer(r['index']) == index,
      orElse: () => const {},
    );
    final fed = FarmJson.flag(slot['fed']);
    final groups = [
      for (final raw in FarmJson.rows(today, 'groups'))
        if (!fed && (FarmJson.number(raw['mixKgPerDay']) ?? 0) > 0)
          '${FarmJson.text(raw['labelBn'])} '
              '${pdAmount(FarmJson.number(raw['mixKgPerDay']), bengali: copy.bengali)}',
    ];
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(
          fed
              ? copy('টিক তুলে ফেলবেন?', 'Undo this feeding?')
              : copy('এই বেলার খাবার দিয়েছেন?', 'Given this feeding?'),
        ),
        content: Text(
          groups.isEmpty
              ? copy(
                  'পুরো খামারের এই বেলার হিসাব বদলে যাবে।',
                  'This changes the whole farm’s record for this feeding.',
                )
              : copy(
                  'পুরো খামারের এই বেলায় এই দলগুলো একসঙ্গে ধরা হবে:\n${groups.join('\n')}',
                  'These groups are recorded together for this feeding:\n${groups.join('\n')}',
                ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(copy('না', 'No')),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(copy('হ্যাঁ', 'Yes')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => busy = true);
    try {
      await scope.api.route('POST', '/feed/today', {
        'farmId': scope.farmId,
        'slot': index,
        'fed': !fed,
      });
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() => busy = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_farmLoadFail(e, copy))));
    }
  }
}

class _FarmSlotRow extends StatelessWidget {
  const _FarmSlotRow({
    required this.copy,
    required this.raw,
    required this.kg,
    required this.onTap,
  });
  final FarmCopy copy;
  final Map<String, dynamic> raw;
  final double? kg;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final fed = FarmJson.flag(raw['fed']);
    final name = copy(
      '${FarmJson.text(raw['name'])}র খাবার',
      '${FarmJson.text(raw['name'])} feed',
    );
    return InkWell(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: PdColors.rowLine)),
        ),
        child: Row(
          children: [
            PdIconTile(
              icon: fed ? Icons.check_rounded : Icons.schedule_rounded,
              tone: fed ? PdTone.neutral : PdTone.ok,
              size: 32,
            ),
            const SizedBox(width: 12),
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
                  if (kg != null)
                    Text(
                      copy(
                        '${pdAmount(kg, bengali: copy.bengali)} মিশ্রণ',
                        '${pdAmount(kg, bengali: false)} mix',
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
              fed ? copy('হয়েছে', 'Done') : copy('বাকি', 'Pending'),
              tone: fed ? PdTone.ok : PdTone.warn,
            ),
          ],
        ),
      ),
    );
  }
}

class _FarmGroupTile extends StatelessWidget {
  const _FarmGroupTile({
    required this.icon,
    required this.tone,
    required this.title,
    required this.meta,
    required this.onTap,
  });
  final IconData icon;
  final PdTone tone;
  final String title;
  final String meta;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => PdCard(
    onTap: onTap,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PdIconTile(icon: icon, tone: tone, size: 36),
        const SizedBox(height: 8),
        Text(
          title,
          style: const TextStyle(
            fontSize: 16,
            height: 23 / 16,
            fontWeight: FontWeight.w700,
            color: PdColors.ink,
          ),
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
  );
}

// ---------------------------------------------------------- pages 23-25

/// The saved group mix: the shares (23), who gets what (24) and the weighing
/// chart (25), all on one page with three tabs.
class FarmGroupMixDetailPage extends StatefulWidget {
  const FarmGroupMixDetailPage({
    required this.scope,
    required this.group,
    this.startTab = 0,
    super.key,
  });
  final FarmScope scope;
  final String group;
  final int startTab;

  @override
  State<FarmGroupMixDetailPage> createState() => _FarmGroupMixDetailPageState();
}

class _FarmGroupMixDetailPageState extends State<FarmGroupMixDetailPage> {
  int tab = 0;
  bool loading = true;
  String? error;
  Map<String, dynamic>? data;
  List<Map<String, dynamic>> members = const [];
  bool byDays = true;
  int days = 7;
  double batchKg = 0;
  final Set<String> unticked = <String>{};
  final Map<String, double> onHand = {};
  bool busy = false;

  FarmScope get scope => widget.scope;
  FarmCopy get copy => scope.copy;

  @override
  void initState() {
    super.initState();
    tab = widget.startTab;
    _load();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final results = await Future.wait([
        _farmSectionFormula(
          scope,
          widget.group,
          query: {if (byDays) 'days': '$days' else 'kg': _farmFigure(batchKg)},
        ),
        _farmSectionFormula(scope, widget.group, query: const {'members': '1'}),
        scope.api.route('GET', '/feed/store'),
      ]);
      if (!mounted) return;
      final chart = FarmJson.map(results[0]['chart']);
      setState(() {
        data = results[0];
        members = FarmJson.rows(results[1], 'members');
        batchKg = FarmJson.number(chart['totalKg']) ?? batchKg;
        onHand.clear();
        for (final item in FarmJson.rows(results[2], 'items')) {
          onHand[FarmJson.text(item['code'])] =
              FarmJson.number(item['onHandKg']) ?? 0;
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

  Map<String, dynamic> get _saved => FarmJson.map(data?['saved']);
  Map<String, dynamic> get _formula => FarmJson.map(_saved['formula']);
  Map<String, dynamic> get _chart => FarmJson.map(data?['chart']);

  Map<String, dynamic> _memberOf(String animalId) => members.firstWhere(
    (r) => FarmJson.text(r['animalId']) == animalId,
    orElse: () => const {},
  );

  String _nameOf(Map<String, dynamic> raw) {
    final member = _memberOf(FarmJson.text(raw['animalId']));
    if (member.isNotEmpty) return _farmMemberName(member, copy);
    return FarmJson.text(raw['label'], copy('প্রাণী', 'Animal'));
  }

  @override
  Widget build(BuildContext context) {
    final label = _farmGroupLabel(widget.group, copy);
    final mix = FarmJson.rows(_formula, 'mix');
    final animals = FarmJson.rows(_formula, 'animals');
    return Scaffold(
      backgroundColor: PdColors.bg,
      body: Column(
        children: [
          PdHeader(
            title: label,
            subtitle: copy('মিশ্রণ চলছে', 'The mix is running'),
            onBack: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: loading
                ? const PdLoading()
                : error != null
                ? PdError(message: error!, onRetry: _load)
                : mix.isEmpty
                ? PdEmpty(
                    title: copy('মিশ্রণ বানানো হয়নি', 'No mix yet'),
                    body: copy(
                      'আগে এই দলের মিশ্রণ বানান।',
                      'Build this group’s mix first.',
                    ),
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
                : PdBody(
                    children: [
                      PdSegmented(
                        values: [
                          copy('মিশ্রণ', 'Mix'),
                          copy('কে কত পাবে', 'Who gets what'),
                          copy('মাপার তালিকা', 'Weighing chart'),
                        ],
                        index: tab,
                        onChanged: (i) => setState(() => tab = i),
                      ),
                      if (tab == 0) ..._mixTab(animals.length),
                      if (tab == 1) ..._animalsTab(animals),
                      if (tab == 2) ..._chartTab(),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  // ------------------------------------------------------------- tab 1

  List<Widget> _mixTab(int count) {
    final mix = FarmJson.rows(_formula, 'mix');
    final roughage = FarmJson.rows(_formula, 'roughageTotals');
    final analysis = FarmJson.rows(data, 'analysis');
    final mixKg = FarmJson.number(_formula['mixKgPerDay']);
    final dayCost = FarmJson.number(
      _tierRow(FarmJson.text(_saved['tier']))['costPerDayTk'],
    );
    return [
      PdCard(
        child: Row(
          children: [
            Expanded(
              child: _FarmFigure(
                value: mixKg == null
                    ? copy.text(null)
                    : pdAmount(mixKg, bengali: copy.bengali),
                label: copy('দিনে মিশ্রণ', 'Mix a day'),
              ),
            ),
            Expanded(
              child: _FarmFigure(
                value: copy.digits('$count'),
                label: copy('প্রাণী', 'Animals'),
              ),
            ),
            if (dayCost != null)
              Expanded(
                child: _FarmFigure(
                  value: copy.digits('৳${_farmFigure(dayCost)}'),
                  label: copy('দিনে খরচ', 'Cost a day'),
                ),
              ),
          ],
        ),
      ),
      PdSectionTitle(copy('১০০ ভাগে কী কতটুকু', 'Share of the mix')),
      PdCard(
        flush: true,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: SizedBox(
                  height: 18,
                  child: Row(
                    children: [
                      for (var i = 0; i < mix.length; i++)
                        Expanded(
                          flex: (FarmJson.number(mix[i]['sharePercent']) ?? 1)
                              .clamp(0.1, 100)
                              .round(),
                          child: Container(
                            color: _farmMixColors[i % _farmMixColors.length],
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            for (var i = 0; i < mix.length; i++)
              PdLineRow(
                leading: Container(
                  width: 12,
                  height: 12,
                  decoration: BoxDecoration(
                    color: _farmMixColors[i % _farmMixColors.length],
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                label: FarmJson.text(
                  mix[i]['nameBn'],
                  FarmJson.text(mix[i]['code']),
                ),
                value: copy.digits(
                  '${_farmFigure(FarmJson.number(mix[i]['sharePercent']) ?? 0)}%',
                ),
              ),
          ],
        ),
      ),
      if (roughage.isNotEmpty) ...[
        PdSectionTitle(copy('ঘাস ও খড়', 'Grass & straw')),
        PdCard(
          flush: true,
          child: Column(
            children: [
              for (final raw in roughage)
                PdLineRow(
                  label: FarmJson.text(
                    raw['nameBn'],
                    FarmJson.text(raw['code']),
                  ),
                  value: pdAmount(
                    FarmJson.number(raw['asFedKg']),
                    bengali: copy.bengali,
                  ),
                ),
            ],
          ),
        ),
      ],
      if (analysis.isNotEmpty) ...[
        PdSectionTitle(copy('চাহিদা মিটছে?', 'Does it meet the need?')),
        PdCard(
          flush: true,
          child: Column(
            children: [
              for (final raw in analysis)
                PdNutrientBar(
                  label: _farmNutrientLabel(
                    FarmJson.text(raw['nutrient']),
                    FarmJson.text(raw['nameBn']),
                    copy,
                  ),
                  code: _farmNutrientCode(FarmJson.text(raw['nutrient'])),
                  tone: _farmNutrientTone(raw),
                  valuePercent: _farmNutrientPercent(raw),
                  minPercent: _farmNutrientMarker(raw),
                  toneLabel: _farmNutrientStatusText(raw, copy),
                ),
            ],
          ),
        ),
      ],
      PdSectionTitle(
        copy('কে কত কেজি পাবে', 'Who gets how much'),
        action: copy('সব দেখুন', 'See all'),
        onAction: () => setState(() => tab = 1),
      ),
      PdCard(
        flush: true,
        child: Column(
          children: [
            for (final raw in FarmJson.rows(_formula, 'animals'))
              PdLineRow(
                leading: PdAvatar(
                  size: 44,
                  photoUrl: FarmJson.optional(
                    _memberOf(FarmJson.text(raw['animalId']))['photoUrl'],
                  ),
                  loader: scope.controller.authApi.animalPhoto,
                ),
                label: _nameOf(raw),
                note: _farmPlanExtra(
                  scope,
                  _memberOf(FarmJson.text(raw['animalId'])),
                ),
                value: pdAmount(
                  FarmJson.number(raw['mixKgPerDay']),
                  bengali: copy.bengali,
                ),
              ),
          ],
        ),
      ),
      for (final text in (data?['warningsBn'] as List?) ?? const [])
        PdNotice(
          title: copy('সতর্কতা', 'Warning'),
          body: text.toString(),
          tone: PdTone.warn,
          icon: Icons.warning_amber_rounded,
        ),
      for (final raw in FarmJson.rows(data, 'fixes'))
        PdNotice(
          title: FarmJson.text(raw['titleBn'], copy('পরামর্শ', 'Suggestion')),
          body: FarmJson.text(raw['messageBn'], FarmJson.text(raw['bodyBn'])),
          tone: PdTone.info,
          icon: Icons.lightbulb_outline_rounded,
        ),
      for (final raw in FarmJson.rows(data, 'assumed'))
        PdNotice(
          title: copy('অনুমান', 'Assumed'),
          body: FarmJson.text(raw['messageBn'], FarmJson.text(raw['textBn'])),
          tone: PdTone.neutral,
          icon: Icons.help_outline_rounded,
        ),
    ];
  }

  Map<String, dynamic> _tierRow(String tier) {
    for (final raw in FarmJson.rows(data, 'tiers')) {
      if (FarmJson.text(raw['tier']) == tier) return raw;
    }
    return const {};
  }

  // ------------------------------------------------------------- tab 2

  List<Widget> _animalsTab(List<Map<String, dynamic>> animals) {
    final roughage = <String, List<Map<String, dynamic>>>{
      for (final raw in animals)
        FarmJson.text(raw['animalId']): FarmJson.rows(raw, 'roughage'),
    };
    return [
      Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Text(
          copy(
            'মিশ্রণ সবার এক, পরিমাণ আলাদা। ঘাস-খড়ও ওজন অনুযায়ী আলাদা।',
            'One mix for all, a different amount for each. Grass and straw differ by weight too.',
          ),
          style: const TextStyle(
            fontSize: 14,
            height: 21 / 14,
            color: PdColors.muted,
          ),
        ),
      ),
      for (final raw in animals)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: _FarmPerAnimalCard(
            scope: scope,
            raw: raw,
            member: _memberOf(FarmJson.text(raw['animalId'])),
            roughage: roughage[FarmJson.text(raw['animalId'])] ?? const [],
            name: _nameOf(raw),
          ),
        ),
      if (animals.any((raw) => FarmJson.flag(raw['farFromMix'])))
        PdNotice(
          title: copy(
            'কেউ দলের মিশ্রণ থেকে আলাদা',
            'One of them is not the group’s mix',
          ),
          body: copy(
            'ওজন বা দুধ কম-বেশি হলে তার পরিমাণ আলাদা হয়। আলাদা দলে রাখলে তার খাবার আরও সঠিক হবে।',
            'A different weight or milk changes the amount. In its own group the feed fits better.',
          ),
          tone: PdTone.warn,
          icon: Icons.info_outline_rounded,
        ),
    ];
  }

  // ------------------------------------------------------------- tab 3

  /// The lines the weighing chart needs goods for (design 25's buy banner).
  List<Map<String, dynamic>> get _chartShort => [
    for (final raw in FarmJson.rows(_chart, 'lines'))
      if (!unticked.contains(FarmJson.text(raw['code'])) &&
          (FarmJson.number(raw['kg']) ?? 0) >
              (onHand[FarmJson.text(raw['code'])] ?? 0))
        raw,
  ];

  List<Widget> _chartTab() {
    final chart = _chart;
    final lines = FarmJson.rows(chart, 'lines');
    final totalKg = FarmJson.number(chart['totalKg']);
    final chartDays = FarmJson.integer(chart['days']);
    return [
      PdCard(
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    byDays
                        ? copy(
                            '${copy.digits('$days')} দিনের মিশ্রণ',
                            '$days days’ mix',
                          )
                        : copy(
                            '${pdAmount(batchKg, bengali: copy.bengali)} মিশ্রণ',
                            '${pdAmount(batchKg, bengali: false)} mix',
                          ),
                    style: const TextStyle(
                      fontSize: 16,
                      height: 23 / 16,
                      fontWeight: FontWeight.w700,
                      color: PdColors.ink,
                    ),
                  ),
                  Text(
                    totalKg == null
                        ? copy.text(null)
                        : copy(
                            'মোট ${pdAmount(totalKg, bengali: copy.bengali)}',
                            '${pdAmount(totalKg, bengali: false)} in all',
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
            PdButton(
              label: copy('বদলান', 'Change'),
              kind: PdButtonKind.outline,
              small: true,
              expand: false,
              onPressed: () => _askBatch(chartDays ?? days),
            ),
          ],
        ),
      ),
      PdSectionTitle(copy('একটা একটা করে মাপুন', 'Weigh it one by one')),
      PdCard(
        flush: true,
        child: Column(
          children: [
            for (final raw in lines)
              _FarmChartLine(
                copy: copy,
                raw: raw,
                ticked: !unticked.contains(FarmJson.text(raw['code'])),
                onToggle: () {
                  final code = FarmJson.text(raw['code']);
                  setState(() {
                    if (!unticked.add(code)) unticked.remove(code);
                  });
                },
              ),
          ],
        ),
      ),
      PdNotice(
        title: copy('মেশানোর নিয়ম', 'How to mix it'),
        body: copy(
          'আগে কম ওজনের উপাদান (ছুরু, ক্যালসিয়াম, মিনারেল) বড় অংশের সামান্য মিশ্রণের সঙ্গে মেশান। তারপর ধীরে ধীরে বাকি সব ঢেলে ভালো করে মেশান।',
          'First mix the small things (starter, calcium, minerals) into a little of the main feed. Then add the rest slowly and mix it through.',
        ),
        tone: PdTone.ok,
        icon: Icons.merge_type_rounded,
      ),
      if (_chartShort.isNotEmpty)
        PdNotice(
          title: _chartShort.length == 1
              ? copy(
                  '${FarmJson.text(_chartShort.first['nameBn'], FarmJson.text(_chartShort.first['code']))} '
                      '${pdAmount(FarmJson.number(_chartShort.first['kg']), bengali: copy.bengali)} কিনতে হবে',
                  'Buy ${FarmJson.text(_chartShort.first['nameEn'], FarmJson.text(_chartShort.first['code']))} '
                      '${pdAmount(FarmJson.number(_chartShort.first['kg']), bengali: false)}',
                )
              : copy(
                  '${copy.digits('${_chartShort.length}')}টি খাবার কিনতে হবে',
                  '${_chartShort.length} feeds to buy',
                ),
          body: copy('বাকি সব ভাণ্ডারে আছে।', 'The rest is already in store.'),
          tone: PdTone.warn,
          icon: Icons.shopping_cart_rounded,
        ),
      PdButton(
        label: copy('তালিকা কপি করুন', 'Copy the list'),
        icon: Icons.copy_rounded,
        kind: PdButtonKind.outline,
        small: true,
        onPressed: lines.isEmpty
            ? null
            : () async {
                final text = [
                  copy(
                    '${_farmGroupLabel(widget.group, copy)} · ${totalKg == null ? '' : pdAmount(totalKg, bengali: copy.bengali)}',
                    '${_farmGroupLabel(widget.group, copy)} · ${totalKg == null ? '' : pdAmount(totalKg, bengali: false)}',
                  ),
                  for (final raw in lines)
                    if (!unticked.contains(FarmJson.text(raw['code'])))
                      '${FarmJson.text(raw['nameBn'], FarmJson.text(raw['code']))} — '
                          '${pdAmount(FarmJson.number(raw['kg']), bengali: copy.bengali)}',
                ].join('\n');
                await Clipboard.setData(ClipboardData(text: text));
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(copy('তালিকা কপি হয়েছে', 'List copied')),
                  ),
                );
              },
      ),
      PdButton(
        label: copy('এই মিশ্রণ বানান', 'Make this mix'),
        icon: Icons.blender_rounded,
        busy: busy,
        onPressed: busy || totalKg == null || totalKg < 5 ? null : _make,
      ),
      PdNotice(
        title: copy('একবারে বেশি নয়', 'Not too much at once'),
        body: copy(
          'একবারে এমন পরিমাণ বানান, যা ভালো থাকতে থাকতে শেষ হবে। ভেজা জায়গায় রাখবেন না।',
          'Make only as much as the animals finish while it is still good. Never store it wet.',
        ),
        tone: PdTone.neutral,
        icon: Icons.info_outline_rounded,
      ),
    ];
  }

  Future<void> _askBatch(int current) async {
    final picked = await showDialog<int>(
      context: context,
      builder: (dialog) => SimpleDialog(
        title: Text(copy('কতদিনের মিশ্রণ?', 'How many days?')),
        children: [
          for (final d in const [3, 7, 10, 15])
            SimpleDialogOption(
              onPressed: () => Navigator.of(dialog).pop(d),
              child: Text(
                copy('${copy.digits('$d')} দিন', '$d days'),
                style: TextStyle(
                  fontWeight: d == current ? FontWeight.w700 : FontWeight.w400,
                ),
              ),
            ),
          SimpleDialogOption(
            onPressed: () => Navigator.of(dialog).pop(0),
            child: Text(copy('আগের মতো', 'As before')),
          ),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    setState(() {
      byDays = picked > 0;
      if (picked > 0) days = picked;
    });
    await _load();
  }

  Future<void> _make() async {
    final totalKg = FarmJson.number(_chart['totalKg']);
    if (totalKg == null) return;
    final kg = totalKg.clamp(5, 5000).toDouble();
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: Text(copy('মিশ্রণ বানাবেন?', 'Make the mix?')),
        content: Text(
          copy(
            '${pdAmount(kg, bengali: copy.bengali)} মিশ্রণ মজুদে যোগ হবে।',
            '${pdAmount(kg, bengali: false)} will be added to the mix store.',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(false),
            child: Text(copy('না', 'No')),
          ),
          TextButton(
            onPressed: () => Navigator.of(dialog).pop(true),
            child: Text(copy('হ্যাঁ', 'Yes')),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => busy = true);
    try {
      await scope.api.route('POST', '/feed/mix', {
        'farmId': scope.farmId,
        'action': 'make',
        'group': widget.group,
        'batchKg': kg,
      });
      if (!mounted) return;
      setState(() => busy = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            copy('মিশ্রণ মজুদে যোগ হয়েছে', 'Mix added to the store'),
          ),
        ),
      );
      await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() => busy = false);
      // The server says which raw feed is short; it is only shown, never guessed.
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            copy(
              'কাঁচা খাবার যথেষ্ট নেই। কেনার তালিকা দেখুন।',
              'Not enough raw feed. Open the buying list.',
            ),
          ),
          action: SnackBarAction(
            label: copy('কেনার তালিকা', 'Buying list'),
            onPressed: () =>
                FarmNav.open(context, scope, FarmPage.shoppingList),
          ),
        ),
      );
    }
  }
}

class _FarmPerAnimalCard extends StatelessWidget {
  const _FarmPerAnimalCard({
    required this.scope,
    required this.raw,
    required this.member,
    required this.roughage,
    required this.name,
  });
  final FarmScope scope;
  final Map<String, dynamic> raw;
  final Map<String, dynamic> member;
  final List<Map<String, dynamic>> roughage;
  final String name;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final far = FarmJson.flag(raw['farFromMix']);
    final mixKg = FarmJson.number(raw['mixKgPerDay']);
    final roughageKg = roughage.fold<double>(
      0,
      (sum, r) => sum + (FarmJson.number(r['asFedKg']) ?? 0),
    );
    return PdCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              PdAvatar(
                photoUrl: FarmJson.optional(member['photoUrl']),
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
                          name,
                          style: const TextStyle(
                            fontSize: 16,
                            height: 23 / 16,
                            fontWeight: FontWeight.w700,
                            color: PdColors.ink,
                          ),
                        ),
                        if (FarmJson.text(member['tagNumber']).isNotEmpty)
                          PdTagChip(FarmJson.text(member['tagNumber'])),
                        if (far)
                          PdStatusChip(
                            copy('আলাদা', 'Differs'),
                            tone: PdTone.warn,
                          ),
                      ],
                    ),
                    Text(
                      _farmAnimalMeta(member, copy),
                      style: const TextStyle(
                        fontSize: 13.5,
                        height: 20 / 13.5,
                        color: PdColors.muted,
                      ),
                    ),
                    Text(
                      _farmWeightLine(member, copy),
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
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _FarmFigure(
                  value: pdAmount(mixKg, bengali: copy.bengali),
                  label: copy('মিশ্রণ / দিন', 'Mix / day'),
                ),
              ),
              Expanded(
                child: _FarmFigure(
                  value: pdAmount(roughageKg, bengali: copy.bengali),
                  label: copy('ঘাস-খড় / দিন', 'Grass / day'),
                ),
              ),
            ],
          ),
          if (roughage.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(
                [
                  for (final r in roughage)
                    '${FarmJson.text(r['nameBn'], FarmJson.text(r['code']))} '
                        '${pdAmount(FarmJson.number(r['asFedKg']), bengali: copy.bengali)}',
                ].join(' · '),
                style: const TextStyle(
                  fontSize: 13,
                  height: 19 / 13,
                  color: PdColors.muted,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _FarmChartLine extends StatelessWidget {
  const _FarmChartLine({
    required this.copy,
    required this.raw,
    required this.ticked,
    required this.onToggle,
  });
  final FarmCopy copy;
  final Map<String, dynamic> raw;
  final bool ticked;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final name = FarmJson.text(raw['nameBn'], FarmJson.text(raw['code']));
    return InkWell(
      onTap: onToggle,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 11, 14, 11),
        decoration: const BoxDecoration(
          border: Border(top: BorderSide(color: PdColors.rowLine)),
        ),
        child: Row(
          children: [
            _FarmTick(on: ticked),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                name,
                style: TextStyle(
                  fontSize: 16,
                  height: 23 / 16,
                  fontWeight: FontWeight.w600,
                  color: ticked ? PdColors.ink : PdColors.muted,
                  decoration: ticked ? null : TextDecoration.lineThrough,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              pdAmount(FarmJson.number(raw['kg']), bengali: copy.bengali),
              style: const TextStyle(
                fontSize: 16,
                height: 23 / 16,
                fontWeight: FontWeight.w700,
                color: PdColors.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ------------------------------------------------------------ pages 19, 20

/// Bring animals into the group (design 19). Membership is the animal's stage,
/// so this sets the stage in bulk and says which animals did not change.
class FarmGroupAddAnimalsPage extends StatefulWidget {
  const FarmGroupAddAnimalsPage({
    required this.scope,
    required this.group,
    super.key,
  });
  final FarmScope scope;
  final String group;

  @override
  State<FarmGroupAddAnimalsPage> createState() =>
      _FarmGroupAddAnimalsPageState();
}

class _FarmGroupAddAnimalsPageState extends State<FarmGroupAddAnimalsPage> {
  bool loading = true;
  String? error;
  List<Map<String, dynamic>> animals = const [];
  final Set<String> picked = <String>{};
  // The page is for bringing animals in, so it opens on those still outside.
  String filter = 'OUT';
  String query = '';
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
      final data = await scope.api.farm(scope.farmId, 'animals');
      if (!mounted) return;
      setState(() {
        animals = FarmJson.rows(data, 'animals');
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

  bool _inGroup(String stage) => _farmStagesOf(widget.group).contains(stage);

  /// The server allows no group until the sex is known.
  bool _sexMissing(Map<String, dynamic> raw) {
    final sex = FarmJson.text(raw['sex']);
    return sex != 'MALE' && sex != 'FEMALE';
  }

  Future<void> _place(String id) async {
    final saved = await _farmEditStage(context, scope, id);
    if (saved && mounted) await _load();
  }

  /// Whether the stage list the server sent for this animal has any stage of
  /// the group this page is adding to. A bull can never join the dairy group,
  /// so the card is shown but cannot be ticked, instead of the whole save
  /// failing at the end. An animal with no `allowedStages` is left selectable
  /// and the server gives the final word.
  bool _farmStageFits(String animalId, String group) {
    final stages = _farmStagesOf(group);
    if (stages.isEmpty) return true;
    for (final raw in animals) {
      if (FarmJson.text(raw['id']) != animalId) continue;
      final allowed = (raw['allowedStages'] as List?) ?? const [];
      if (allowed.isEmpty) return true;
      return allowed.any((s) => stages.contains('$s'));
    }
    return true;
  }

  List<Map<String, dynamic>> get _visible {
    final q = query.trim();
    return [
      for (final raw in animals)
        if ((filter == 'ALL'
                ? true
                : filter == 'IN'
                ? _inGroup(FarmJson.text(raw['stage']))
                : !_inGroup(FarmJson.text(raw['stage']))) &&
            (q.isEmpty ||
                FarmJson.text(raw['name']).contains(q) ||
                FarmJson.text(raw['tagNumber']).contains(q)))
          raw,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final label = _farmGroupLabel(widget.group, copy);
    return Scaffold(
      backgroundColor: PdColors.bg,
      body: Column(
        children: [
          PdHeader(
            title: copy('দলে প্রাণী আনুন', 'Bring animals into the group'),
            subtitle: copy('$label দল', '$label group'),
            onBack: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: loading
                ? const PdLoading()
                : error != null
                ? PdError(message: error!, onRetry: _load)
                : _body(label),
          ),
        ],
      ),
    );
  }

  Widget _body(String label) {
    final visible = _visible;
    final inGroup = animals
        .where((r) => _inGroup(FarmJson.text(r['stage'])))
        .length;
    final outside = animals.length - inGroup;
    return Column(
      children: [
        Expanded(
          child: PdBody(
            children: [
              TextField(
                onChanged: (v) => setState(() => query = v),
                decoration: InputDecoration(
                  hintText: copy(
                    'নাম বা ট্যাগ খুঁজুন',
                    'Search by name or tag',
                  ),
                  prefixIcon: const Icon(Icons.search_rounded),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: PdColors.line),
                  ),
                ),
              ),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  PdChoiceChip(
                    label: copy(
                      'দলে আছে ${copy.digits('$inGroup')}',
                      'In the group: $inGroup',
                    ),
                    selected: filter == 'IN',
                    onTap: () => setState(() => filter = 'IN'),
                  ),
                  PdChoiceChip(
                    label: copy(
                      'দলের বাইরে ${copy.digits('$outside')}',
                      'Outside: $outside',
                    ),
                    selected: filter == 'OUT',
                    onTap: () => setState(() => filter = 'OUT'),
                  ),
                  PdChoiceChip(
                    label: copy('সব', 'All'),
                    selected: filter == 'ALL',
                    onTap: () => setState(() => filter = 'ALL'),
                  ),
                ],
              ),
              if (visible.isEmpty)
                PdEmpty(
                  title: copy('কোনো প্রাণী নেই', 'No animals here'),
                  body: animals.isEmpty
                      ? copy(
                          'এই বিভাগে এখনো কোনো প্রাণী যোগ করা হয়নি।',
                          'No animal has been added to this section yet.',
                        )
                      : copy(
                          'এই তালিকায় কোনো প্রাণী নেই। "সব" চেপে দেখুন।',
                          'Nothing in this list. Try "All".',
                        ),
                  icon: Icons.pets_rounded,
                  actionLabel: copy('প্রাণী যোগ করুন', 'Add an animal'),
                  onAction: () async {
                    await FarmNav.open(context, scope, FarmPage.addAnimal);
                    if (mounted) await _load();
                  },
                )
              else
                for (final raw in visible)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _FarmPickAnimalCard(
                      scope: scope,
                      raw: raw,
                      inGroup: _inGroup(FarmJson.text(raw['stage'])),
                      selected: picked.contains(FarmJson.text(raw['id'])),
                      eligible: _farmStageFits(
                        FarmJson.text(raw['id']),
                        widget.group,
                      ),
                      groupLabel: label,
                      sexMissing: _sexMissing(raw),
                      onToggle: () {
                        final id = FarmJson.text(raw['id']);
                        if (_sexMissing(raw)) {
                          _place(id);
                          return;
                        }
                        if (_inGroup(FarmJson.text(raw['stage']))) return;
                        if (!_farmStageFits(id, widget.group)) return;
                        setState(() {
                          if (!picked.add(id)) picked.remove(id);
                        });
                      },
                    ),
                  ),
              PdNotice(
                title: copy(
                  'দল বদলালে হিসাব আবার',
                  'A new group means a new mix',
                ),
                body: copy(
                  'প্রাণী অন্য দলে গেলে দুই দলের মিশ্রণই আবার হিসাব করতে হবে।',
                  'When an animal changes group, both groups’ mixes have to be worked out again.',
                ),
                tone: PdTone.warn,
                icon: Icons.info_outline_rounded,
              ),
            ],
          ),
        ),
        PdStickyFooter(
          child: PdButton(
            label: picked.isEmpty
                ? copy('প্রাণী বাছুন', 'Pick animals')
                : copy(
                    '${copy.digits('${picked.length}')}টি দলে নিন',
                    'Add ${picked.length} to the group',
                  ),
            icon: Icons.done_rounded,
            busy: busy,
            onPressed: picked.isEmpty || busy ? null : _apply,
          ),
        ),
      ],
    );
  }

  Future<void> _apply() async {
    final stage = await _farmPickStage(context, copy, widget.group);
    if (stage == null || !mounted) return;
    setState(() => busy = true);
    try {
      final res = await scope.api.post(scope.farmId, 'stages/bulk', {
        'animalIds': picked.toList(),
        'stage': stage,
      });
      final applied = FarmJson.integer(res['applied']) ?? 0;
      final requested = FarmJson.integer(res['requested']) ?? picked.length;
      final refused = FarmJson.rows(res, 'refused');
      if (!mounted) return;
      setState(() => busy = false);
      final missed = requested - applied;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            missed <= 0
                ? copy('দলে যোগ হয়েছে', 'Added to the group')
                : copy(
                    '${copy.digits('$applied')}টি যোগ হয়েছে, ${copy.digits('$missed')}টি হয়নি',
                    '$applied added, $missed not changed',
                  ),
          ),
        ),
      );
      if (refused.isNotEmpty) {
        // The server says which animal was refused and why; the app only names it.
        final names = {
          for (final raw in animals)
            FarmJson.text(raw['id']): _farmMemberName(raw, copy),
        };
        await showDialog<void>(
          context: context,
          builder: (dialog) => AlertDialog(
            title: Text(
              copy('এই প্রাণীরা বদলায়নি', 'These animals did not change'),
            ),
            content: Text(
              [
                for (final raw in refused)
                  '${names[FarmJson.text(raw['animalId'])] ?? copy('প্রাণী', 'Animal')} — '
                      '${pdDigits(FarmJson.text(raw['message']), bengali: copy.bengali)}',
              ].join('\n'),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.of(dialog).pop(),
                child: Text(copy('বুঝেছি', 'Got it')),
              ),
            ],
          ),
        );
      }
      picked.clear();
      if (mounted) await _load();
    } catch (e) {
      if (!mounted) return;
      setState(() => busy = false);
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(_farmFail(e, copy))));
    }
  }
}

class _FarmPickAnimalCard extends StatelessWidget {
  const _FarmPickAnimalCard({
    required this.scope,
    required this.raw,
    required this.inGroup,
    required this.selected,
    required this.eligible,
    required this.sexMissing,
    required this.groupLabel,
    required this.onToggle,
  });
  final FarmScope scope;
  final Map<String, dynamic> raw;
  final bool inGroup;
  final bool selected;

  /// false = this animal's age or sex keeps it out of this group.
  final bool eligible;

  /// true = tapping asks the sex first; without it no group is allowed.
  final bool sexMissing;
  final String groupLabel;
  final VoidCallback onToggle;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    return PdCard(
      selected: selected,
      onTap: onToggle,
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
                      FarmJson.text(raw['name'], copy('নামহীন', 'Unnamed')),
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
                Padding(
                  padding: const EdgeInsets.only(top: 5),
                  child: PdStatusChip(
                    sexMissing
                        ? copy(
                            'আগে লিঙ্গ ঠিক করুন, চাপুন',
                            'Tap to set the sex first',
                          )
                        : !eligible
                        ? copy(
                            'এই দলে নেওয়া যায় না',
                            'Not allowed in this group',
                          )
                        : inGroup
                        ? copy(
                            '$groupLabel দলে আছে',
                            'In the $groupLabel group',
                          )
                        : copy('দলে নেই', 'Not in the group'),
                    tone: sexMissing || !eligible
                        ? PdTone.warn
                        : inGroup
                        ? PdTone.ok
                        : PdTone.neutral,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          if (sexMissing)
            const Icon(Icons.chevron_right_rounded, color: PdColors.muted)
          else
            _FarmTick(on: selected || inGroup),
        ],
      ),
    );
  }
}

/// The stage that puts an animal in the feed group (design 20's four answers).
List<String> _farmStagesOf(String group) => switch (group) {
  'CALF' => const ['CALF'],
  'HEIFER' => const ['HEIFER'],
  'GROWING' => const ['GROWING'],
  'FATTENING' => const ['FATTENING'],
  'DAIRY' => const ['DAIRY_MILKING', 'DRY', 'CLOSE_UP'],
  _ => const [],
};

/// DAIRY is three stages on the server, so the farmer is asked which one.
Future<String?> _farmPickStage(
  BuildContext context,
  FarmCopy copy,
  String group,
) async {
  final options = switch (group) {
    'DAIRY' => const [
      ('DAIRY_MILKING', 'দুধ দিচ্ছে', 'Milking now'),
      ('DRY', 'দুধ বন্ধ', 'Dried off'),
      ('CLOSE_UP', 'বাচ্চা হবে', 'Calf due'),
    ],
    'CALF' => const [('CALF', 'বাছুর', 'Calf')],
    'HEIFER' => const [('HEIFER', 'বকনা', 'Heifer')],
    'GROWING' => const [('GROWING', 'বাড়ন্ত এঁড়ে', 'Growing bull')],
    'FATTENING' => const [('FATTENING', 'মোটাতাজা', 'Fattening')],
    _ => const <(String, String, String)>[],
  };
  if (options.isEmpty) return null;
  if (options.length == 1) return options.first.$1;
  return showDialog<String>(
    context: context,
    builder: (dialog) => SimpleDialog(
      title: Text(
        copy('দুধের গরু এখন কী অবস্থায়?', 'What is the cow doing now?'),
      ),
      children: [
        for (final o in options)
          SimpleDialogOption(
            onPressed: () => Navigator.of(dialog).pop(o.$1),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(copy(o.$2, o.$3)),
            ),
          ),
        SimpleDialogOption(
          onPressed: () => Navigator.of(dialog).pop(),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6),
            child: Text(
              copy('বাতিল', 'Cancel'),
              style: const TextStyle(color: PdColors.muted),
            ),
          ),
        ),
      ],
    ),
  );
}

// ------------------------------------------------------- /feed/milk-calves

/// Milk calves (design 43's small list): the calves that get milk and starter,
/// so they are never counted in the CALF group's mix.
class FarmMilkCalvesPage extends StatefulWidget {
  const FarmMilkCalvesPage({required this.scope, super.key});
  final FarmScope scope;

  @override
  State<FarmMilkCalvesPage> createState() => _FarmMilkCalvesPageState();
}

class _FarmMilkCalvesPageState extends State<FarmMilkCalvesPage> {
  FarmScope get scope => widget.scope;
  FarmCopy get copy => scope.copy;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: PdColors.bg,
    body: Column(
      children: [
        PdHeader(
          title: copy('দুধ খাওয়া বাছুর', 'Milk calves'),
          subtitle: copy('দুধ ও স্টার্টার', 'Milk and starter'),
          onBack: () => Navigator.of(context).pop(),
        ),
        Expanded(
          child: FarmAsync<Map<String, dynamic>>(
            copy: copy,
            load: () => scope.api.route(
              'GET',
              '/feed/milk-calves?farmId=${Uri.encodeComponent(scope.farmId)}',
            ),
            builder: (data, reload) {
              final calves = FarmJson.rows(data, 'calves');
              final totals = FarmJson.map(data['totals']);
              final rule = FarmJson.map(data['rule']);
              if (calves.isEmpty) {
                return PdBody(
                  children: [
                    PdEmpty(
                      title: copy('দুধ খাওয়া বাছুর নেই', 'No milk calves'),
                      body: copy(
                        '৩ মাসের কম বয়স বা ৭৫ কেজির কম ওজনের বাছুর দুধ ও স্টার্টার পায়।',
                        'Calves under 3 months or under 75 kg get milk and starter.',
                      ),
                      icon: Icons.child_care_rounded,
                    ),
                  ],
                );
              }
              return PdBody(
                children: [
                  PdCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: _FarmFigure(
                            value: copy.digits('${calves.length}'),
                            label: copy('বাছুর', 'Calves'),
                          ),
                        ),
                        Expanded(
                          child: _FarmFigure(
                            value: copy.digits(
                              _farmFigure(
                                FarmJson.number(totals['litersPerDay']) ?? 0,
                              ),
                            ),
                            label: copy('লিটার দুধ / দিন', 'Litres a day'),
                          ),
                        ),
                        Expanded(
                          child: _FarmFigure(
                            value: pdAmount(
                              FarmJson.number(totals['starterKgPerDay']),
                              bengali: copy.bengali,
                            ),
                            label: copy('স্টার্টার / দিন', 'Starter a day'),
                          ),
                        ),
                      ],
                    ),
                  ),
                  for (final raw in calves)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: PdCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                PdAvatar(
                                  photoUrl: FarmJson.optional(raw['photoUrl']),
                                  loader: scope.controller.authApi.animalPhoto,
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        FarmJson.text(
                                          raw['label'],
                                          copy('বাছুর', 'Calf'),
                                        ),
                                        style: const TextStyle(
                                          fontSize: 16,
                                          height: 23 / 16,
                                          fontWeight: FontWeight.w700,
                                          color: PdColors.ink,
                                        ),
                                      ),
                                      Text(
                                        _farmCalfMeta(raw, copy),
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
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(
                                  child: _FarmFigure(
                                    value: copy.digits(
                                      _farmFigure(
                                        FarmJson.number(raw['litersPerDay']) ??
                                            0,
                                      ),
                                    ),
                                    label: copy(
                                      'লিটার দুধ / দিন',
                                      'Litres a day',
                                    ),
                                  ),
                                ),
                                Expanded(
                                  child: _FarmFigure(
                                    value: pdAmount(
                                      FarmJson.number(raw['starterKgPerDay']),
                                      bengali: copy.bengali,
                                    ),
                                    label: copy(
                                      'স্টার্টার / দিন',
                                      'Starter a day',
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            if (FarmJson.text(raw['weaningMessageBn'])
                                .isNotEmpty)
                              Padding(
                                padding: const EdgeInsets.only(top: 8),
                                child: Text(
                                  FarmJson.text(raw['weaningMessageBn']),
                                  style: const TextStyle(
                                    fontSize: 13.5,
                                    height: 20 / 13.5,
                                    color: PdColors.muted,
                                  ),
                                ),
                              ),
                          ],
                        ),
                      ),
                    ),
                  PdNotice(
                    title: copy('নিয়ম', 'The rule'),
                    body: copy(
                      '${copy.digits('${FarmJson.integer(rule['underMonths']) ?? 3}')} মাসের কম বয়স বা '
                          '${pdAmount(FarmJson.number(rule['underKg']), bengali: copy.bengali)}র কম ওজনের বাছুর এই দলে।',
                      'Under ${FarmJson.integer(rule['underMonths']) ?? 3} months or '
                          'under ${pdAmount(FarmJson.number(rule['underKg']), bengali: false)}.',
                    ),
                    tone: PdTone.neutral,
                    icon: Icons.info_outline_rounded,
                  ),
                ],
              );
            },
          ),
        ),
      ],
    ),
  );
}

String _farmCalfMeta(Map<String, dynamic> raw, FarmCopy copy) {
  final days = FarmJson.integer(raw['ageDays']);
  final weight = FarmJson.number(raw['weightKg']);
  final feeds = FarmJson.integer(raw['feedsPerDay']);
  return [
    if (days != null) copy('${copy.digits('$days')} দিন', '$days days'),
    if (weight != null)
      copy(
        'ওজন ${pdAmount(weight, bengali: true)}',
        'Weight ${pdAmount(weight, bengali: false)}',
      ),
    if (feeds != null)
      copy('দিনে ${copy.digits('$feeds')} বার', '$feeds times a day'),
  ].join(' · ');
}
