part of '../../main.dart';

/// Keys of the summary tiles; each one is also a filter.
enum _HerdFocus { all, weigh, noGroup, pregnant }

enum _HerdSort { urgent, name, tag, heavy, old }

/// Animals registered without a farm section; they belong to no section list.
const _farmNoSection = '-';

/// Every animal of the farm on one page (design page 3).
///
/// The server lists animals per section, so all sections are read together and
/// each row remembers its own section: opening, weighing or moving an animal
/// always goes to the section it really lives in. One section that fails to
/// load is named, and the others are still shown.
class FarmAnimalListPage extends StatefulWidget {
  const FarmAnimalListPage({required this.scope, this.initialGroup, super.key});
  final FarmScope scope;

  /// A herd group to open on (CALF, HEIFER, DAIRY …), from a group card.
  final String? initialGroup;

  @override
  State<FarmAnimalListPage> createState() => _FarmAnimalListPageState();
}

class _FarmAnimalListPageState extends State<FarmAnimalListPage> {
  final search = TextEditingController();
  List<Map<String, dynamic>> animals = const [];
  List<String> failed = const [];
  bool loading = true;
  String? error;

  /// Section id, [_farmNoSection], or null for the whole farm.
  late String? section = widget.scope.section?.id;
  late String? group = widget.initialGroup;

  /// Animals ticked for one job on all of them (long-press to start).
  final picked = <String>{};
  _HerdFocus focus = _HerdFocus.all;
  _HerdSort sort = _HerdSort.urgent;
  int _request = 0;

  FarmScope get scope => widget.scope;
  FarmCopy get copy => scope.copy;
  List<FarmSectionInfo> get sections => scope.site.activeSections;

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

  /// Keeps the rows, filters and scroll position while it reads again.
  Future<void> _load() async {
    final request = ++_request;
    setState(() {
      loading = true;
      error = null;
    });
    final rows = <String, Map<String, dynamic>>{};
    final missed = <String>[];
    Object? lastError;
    final parts = await Future.wait([
      for (final s in sections)
        _section(s).then<(String, List<Map<String, dynamic>>, Object?)>(
          (list) => (s.name(scope.controller.language), list, null),
          onError: (Object e) => (
            s.name(scope.controller.language),
            const <Map<String, dynamic>>[],
            e,
          ),
        ),
      if (scope.site.isOwner)
        _unassigned().then<(String, List<Map<String, dynamic>>, Object?)>(
          (list) => ('', list, null),
          onError: (Object e) => (
            copy('বিভাগ ছাড়া প্রাণী', 'Animals without a section'),
            const <Map<String, dynamic>>[],
            e,
          ),
        ),
    ]);
    for (final (name, list, failure) in parts) {
      if (failure != null) {
        missed.add(name);
        lastError = failure;
      }
      for (final raw in list) {
        rows[FarmJson.text(raw['id'])] = raw;
      }
    }
    if (!mounted || request != _request) return;
    setState(() {
      loading = false;
      failed = missed;
      if (missed.isNotEmpty && missed.length == parts.length) {
        error = _farmLoadFail(lastError!, copy);
      } else {
        animals = rows.values.toList();
      }
    });
  }

  Future<List<Map<String, dynamic>>> _section(FarmSectionInfo s) async {
    final results = await Future.wait([
      scope.api.farm(s.id, 'animals'),
      // The weight is an extra; without it the animals are still listed.
      scope.api
          .farm(s.id, 'herd-status')
          .catchError((Object _) => <String, dynamic>{}),
    ]);
    final status = {
      for (final raw in FarmJson.rows(results[1], 'animals'))
        FarmJson.text(raw['id']): raw,
    };
    return [
      for (final raw in FarmJson.rows(results[0], 'animals'))
        {
          ...raw,
          'sectionId': s.id,
          'hasStatus': status.isNotEmpty,
          'weightKg': status[FarmJson.text(raw['id'])]?['weightKg'],
          'weightStatus': status[FarmJson.text(raw['id'])]?['weightStatus'],
          'pregnant': status[FarmJson.text(raw['id'])]?['pregnant'],
        },
    ];
  }

