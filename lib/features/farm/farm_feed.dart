part of '../../main.dart';

/// The five ration groups every `/feed/*` group route accepts.
const _farmGroups = ['CALF', 'HEIFER', 'GROWING', 'FATTENING', 'DAIRY'];

String _farmGroupLabel(String group, FarmCopy copy) => switch (group) {
  'CALF' => copy('বাছুর', 'Calf'),
  'HEIFER' => copy('বকনা', 'Heifer'),
  'GROWING' => copy('বাড়ন্ত এঁড়ে', 'Growing'),
  'FATTENING' => copy('মোটাতাজা', 'Fattening'),
  'DAIRY' => copy('দুধের ও গাভিন গাই', 'Dairy'),
  _ => copy('অজানা গোষ্ঠী', 'Unknown group'),
};

String _farmRationKind(String kind, FarmCopy copy) => switch (kind) {
  '' => copy('রেশন', 'Ration'),
  'QURBANI' => copy('কোরবানি প্যাকেজ', 'Qurbani package'),
  'SECTION_FORMULA' => copy('দলের রেশন', 'Group ration'),
  _ => kind,
};

(String, FarmTone, IconData) _farmFeedStatus(String status, FarmCopy copy) =>
    switch (status) {
      'OUT' => (copy('শেষ', 'Out'), FarmTone.error, Icons.error_outline),
      'LOW' => (copy('কম', 'Low'), FarmTone.warn, Icons.warning_amber_rounded),
      'OK' => (copy('ঠিক', 'OK'), FarmTone.primary, Icons.check_circle_outline),
      'UNUSED' => (
        copy('ব্যবহার হয়নি', 'Not used'),
        FarmTone.neutral,
        Icons.remove_circle_outline,
      ),
      _ => (copy('অজানা', 'Unknown'), FarmTone.neutral, Icons.help_outline),
    };

/// A server number as text: glyphs localised, its own precision kept, no dead
/// trailing zeros ("2.50" is "2.5", "10.00" is "10").
String _farmFigure(double value) => value == value.roundToDouble()
    ? value.toStringAsFixed(0)
    : value
          .toStringAsFixed(2)
          .replaceFirst(RegExp(r'0+$'), '')
          .replaceFirst(RegExp(r'\.$'), '');

String _farmTk(FarmCopy copy, Object? value) {
  final n = FarmJson.number(value);
  if (n == null) return copy.text(null);
  return copy.digits('৳${_farmFigure(n)}');
}

String _farmKgText(FarmCopy copy, Object? value) {
  final n = FarmJson.number(value);
  if (n == null) return copy.text(null);
  return '${copy.digits(_farmFigure(n))} ${copy('কেজি', 'kg')}';
}

String _farmPercent(FarmCopy copy, Object? value) {
  final n = FarmJson.number(value);
  return n == null ? '' : '${copy.digits(_farmFigure(n))}%';
}

({String label, String value})? _farmFigureLine(
  FarmCopy copy,
  String label,
  Object? value, {
  bool money = false,
}) {
  final n = FarmJson.number(value);
  if (n == null) return null;
  return (
    label: label,
    value: money ? _farmTk(copy, n) : copy.digits(_farmFigure(n)),
  );
}

String _farmCoverageLine(FarmCopy copy, Map<String, dynamic> raw) {
  final withRation = FarmJson.integer(raw['withRation']) ?? 0;
  final without = FarmJson.integer(raw['withoutRation']) ?? 0;
  final cost = FarmJson.number(raw['costPerDayTk']);
  final line = copy(
    'রেশন ${copy.digits('$withRation')} · বাকি ${copy.digits('$without')}',
    'With ration $withRation · without $without',
  );
  if (cost == null) return line;
  return '$line · ${_farmTk(copy, cost)}/${copy('দিন', 'day')}';
}

/// The ration hub's "one animal's ration" shortcut carries no animal, so the
/// page asks which one — calling `/animals//profile` with an empty id is a 404
/// that used to surface as "check the internet".
///
/// The list is the picker: who has a mix today, who does not and why, a search
/// box and one chip per ration group.
class _FarmRationAnimalPicker extends StatefulWidget {
  const _FarmRationAnimalPicker({required this.scope});
  final FarmScope scope;

  @override
  State<_FarmRationAnimalPicker> createState() =>
      _FarmRationAnimalPickerState();
}

/// Whether a saved mix already covers the animal today, and the server's own
/// sentence when it does not.
typedef _FarmRationCover = ({bool covered, String note});

class _FarmRationAnimalPickerState extends State<_FarmRationAnimalPicker> {
  final search = TextEditingController();
  bool loading = true;
  String? error;
  List<Map<String, dynamic>> animals = const [];
  final Map<String, _FarmRationCover> coverage = {};
  String query = '';

  /// Empty = every group.
  String group = '';

