part of '../../main.dart';

/// Runs the two-step add-animal flow and returns the animal the server
/// created, or null when the operator backed out.
Future<BookingAnimal?> openBookingAddAnimal(
  BuildContext context, {
  required AuthApi api,
  required AppLanguage language,
}) => Navigator.of(context).push<BookingAnimal>(
  MaterialPageRoute<BookingAnimal>(
    builder: (_) => AddAnimalSpeciesScreen(api: api, language: language),
  ),
);

/// Screen 5 — pick the species to register.
class AddAnimalSpeciesScreen extends StatefulWidget {
  const AddAnimalSpeciesScreen({
    required this.api,
    required this.language,
    super.key,
  });

  final AuthApi api;
  final AppLanguage language;

  @override
  State<AddAnimalSpeciesScreen> createState() => _AddAnimalSpeciesScreenState();
}

class _AddAnimalSpeciesScreenState extends State<AddAnimalSpeciesScreen> {
  List<CatalogSpecies> catalog = const [];
  CatalogSpecies? chosen;
  String query = '';
  bool loading = true;
  bool failed = false;

  /// Stored pet kinds (customer_context_v1) when dynamic onboarding is on.
  List<String>? prefillPetKinds;
  bool _appliedPrefill = false;

  String t(String bn, String en) => _authCopy(widget.language, bn, en);

  @override
  void initState() {
    super.initState();
    load();
    _readPrefill();
  }

  /// Reads the stored `pet_kinds` answer. Fail-open: nothing changes on error
  /// or when the flag is off.
  Future<void> _readPrefill() async {
    if (!DynamicOnboardingFlags.enabled) return;
    try {
      final data = _onboardingUnwrap(
        await widget.api.onboarding('GET', '/customer_context_v1'),
      );
      final progress = data['progress'];
      if (progress is! Map) return;
      final list = progress['answers'] is List
          ? progress['answers'] as List
          : const [];
      String? context;
      for (final item in list.whereType<Map>()) {
        if (item['stepId'] == 'context') {
          final value = item['value'];
          if (value is String) context = value;
        }
      }
      if (context != 'PET' && context != 'BOTH') return;
      final kinds = <String>[];
      for (final item in list.whereType<Map>()) {
        if (item['stepId'] == 'pet_kinds') {
          kinds.addAll(_onboardingKinds(item['value']));
        }
      }
      if (!mounted) return;
      setState(() => prefillPetKinds = kinds.isEmpty ? null : kinds);
      // The catalog may already be on screen: apply now instead of waiting.
      if (!loading) _applyPrefill(catalog);
    } catch (_) {
      // Fail open.
    }
  }