  Future<List<Map<String, dynamic>>> _unassigned() async {
    final data = await scope.api.route('GET', '/animals?unassigned=true');
    return [
      for (final raw in FarmJson.rows(data, 'animals'))
        {
          'id': raw['id'],
          'name': raw['name'],
          'tagNumber': raw['tagNumber'],
          'sex': raw['sex'],
          'ageMonths': raw['ageMonths'],
          'breedBn': FarmJson.map(raw['breed'])['labelBn'],
          'speciesCode': FarmJson.map(raw['species'])['code'],
          'photoUrl': FarmJson.rows(raw, 'photos').firstOrNull?['url'],
          'sectionId': _farmNoSection,
          'hasStatus': false,
        },
    ];
  }

  // ------------------------------------------------------------- filtering

  String _groupOf(Map<String, dynamic> raw) =>
      _farmAnimalGroup(FarmJson.text(raw['stage'])) ?? '';

  bool _weigh(Map<String, dynamic> raw) =>
      FarmJson.flag(raw['hasStatus']) && _farmNeedsWeight(raw);

  /// Groups are for cattle; a goat or hen without one is not a gap.
  bool _groupMissing(Map<String, dynamic> raw) =>
      _groupOf(raw).isEmpty && (_sectionOf(raw)?.isCattle ?? false);

  bool _inFocus(Map<String, dynamic> raw, _HerdFocus f) => switch (f) {
    _HerdFocus.all => true,
    _HerdFocus.weigh => _weigh(raw),
    _HerdFocus.noGroup => _groupMissing(raw),
    _HerdFocus.pregnant => FarmJson.flag(raw['pregnant']),
  };

  FarmSectionInfo? _sectionOf(Map<String, dynamic> raw) {
    final id = FarmJson.text(raw['sectionId']);
    for (final s in sections) {
      if (s.id == id) return s;
    }
    return null;
  }

  String _sectionName(String id) {
    for (final s in sections) {
      if (s.id == id) return s.name(scope.controller.language);
    }
    return copy('বিভাগ ঠিক করা নেই', 'No section');
  }

  int _bySort(Map<String, dynamic> a, Map<String, dynamic> b) {
    int name() => FarmJson.text(a['name']).compareTo(FarmJson.text(b['name']));
    int number(String key) => (FarmJson.number(b[key]) ?? -1).compareTo(
      FarmJson.number(a[key]) ?? -1,
    );
    int urgency(Map<String, dynamic> raw) => _weigh(raw)
        ? 0
        : _groupMissing(raw)
        ? 1
        : 2;
    final first = switch (sort) {
      _HerdSort.urgent => urgency(a).compareTo(urgency(b)),
      _HerdSort.name => 0,
      _HerdSort.tag => _tagOrder(a).compareTo(_tagOrder(b)),
      _HerdSort.heavy => number('weightKg'),
      _HerdSort.old => number('ageMonths'),
    };
    return first != 0 ? first : name();
  }

  /// Animals without a tag go last.
  String _tagOrder(Map<String, dynamic> raw) {
    final tag = FarmJson.text(raw['tagNumber']);
    return tag.isEmpty ? '\uFFFF' : tag.toUpperCase();
  }

  String _sortName(_HerdSort s) => switch (s) {
    _HerdSort.urgent => copy('জরুরি আগে', 'Urgent first'),
    _HerdSort.name => copy('নাম অনুযায়ী', 'By name'),
    _HerdSort.tag => copy('ট্যাগ অনুযায়ী', 'By tag'),
    _HerdSort.heavy => copy('ওজন বেশি আগে', 'Heaviest first'),
    _HerdSort.old => copy('বয়স বেশি আগে', 'Oldest first'),
  };

  // --------------------------------------------------------------- actions

  Future<void> _add() async {
    final target = sections.where((s) => s.id == section).firstOrNull;
    await FarmNav.open(
      context,
      target == null ? _wholeFarm() : scope.withSection(target),
      FarmPage.addAnimal,
    );
    if (mounted) await _load();
  }

  /// The same farm with no section chosen, so the add page asks for one.
  FarmScope _wholeFarm() => FarmScope(
    controller: scope.controller,
    api: scope.api,
    site: scope.site,
    onSignOut: scope.onSignOut,
  );