  FarmScope get scope => widget.scope;
  FarmCopy get copy => scope.copy;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final data = await scope.api.farm(scope.farmId, 'animals');
      final today = await _today();
      if (!mounted) return;
      setState(() {
        animals = FarmJson.rows(data, 'animals');
        coverage
          ..clear()
          ..addAll(today);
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

  /// Which animals today's mix covers. Only the status line is lost when this
  /// fails, so the picker still opens.
  Future<Map<String, _FarmRationCover>> _today() async {
    final out = <String, _FarmRationCover>{};
    try {
      final data = await scope.api.route(
        'GET',
        '/feed/today?farmId=${Uri.encodeComponent(scope.farmId)}',
      );
      for (final g in FarmJson.rows(data, 'groups')) {
        final label = _farmGroupLabel(FarmJson.text(g['group']), copy);
        for (final raw in FarmJson.rows(g, 'animals')) {
          final id = FarmJson.text(raw['animalId']);
          if (id.isNotEmpty) {
            out[id] = (
              covered: true,
              note: copy(
                'আজকের মিশ্রণে আছে · $label',
                'In today’s mix · $label',
              ),
            );
          }
        }
        for (final raw in FarmJson.rows(g, 'uncovered')) {
          final id = FarmJson.text(raw['animalId']);
          if (id.isNotEmpty) {
            out[id] = (
              covered: false,
              note: FarmJson.text(raw['messageBn']).isEmpty
                  ? copy('রেশন এখনো তৈরি হয়নি', 'No ration yet')
                  : FarmJson.text(raw['messageBn']),
            );
          }
        }
      }
    } catch (_) {
      // A missing mix list is not a reason to hide the animals.
    }
    return out;
  }

  /// The ration group the chips filter on; animals without a stage fall under
  /// their own chip so none of them can be filtered out by accident.
  String _groupOf(Map<String, dynamic> raw) =>
      _farmAnimalGroup(FarmJson.text(raw['stage'])) ?? '';

  bool _matches(Map<String, dynamic> raw) {
    if (group.isNotEmpty && _groupOf(raw) != group) return false;
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return true;
    final hay = [
      FarmJson.text(raw['name']),
      FarmJson.text(raw['tagNumber']),
      FarmJson.text(raw['stage']),
    ].join(' ').toLowerCase();
    return hay.contains(needle);
  }

  List<Map<String, dynamic>> get _shown => [
    for (final raw in animals)
      if (_matches(raw)) raw,
  ];

  List<String> get _groups {
    final seen = <String>{for (final raw in animals) _groupOf(raw)};
    return [...seen];
  }

  @override
  Widget build(BuildContext context) {
    if (scope.farmId.isEmpty) {
      return PdEmpty(
        title: copy('আগে খামার বানান', 'Create a farm first'),
        body: copy(
          'রেশন দেখতে একটি খামার দরকার।',
          'A ration belongs to a farm.',
        ),
        icon: Icons.grass_outlined,
      );
    }
    if (loading) return const PdLoading();
    if (error != null) {
      return PdError(
        title: copy('প্রাণীর তালিকা আসেনি', 'The list did not load'),
        message: error!,
        onRetry: _load,
      );
    }
    if (animals.isEmpty) {
      return PdEmpty(
        title: copy('খামারে কোনো প্রাণী নেই', 'No animals in this farm'),
        body: copy(
          'আগে একটি প্রাণী যোগ করুন, তারপর রেশন দেখুন।',
          'Add an animal first, then open its ration.',
        ),
        icon: Icons.pets_rounded,
      );
    }
    final covered = animals
        .where((raw) => coverage[FarmJson.text(raw['id'])]?.covered == true)
        .length;
    final counted = coverage.length;
    final shown = _shown;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        PdSectionTitle(copy('কার রেশন দেখবেন?', 'Whose ration?')),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            PdStatusChip(
              copy(
                'প্রাণী ${copy.digits('${animals.length}')}',
                '${animals.length} animals',
              ),
              icon: Icons.pets_rounded,
            ),
            if (covered > 0)
              PdStatusChip(
                copy(
                  'রেশন আছে ${copy.digits('$covered')}',
                  'With a ration $covered',
                ),
                tone: PdTone.ok,
                icon: Icons.check_circle_outline,
              ),
            if (counted > 0)
              PdStatusChip(
                copy(
                  'মিশ্রণে নেই ${copy.digits('${animals.length - covered}')}',
                  'Not in a mix ${animals.length - covered}',
                ),
                tone: PdTone.warn,
                icon: Icons.error_outline,
              ),
          ],
        ),
        const SizedBox(height: 12),
        PdSearchField(
          controller: search,
          hint: copy('নাম বা ট্যাগ দিয়ে খুঁজুন', 'Search by name or tag'),
          onChanged: (value) => setState(() => query = value),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            PdChoiceChip(
              label: copy('সব', 'All'),
              selected: group.isEmpty,
              onTap: () => setState(() => group = ''),
            ),
            for (final g in _groups)
              PdChoiceChip(
                label: g.isEmpty
                    ? copy('দল নেই', 'No group')
                    : _farmAnimalGroupLabel(g, copy),
                selected: group == g,
                onTap: () => setState(() => group = g),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (shown.isEmpty)
          PdEmpty(
            title: copy('এই খোঁজে প্রাণী নেই', 'No animal matches'),
            body: copy(
              'অন্য নাম, ট্যাগ বা দল বেছে দেখুন।',
              'Try another name, tag or group.',
            ),
            icon: Icons.search_off_rounded,
          )
        else
          for (final raw in shown)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _tile(raw),
            ),
      ],
    );
  }

  Widget _tile(Map<String, dynamic> raw) {
    final id = FarmJson.text(raw['id']);
    final stage = FarmJson.text(raw['stage']);
    final cover = coverage[id];
    final age = FarmJson.integer(raw['ageMonths']);
    final meta = [
      if (stage.isNotEmpty) _stageLabel(stage, copy),
      if (age != null) copy('${copy.digits('$age')} মাস', '$age months'),
      if (FarmJson.text(raw['sex']) == 'MALE')
        copy('ষাঁড়', 'Male')
      else if (FarmJson.text(raw['sex']) == 'FEMALE')
        copy('গাভী', 'Female'),
    ].join(' · ');
    return PdAnimalTile(
      name: FarmJson.text(raw['name']).isEmpty
          ? copy('নাম নেই', 'No name')
          : FarmJson.text(raw['name']),
      tag: FarmJson.text(raw['tagNumber']),
      meta: meta,
      extra:
          cover?.note ??
          (coverage.isEmpty
              ? null
              : copy('আজকের মিশ্রণে নেই', 'Not in today’s mix')),
      trailing: const Icon(
        Icons.chevron_right_rounded,
        color: PdColors.offInk,
        size: 22,
      ),
      onTap: () =>
          FarmNav.open(context, scope, FarmPage.animalRation, animalId: id),
    );
  }
}