  /// Preselects the species when exactly one stored pet kind maps to a
  /// supported pet here. Never auto-advances; bird drill-in is left alone.
  void _applyPrefill(List<CatalogSpecies> rows) {
    if (_appliedPrefill || prefillPetKinds == null || chosen != null) return;
    final codes = <String>{
      for (final kind in prefillPetKinds!)
        if (_kindToAnimalCode[kind] != null) _kindToAnimalCode[kind]!,
    };
    final matches = rows
        .where(
          (species) =>
              species.isPet &&
              species.code != 'PET_BIRD' &&
              codes.any((c) => c.toLowerCase() == species.code.toLowerCase()),
        )
        .toList();
    if (matches.length != 1) return;
    _appliedPrefill = true;
    if (mounted) setState(() => chosen = matches.single);
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      failed = false;
    });
    try {
      final rows = await BookingData(widget.api).loadCatalog();
      if (!mounted) return;
      setState(() {
        catalog = rows;
        loading = false;
      });
      _applyPrefill(rows);
    } catch (_) {
      if (mounted) {
        setState(() {
          loading = false;
          failed = true;
        });
      }
    }
  }

  /// Livestock register through the farm registry, pets do not.
  List<CatalogSpecies> get livestock =>
      catalog.where((species) => !species.isPet).toList();

  /// Pets, minus the pet birds that drill in on their own screen.
  List<CatalogSpecies> get pets => catalog
      .where((species) => species.isPet && species.code != 'PET_BIRD')
      .toList();

  CatalogSpecies? get birds =>
      catalog.where((species) => species.code == 'PET_BIRD').firstOrNull;

  static const _birdSearchWords = [
    'পাখি',
    'পোষা পাখি',
    'টিয়া',
    'ম্যাকাও',
    'বাজরিগার',
    'কবুতর',
    'bird',
    'parrot',
    'macaw',
    'pigeon',
  ];

  bool matches(CatalogSpecies species) {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return true;
    return [
      species.labelBn,
      species.labelEn,
      species.code,
      for (final breed in species.breeds) ...[breed.labelBn, breed.labelEn],
    ].join(' ').toLowerCase().contains(needle);
  }

  /// The bird row is one drill-in, so it answers to bird words as well as to
  /// the row's own label.
  bool get showBirds {
    if (birds == null) return false;
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return true;
    return _birdSearchWords.any((word) => word.toLowerCase().contains(needle));
  }

  @override
  Widget build(BuildContext context) =>
      TelemedTheme(child: Builder(builder: _build));

  Widget _build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final visibleLivestock = livestock.where(matches).toList();
    final visiblePets = pets.where(matches).toList();
    final birdRow = birds;
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: BookingHeader(
        language: widget.language,
        title: t('নতুন প্রাণী যোগ করুন', 'Add a new animal'),
        subtitle: t('ধাপ ১ / ২ · প্রাণীর ধরন', 'Step 1 / 2 · Animal type'),
        onBack: () => Navigator.of(context).maybePop(),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              TelemedTokens.spaceLG,
              TelemedTokens.spaceMD,
              TelemedTokens.spaceLG,
              TelemedTokens.spaceXS,
            ),
            child: BookingSearchField(
              hint: t(
                'প্রাণী খুঁজুন, যেমন: গরু, টিয়া',
                'Search, e.g. cow, parrot',
              ),
              onChanged: (value) => setState(() => query = value),
            ),
          ),
          Expanded(
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : failed
                ? Center(
                    child: Padding(
                      padding: BookingMetrics.pagePadding,
                      child: _DashboardError(
                        language: widget.language,
                        onRetry: load,
                      ),
                    ),
                  )
                : SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(
                      TelemedTokens.spaceLG,
                      TelemedTokens.spaceSM,
                      TelemedTokens.spaceLG,
                      TelemedTokens.spaceLG,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (visibleLivestock.isNotEmpty) ...[
                          BookingSectionLabel(t('গবাদিপশু', 'Livestock')),
                          _BookingTileGrid(
                            children: [
                              for (final species in visibleLivestock)
                                _SpeciesTile(
                                  label: species.label(widget.language),
                                  imageKey: bookingImageKey(species.code),
                                  selected: chosen?.code == species.code,
                                  onTap: () => setState(() => chosen = species),
                                ),
                            ],
                          ),
                          const SizedBox(height: TelemedTokens.spaceMD),
                        ],
                        if (visiblePets.isNotEmpty) ...[
                          BookingSectionLabel(t('পোষা প্রাণী', 'Pets')),
                          _BookingTileGrid(
                            children: [
                              for (final species in visiblePets)
                                _SpeciesTile(
                                  label: species.label(widget.language),
                                  imageKey: bookingImageKey(species.code),
                                  selected: chosen?.code == species.code,
                                  onTap: () => setState(() => chosen = species),
                                ),
                            ],
                          ),
                          const SizedBox(height: TelemedTokens.spaceMD),
                        ],
                        if (showBirds) ...[
                          BookingSectionLabel(t('পোষা পাখি', 'Pet birds')),
                          SizedBox(
                            height: 64,
                            child: Material(
                              color: scheme.surface,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(14),
                                side: BorderSide(
                                  color: chosen?.code == 'PET_BIRD'
                                      ? scheme.primary
                                      : scheme.outlineVariant,
                                  width: chosen?.code == 'PET_BIRD' ? 2 : 1,
                                ),
                              ),
                              child: InkWell(
                                onTap: () {
                                  if (birdRow != null) _continue(birdRow);
                                },
                                borderRadius: BorderRadius.circular(14),
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                  ),
                                  child: Row(
                                    children: [
                                      ClipRRect(
                                        borderRadius: BorderRadius.circular(20),
                                        child: SizedBox.square(
                                          dimension: 40,
                                          child: Image.asset(
                                            _animalArtworkPath('bird'),
                                            fit: BoxFit.cover,
                                            excludeFromSemantics: true,
                                            errorBuilder: (_, _, _) => Icon(
                                              Icons.flutter_dash,
                                              size: 22,
                                              color: scheme.primary,
                                            ),
                                          ),
                                        ),
                                      ),
                                      const SizedBox(
                                        width: TelemedTokens.spaceMD,
                                      ),
                                      Expanded(
                                        child: Column(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              t(
                                                'টিয়া, ম্যাকাও, বাজরিগার ও অন্যান্য',
                                                'Parrots, macaws, budgerigars and more',
                                              ),
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: BookingType.option(context)
                                                  .copyWith(fontSize: 15),
                                            ),
                                            Text(
                                              t(
                                                'নাম লিখে বেছে নিন',
                                                'Choose by name',
                                              ),
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: BookingType.tiny(context)
                                                  .copyWith(
                                                    color:
                                                        scheme.onSurfaceVariant,
                                                  ),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Icon(
                                        Icons.chevron_right,
                                        size: 20,
                                        color: scheme.onSurfaceVariant,
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                        if (!loading &&
                            !failed &&
                            visibleLivestock.isEmpty &&
                            visiblePets.isEmpty &&
                            !showBirds)
                          Padding(
                            padding: const EdgeInsets.only(top: 32),
                            child: Text(
                              t(
                                'কোনো প্রাণীর ধরন পাওয়া যায়নি। অন্য নাম দিয়ে খুঁজুন।',
                                'No animal type found. Try another name.',
                              ),
                              style: BookingType.body(context)
                                  .copyWith(color: scheme.onSurfaceVariant),
                            ),
                          ),
                      ],
                    ),
                  ),
          ),
        ],
      ),
      bottomNavigationBar: BookingFooter(
        child: BookingPrimaryAction(
          label: chosen == null
              ? t('পরবর্তী · ধরন বাছুন', 'Next · Choose a type')
              : t(
                  'পরবর্তী · ${chosen!.label(widget.language)}',
                  'Next · ${chosen!.label(widget.language)}',
                ),
          onPressed: chosen == null ? null : () => _continue(chosen!),
        ),
      ),
    );
  }

  Future<void> _continue(CatalogSpecies species) async {
    if (species.code == 'PET_BIRD') {
      List<BookingSpecies> rows;
      try {
        final speciesRows = await BookingData(widget.api).loadSpecies();
        rows = speciesRows
            .where((entry) => entry.code == 'PET_BIRD')
            .expand((entry) => entry.children)
            .toList();
      } catch (_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              t(
                'পাখির তালিকা আনা যায়নি। আবার চেষ্টা করুন।',
                'Could not load the bird list. Try again.',
              ),
            ),
          ),
        );
        return;
      }
      if (!mounted) return;
      final picked = await Navigator.of(context).push<String>(
        MaterialPageRoute<String>(
          builder: (_) =>
              AddBirdSpeciesScreen(language: widget.language, birds: rows),
        ),
      );
      if (picked == null || !mounted) return;
      await _openDetails(species, breedNote: picked, speciesLabel: picked);
      return;
    }
    await _openDetails(species);
  }

  Future<void> _openDetails(
    CatalogSpecies species, {
    String? breedNote,
    String? speciesLabel,
  }) async {
    final created = await Navigator.of(context).push<BookingAnimal>(
      MaterialPageRoute<BookingAnimal>(
        builder: (_) => AddAnimalDetailsScreen(
          api: widget.api,
          language: widget.language,
          species: species,
          breedNote: breedNote,
          speciesLabel: speciesLabel,
        ),
      ),
    );
    if (created != null && mounted) Navigator.of(context).pop(created);
  }
}