  Future<void> _open(Map<String, dynamic> raw) async {
    final home = _sectionOf(raw);
    if (home == null) return _placeInSection(raw);
    await FarmNav.open(
      context,
      scope.withSection(home),
      FarmPage.animalProfile,
      animalId: FarmJson.text(raw['id']),
    );
    if (mounted) await _load();
  }

  /// An animal with no section has no farm profile yet; choosing one gives it.
  Future<void> _placeInSection(Map<String, dynamic> raw) async {
    if (sections.isEmpty) return;
    final species = FarmJson.text(raw['speciesCode']);
    final cattle = species == 'COW' || species == 'BUFFALO';
    final fitting = cattle
        ? sections.where((s) => s.isCattle).toList()
        : sections;
    final picked = await _farmPickSection(
      context,
      scope,
      sections: fitting.isEmpty ? null : fitting,
    );
    if (picked == null || !mounted) return;
    final id = FarmJson.text(raw['id']);
    try {
      await scope.api.route('PATCH', '/animals/${Uri.encodeComponent(id)}', {
        'farmId': picked.id,
      });
      if (!mounted) return;
      _farmToast(context, copy('বিভাগে যোগ হয়েছে', 'Added to the section'));
      if (cattle) await _farmEditStage(context, scope.withSection(picked), id);
    } catch (e) {
      if (mounted) _farmToast(context, _farmFail(e, copy));
    }
    if (mounted) await _load();
  }