/// Per-animal ration (design: AnimalRation). The profile carries only the
/// ration's id, kind, tier and daily cost; the mix itself comes from the
/// animal's row in `/feed/today`.
class FarmAnimalRationPage extends StatelessWidget {
  const FarmAnimalRationPage({
    required this.scope,
    required this.animalId,
    super.key,
  });
  final FarmScope scope;
  final String animalId;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    return FarmScaffold(
      copy: copy,
      title: copy('রেশন', 'Ration'),
      subtitle: copy('দৈনিক মিশ্রণ ও খরচ', 'Daily mix and cost'),
      onBack: () => Navigator.of(context).pop(),
      children: [
        if (animalId.isEmpty)
          _FarmRationAnimalPicker(scope: scope)
        else
          FarmAsync<Map<String, dynamic>>(
            copy: copy,
            load: () async {
              final results = await Future.wait([
                scope.api.farm(scope.farmId, 'animals/$animalId/profile'),
                scope.api.route(
                  'GET',
                  '/feed/today?farmId=${Uri.encodeComponent(scope.farmId)}',
                ),
              ]);
              return {'profile': results[0], 'today': results[1]};
            },
            builder: (data, reload) {
              final profile = FarmJson.map(data['profile']);
              final ration = FarmJson.map(profile['ration']);
              final today = FarmJson.map(data['today']);
              var mix = <String, dynamic>{};
              var gap = <String, dynamic>{};
              for (final group in FarmJson.rows(today, 'groups')) {
                for (final raw in FarmJson.rows(group, 'animals')) {
                  if (FarmJson.text(raw['animalId']) == animalId) mix = raw;
                }
                for (final raw in FarmJson.rows(group, 'uncovered')) {
                  if (FarmJson.text(raw['animalId']) == animalId) gap = raw;
                }
              }
              final roughage = FarmJson.rows(mix, 'roughage');
              if (ration.isEmpty && mix.isEmpty && gap.isEmpty) {
                return Column(
                  children: [
                    FarmEmpty(
                      title: copy(
                        'এই প্রাণীর রেশন তৈরি হয়নি',
                        'This animal has no ration yet',
                      ),
                      body: copy(
                        'ওজন ঠিক না থাকলে রেশন বানানো যায় না — এটি নিরাপত্তার নিয়ম।',
                        'A ration needs a current weight; this is a safety rule.',
                      ),
                      icon: Icons.grass_outlined,
                      action: copy('রেশন বানান', 'Build a ration'),
                      onAction: () async {
                        await _farmOpenRation(context, scope, animalId);
                        reload();
                      },
                    ),
                  ],
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  FarmCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                copy('চলমান রেশন', 'Current ration'),
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: FarmPalette.ink,
                                ),
                              ),
                            ),
                            FarmChip(
                              icon: ration.isEmpty
                                  ? Icons.help_outline
                                  : Icons.grass_outlined,
                              label: ration.isEmpty
                                  ? copy('রেশন নেই', 'No ration')
                                  : _farmRationKind(
                                      FarmJson.text(ration['kind']),
                                      copy,
                                    ),
                              tone: ration.isEmpty
                                  ? FarmTone.warn
                                  : FarmTone.primary,
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: _FarmRationFigure(
                                value: _farmKgText(copy, mix['mixKgPerDay']),
                                label: copy('দৈনিক মিশ্রণ', 'Daily mix'),
                              ),
                            ),
                            Expanded(
                              child: _FarmRationFigure(
                                value: _farmTk(copy, ration['costPerDayTk']),
                                label: copy('প্রতিদিন খরচ', 'Daily cost'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  if (roughage.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    FarmSectionHead(
                      title: copy('মিশ্রণের উপাদান', 'Mix ingredients'),
                    ),
                    FarmCard(
                      child: Column(
                        children: [
                          for (final raw in roughage)
                            FarmKeyValue(
                              label: FarmJson.text(
                                raw['nameBn'],
                                FarmJson.text(raw['code']),
                              ),
                              value: _farmKgText(copy, raw['kgPerDay']),
                            ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  FarmSectionHead(title: copy('আজকের খাবার', 'Today’s feed')),
                  _FarmMealCards(
                    scope: scope,
                    care: FarmJson.map(profile['care']),
                  ),
                  if (gap.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    FarmNotice(
                      FarmJson.text(gap['messageBn']),
                      icon: Icons.warning_amber_rounded,
                      tone: FarmTone.warn,
                    ),
                  ],
                  const SizedBox(height: 8),
                  if (scope.isOwner)
                    FarmButton(
                      label: ration.isEmpty
                          ? copy('রেশন বানান', 'Build a ration')
                          : copy('রেশন বদলান', 'Change the ration'),
                      icon: Icons.tune,
                      onPressed: () async {
                        await _farmOpenRation(context, scope, animalId);
                        reload();
                      },
                    ),
                  const SizedBox(height: 12),
                  FarmButton(
                    label: copy('কী কিনতে হবে', 'What to buy'),
                    icon: Icons.shopping_bag_outlined,
                    kind: FarmButtonKind.outline,
                    onPressed: () =>
                        FarmNav.open(context, scope, FarmPage.shoppingList),
                  ),
                ],
              );
            },
          ),
      ],
    );
  }
}

/// Big value over a small caption — the design's figure block, not a label/value row.
class _FarmRationFigure extends StatelessWidget {
  const _FarmRationFigure({required this.value, required this.label});
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        value,
        style: const TextStyle(
          fontSize: 20,
          height: 28 / 20,
          fontWeight: FontWeight.w700,
          color: FarmPalette.ink,
        ),
      ),
      Text(
        label,
        style: const TextStyle(
          fontSize: 13,
          height: 18 / 13,
          color: FarmPalette.muted,
        ),
      ),
    ],
  );
}

/// What to buy (design: ShoppingList). `/feed/shopping` is per ration group,
/// so the chip row picks the group; the groups offered are the ones that
/// actually hold animals today.
class FarmShoppingListPage extends StatefulWidget {
  const FarmShoppingListPage({required this.scope, super.key});
  final FarmScope scope;