/// Four-up species tiles, the artboard's 84-point squares.
class _BookingTileGrid extends StatelessWidget {
  const _BookingTileGrid({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final columns = constraints.maxWidth >= 560 ? 6 : 4;
      const gap = TelemedTokens.spaceSM;
      final width = (constraints.maxWidth - gap * (columns - 1)) / columns;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );
}

class _SpeciesTile extends StatelessWidget {
  const _SpeciesTile({
    required this.label,
    required this.imageKey,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String imageKey;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      button: true,
      child: SizedBox(
        height: BookingMetrics.speciesTileHeight(context),
        child: Material(
          color: selected ? scheme.primaryContainer : scheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
            side: BorderSide(
              color: selected ? scheme.primary : scheme.outlineVariant,
              width: selected ? 2 : 1,
            ),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(14),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(
                      BookingMetrics.speciesCircle / 2,
                    ),
                    child: SizedBox.square(
                      dimension: BookingMetrics.speciesCircle,
                      child: Image.asset(
                        _animalArtworkPath(imageKey),
                        fit: BoxFit.cover,
                        excludeFromSemantics: true,
                        errorBuilder: (_, _, _) => Center(
                          child: Icon(
                            Icons.pets_outlined,
                            size: 20,
                            color: scheme.primary,
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: TelemedTokens.spaceXS),
                  Text(
                    label,
                    maxLines: 2,
                    textAlign: TextAlign.center,
                    overflow: TextOverflow.ellipsis,
                    style: BookingType.option(context).copyWith(
                      fontSize: 14,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                      color: selected ? scheme.onPrimaryContainer : null,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Screen 6 — the pet-bird sub-types.
class AddBirdSpeciesScreen extends StatefulWidget {
  const AddBirdSpeciesScreen({
    required this.language,
    required this.birds,
    super.key,
  });

  final AppLanguage language;

  /// Every bird row the catalog returned, `PET_BIRD` included.
  final List<BookingSpecies> birds;

  @override
  State<AddBirdSpeciesScreen> createState() => _AddBirdSpeciesScreenState();
}

class _AddBirdSpeciesScreenState extends State<AddBirdSpeciesScreen> {
  String query = '';
  String? chosen;

  String t(String bn, String en) => _authCopy(widget.language, bn, en);

  List<BookingSpecies> get all => widget.birds
      .where((bird) => bird.code.startsWith('bird_'))
      .toList(growable: false);

  List<BookingSpecies> get matches => all.where((bird) {
    final needle = query.trim().toLowerCase();
    if (needle.isEmpty) return true;
    return [
      bird.labelBn,
      bird.labelEn,
      bird.code,
    ].join(' ').toLowerCase().contains(needle);
  }).toList();

  @override
  Widget build(BuildContext context) =>
      TelemedTheme(child: Builder(builder: _build));

  Widget _build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final rows = matches;
    final popular = all.take(3).toList();
    final popularCodes = {for (final bird in popular) bird.code};
    final grouped = query.trim().isEmpty
        ? rows.where((bird) => !popularCodes.contains(bird.code))
        : rows;
    final groups = <String, List<BookingSpecies>>{};
    for (final bird in grouped) {
      groups.putIfAbsent(bookingBirdFamily(bird.code), () => []).add(bird);
    }
    final selectedBird = all.where((bird) => bird.code == chosen).firstOrNull;
    return Scaffold(
      backgroundColor: scheme.surface,
      appBar: BookingHeader(
        language: widget.language,
        title: t('পোষা পাখি', 'Pet birds'),
        subtitle: t('কোন ধরনের পাখি?', 'Which kind of bird?'),
        onBack: () => Navigator.of(context).maybePop(),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              TelemedTokens.spaceLG,
              TelemedTokens.spaceMD,
              TelemedTokens.spaceLG,
              TelemedTokens.spaceXS,
            ),
            child: BookingSearchField(
              hint: t('ধরন খুঁজুন', 'Search a kind'),
              fill: TelemedTokens.surface,
              onChanged: (value) => setState(() => query = value),
            ),
          ),
          Expanded(
            child: rows.isEmpty
                ? Padding(
                    padding: BookingMetrics.pagePadding,
                    child: Text(
                      t(
                        'কোনো পাখির ধরন পাওয়া যায়নি। নিচে নিজে নাম লিখুন।',
                        'No bird kind found. Type its name below.',
                      ),
                      style: BookingType.body(context)
                          .copyWith(color: scheme.onSurfaceVariant),
                    ),
                  )
                : ListView(
                    padding: const EdgeInsets.only(
                      bottom: TelemedTokens.spaceLG,
                    ),
                    children: [
                      if (query.trim().isEmpty && popular.isNotEmpty) ...[
                        BookingSectionLabel(t('জনপ্রিয়', 'Popular')),
                        for (final bird in popular)
                          _BirdRow(
                            bird: bird,
                            language: widget.language,
                            selected: chosen == bird.code,
                            onTap: () => setState(() => chosen = bird.code),
                          ),
                      ],
                      for (final entry in groups.entries)
                        if (entry.value.isNotEmpty) ...[
                          Container(
                            decoration: BoxDecoration(
                              border: Border(
                                top: BorderSide(color: scheme.outlineVariant),
                              ),
                            ),
                            margin: const EdgeInsets.only(
                              top: TelemedTokens.spaceXS,
                            ),
                            child: BookingSectionLabel(entry.key),
                          ),
                          for (final bird in entry.value)
                            _BirdRow(
                              bird: bird,
                              language: widget.language,
                              selected: chosen == bird.code,
                              onTap: () => setState(() => chosen = bird.code),
                            ),
                        ],
                      Container(
                        decoration: BoxDecoration(
                          border: Border(
                            top: BorderSide(color: scheme.outlineVariant),
                          ),
                        ),
                        margin: const EdgeInsets.only(
                          top: TelemedTokens.spaceXS,
                        ),
                        child: BookingSectionLabel(
                          t('তালিকায় নেই?', 'Not in the list?'),
                        ),
                      ),
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: TelemedTokens.spaceLG,
                          vertical: TelemedTokens.spaceSM,
                        ),
                        child: InkWell(
                          onTap: _typeOwnBird,
                          borderRadius: BorderRadius.circular(10),
                          child: Row(
                            children: [
                              BookingDashedBox(
                                color: scheme.primary,
                                radius: 10,
                                child: SizedBox.square(
                                  dimension: BookingMetrics.birdThumb,
                                  child: Icon(
                                    Icons.add,
                                    size: 20,
                                    color: scheme.primary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: TelemedTokens.spaceMD),
                              Expanded(
                                child: Text(
                                  t(
                                    'অন্য পাখি — নিজে লিখুন',
                                    'Another bird — type it',
                                  ),
                                  style: BookingType.option(context).copyWith(
                                    fontSize: 15,
                                    color: scheme.primary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ],
      ),
      bottomNavigationBar: BookingFooter(
        child: BookingPrimaryAction(
          label: selectedBird == null
              ? t('পরবর্তী · পাখি বাছুন', 'Next · Choose a bird')
              : t(
                  'পরবর্তী · ${selectedBird.label(widget.language)}',
                  'Next · ${selectedBird.label(widget.language)}',
                ),
          onPressed: selectedBird == null
              ? null
              : () =>
                    Navigator.of(context)
                        .pop(selectedBird.label(widget.language)),
        ),
      ),
    );
  }

  Future<void> _typeOwnBird() async {
    final name = await showDialog<String>(
      context: context,
      builder: (context) => _BookingTextPrompt(
        language: widget.language,
        title: t('পাখির নাম লিখুন', 'Type the bird name'),
        hint: t('যেমন: দেশি টিয়া', 'e.g. local parrot'),
      ),
    );
    final trimmed = name?.trim() ?? '';
    if (trimmed.isEmpty || !mounted) return;
    Navigator.of(context).pop(trimmed);
  }
}

/// The bird families the catalog order implies. Codes are stable, so this
/// grouping holds without a family field on the wire.
String bookingBirdFamily(String code) => switch (code) {
  'bird_blue_gold_macaw' ||
  'bird_scarlet_macaw' ||
  'bird_green_wing_macaw' ||
  'bird_hyacinth_macaw' => 'ম্যাকাও',
  'bird_common_myna' ||
  'bird_hill_myna' ||
  'bird_rock_pigeon' ||
  'bird_zebra_finch' ||
  'bird_gouldian_finch' ||
  'bird_society_finch' ||
  'bird_java_sparrow' ||
  'bird_canary' => 'অন্যান্য পাখি',
  _ => 'টিয়া',
};

class _BirdRow extends StatelessWidget {
  const _BirdRow({
    required this.bird,
    required this.language,
    required this.selected,
    required this.onTap,
  });

  final BookingSpecies bird;
  final AppLanguage language;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? scheme.primaryContainer : Colors.transparent,
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(
              minHeight: BookingMetrics.rowHeight,
            ),
            decoration: selected
                ? BoxDecoration(
                    border: Border(
                      left: BorderSide(color: scheme.primary, width: 4),
                    ),
                  )
                : null,
            padding: const EdgeInsets.symmetric(
              horizontal: TelemedTokens.spaceLG,
              vertical: TelemedTokens.spaceLG,
            ),
            child: Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(10),
                  child: SizedBox.square(
                    dimension: BookingMetrics.birdThumb,
                    child: Image.asset(
                      _animalArtworkPath(
                        bird.imageKey.isEmpty ? bird.code : bird.imageKey,
                      ),
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                      errorBuilder: (_, _, _) => ColoredBox(
                        color: scheme.surfaceContainerLow,
                        child: Icon(
                          Icons.flutter_dash,
                          size: 20,
                          color: scheme.primary,
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: TelemedTokens.spaceMD),
                Expanded(
                  child: Text(
                    bird.label(language),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: BookingType.option(context).copyWith(
                      fontSize: 15,
                      fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(width: TelemedTokens.spaceSM),
                BookingSelectionDot(selected: selected),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Screen 7 — the details the registry needs before it will store the animal.
class AddAnimalDetailsScreen extends StatefulWidget {
  const AddAnimalDetailsScreen({
    required this.api,
    required this.language,
    required this.species,
    this.breedNote,
    this.speciesLabel,
    super.key,
  });

  final AuthApi api;
  final AppLanguage language;
  final CatalogSpecies species;

  /// Bird code or free-typed bird name, stored as the breed note.
  final String? breedNote;
  final String? speciesLabel;

  @override
  State<AddAnimalDetailsScreen> createState() => _AddAnimalDetailsScreenState();
}

class _AddAnimalDetailsScreenState extends State<AddAnimalDetailsScreen> {
  final name = TextEditingController();
  final age = TextEditingController();
  final tag = TextEditingController();
  final photos = <String, PickedPhoto>{};
  String sex = 'UNKNOWN';
  String? breedCode;
  bool inYears = false;
  bool busy = false;
  String? error;

  String t(String bn, String en) => _authCopy(widget.language, bn, en);
  bool get english => widget.language == AppLanguage.english;

  @override
  void initState() {
    super.initState();
    name.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    name.dispose();
    age.dispose();
    tag.dispose();
    super.dispose();
  }

  CatalogBreed? get breed =>
      widget.species.breeds.where((row) => row.code == breedCode).firstOrNull;

  /// Months as the server stores them; years are a display convenience.
  int? get ageMonths {
    final raw = num.tryParse(age.text.trim());
    if (raw == null || raw < 0) return null;
    final months = inYears ? (raw * 12).round() : raw.round();
    return months <= 1200 ? months : null;
  }

  List<String> get angles => widget.species.photoAngles;

  bool get photosComplete {
    final required = widget.species.requiredAngles.isEmpty
        ? widget.species.minPhotos
        : widget.species.requiredAngles.length;
    final present = widget.species.requiredAngles.isEmpty
        ? photos.length
        : widget.species.requiredAngles.where(photos.containsKey).length;
    return present >= required && photos.isNotEmpty;
  }

  @override
  Widget build(BuildContext context) =>
      TelemedTheme(child: Builder(builder: _build));

  Widget _build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final title = widget.speciesLabel ?? widget.species.label(widget.language);
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: BookingHeader(
        language: widget.language,
        title: t('প্রাণীর তথ্য', 'Animal details'),
        subtitle: t('ধাপ ২ / ২', 'Step 2 / 2'),
        onBack: busy ? null : () => Navigator.of(context).maybePop(),
      ),
      body: BookingBody(
        children: [
          Row(
            children: [
              _PhotoSlot(
                label: photos[angles.first] == null
                    ? t('ছবি যোগ', 'Add photo')
                    : t('ছবি', 'Photo'),
                angle: angles.first,
                photo: photos[angles.first],
                onTap: busy ? null : () => _pick(angles.first),
              ),
              const SizedBox(width: TelemedTokens.spaceMD),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t('নির্বাচিত ধরন', 'Selected type'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: BookingType.tiny(context)
                          .copyWith(color: scheme.onSurfaceVariant),
                    ),
                    Text(
                      title,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: BookingType.cardTitle(context),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: TelemedTokens.spaceSM),
              BookingChangeButton(
                label: t('পরিবর্তন', 'Change'),
                onPressed: busy ? null : () => Navigator.of(context).maybePop(),
              ),
            ],
          ),
          if (angles.length > 1) ...[
            const SizedBox(height: TelemedTokens.spaceMD),
            Text(
              t(
                'প্রতিটি দিকের ছবি দরকার: ${angles.map((angle) => _angleLabel(angle, widget.language)).join(', ')}',
                'A photo of each side is needed: ${angles.join(', ')}',
              ),
              style: BookingType.tiny(context)
                  .copyWith(color: scheme.onSurfaceVariant),
            ),
            const SizedBox(height: TelemedTokens.spaceSM),
            Wrap(
              spacing: TelemedTokens.spaceMD,
              runSpacing: TelemedTokens.spaceMD,
              children: [
                for (final angle in angles.skip(1))
                  _PhotoSlot(
                    label: _angleLabel(angle, widget.language),
                    angle: angle,
                    photo: photos[angle],
                    onTap: busy ? null : () => _pick(angle),
                    size: 56,
                  ),
              ],
            ),
          ],
          const SizedBox(height: TelemedTokens.spaceLG),
          _BookingField(
            label: t('নাম *', 'Name *'),
            child: TextField(
              controller: name,
              enabled: !busy,
              textInputAction: TextInputAction.next,
              style: BookingType.body(context),
              decoration: _bookingFieldDecoration(
                scheme,
                t('যেমন: মিঠু', 'e.g. Mithu'),
              ),
            ),
          ),
          const SizedBox(height: 14),
          if (widget.species.breeds.isNotEmpty) ...[
            _BookingField(
              label: t('জাত (জানা থাকলে)', 'Breed (if known)'),
              child: InkWell(
                onTap: busy ? null : _pickBreed,
                borderRadius: BorderRadius.circular(
                  TelemedTokens.radiusControl,
                ),
                child: Container(
                  height: BookingMetrics.fieldHeight,
                  padding: const EdgeInsets.symmetric(horizontal: 14),
                  decoration: _bookingBoxDecoration(scheme),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          breed?.label(widget.language) ??
                              t('জাত খুঁজে বেছে নিন', 'Choose a breed'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: BookingType.body(context).copyWith(
                            color: breed == null
                                ? scheme.onSurfaceVariant
                                : scheme.onSurface,
                          ),
                        ),
                      ),
                      Icon(
                        Icons.keyboard_arrow_down,
                        size: 20,
                        color: scheme.onSurfaceVariant,
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
          ],
          _BookingField(
            label: t('লিঙ্গ', 'Sex'),
            child: Row(
              children: [
                for (final option in const [
                  ('MALE', 'পুরুষ', 'Male'),
                  ('FEMALE', 'স্ত্রী', 'Female'),
                  ('UNKNOWN', 'জানি না', 'Unknown'),
                ])
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        right: option.$1 == 'UNKNOWN'
                            ? 0
                            : TelemedTokens.spaceSM,
                      ),
                      child: _OptionButton(
                        label: _authCopy(widget.language, option.$2, option.$3),
                        selected: sex == option.$1,
                        onTap: busy
                            ? null
                            : () => setState(() => sex = option.$1),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _BookingField(
            label: t('বয়স', 'Age'),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: age,
                    enabled: !busy,
                    keyboardType: TextInputType.number,
                    style: BookingType.body(context),
                    decoration: _bookingFieldDecoration(
                      scheme,
                      t('সংখ্যা', 'Number'),
                    ),
                  ),
                ),
                const SizedBox(width: TelemedTokens.spaceSM),
                Container(
                  height: BookingMetrics.fieldHeight,
                  decoration: BoxDecoration(
                    color: scheme.surface,
                    borderRadius: BorderRadius.circular(
                      TelemedTokens.radiusControl,
                    ),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: Row(
                    children: [
                      _AgeToggle(
                        label: t('মাস', 'Months'),
                        selected: !inYears,
                        onTap: busy
                            ? null
                            : () => setState(() => inYears = false),
                      ),
                      _AgeToggle(
                        label: t('বছর', 'Years'),
                        selected: inYears,
                        onTap: busy
                            ? null
                            : () => setState(() => inYears = true),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _BookingField(
            label: t(
              'ট্যাগ বা রিং নম্বর (ঐচ্ছিক)',
              'Tag or ring number (optional)',
            ),
            child: TextField(
              controller: tag,
              enabled: !busy,
              textInputAction: TextInputAction.done,
              style: BookingType.body(context),
              decoration: _bookingFieldDecoration(
                scheme,
                t('নম্বর লিখুন', 'Type a number'),
              ),
            ),
          ),
          if (error != null) ...[
            const SizedBox(height: TelemedTokens.spaceMD),
            Text(
              error!,
              style: BookingType.body(context).copyWith(color: scheme.error),
            ),
          ],
          const SizedBox(height: 96),
        ],
      ),
      bottomNavigationBar: BookingFooter(
        child: BookingPrimaryAction(
          label: busy
              ? t('সংরক্ষণ হচ্ছে…', 'Saving…')
              : t('সংরক্ষণ করে নির্বাচন করুন', 'Save and select'),
          onPressed: busy ? null : _save,
        ),
      ),
    );
  }

  Future<void> _pick(String angle) async {
    try {
      final picked = await bookingPickPhoto();
      if (picked == null || !mounted) return;
      setState(() {
        photos[angle] = picked;
        error = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(
        () => error = t(
          'ছবি নির্বাচন করা যায়নি। JPG, PNG বা WebP ছবি দিন।',
          'Could not select the photo. Choose a JPG, PNG or WebP image.',
        ),
      );
    }
  }

  Future<void> _pickBreed() async {
    final picked = await showModalBottomSheet<CatalogBreed>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                TelemedTokens.spaceLG,
                0,
                TelemedTokens.spaceLG,
                TelemedTokens.spaceSM,
              ),
              child: Text(
                t('জাত বাছুন', 'Choose a breed'),
                style: BookingType.sectionTitle(context),
              ),
            ),
            for (final breed in widget.species.breeds)
              ListTile(
                title: Text(breed.label(widget.language)),
                trailing: breedCode == breed.code
                    ? Icon(
                        Icons.check,
                        color: Theme.of(context).colorScheme.primary,
                      )
                    : null,
                onTap: () => Navigator.of(context).pop(breed),
              ),
          ],
        ),
      ),
    );
    if (picked != null && mounted) setState(() => breedCode = picked.code);
  }

  Future<void> _save() async {
    final trimmedName = name.text.trim();
    if (trimmedName.isEmpty) {
      setState(() => error = t('প্রাণীর নাম লিখুন।', 'Enter the animal name.'));
      return;
    }
    if (!photosComplete) {
      setState(
        () => error = t(
          'ছবি যোগ করুন — এই ধরনের জন্য ${_numLabel(widget.species.requiredAngles.isEmpty ? widget.species.minPhotos : widget.species.requiredAngles.length, false)}টি দরকার।',
          'Add photos — this type needs ${widget.species.requiredAngles.isEmpty ? widget.species.minPhotos : widget.species.requiredAngles.length}.',
        ),
      );
      return;
    }
    final months = age.text.trim().isEmpty ? null : ageMonths;
    if (age.text.trim().isNotEmpty && months == null) {
      setState(
        () => error = t(
          'বয়স ০ থেকে ১২০০ মাসের মধ্যে দিন।',
          'Age must be between 0 and 1200 months.',
        ),
      );
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final created = await BookingData(widget.api).createAnimal(
        NewAnimalDraft(
          speciesCode: widget.species.code,
          name: trimmedName,
          sex: sex,
          breedCode: breedCode,
          breedNote: widget.breedNote,
          ageMonths: months,
          tagNumber: tag.text.trim().isEmpty ? null : tag.text.trim(),
          photos: photos,
        ),
      );
      if (mounted) Navigator.of(context).pop(created);
    } catch (e) {
      if (!mounted) return;
      setState(
        () => error =
            friendlyTelemedError(e, english) ??
            t(
              'প্রাণী সংরক্ষণ করা যায়নি। তথ্য যাচাই করে আবার চেষ্টা করুন।',
              'Could not save the animal. Check the details and try again.',
            ),
      );
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }
}

InputDecoration _bookingFieldDecoration(ColorScheme scheme, String hint) =>
    InputDecoration(
      isDense: true,
      filled: true,
      fillColor: scheme.surface,
      hintText: hint,
      hintStyle: TextStyle(color: scheme.onSurfaceVariant, fontSize: 15),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(TelemedTokens.radiusControl),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(TelemedTokens.radiusControl),
        borderSide: BorderSide(color: scheme.outlineVariant),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(TelemedTokens.radiusControl),
        borderSide: BorderSide(color: scheme.primary, width: 1.5),
      ),
    );

BoxDecoration _bookingBoxDecoration(ColorScheme scheme) => BoxDecoration(
  color: scheme.surface,
  borderRadius: BorderRadius.circular(TelemedTokens.radiusControl),
  border: Border.all(color: scheme.outlineVariant),
);

/// Label above a 48-point field.
class _BookingField extends StatelessWidget {
  const _BookingField({required this.label, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        label,
        style: BookingType.meta(context)
            .copyWith(fontSize: 13, fontWeight: FontWeight.w600),
      ),
      const SizedBox(height: 6),
      child,
    ],
  );
}

/// The 44-point 3-way option button (sex).
class _OptionButton extends StatelessWidget {
  const _OptionButton({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      button: true,
      child: SizedBox(
        height: BookingMetrics.slotHeight,
        child: Material(
          color: selected ? scheme.primaryContainer : scheme.surface,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(TelemedTokens.radiusControl),
            side: BorderSide(
              color: selected ? scheme.primary : scheme.outlineVariant,
              width: selected ? 2 : 1,
            ),
          ),
          child: InkWell(
            onTap: onTap,
            borderRadius: BorderRadius.circular(TelemedTokens.radiusControl),
            child: Center(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: BookingType.option(context).copyWith(
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? scheme.onPrimaryContainer : null,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AgeToggle extends StatelessWidget {
  const _AgeToggle({
    required this.label,
    required this.selected,
    required this.onTap,
  });
  final String label;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      selected: selected,
      button: true,
      child: InkWell(
        onTap: onTap,
        child: Container(
          width: 64,
          alignment: Alignment.center,
          height: double.infinity,
          color: selected ? scheme.primaryContainer : Colors.transparent,
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: BookingType.option(context).copyWith(
              fontSize: 14,
              fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
              color: selected ? scheme.onPrimaryContainer : scheme.onSurface,
            ),
          ),
        ),
      ),
    );
  }
}

/// The circular photo slot.
class _PhotoSlot extends StatelessWidget {
  const _PhotoSlot({
    required this.label,
    required this.angle,
    required this.photo,
    required this.onTap,
    this.size = BookingMetrics.detailsPhoto,
  });

  final String label;
  final String angle;
  final PickedPhoto? photo;
  final VoidCallback? onTap;
  final double size;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final picked = photo;
    final caption = Text(
      label,
      maxLines: 2,
      textAlign: TextAlign.center,
      overflow: TextOverflow.ellipsis,
      style: BookingType.tiny(context)
          .copyWith(fontSize: 11, color: scheme.onSurfaceVariant),
    );
    return Semantics(
      button: true,
      label: label,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: SizedBox(
          width: size,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // The empty slot carries its label inside the circle, the way the
              // artboard draws it; a caption underneath pushed the row taller
              // than the design and left the circle looking unfinished.
              if (picked == null)
                BookingDashedBox(
                  color: scheme.primary,
                  radius: size / 2,
                  child: SizedBox.square(
                    dimension: size,
                    child: ClipOval(
                      child: ColoredBox(
                        color: scheme.primaryContainer,
                        child: Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 6),
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: caption,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                )
              else ...[
                SizedBox.square(
                  dimension: size,
                  child: ClipOval(
                    child: Image.memory(
                      picked.bytes,
                      fit: BoxFit.cover,
                      excludeFromSemantics: true,
                      errorBuilder: (_, _, _) =>
                          ColoredBox(color: scheme.primaryContainer),
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                caption,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A one-line text prompt, used for "another bird — type it".
class _BookingTextPrompt extends StatefulWidget {
  const _BookingTextPrompt({
    required this.language,
    required this.title,
    required this.hint,
  });

  final AppLanguage language;
  final String title;
  final String hint;

  @override
  State<_BookingTextPrompt> createState() => _BookingTextPromptState();
}

class _BookingTextPromptState extends State<_BookingTextPrompt> {
  final controller = TextEditingController();

  bool get english => widget.language == AppLanguage.english;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    content: TextField(
      controller: controller,
      autofocus: true,
      maxLength: 60,
      // Same reason as the problem field: Flutter's counter is ASCII and the
      // rest of this flow counts in Bengali digits.
      buildCounter:
          (
            context, {
            required currentLength,
            required isFocused,
            required maxLength,
          }) => Text(
            '${_numLabel(currentLength, english)}/'
            '${_numLabel(maxLength ?? 0, english)}',
          ),
      decoration: InputDecoration(hintText: widget.hint),
      onSubmitted: (value) => Navigator.of(context).pop(value),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: Text(_authCopy(widget.language, 'বাতিল', 'Cancel')),
      ),
      FilledButton(
        onPressed: () => Navigator.of(context).pop(controller.text),
        child: Text(_authCopy(widget.language, 'ঠিক আছে', 'Done')),
      ),
    ],
  );
}