  Future<void> _pickSort() async {
    final picked = await showModalBottomSheet<_HerdSort>(
      context: context,
      useSafeArea: true,
      isScrollControlled: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheet) => SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                copy('কীভাবে সাজাবেন?', 'How to sort?'),
                style: const TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: PdColors.ink,
                ),
              ),
              const SizedBox(height: 12),
              for (final s in _HerdSort.values)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: PdChoiceCard(
                    title: _sortName(s),
                    selected: sort == s,
                    onTap: () => Navigator.of(sheet).pop(s),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (picked != null && mounted) setState(() => sort = picked);
  }

  void _clear() => setState(() {
    search.clear();
    section = null;
    group = null;
    focus = _HerdFocus.all;
  });

  // ------------------------------------------------------------------ page

  @override
  Widget build(BuildContext context) {
    final inSection = [
      for (final raw in animals)
        if (section == null || FarmJson.text(raw['sectionId']) == section) raw,
    ];
    final inFocus = [
      for (final raw in inSection)
        if (_inFocus(raw, focus)) raw,
    ];
    final counts = <String, int>{};
    for (final raw in inFocus) {
      final key = _groupOf(raw);
      counts[key] = (counts[key] ?? 0) + 1;
    }
    final chosen = (counts[group] ?? 0) > 0 ? group : null;
    final query = search.text.trim().toLowerCase();
    // Tags are often typed with Bengali digits.
    final latin = query.replaceAllMapped(
      RegExp('[০-৯]'),
      (m) => String.fromCharCode(m[0]!.codeUnitAt(0) - 0x09E6 + 48),
    );
    final rows = [
      for (final raw in inFocus)
        if (chosen == null || _groupOf(raw) == chosen)
          if (query.isEmpty ||
              FarmJson.text(raw['name']).toLowerCase().contains(query) ||
              FarmJson.text(raw['tagNumber']).toLowerCase().contains(latin))
            raw,
    ]..sort(_bySort);

    // With the whole farm open the rows sit under their section's name.
    final order = [for (final s in sections) s.id, _farmNoSection];
    final items = <Object>[];
    if (section == null && order.length > 2) {
      for (final id in order) {
        final own = [
          for (final raw in rows)
            if (FarmJson.text(raw['sectionId']) == id) raw,
        ];
        if (own.isEmpty) continue;
        items
          ..add((_sectionName(id), own.length))
          ..addAll(own);
      }
    } else {
      items.addAll(rows);
    }
    final filtered =
        section != null ||
        chosen != null ||
        focus != _HerdFocus.all ||
        query.isNotEmpty;

    return Scaffold(
      backgroundColor: PdColors.bg,
      body: Column(
        children: [
          PdHeader(
            title: copy('সব প্রাণী', 'All animals'),
            subtitle: scope.site.name.isEmpty ? null : scope.site.name,
            onBack: () => Navigator.of(context).pop(),
            actions: [
              // Pets and anything registered before the farm module.
              IconButton(
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => RegistryScreen(
                      controller: scope.controller,
                      farms: false,
                    ),
                  ),
                ),
                tooltip: copy('পোষা প্রাণী', 'Pets'),
                icon: const Icon(Icons.pets_rounded, color: PdColors.muted),
              ),
            ],
          ),
          if (loading && animals.isNotEmpty)
            const LinearProgressIndicator(minHeight: 2),
          Expanded(
            child: loading && animals.isEmpty
                ? const PdLoading()
                : error != null && animals.isEmpty
                ? PdBody(
                    children: [PdError(message: error!, onRetry: _load)],
                  )
                : RefreshIndicator(
                    onRefresh: _load,
                    child: CustomScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      slivers: [
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                          sliver: SliverList.list(
                            children: _top(
                              inSection,
                              inFocus.length,
                              counts,
                              chosen,
                              rows.length,
                              filtered,
                            ),
                          ),
                        ),
                        SliverPadding(
                          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
                          // Built as they scroll in, so a large herd stays light.
                          sliver: SliverList.builder(
                            itemCount: items.length,
                            itemBuilder: (context, i) => switch (items[i]) {
                              (final String name, final int count) =>
                                _sectionHead(name, count),
                              final Map<String, dynamic> raw => Padding(
                                padding: const EdgeInsets.only(bottom: 10),
                                child: _Pickable(
                                  on: picked.contains(FarmJson.text(raw['id'])),
                                  onLongPress: () => _toggle(raw),
                                  child: _FarmAnimalCard(
                                    scope: scope,
                                    raw: raw,
                                    sectionName:
                                        FarmJson.text(raw['sectionId']) ==
                                            _farmNoSection
                                        ? copy(
                                            'বিভাগ ঠিক করুন',
                                            'Choose a section',
                                          )
                                        : null,
                                    weigh: _weigh(raw),
                                    groupMissing: _groupMissing(raw),
                                    onOpen: () => picked.isNotEmpty
                                        ? _toggle(raw)
                                        : _open(raw),
                                  ),
                                ),
                              ),
                              _ => const SizedBox.shrink(),
                            },
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
          PdStickyFooter(
            child: picked.isEmpty
                ? PdButton(
                    label: copy('নতুন প্রাণী যোগ করুন', 'Add an animal'),
                    icon: Icons.add_rounded,
                    onPressed: _add,
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              copy(
                                '${copy.digits('${picked.length}')}টি বাছাই করা',
                                '${picked.length} selected',
                              ),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: PdColors.ink,
                              ),
                            ),
                          ),
                          TextButton(
                            onPressed: () => setState(
                              () => picked.addAll([
                                for (final r in rows) FarmJson.text(r['id']),
                              ]),
                            ),
                            child: Text(copy('এখানকার সব', 'All shown')),
                          ),
                          TextButton(
                            onPressed: () => setState(picked.clear),
                            child: Text(copy('বাতিল', 'Cancel')),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _weights,
                              icon: const Icon(Icons.scale_outlined, size: 18),
                              label: Text(copy('ওজন', 'Weights')),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: _moveShed,
                              icon: const Icon(
                                Icons.home_work_outlined,
                                size: 18,
                              ),
                              label: Text(copy('শেড বদল', 'Move shed')),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      PdButton(
                        label: copy(
                          'টিকা বা কৃমিনাশক দিন',
                          'Vaccine or deworming',
                        ),
                        icon: Icons.vaccines_outlined,
                        onPressed: _dose,
                      ),
                    ],
                  ),
          ),
        ],
      ),
    );
  }

  List<Widget> _top(
    List<Map<String, dynamic>> inSection,
    int focusCount,
    Map<String, int> counts,
    String? chosen,
    int shown,
    bool filtered,
  ) {
    final loose = animals
        .where((raw) => FarmJson.text(raw['sectionId']) == _farmNoSection)
        .length;
    return [
      _summary(inSection),
      const SizedBox(height: 12),
      if (failed.isNotEmpty) ...[
        PdNotice(
          title: copy('কিছু প্রাণী আসেনি', 'Some animals did not load'),
          body: copy(
            '${failed.join(', ')}: তালিকা আনা যায়নি। নিচে টেনে আবার চেষ্টা করুন।',
            '${failed.join(', ')}: could not be loaded. Pull down to try again.',
          ),
          tone: PdTone.warn,
          icon: Icons.error_outline_rounded,
        ),
        const SizedBox(height: 12),
      ],
      PdSearchField(
        controller: search,
        hint: copy('নাম বা কানের ট্যাগ নম্বর', 'Name or ear tag number'),
        onChanged: (_) => setState(() {}),
      ),
      const SizedBox(height: 12),
      if (sections.length > 1 || loose > 0) ...[
        _strip([
          PdChoiceChip(
            label: copy('সব বিভাগ', 'All sections'),
            selected: section == null,
            onTap: () => setState(() => section = null),
          ),
          for (final s in sections)
            PdChoiceChip(
              label: _counted(
                s.name(scope.controller.language),
                animals
                    .where((raw) => FarmJson.text(raw['sectionId']) == s.id)
                    .length,
              ),
              selected: section == s.id,
              onTap: () => setState(() => section = s.id),
            ),
          if (loose > 0)
            PdChoiceChip(
              label: _counted(copy('বিভাগ নেই', 'No section'), loose),
              selected: section == _farmNoSection,
              onTap: () => setState(() => section = _farmNoSection),
            ),
        ]),
        const SizedBox(height: 8),
      ],
      _strip([
        PdChoiceChip(
          label: _counted(copy('সব', 'All'), focusCount),
          selected: chosen == null,
          onTap: () => setState(() => group = null),
        ),
        for (final g in const ['', ..._farmGroups, 'BULL', 'SICK'])
          if ((counts[g] ?? 0) > 0)
            PdChoiceChip(
              label: _counted(_farmAnimalGroupLabel(g, copy), counts[g]!),
              selected: chosen == g,
              onTap: () => setState(() => group = g),
            ),
      ]),
      const SizedBox(height: 4),
      if (animals.isNotEmpty)
        Row(
          children: [
            Expanded(
              child: Text(
                copy(
                  '${copy.digits('$shown')}টি দেখানো হচ্ছে',
                  'Showing $shown',
                ),
                style: const TextStyle(fontSize: 13.5, color: PdColors.muted),
              ),
            ),
            if (filtered)
              TextButton(
                onPressed: _clear,
                child: Text(copy('সব দেখুন', 'Show all')),
              ),
            Flexible(
              child: TextButton.icon(
                onPressed: _pickSort,
                icon: const Icon(Icons.sort_rounded, size: 18),
                label: Text(_sortName(sort), overflow: TextOverflow.ellipsis),
              ),
            ),
          ],
        ),
      const SizedBox(height: 4),
      if (animals.isEmpty)
        PdEmpty(
          title: copy('এখনো কোনো প্রাণী নেই', 'No animals yet'),
          body: copy(
            'প্রথম প্রাণী যোগ করলে তালিকা, রেশন ও সূচি তৈরি হবে।',
            'Add the first animal to build the list, rations and schedule.',
          ),
          icon: Icons.pets_rounded,
        )
      else if (shown == 0)
        PdEmpty(
          title: copy('কিছু পাওয়া যায়নি', 'Nothing matched'),
          body: copy(
            'অন্য নাম বা ধরন দিয়ে খুঁজুন।',
            'Try another name or group.',
          ),
          icon: Icons.search_off_rounded,
          actionLabel: copy('সব প্রাণী দেখুন', 'Show all animals'),
          onAction: _clear,
        ),
    ];
  }

  void _toggle(Map<String, dynamic> raw) {
    final id = FarmJson.text(raw['id']);
    setState(() {
      if (!picked.remove(id)) picked.add(id);
    });
  }

  /// One dose job for every ticked animal, in the section of the first one.
  Future<void> _dose() async {
    FarmSectionInfo? first;
    for (final raw in animals) {
      if (picked.contains(FarmJson.text(raw['id']))) {
        first = _sectionOf(raw);
        if (first != null) break;
      }
    }
    final target = first == null ? scope : scope.withSection(first);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) =>
            FarmGroupDosePage(scope: target, preselect: {...picked}),
      ),
    );
    if (mounted) setState(picked.clear);
  }

  /// A kg field for every ticked animal, on one page.
  Future<void> _weights() async {
    FarmSectionInfo? first;
    for (final raw in animals) {
      if (picked.contains(FarmJson.text(raw['id']))) {
        first = _sectionOf(raw);
        if (first != null) break;
      }
    }
    final target = first == null ? scope : scope.withSection(first);
    final rows = [
      for (final raw in animals)
        if (picked.contains(FarmJson.text(raw['id']))) raw,
    ];
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute<bool>(
        builder: (_) => FarmBulkWeightPage(scope: target, animals: rows),
      ),
    );
    if (saved == true && mounted) {
      setState(picked.clear);
      await _load();
    }
  }

  /// Moves every ticked animal of one section into one shed.
  Future<void> _moveShed() async {
    FarmSectionInfo? first;
    for (final raw in animals) {
      if (picked.contains(FarmJson.text(raw['id']))) {
        first = _sectionOf(raw);
        if (first != null) break;
      }
    }
    if (first == null) return;
    final target = scope.withSection(first);
    final ids = [
      for (final raw in animals)
        if (picked.contains(FarmJson.text(raw['id'])) &&
            FarmJson.text(raw['sectionId']) == first.id)
          FarmJson.text(raw['id']),
    ];
    final messenger = ScaffoldMessenger.of(context);
    try {
      final sheds = FarmJson.rows(
        await target.api.farm(target.farmId, 'sheds'),
        'sheds',
      );
      if (!mounted) return;
      if (sheds.isEmpty) {
        messenger.showSnackBar(
          SnackBar(
            content: Text(copy('আগে একটি শেড বানান।', 'Add a shed first.')),
          ),
        );
        return;
      }
      final shed = await showModalBottomSheet<Map<String, dynamic>>(
        context: context,
        builder: (sheet) => SafeArea(
          child: ListView(
            shrinkWrap: true,
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  copy(
                    '${copy.digits('${ids.length}')}টি প্রাণী কোন শেডে?',
                    'Move ${ids.length} animals to which shed?',
                  ),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              for (final s in sheds)
                ListTile(
                  title: Text(FarmJson.text(s['name'])),
                  onTap: () => Navigator.of(sheet).pop(s),
                ),
            ],
          ),
        ),
      );
      if (shed == null || !mounted) return;
      await target.api.post(target.farmId, 'sheds/assign', {
        'shedId': FarmJson.text(shed['id']),
        'animalIds': ids,
      });
      if (!mounted) return;
      setState(picked.clear);
      messenger.showSnackBar(
        SnackBar(content: Text(copy('শেড বদল হয়েছে', 'Moved'))),
      );
      await _load();
    } catch (_) {
      messenger.showSnackBar(
        SnackBar(content: Text(copy('শেড বদল ব্যর্থ', 'Could not move'))),
      );
    }
  }

  String _counted(String label, int count) =>
      copy('$label ${copy.digits('$count')}', '$label $count');

  Widget _strip(List<Widget> chips) => SingleChildScrollView(
    scrollDirection: Axis.horizontal,
    child: Row(
      children: [
        for (var i = 0; i < chips.length; i++) ...[
          if (i > 0) const SizedBox(width: 8),
          chips[i],
        ],
      ],
    ),
  );

  Widget _sectionHead(String name, int count) => Padding(
    padding: const EdgeInsets.only(top: 6, bottom: 8),
    child: Row(
      children: [
        Expanded(
          child: Text(
            name,
            style: const TextStyle(
              fontSize: 17,
              height: 24 / 17,
              fontWeight: FontWeight.w700,
              color: PdColors.ink,
            ),
          ),
        ),
        Text(
          copy('${copy.digits('$count')}টি', '$count'),
          style: const TextStyle(fontSize: 14, color: PdColors.muted),
        ),
      ],
    ),
  );

  /// Four counts on the brand colour; tapping one filters the list.
  Widget _summary(List<Map<String, dynamic>> rows) {
    Widget tile(_HerdFocus f, String label) {
      final on = focus == f;
      final count = rows.where((raw) => _inFocus(raw, f)).length;
      return Expanded(
        child: Semantics(
          button: true,
          selected: on,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() {
              focus = on ? _HerdFocus.all : f;
              group = null;
            }),
            child: Container(
              constraints: const BoxConstraints(minHeight: 76),
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              decoration: BoxDecoration(
                color: on ? Colors.white : const Color(0x1FFFFFFF),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    copy.digits('$count'),
                    style: TextStyle(
                      fontSize: 22,
                      height: 30 / 22,
                      fontWeight: FontWeight.w700,
                      color: on ? PdColors.primary : Colors.white,
                    ),
                  ),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.5,
                      height: 17 / 12.5,
                      fontWeight: FontWeight.w600,
                      color: on ? PdColors.primary : Colors.white,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [PdColors.primary, PdColors.primaryDark],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            tile(_HerdFocus.all, copy('মোট প্রাণী', 'Animals')),
            const SizedBox(width: 8),
            tile(_HerdFocus.weigh, copy('ওজন বাকি', 'To weigh')),
            const SizedBox(width: 8),
            tile(_HerdFocus.noGroup, copy('দল নেই', 'No group')),
            const SizedBox(width: 8),
            tile(_HerdFocus.pregnant, copy('গাভিন', 'Pregnant')),
          ],
        ),
      ),
    );
  }
}