  @override
  State<FarmShoppingListPage> createState() => _FarmShoppingListPageState();
}

class _FarmShoppingListPageState extends State<FarmShoppingListPage> {
  int groupIndex = 0;

  @override
  Widget build(BuildContext context) {
    final scope = widget.scope;
    final copy = scope.copy;
    return FarmScaffold(
      copy: copy,
      title: copy('কী কিনতে হবে', 'What to buy'),
      subtitle: scope.section?.name(scope.controller.language),
      onBack: () => Navigator.of(context).pop(),
      children: [
        FarmAsync<Map<String, dynamic>>(
          key: ValueKey(groupIndex),
          copy: copy,
          load: () async {
            final farmId = Uri.encodeComponent(scope.farmId);
            final today = await scope.api.route(
              'GET',
              '/feed/today?farmId=$farmId',
            );
            final groups = [
              for (final raw in FarmJson.rows(today, 'groups'))
                if ((FarmJson.integer(raw['headCount']) ?? 0) > 0)
                  {'group': FarmJson.text(raw['group'])},
            ];
            if (groups.isEmpty) return {'groups': groups};
            final group = FarmJson.text(
              groups[groupIndex.clamp(0, groups.length - 1)]['group'],
            );
            final list = await scope.api.route(
              'GET',
              '/feed/shopping?farmId=$farmId&group=$group',
            );
            return {'groups': groups, 'group': group, 'list': list};
          },
          builder: (data, reload) {
            final groups = [
              for (final raw in FarmJson.rows(data, 'groups'))
                FarmJson.text(raw['group']),
            ];
            if (groups.isEmpty) {
              return FarmEmpty(
                title: copy('গোষ্ঠী নেই', 'No groups yet'),
                body: copy(
                  'কোনো গোষ্ঠীতে প্রাণী যোগ হলে কেনাকাটার তালিকা তৈরি হবে।',
                  'Add animals to a group to get a shopping list.',
                ),
                icon: Icons.groups_outlined,
              );
            }
            final index = groupIndex.clamp(0, groups.length - 1);
            final group = groups[index];
            final list = FarmJson.map(data['list']);
            final rows = FarmJson.rows(list, 'items');
            final totalKnown = FarmJson.flag(list['totalKnown']);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FarmFilters(
                  values: [
                    for (final code in groups) _farmGroupLabel(code, copy),
                  ],
                  index: index,
                  icons: const [
                    Icons.child_care,
                    Icons.female,
                    Icons.male,
                    Icons.scale_outlined,
                    Icons.water_drop_outlined,
                  ],
                  onChanged: (v) => setState(() => groupIndex = v),
                ),
                const SizedBox(height: 12),
                FarmCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        copy(
                          '${_farmGroupLabel(group, copy)} — মোট কিনতে হবে',
                          '${_farmGroupLabel(group, copy)} — total to buy (server figure)',
                        ),
                        style: const TextStyle(
                          fontSize: 14,
                          color: FarmPalette.muted,
                        ),
                      ),
                      Text(
                        _farmTk(copy, list['totalCostTk']),
                        style: const TextStyle(
                          fontSize: 26,
                          height: 34 / 26,
                          fontWeight: FontWeight.w700,
                          color: FarmPalette.ink,
                        ),
                      ),
                      if (!totalKnown)
                        Text(
                          copy(
                            'কিছু খাবারের দাম এখনো জানা নেই, তাই মোট কম দেখাতে পারে।',
                            'Some feeds have no price on the server, so the total may be low.',
                          ),
                          style: const TextStyle(
                            fontSize: 12,
                            color: FarmPalette.muted,
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (rows.isEmpty)
                  FarmEmpty(
                    title: copy(
                      'এই গোষ্ঠীতে কেনার কিছু নেই',
                      'Nothing to buy for this group',
                    ),
                    body: copy('মজুদ কভার করছে।', 'Stock covers the group.'),
                    icon: Icons.check_circle_outline,
                  )
                else
                  for (final raw in rows)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _FarmShoppingCard(scope: scope, raw: raw),
                    ),
                const SizedBox(height: 12),
                FarmButton(
                  label: copy(
                    'সব শপে অর্ডারে নিন',
                    'Order everything from the shop',
                  ),
                  icon: Icons.shopping_cart_outlined,
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          copy(
                            'শপের অর্ডার আলাদা মডিউলে যাবে।',
                            'Shop ordering lives in the shop module.',
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _FarmShoppingCard extends StatelessWidget {
  const _FarmShoppingCard({required this.scope, required this.raw});
  final FarmScope scope;
  final Map<String, dynamic> raw;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final name = FarmJson.text(raw['nameBn'], FarmJson.text(raw['name']));
    final status = FarmJson.text(raw['status']);
    final (label, tone, icon) = _farmFeedStatus(status, copy);
    final buyKg = FarmJson.number(raw['buyKg']);
    final buyCost = FarmJson.number(raw['buyCostTk']);
    return FarmCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: FarmPalette.ink,
                  ),
                ),
              ),
              if (status.isNotEmpty)
                FarmChip(icon: icon, label: label, tone: tone),
            ],
          ),
          if (buyKg != null) ...[
            const SizedBox(height: 4),
            Text(
              '${copy('কিনতে হবে', 'To buy')} ${_farmKgText(copy, buyKg)}',
              style: const TextStyle(fontSize: 13, color: FarmPalette.muted),
            ),
          ],
          if (buyCost != null) ...[
            const SizedBox(height: 2),
            Text(
              _farmTk(copy, buyCost),
              style: const TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: FarmPalette.primary,
              ),
            ),
          ],
          const SizedBox(height: 8),
          FarmButton(
            label: copy('শপ থেকে কিনুন', 'Buy from shop'),
            onPressed: () {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    copy(
                      'শপ মডিউল থেকে অর্ডার করুন।',
                      'Order from the shop module.',
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Section concentrate formula (design: SectionFormula). The route answers
/// `{farm, group, saved}` and nothing else; everything shown here is read off
/// `saved`, which stays null until a mix is saved for that group.
class FarmSectionFormulaPage extends StatefulWidget {
  const FarmSectionFormulaPage({required this.scope, super.key});
  final FarmScope scope;

  @override
  State<FarmSectionFormulaPage> createState() => _FarmSectionFormulaPageState();
}

class _FarmSectionFormulaPageState extends State<FarmSectionFormulaPage> {
  int groupIndex = 0;

  @override
  Widget build(BuildContext context) {
    final scope = widget.scope;
    final copy = scope.copy;
    final group = _farmGroups[groupIndex];
    return FarmScaffold(
      copy: copy,
      title: copy('দলের রেশন', 'Group ration'),
      onBack: () => Navigator.of(context).pop(),
      children: [
        FarmFilters(
          values: [for (final code in _farmGroups) _farmGroupLabel(code, copy)],
          index: groupIndex,
          icons: const [
            Icons.child_care,
            Icons.female,
            Icons.male,
            Icons.scale_outlined,
            Icons.water_drop_outlined,
          ],
          onChanged: (v) => setState(() => groupIndex = v),
        ),
        const SizedBox(height: 12),
        FarmAsync<Map<String, dynamic>>(
          key: ValueKey(group),
          copy: copy,
          load: () => scope.api.route(
            'GET',
            '/feed/section-formula?farmId=${Uri.encodeComponent(scope.farmId)}&group=$group',
          ),
          builder: (data, reload) {
            final saved = FarmJson.map(data['saved']);
            if (saved.isEmpty) {
              return FarmEmpty(
                title: copy(
                  'এই দলের মিশ্রণ এখনো বানাননি',
                  'This group’s mix is not saved yet',
                ),
                body: copy(
                  'রেশন বানালে এখানে উপাদান দেখাবে।',
                  'Save a mix in the ration wizard and its ingredients show here.',
                ),
                icon: Icons.blender_outlined,
              );
            }
            final mix = [
              for (final raw in FarmJson.rows(saved, 'mix'))
                if (FarmJson.text(
                  raw['nameBn'],
                  FarmJson.text(raw['code']),
                ).isNotEmpty)
                  raw,
            ];
            final roughage = FarmJson.rows(saved, 'roughage');
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FarmCard(
                  child: Row(
                    children: [
                      Expanded(
                        child: _FarmRationFigure(
                          value: _farmKgText(copy, saved['mixKgPerDay']),
                          label: copy('দৈনিক মিশ্রণ', 'Daily mix'),
                        ),
                      ),
                      Expanded(
                        child: _FarmRationFigure(
                          value: copy.digits('${mix.length}'),
                          label: copy('উপাদান', 'Ingredients'),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                FarmSectionHead(
                  title: copy('ওজন করার তালিকা', 'Weighing list'),
                ),
                if (mix.isEmpty)
                  FarmEmpty(
                    title: copy('মিশ্রণের উপাদান নেই', 'No ingredients listed'),
                    icon: Icons.blender_outlined,
                  )
                else
                  FarmCard(
                    padding: const EdgeInsets.symmetric(vertical: 4),
                    child: Column(
                      children: [
                        for (var i = 0; i < mix.length; i++) ...[
                          Padding(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    FarmJson.text(
                                      mix[i]['nameBn'],
                                      FarmJson.text(mix[i]['code']),
                                    ),
                                    style: const TextStyle(
                                      fontSize: 15,
                                      color: FarmPalette.ink,
                                    ),
                                  ),
                                ),
                                Text(
                                  _farmKgText(copy, mix[i]['kgPerDay']),
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w600,
                                    color: FarmPalette.ink,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                SizedBox(
                                  width: 52,
                                  child: Text(
                                    _farmPercent(copy, mix[i]['sharePercent']),
                                    textAlign: TextAlign.right,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      color: FarmPalette.muted,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (i != mix.length - 1)
                            const Divider(height: 1, color: FarmPalette.border),
                        ],
                      ],
                    ),
                  ),
                if (roughage.isNotEmpty) ...[
                  const SizedBox(height: 16),
                  FarmSectionHead(title: copy('আঁশ', 'Roughage')),
                  FarmCard(
                    child: Column(
                      children: [
                        for (final raw in roughage)
                          FarmKeyValue(
                            label: FarmJson.text(
                              raw['nameBn'],
                              FarmJson.text(raw['code']),
                            ),
                            value: _farmKgText(copy, raw['kgPerDay']),
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 12),
                FarmNotice(
                  copy(
                    'পরিমাণ ও শতাংশ নিজেই হিসাব হয়ে যায়। মিশ্রণ তৈরি ও রাখা হয় দলের রেশনে।',
                    'The server computes amounts and percentages. Mixes are built and saved in the ration wizard.',
                  ),
                  icon: Icons.info_outline,
                  tone: FarmTone.neutral,
                ),
                const SizedBox(height: 12),
                FarmButton(
                  label: copy('আজকের ফিডিং', 'Today’s feeding'),
                  icon: Icons.grass_outlined,
                  onPressed: () =>
                      FarmNav.open(context, scope, FarmPage.feeding),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

/// Feed store and stock (design: FeedStock). `/feed/store` takes the horizon
/// (1/7/30/90) and answers items, totals and the shopping list in one payload.
class FarmFeedStockPage extends StatefulWidget {
  const FarmFeedStockPage({required this.scope, super.key});
  final FarmScope scope;

  @override
  State<FarmFeedStockPage> createState() => _FarmFeedStockPageState();
}

class _FarmFeedStockPageState extends State<FarmFeedStockPage> {
  static const _horizons = [1, 7, 30, 90];
  int horizonIndex = 1;

  @override
  Widget build(BuildContext context) {
    final scope = widget.scope;
    final copy = scope.copy;
    return FarmScaffold(
      copy: copy,
      title: copy('খাদ্য ভাণ্ডার', 'Feed store'),
      subtitle: copy('খামারের মজুদ', 'Farm stock'),
      onBack: () => Navigator.of(context).pop(),
      children: [
        FarmFilters(
          values: [
            copy('আজ', 'Today'),
            copy('৭ দিন', '7 days'),
            copy('৩০ দিন', '30 days'),
            copy('৯০ দিন', '90 days'),
          ],
          index: horizonIndex,
          icons: const [
            Icons.today_outlined,
            Icons.date_range_outlined,
            Icons.event_outlined,
            Icons.calendar_month_outlined,
          ],
          onChanged: (v) => setState(() => horizonIndex = v),
        ),
        const SizedBox(height: 12),
        FarmAsync<Map<String, dynamic>>(
          key: ValueKey(horizonIndex),
          copy: copy,
          load: () => scope.api.route(
            'GET',
            '/feed/store?horizon=${_horizons[horizonIndex]}',
          ),
          builder: (data, reload) {
            final all = FarmJson.rows(data, 'items');
            final items = all.where((raw) {
              final need = FarmJson.number(raw['needHorizonKg']) ?? 0;
              final onHand = FarmJson.number(raw['onHandKg']) ?? 0;
              return FarmJson.flag(raw['inStore']) || need > 0 || onHand > 0;
            }).toList();
            final totals = FarmJson.map(data['totals']);
            final coverageDays = FarmJson.number(totals['coverageDays']);
            final coverageFeed = FarmJson.text(totals['coverageFeedBn']);
            final summary = [
              ?_farmFigureLine(
                copy,
                copy('রেশনে প্রাণী', 'Animals on ration'),
                totals['animalsOnRation'],
              ),
              ?_farmFigureLine(
                copy,
                copy('দৈনিক খরচ', 'Daily cost'),
                totals['dailyCostTk'],
                money: true,
              ),
              ?_farmFigureLine(
                copy,
                copy('এ মাসের হিসাব', 'Month estimate'),
                totals['monthCostEstimateTk'],
                money: true,
              ),
              ?_farmFigureLine(
                copy,
                copy('মজুদের মূল্য', 'Stock value'),
                totals['stockValueTk'],
                money: true,
              ),
              ?_farmFigureLine(
                copy,
                copy('শেষ হয়েছে', 'Out'),
                totals['outCount'],
              ),
              ?_farmFigureLine(copy, copy('কম আছে', 'Low'), totals['lowCount']),
              if (coverageDays != null)
                (
                  label: copy('মজুদ কত দিন', 'Stock covers'),
                  value:
                      '${copy.digits(_farmFigure(coverageDays))} ${copy('দিন', 'days')}${coverageFeed.isEmpty ? '' : ' · $coverageFeed'}',
                ),
            ];
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (summary.isNotEmpty) ...[
                  FarmCard(
                    child: Column(
                      children: [
                        for (final line in summary)
                          FarmKeyValue(label: line.label, value: line.value),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                if (items.isEmpty)
                  FarmEmpty(
                    title: copy('ভাণ্ডার খালি', 'The store is empty'),
                    body: copy(
                      'খাদ্য যোগ করলে মজুদ ও কেনাকাটার হিসাব তৈরি হবে।',
                      'Add feeds to get stock and shopping figures.',
                    ),
                    icon: Icons.inventory_2_outlined,
                    action: copy('মজুদ যোগ', 'Add stock'),
                    onAction: () => _farmAddStock(context, scope, all, reload),
                  )
                else
                  for (final raw in items)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _FarmStockRow(scope: scope, raw: raw),
                    ),
                const SizedBox(height: 4),
                FarmNotice(
                  copy(
                    'খাওয়ানো নিশ্চিত করলে মজুদ থেকে নিজে কমে যায়। হাতে কিছু কমালে কারণ লিখতে হয়।',
                    'Confirming feeding reduces stock automatically. A manual change needs a reason.',
                  ),
                  icon: Icons.info_outline,
                  tone: FarmTone.neutral,
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: FarmButton(
                        label: copy('মজুদ যোগ', 'Add stock'),
                        kind: FarmButtonKind.outline,
                        onPressed: () =>
                            _farmAddStock(context, scope, all, reload),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: FarmButton(
                        label: copy('কী কিনতে হবে', 'What to buy'),
                        onPressed: () =>
                            FarmNav.open(context, scope, FarmPage.shoppingList),
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _FarmStockRow extends StatelessWidget {
  const _FarmStockRow({required this.scope, required this.raw});
  final FarmScope scope;
  final Map<String, dynamic> raw;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final status = FarmJson.text(raw['status']);
    final (label, tone, icon) = _farmFeedStatus(status, copy);
    final onHand = FarmJson.number(raw['onHandKg']);
    final price = FarmJson.number(raw['priceTkPerKg']);
    final daysLeft = FarmJson.number(raw['daysLeft']);
    final needKg = FarmJson.number(raw['needHorizonKg']);
    final line = [
      if (onHand != null && onHand > 0)
        '${copy('মজুদ', 'In store')} ${_farmKgText(copy, onHand)}',
      if (price != null) '${_farmTk(copy, price)}/${copy('কেজি', 'kg')}',
      if (daysLeft != null)
        '${copy.digits(_farmFigure(daysLeft))} ${copy('দিন বাকি', 'days left')}',
      if (needKg != null && needKg > 0)
        '${copy('লাগবে', 'Need')} ${_farmKgText(copy, needKg)}',
    ].where((v) => v.isNotEmpty).join(' · ');
    return FarmRow(
      leading: FarmIconTile(icon: Icons.grass_outlined, tone: tone),
      title: FarmJson.text(raw['nameBn'], FarmJson.text(raw['code'])),
      subtitle: line.isEmpty ? null : line,
      trailing: status.isEmpty
          ? null
          : FarmChip(icon: icon, label: label, tone: tone),
    );
  }
}

Future<void> _farmAddStock(
  BuildContext context,
  FarmScope scope,
  List<Map<String, dynamic>> feeds,
  VoidCallback onSaved,
) async {
  final copy = scope.copy;
  final names = {
    for (final raw in feeds)
      if (FarmJson.text(raw['code']).isNotEmpty)
        FarmJson.text(raw['code']): FarmJson.text(
          raw['nameBn'],
          FarmJson.text(raw['code']),
        ),
  };
  if (names.isEmpty) {
    _farmToast(
      context,
      copy(
        'আগে রেশন অংশ থেকে খাদ্যের তালিকায় খাবার যোগ করুন।',
        'Add feeds to your feed list from the ration section first.',
      ),
    );
    return;
  }
  final form = await _planForm(
    context,
    scope.controller,
    copy('মজুদ লিখুন', 'Record stock'),
    [
      _PlanField(
        'feed',
        copy('কোন খাবার', 'Which feed'),
        required: true,
        options: names,
      ),
      _PlanField(
        'kind',
        copy('কী হয়েছে', 'What happened'),
        initial: 'PURCHASE',
        required: true,
        options: {
          'PURCHASE': copy('কিনেছি', 'Purchase'),
          'OPENING': copy('আগে থেকে ছিল', 'Opening stock'),
          'WASTE': copy('নষ্ট হয়েছে', 'Waste'),
          'ADJUST': copy('গুনে মোট এত আছে', 'Counted total'),
        },
      ),
      _PlanField(
        'kg',
        copy('পরিমাণ (কেজি)', 'Amount (kg)'),
        required: true,
        number: true,
      ),
      _PlanField(
        'price',
        copy('প্রতি কেজির দাম ৳ (কিনলে)', 'Price per kg (if bought)'),
        number: true,
      ),
      _PlanField('note', copy('নোট (ঐচ্ছিক)', 'Note (optional)')),
    ],
  );
  if (form == null || !context.mounted) return;
  final kind = form['kind']!;
  final kg = _feedNumber(form['kg']!);
  final price = _feedNumber(form['price'] ?? '');
  try {
    await scope.api.route('POST', '/feed/store/ledger', {
      'feedCode': form['feed'],
      'nameBn': names[form['feed']],
      'kind': kind,
      if (kind == 'ADJUST') 'countedKg': kg else 'qtyKg': kg,
      if (price != null && (kind == 'PURCHASE' || kind == 'OPENING'))
        'unitPriceTk': price,
      if ((form['note'] ?? '').isNotEmpty) 'note': form['note'],
      'date': _planToday(),
      'idempotencyKey': _planUuid(),
      if (scope.section != null) 'farmId': scope.section!.id,
    });
    if (context.mounted) {
      _farmToast(context, copy('সংরক্ষণ হয়েছে', 'Saved'));
    }
    onSaved();
  } catch (e) {
    if (context.mounted) _farmToast(context, _farmFail(e, copy));
  }
}

/// Ration coverage (design: RationCoverage) — which groups have animals
/// without a ration. `/rations` gives the per-group counts; `/feed/today`
/// gives the animals and the server's own reason for each.
class FarmRationCoveragePage extends StatelessWidget {
  const FarmRationCoveragePage({required this.scope, super.key});
  final FarmScope scope;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    return FarmScaffold(
      copy: copy,
      title: copy('রেশন কভারেজ', 'Ration coverage'),
      subtitle: copy('কোন প্রাণীর রেশন নেই', 'Which animals have no ration'),
      onBack: () => Navigator.of(context).pop(),
      children: [
        FarmAsync<Map<String, dynamic>>(
          copy: copy,
          load: () async {
            final results = await Future.wait([
              scope.api.farm(scope.farmId, 'rations'),
              scope.api.route(
                'GET',
                '/feed/today?farmId=${Uri.encodeComponent(scope.farmId)}',
              ),
            ]);
            return {'rations': results[0], 'today': results[1]};
          },
          builder: (data, reload) {
            final rations = FarmJson.map(data['rations']);
            final groups = FarmJson.rows(rations, 'groups');
            final pending = [
              for (final group in FarmJson.rows(data['today'], 'groups'))
                for (final gap in FarmJson.rows(group, 'uncovered'))
                  {
                    'group': FarmJson.text(group['labelBn']),
                    'animalId': FarmJson.text(gap['animalId']),
                    'label': FarmJson.text(gap['label']),
                    'messageBn': FarmJson.text(gap['messageBn']),
                  },
            ];
            final canMake = FarmJson.flag(rations['canMakeRation']);
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                FarmCard(
                  child: Row(
                    children: [
                      Expanded(
                        child: _FarmRationFigure(
                          value: copy.digits('${groups.length}'),
                          label: copy('গোষ্ঠী', 'Groups'),
                        ),
                      ),
                      FarmChip(
                        icon: canMake
                            ? Icons.verified_outlined
                            : Icons.lock_outline,
                        label: canMake
                            ? copy('রেশন বানানো যাবে', 'Can build rations')
                            : copy('অনুমতি নেই', 'Not allowed'),
                        tone: canMake ? FarmTone.primary : FarmTone.warn,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                if (groups.isEmpty)
                  FarmEmpty(
                    title: copy('কোনো গোষ্ঠী নেই', 'No groups yet'),
                    body: copy(
                      'প্রাণী যোগ করে গোষ্ঠী ঠিক করলে কভারেজ দেখাবে।',
                      'Add animals and set their group to see coverage.',
                    ),
                    icon: Icons.groups_outlined,
                  )
                else ...[
                  FarmSectionHead(
                    title: copy(
                      'প্রাণীর নিজস্ব রেশন',
                      'Rations made per animal',
                    ),
                  ),
                  FarmCard(
                    child: Column(
                      children: [
                        for (final raw in groups)
                          FarmKeyValue(
                            label: FarmJson.text(raw['labelBn'], '—'),
                            value: _farmCoverageLine(copy, raw),
                          ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                if (pending.isEmpty && groups.isNotEmpty)
                  FarmEmpty(
                    title: copy(
                      'সবাই দলের মিশ্রণে আছে',
                      'Every animal is in the group mix',
                    ),
                    icon: Icons.check_circle_outline,
                  )
                else if (pending.isNotEmpty) ...[
                  FarmSectionHead(
                    title: copy(
                      'দলের মিশ্রণে নেই (${copy.digits('${pending.length}')}টি)',
                      'Not in the group mix (${pending.length})',
                    ),
                  ),
                  for (final raw in pending)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: FarmRow(
                        leading: const FarmIconTile(
                          icon: Icons.error_outline,
                          tone: FarmTone.warn,
                        ),
                        title: FarmJson.text(raw['label']),
                        subtitle: [
                          FarmJson.text(raw['group']),
                          FarmJson.text(raw['messageBn']),
                        ].where((v) => v.isNotEmpty).join(' · '),
                        trailing: TextButton(
                          onPressed: () async {
                            await FarmNav.open(
                              context,
                              scope,
                              FarmPage.animalRation,
                              animalId: FarmJson.text(raw['animalId']),
                            );
                            reload();
                          },
                          child: Text(copy('দেখুন', 'Open')),
                        ),
                      ),
                    ),
                ],
                const SizedBox(height: 8),
                FarmNotice(
                  copy(
                    'ওজন ঠিক না থাকলে রেশন বানানো যায় না। এটি নিরাপত্তার নিয়ম।',
                    'A ration cannot be built without a current weight; this is a safety rule.',
                  ),
                  icon: Icons.shield_outlined,
                  tone: FarmTone.neutral,
                ),
                const SizedBox(height: 12),
                FarmButton(
                  label: copy('দলের মিশ্রণ দেখুন', 'Open the group mix'),
                  icon: Icons.grass_outlined,
                  onPressed: () =>
                      FarmNav.open(context, scope, FarmPage.sectionFormula),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}