/// One animal: photo, name, tag, who it is, and what needs doing.
class _FarmAnimalCard extends StatelessWidget {
  const _FarmAnimalCard({
    required this.scope,
    required this.raw,
    required this.weigh,
    required this.groupMissing,
    required this.onOpen,
    this.sectionName,
  });
  final FarmScope scope;
  final Map<String, dynamic> raw;
  final bool weigh;
  final bool groupMissing;
  final VoidCallback onOpen;

  /// Only set when the animal has no section and the card asks for one.
  final String? sectionName;

  @override
  Widget build(BuildContext context) {
    final copy = scope.copy;
    final row = FarmAnimalRow(raw);
    final stage = FarmJson.text(raw['stage']);
    final weight = FarmJson.number(raw['weightKg']);
    final meta = _farmAnimalMeta(raw, copy);
    return PdCard(
      onTap: onOpen,
      child: Row(
        children: [
          PdAvatar(
            photoUrl: row.photoUrl,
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
                    // Shown exactly as printed on the ear tag.
                    if (row.tag != null) PdTagChip(row.tag!),
                  ],
                ),
                if (meta.isNotEmpty)
                  Text(
                    meta,
                    style: const TextStyle(
                      fontSize: 13.5,
                      height: 20 / 13.5,
                      color: PdColors.muted,
                    ),
                  ),
                const SizedBox(height: 5),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (sectionName != null)
                      PdStatusChip(
                        sectionName!,
                        tone: PdTone.warn,
                        icon: Icons.grid_view_rounded,
                      ),
                    if (_farmStageName(stage, copy) != null)
                      PdStatusChip(
                        _farmStageName(stage, copy)!,
                        tone: stage == 'SICK_ISOLATED'
                            ? PdTone.error
                            : PdTone.ok,
                      )
                    else if (groupMissing)
                      PdStatusChip(
                        copy('দল ঠিক করুন', 'Set the group'),
                        tone: PdTone.warn,
                      ),
                    if (weigh)
                      PdStatusChip(
                        copy('ওজন মাপতে হবে', 'Weigh this one'),
                        tone: PdTone.warn,
                        icon: Icons.scale_outlined,
                      )
                    else if (weight != null)
                      PdStatusChip(pdAmount(weight, bengali: copy.bengali)),
                    if (FarmJson.flag(raw['pregnant']))
                      PdStatusChip(
                        copy('গাভিন', 'Pregnant'),
                        tone: PdTone.info,
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          const Icon(
            Icons.chevron_right_rounded,
            size: 22,
            color: PdColors.muted,
          ),
        ],
      ),
    );
  }
}

/// Marks an animal card as ticked; a long press ticks it.
class _Pickable extends StatelessWidget {
  const _Pickable({
    required this.on,
    required this.onLongPress,
    required this.child,
  });
  final bool on;
  final VoidCallback onLongPress;
  final Widget child;

  @override
  Widget build(BuildContext context) => GestureDetector(
    onLongPress: onLongPress,
    child: Stack(
      children: [
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: on ? PdColors.primary : Colors.transparent,
              width: 2,
            ),
          ),
          child: child,
        ),
        if (on)
          const Positioned(
            top: 8,
            right: 8,
            child: Icon(
              Icons.check_circle_rounded,
              color: PdColors.primary,
              size: 22,
            ),
          ),
      ],
    ),
  );
}
