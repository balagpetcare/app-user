part of '../../main.dart';

const _animalCategoryPhotoKeys = {
  'dog',
  'cat',
  'rabbit',
  'bird',
  'reptile',
  'other_pet',
  'cow',
  'buffalo',
  'goat',
  'sheep',
  'chicken',
  'duck',
};

String _animalArtworkPath(String key) {
  if (_animalCategoryPhotoKeys.contains(key)) {
    return 'assets/images/animals/category_${key}_photo.webp';
  }
  if (key.startsWith('bird_')) {
    return 'assets/images/animals/${key}_photo.webp';
  }
  return 'assets/images/animals/$key.png';
}

/// Maps a stored onboarding kind (customer_context_v1 `pet_kinds` /
/// `farm_kinds`) to the discovery grid's animal code.
const _kindToAnimalCode = {
  'DOG': 'DOG',
  'CAT': 'CAT',
  'BIRD': 'PET_BIRD',
  'OTHER': 'OTHER_PET',
  'COW': 'COW',
  'BUFFALO': 'BUFFALO',
  'GOAT': 'GOAT',
  'SHEEP': 'SHEEP',
  'CHICKEN': 'CHICKEN',
  'DUCK': 'DUCK',
};

/// Reads a stored onboarding answer list (or a single value).
List<String> _onboardingKinds(Object? value) {
  if (value is List) return value.whereType<String>().toList();
  if (value is String && value.isNotEmpty) return [value];
  return const [];
}

/// Unwraps the onboarding `{ data: ... }` envelope.
Map<String, dynamic> _onboardingUnwrap(dynamic raw) {
  final map = raw is Map ? raw : const <String, dynamic>{};
  final data = map['data'];
  return Map<String, dynamic>.from(data is Map ? data : map);
}

/// Quick-pick chip for a stored onboarding animal kind. Pill shaped, 48dp tall,
/// with a selected state that is never the only cue (border + fill + icon).
class _PrefillChip extends StatelessWidget {
  const _PrefillChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.enabled = true,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = selected ? scheme.primary : scheme.surfaceContainerLow;
    final foreground = selected ? scheme.onPrimary : scheme.onSurface;
    final border = selected ? scheme.primary : scheme.outlineVariant;
    return Semantics(
      button: true,
      selected: selected,
      enabled: enabled,
      label: label,
      child: Opacity(
        opacity: enabled ? 1 : 0.55,
        child: Material(
          color: background,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
            side: BorderSide(color: border, width: selected ? 2 : 1),
          ),
          clipBehavior: Clip.antiAlias,
          child: InkWell(
            onTap: enabled ? onTap : null,
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 8,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                        color: foreground,
                      ),
                    ),
                    if (selected) ...[
                      const SizedBox(width: 6),
                      Icon(Icons.check, size: 18, color: foreground),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class EmergencyDoctorSearch extends StatefulWidget {
  const EmergencyDoctorSearch({
    super.key,
    required this.api,
    required this.language,
  });
  final AuthApi api;
  final AppLanguage language;
  @override
  State<EmergencyDoctorSearch> createState() => _EmergencyDoctorSearchState();
}

/// The catalog controls labels, ordering and illustration keys. Missing artwork
/// stays usable through the generic fallback.
class _AnimalDiscoveryGrid extends StatelessWidget {
  const _AnimalDiscoveryGrid({
    required this.animals,
    required this.selected,
    required this.language,
    required this.onSelected,
    this.columns = 3,
    this.imageHeight = 72,
    this.showSelectionIcon = true,
  });
  final List<Map<String, dynamic>> animals;
  final String? selected;
  final AppLanguage language;
  final ValueChanged<Map<String, dynamic>>? onSelected;
  final int columns;
  final double imageHeight;
  final bool showSelectionIcon;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final theme = Theme.of(context);
      final width = (constraints.maxWidth - 8 * (columns - 1)) / columns;
      final labelStyle = theme.textTheme.labelLarge?.copyWith(height: 1.5);
      String label(Map<String, dynamic> animal) =>
          (language == AppLanguage.english
                  ? animal['labelEn']
                  : animal['labelBn'])
              .toString();
      final labelHeights = List<double>.filled(
        (animals.length + columns - 1) ~/ columns,
        0,
      );
      for (var i = 0; i < animals.length; i++) {
        final painter = TextPainter(
          text: TextSpan(text: label(animals[i]), style: labelStyle),
          textDirection: Directionality.of(context),
          textScaler: MediaQuery.textScalerOf(context),
          textAlign: TextAlign.center,
        )..layout(maxWidth: width - 16);
        if (painter.height > labelHeights[i ~/ columns]) {
          labelHeights[i ~/ columns] = painter.height;
        }
        painter.dispose();
      }
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [
          for (var i = 0; i < animals.length; i++)
            SizedBox(
              width: width,
              child: Semantics(
                selected: selected == animals[i]['code'],
                child: Card(
                  margin: EdgeInsets.zero,
                  clipBehavior: Clip.antiAlias,
                  color: selected == animals[i]['code']
                      ? theme.colorScheme.primaryContainer
                      : theme.colorScheme.surfaceContainerLow,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(16),
                    side: BorderSide(
                      color: selected == animals[i]['code']
                          ? theme.colorScheme.primary
                          : theme.colorScheme.outlineVariant,
                      width: selected == animals[i]['code'] ? 2 : 1,
                    ),
                  ),
                  child: InkWell(
                    onTap: onSelected == null
                        ? null
                        : () => onSelected!(animals[i]),
                    child: Padding(
                      padding: const EdgeInsets.all(8),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Stack(
                            alignment: Alignment.center,
                            children: [
                              SizedBox(
                                height: imageHeight,
                                width: double.infinity,
                                child: _illustration(
                                  context,
                                  animals[i]['imageKey'],
                                ),
                              ),
                              if (showSelectionIcon &&
                                  selected == animals[i]['code'])
                                Align(
                                  alignment: Alignment.topRight,
                                  child: Icon(
                                    Icons.check_circle,
                                    color: theme.colorScheme.primary,
                                    size: 18,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 4),
                          SizedBox(
                            height: labelHeights[i ~/ columns],
                            child: Align(
                              alignment: Alignment.topCenter,
                              child: Text(
                                label(animals[i]),
                                textAlign: TextAlign.center,
                                style: labelStyle,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      );
    },
  );

  Widget _illustration(BuildContext context, Object? key) {
    final fallback = Icon(
      Icons.pets_outlined,
      size: 36,
      color: Theme.of(context).colorScheme.primary,
    );
    if (key is! String || !RegExp(r'^[a-z0-9_]{1,80}$').hasMatch(key)) {
      return fallback;
    }
    final photo =
        _animalCategoryPhotoKeys.contains(key) || key.startsWith('bird_');
    final image = Image.asset(
      _animalArtworkPath(key),
      fit: photo ? BoxFit.cover : BoxFit.contain,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => fallback,
    );
    if (photo) {
      return Center(
        child: ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: SizedBox.square(dimension: imageHeight, child: image),
        ),
      );
    }
    return image;
  }
}

/// Search the named species supplied by the discovery catalog.
class _BirdSpeciesPicker extends StatefulWidget {
  const _BirdSpeciesPicker({
    required this.species,
    required this.selected,
    required this.language,
    required this.onSelected,
  });
  final List<Map<String, dynamic>> species;
  final String? selected;
  final AppLanguage language;
  final ValueChanged<Map<String, dynamic>>? onSelected;

  @override
  State<_BirdSpeciesPicker> createState() => _BirdSpeciesPickerState();
}

class _BirdSpeciesPickerState extends State<_BirdSpeciesPicker> {
  String query = '';
  String t(String bn, String en) => _authCopy(widget.language, bn, en);

  @override
  Widget build(BuildContext context) {
    final matches = widget.species.where((s) {
      final words = [
        s['labelBn'],
        s['labelEn'],
        s['scientificName'],
        ...?s['aliases'] as List?,
      ].whereType<String>().join(' ').toLowerCase();
      return words.contains(query.trim().toLowerCase());
    }).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          t('পাখির প্রজাতি বাছুন', 'Choose bird species'),
          style: Theme.of(context).textTheme.titleLarge,
        ),
        const SizedBox(height: 12),
        TextField(
          decoration: InputDecoration(
            labelText: t('পাখির নাম দিয়ে খুঁজুন', 'Search bird species'),
            prefixIcon: const Icon(Icons.search),
            border: const OutlineInputBorder(),
          ),
          onChanged: (value) => setState(() => query = value),
        ),
        const SizedBox(height: 12),
        if (matches.isEmpty)
          Text(
            t(
              'কোনো প্রজাতি পাওয়া যায়নি। অন্য নাম দিয়ে খুঁজুন।',
              'No species found. Try another name.',
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) => _AnimalDiscoveryGrid(
              animals: matches,
              selected: widget.selected,
              language: widget.language,
              columns: constraints.maxWidth >= 640
                  ? 4
                  : constraints.maxWidth >= 480
                  ? 3
                  : 2,
              imageHeight: 96,
              onSelected: widget.onSelected,
            ),
          ),
        if (widget.selected != null &&
            !matches.any((s) => s['code'] == widget.selected)) ...[
          const SizedBox(height: 8),
          Text(
            "${t('নির্বাচিত', 'Selected')} · ${widget.species.firstWhere((s) => s['code'] == widget.selected)[widget.language == AppLanguage.english ? 'labelEn' : 'labelBn']}",
          ),
        ],
      ],
    );
  }
}

/// A separate page keeps the animal list and species search independent.
class _BirdSpeciesScreen extends StatefulWidget {
  const _BirdSpeciesScreen({
    required this.api,
    required this.language,
    required this.species,
    this.emergency = false,
  });

  final AuthApi api;
  final AppLanguage language;
  final List<Map<String, dynamic>> species;
  final bool emergency;

  @override
  State<_BirdSpeciesScreen> createState() => _BirdSpeciesScreenState();
}

class _BirdSpeciesScreenState extends State<_BirdSpeciesScreen> {
  bool searching = false, failed = false;
  Map<String, dynamic>? lastBird;
  final errorKey = GlobalKey();

  Future<void> openBird(Map<String, dynamic> bird) async {
    final code = bird['bookingSpecies'] as String;
    if (!widget.emergency) {
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => _AnimalServiceModeScreen(
            api: widget.api,
            language: widget.language,
            animal: bird,
            species: code,
          ),
        ),
      );
      return;
    }
    if (searching) return;
    setState(() {
      searching = true;
      failed = false;
      lastBird = bird;
    });
    try {
      final data = await widget.api.publicDoctorDiscovery(
        species: code,
        mode: 'EMERGENCY_CALL',
      );
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => _DiscoveryResultsScreen(
            api: widget.api,
            language: widget.language,
            items: (data['items'] as List? ?? [])
                .whereType<Map>()
                .map(Map<String, dynamic>.from)
                .toList(),
            suggestedDoctors: (data['suggestedDoctors'] as List? ?? [])
                .whereType<Map>()
                .map(Map<String, dynamic>.from)
                .toList(),
            species: code,
            animalCode: code,
            mode: 'EMERGENCY_CALL',
          ),
        ),
      );
    } catch (_) {
      if (mounted) {
        setState(() => failed = true);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          final errorContext = errorKey.currentContext;
          if (mounted && errorContext != null) {
            Scrollable.ensureVisible(
              errorContext,
              duration: const Duration(milliseconds: 200),
            );
          }
        });
      }
    } finally {
      if (mounted) setState(() => searching = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(_authCopy(widget.language, 'পাখির প্রজাতি', 'Bird species')),
    ),
    body: SafeArea(
      child: _DashboardScroll(
        children: [
          if (failed && lastBird != null)
            KeyedSubtree(
              key: errorKey,
              child: _DashboardError(
                language: widget.language,
                onRetry: () => openBird(lastBird!),
              ),
            ),
          _BirdSpeciesPicker(
            species: widget.species,
            selected: null,
            language: widget.language,
            onSelected: searching ? null : openBird,
          ),
          if (searching) const LinearProgressIndicator(),
        ],
      ),
    ),
  );
}

class _EmergencyDoctorSearchState extends State<EmergencyDoctorSearch> {
  List<Map<String, dynamic>>? animals;
  Map<String, dynamic>? selected;
  Map<String, dynamic>? selectedGroup;
  bool failed = false, searchFailed = false, searching = false;
  String t(String bn, String en) => _authCopy(widget.language, bn, en);

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      failed = false;
      animals = null;
    });
    try {
      final result = await widget.api.publicInstantSpecies();
      if (mounted) {
        setState(
          () => animals = (result['species'] as List? ?? [])
              .whereType<Map>()
              .map(Map<String, dynamic>.from)
              .toList(),
        );
      }
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  void selectAnimal(Map<String, dynamic> animal) {
    setState(() {
      selectedGroup = animal;
      selected = animal['children'] is List ? null : animal;
    });
    final children = animal['children'];
    if (children is List) {
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => _BirdSpeciesScreen(
            api: widget.api,
            language: widget.language,
            emergency: true,
            species: children
                .whereType<Map>()
                .map(Map<String, dynamic>.from)
                .toList(),
          ),
        ),
      );
    } else {
      search(animal);
    }
  }

  Future<void> search([Map<String, dynamic>? selectedAnimal]) async {
    final animal = selectedAnimal ?? selected;
    if (animal == null || searching) return;
    setState(() {
      searching = true;
      searchFailed = false;
    });
    try {
      final data = await widget.api.publicDoctorDiscovery(
        species: animal['bookingSpecies'] as String,
        mode: 'EMERGENCY_CALL',
      );
      if (!mounted) return;
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => _DiscoveryResultsScreen(
            api: widget.api,
            language: widget.language,
            items: (data['items'] as List? ?? [])
                .whereType<Map>()
                .map(Map<String, dynamic>.from)
                .toList(),
            suggestedDoctors: (data['suggestedDoctors'] as List? ?? [])
                .whereType<Map>()
                .map(Map<String, dynamic>.from)
                .toList(),
            species: animal['bookingSpecies'] as String,
            animalCode: animal['code'] as String,
            mode: 'EMERGENCY_CALL',
          ),
        ),
      );
    } catch (_) {
      if (mounted) setState(() => searchFailed = true);
    } finally {
      if (mounted) setState(() => searching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final list = animals;
    final picked = selected;
    return Scaffold(
      appBar: AppBar(
        centerTitle: false,
        titleSpacing: 0,
        title: Text(
          t('জরুরি অনলাইন পরামর্শ', 'Emergency consultation'),
          style: theme.textTheme.titleLarge?.copyWith(
            fontWeight: FontWeight.w700,
          ),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: load,
          child: _DashboardScroll(
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: scheme.surfaceContainerLow,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(
                    color: scheme.primary.withValues(alpha: 0.2),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: scheme.primary.withValues(alpha: 0.08),
                      blurRadius: 18,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: scheme.primary,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Icon(
                        Icons.bolt_rounded,
                        color: scheme.onPrimary,
                        size: 30,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t(
                              'কোন প্রাণীর জন্য ডাক্তার চান?',
                              'Choose an animal',
                            ),
                            style: theme.textTheme.titleMedium?.copyWith(
                              color: scheme.onSurface,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            t(
                              'এখন জরুরি সেবা নিতে প্রস্তুত ডাক্তারদের খুঁজুন।',
                              'Find doctors currently available for emergency care.',
                            ),
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: scheme.onSurface,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (searchFailed)
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: _ProviderNotice(
                    icon: Icons.cloud_off_outlined,
                    text: t(
                      'ডাক্তার খোঁজা যায়নি। ইন্টারনেট সংযোগ দেখে আবার চেষ্টা করুন।',
                      'Could not search for doctors. Check your connection and try again.',
                    ),
                    actions: [
                      (
                        t('আবার চেষ্টা করুন', 'Try again'),
                        searching || picked == null
                            ? null
                            : () => search(picked),
                      ),
                    ],
                  ),
                ),
              if (failed)
                _ProviderState(
                  icon: Icons.cloud_off_outlined,
                  title: t(
                    'প্রাণীর তালিকা আনা যায়নি',
                    'The animal list could not be loaded',
                  ),
                  body: t(
                    'ইন্টারনেট সংযোগ দেখে আবার চেষ্টা করুন।',
                    'Check your internet connection and try again.',
                  ),
                  action: t('আবার চেষ্টা করুন', 'Try again'),
                  onAction: load,
                )
              else if (list == null)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 48),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (list.isEmpty)
                _ProviderState(
                  icon: Icons.pets_outlined,
                  title: t(
                    'এখন কোনো প্রাণীর ধরন পাওয়া যাচ্ছে না।',
                    'No animal types are available.',
                  ),
                  body: t(
                    'কিছুক্ষণ পরে আবার দেখুন।',
                    'Please check again later.',
                  ),
                )
              else
                for (final group in ['FARM', 'PET'])
                  if (list.any((a) => a['group'] == group)) ...[
                    Padding(
                      padding: const EdgeInsets.only(top: 22, bottom: 10),
                      child: Text(
                        group == 'FARM'
                            ? t('খামারের প্রাণী', 'Farm animals')
                            : t('পোষা প্রাণী', 'Pets'),
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    LayoutBuilder(
                      builder: (context, constraints) => _AnimalDiscoveryGrid(
                        animals: list
                            .where((a) => a['group'] == group)
                            .toList(),
                        selected: selectedGroup?['code'] as String?,
                        language: widget.language,
                        columns: constraints.maxWidth >= 640 ? 4 : 3,
                        imageHeight: constraints.maxWidth >= 640 ? 88 : 72,
                        onSelected: searching ? null : selectAnimal,
                      ),
                    ),
                  ],
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }
}

class _BirdInlineSection extends StatelessWidget {
  const _BirdInlineSection({
    required this.language,
    required this.birds,
    required this.onSelected,
  });
  final AppLanguage language;
  final List<Map<String, dynamic>> birds;
  final ValueChanged<Map<String, dynamic>> onSelected;

  @override
  Widget build(BuildContext context) {
    final english = language == AppLanguage.english;
    return _DashboardPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: double.infinity,
            child: Text(
              english ? 'Pet bird breeds' : 'পোষা পাখির জাত',
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.titleLarge,
            ),
          ),
          const SizedBox(height: 4),
          SizedBox(
            width: double.infinity,
            child: Text(
              english
                  ? '${birds.length} breeds · All shown below'
                  : '${birds.length}টি জাত · সবগুলো একসাথে',
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: 12),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            itemCount: birds.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: .82,
            ),
            itemBuilder: (_, index) {
              final bird = birds[index];
              return InkWell(
                onTap: () => onSelected(bird),
                borderRadius: BorderRadius.circular(12),
                child: Column(
                  children: [
                    _BirdInlineImage(keyName: bird['imageKey']?.toString()),
                    const SizedBox(height: 4),
                    Expanded(
                      child: Text(
                        (english ? bird['labelEn'] : bird['labelBn'])
                            .toString(),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelSmall,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

class _BirdInlineImage extends StatelessWidget {
  const _BirdInlineImage({this.keyName});
  final String? keyName;

  @override
  Widget build(BuildContext context) => ClipOval(
    child: SizedBox.square(
      dimension: 60,
      child: keyName == null
          ? ColoredBox(
              color: Theme.of(context).colorScheme.primaryContainer,
              child: const Icon(Icons.pets_outlined),
            )
          : Image.asset(
              _animalArtworkPath(keyName!),
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => ColoredBox(
                color: Theme.of(context).colorScheme.primaryContainer,
                child: const Icon(Icons.pets_outlined),
              ),
            ),
    ),
  );
}

class DoctorDiscoveryScreen extends StatefulWidget {
  const DoctorDiscoveryScreen({
    super.key,
    required this.language,
    required this.api,
    required this.pets,
  });
  final AppLanguage language;
  final AuthApi api;
  final bool pets;

  @override
  State<DoctorDiscoveryScreen> createState() => _DoctorDiscoveryScreenState();
}

class _DoctorDiscoveryScreenState extends State<DoctorDiscoveryScreen> {
  String? species, mode;
  String? selectedAnimalCode;
  List<Map<String, dynamic>>? animals;
  List<Map<String, dynamic>>? catalogAnimals;
  bool animalsFailed = false;
  Map<String, dynamic>? area, pin;
  Map<String, dynamic>? catalog;
  bool loading = false, failed = false;

  /// Onboarding kinds (customer_context_v1) that map to this discovery grid,
  /// when the dynamic onboarding flag is on. Null when not loaded or off.
  List<String>? prefillKinds;
  bool _appliedPrefill = false;

  String t(String bn, String en) => _authCopy(widget.language, bn, en);
  bool get onsite => mode == 'HOME_VISIT';

  /// Stored kinds that map to an animal this grid knows about.
  Set<String> get _prefillCodes {
    final kinds = prefillKinds;
    if (kinds == null) return const {};
    return {
      for (final kind in kinds)
        // "Other" only maps to a pet species; the farm grid has no such row.
        if (_kindToAnimalCode[kind] != null && (widget.pets || kind != 'OTHER'))
          _kindToAnimalCode[kind]!,
    };
  }

  @override
  void initState() {
    super.initState();
    loadAnimals();
    _readPrefill();
  }

  /// Fetches the stored onboarding answers. Fail-open: anything wrong leaves
  /// the grid exactly as it would be without prefill.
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
      final kinds = <String>[];
      for (final item in list.whereType<Map>()) {
        final stepId = item['stepId'] as String?;
        if (stepId == 'context') {
          final value = item['value'];
          if (value is String) context = value;
        } else if (stepId == (widget.pets ? 'pet_kinds' : 'farm_kinds')) {
          // Only the answer that belongs to this grid: a person who is both a
          // pet owner and a farmer must not get farm answers on the pet grid.
          kinds.addAll(_onboardingKinds(item['value']));
        }
      }
      final relevant = widget.pets ? 'PET' : 'FARM';
      final hasContext = context == 'BOTH' || context == relevant;
      if (!mounted || !hasContext) return;
      setState(() => prefillKinds = kinds);
    } catch (_) {
      // Fail open: no prefill.
    }
  }

  /// The single species to preselect, or null (several kinds, or none).
  String? _singlePrefillSpecies(List<Map<String, dynamic>> rows) {
    final codes = _prefillCodes;
    if (codes.isEmpty) return null;
    final matches = rows.where((row) => codes.contains(row['code'])).toList();
    if (matches.length != 1) return null;
    return matches.single['bookingSpecies'] as String?;
  }

  void _applyPrefill(List<Map<String, dynamic>> rows) {
    if (_appliedPrefill || prefillKinds == null) return;
    if (selectedAnimalCode != null) return; // the person already chose
    final single = _singlePrefillSpecies(rows);
    if (single == null) return;
    _appliedPrefill = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final row = rows.where((r) => r['bookingSpecies'] == single).firstOrNull;
      if (row == null) return;
      setState(() {
        selectedAnimalCode = row['code'] as String;
        species = single;
      });
    });
  }

  Future<void> loadAnimals() async {
    setState(() {
      animalsFailed = false;
      animals = null;
      catalogAnimals = null;
    });
    try {
      final instantResult = await widget.api.publicInstantSpecies();
      Map<String, dynamic> catalogResult = const {};
      try {
        catalogResult = await widget.api.animalCatalog();
      } catch (_) {
        // Instant species remains usable when catalog needs authentication or is unavailable.
      }
      final instantSpecies = instantResult['species'] as List? ?? const [];
      final catalogSpecies = catalogResult['species'] as List? ?? const [];
      final instant =
          [
                ...instantSpecies,
                ...catalogSpecies.where((catalogRow) {
                  if (catalogRow is! Map) return false;
                  final code = catalogRow['code']?.toString().toUpperCase();
                  return code != null &&
                      !instantSpecies.whereType<Map>().any(
                        (row) => row['code'].toString().toUpperCase() == code,
                      );
                }),
              ]
              .whereType<Map>()
              .map(Map<String, dynamic>.from)
              .where((row) => row['group'] == (widget.pets ? 'PET' : 'FARM'))
              .toList();
      final catalog = catalogSpecies
          .whereType<Map>()
          .map(Map<String, dynamic>.from)
          .where(
            (row) =>
                row['group'] == null ||
                row['group'] == (widget.pets ? 'PET' : 'FARM'),
          )
          .toList();
      if (mounted) {
        setState(() {
          animals = instant;
          catalogAnimals = catalog;
        });
      }
    } catch (_) {
      if (mounted) setState(() => animalsFailed = true);
    }
  }

  Future<void> search() async {
    if (species == null ||
        mode == null ||
        (onsite && (area == null || pin == null))) {
      return;
    }
    setState(() {
      loading = true;
      failed = false;
    });
    try {
      final data = await widget.api.discoverDoctorServices(
        species: species!,
        mode: mode!,
        areaId: area?['id'] as String?,
        lat: pin?['lat'] as double?,
        lng: pin?['lng'] as double?,
        catalogId: catalog?['id'] as String?,
      );
      if (!mounted) return;
      final items = (data['items'] as List)
          .whereType<Map>()
          .map(Map<String, dynamic>.from)
          .toList();
      setState(() => loading = false);
      await Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => _DiscoveryResultsScreen(
            api: widget.api,
            language: widget.language,
            items: items,
            species: species!,
            mode: mode!,
            area: area,
            pin: pin,
          ),
        ),
      );
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> chooseArea() async {
    final selected = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) =>
            _DiscoveryAreaScreen(api: widget.api, language: widget.language),
      ),
    );
    if (mounted && selected != null) {
      setState(() {
        area = selected;
        pin = null;
      });
    }
  }

  Future<void> choosePin() async {
    final point = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) =>
            _DiscoveryPinScreen(language: widget.language, initial: pin),
      ),
    );
    if (mounted && point != null) {
      setState(() {
        pin = point;
      });
    }
  }

  Future<void> openFarmAnimal(Map<String, dynamic> value) async {
    final code = value['bookingSpecies'] as String;
    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => _AnimalServiceModeScreen(
          api: widget.api,
          language: widget.language,
          animal: value,
          species: code,
          farm: true,
        ),
      ),
    );
  }

  void openBirdInline(Map<String, dynamic> bird) {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => _AnimalServiceModeScreen(
          api: widget.api,
          language: widget.language,
          animal: bird,
          species: bird['bookingSpecies'] as String,
        ),
      ),
    );
  }

  void changeSpecies(Map<String, dynamic> value) {
    setState(() {
      selectedAnimalCode = value['code'] as String;
      species = value['bookingSpecies'] as String;
      mode = null;
      area = null;
      pin = null;
      catalog = null;
    });
    if (!widget.pets) {
      openFarmAnimal(value);
      return;
    }
    final children = value['children'];
    if (children is List && children.isNotEmpty) {
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => _BirdSpeciesScreen(
            api: widget.api,
            language: widget.language,
            species: children
                .whereType<Map>()
                .map(Map<String, dynamic>.from)
                .toList(),
          ),
        ),
      );
      return;
    }
    openBirdInline(value);
  }

  void changeMode(String value) {
    setState(() {
      mode = value;
      area = null;
      pin = null;
      catalog = null;
    });
    if (widget.pets && value == 'ONLINE_CONSULTATION') search();
  }

  Future<void> chooseCatalog() async {
    final selected = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => _DiscoveryCatalogScreen(
          api: widget.api,
          language: widget.language,
          species: species!,
          mode: mode!,
        ),
      ),
    );
    if (mounted && selected != null) {
      setState(() {
        catalog = selected;
      });
    }
  }

  Widget choice(
    String label,
    bool selected,
    VoidCallback onTap,
    IconData icon, {
    String? imageKey,
    String? subtitle,
  }) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: _DashboardPanel(
      onTap: loading ? null : onTap,
      child: Row(
        children: [
          if (imageKey != null &&
              RegExp(r'^[a-z0-9_]{1,80}$').hasMatch(imageKey))
            Image.asset(
              _animalArtworkPath(imageKey),
              width: 48,
              height: 48,
              fit: BoxFit.contain,
              excludeFromSemantics: true,
              errorBuilder: (_, _, _) =>
                  Icon(icon, color: Theme.of(context).colorScheme.primary),
            )
          else
            Icon(icon, color: Theme.of(context).colorScheme.primary),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(label, style: Theme.of(context).textTheme.titleMedium),
                if (subtitle != null)
                  Text(subtitle, style: Theme.of(context).textTheme.bodyMedium),
              ],
            ),
          ),
          Icon(
            selected ? Icons.check_circle : Icons.chevron_right,
            color: Theme.of(context).colorScheme.primary,
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final modes = {
      (widget.pets ? 'ONLINE_CONSULTATION' : 'EMERGENCY_CALL'): t(
        'অনলাইন পরামর্শ',
        'Online consultation',
      ),
      'HOME_VISIT': widget.pets
          ? t('বাসায় ডাক্তার ডাকুন', 'Home visit')
          : t('খামারে ডাক্তার ডাকুন', 'Farm visit'),
    };
    final source = <Map<String, dynamic>>[...?animals];
    final catalogByCode = {
      for (final row in catalogAnimals ?? const <Map<String, dynamic>>[])
        row['code'].toString().toUpperCase(): row,
    };
    final rows = source.map((row) {
      final code = row['code'].toString().toUpperCase();
      final catalogRow = catalogByCode[code];
      final merged = {...?catalogRow, ...row};
      final booking =
          row['bookingSpecies'] ??
          (code == 'CHICKEN' ? 'hen' : code.toLowerCase());
      return <String, dynamic>{
        ...merged,
        'code': code,
        'bookingSpecies': booking,
        'labelBn': row['labelBn'] ?? catalogRow?['label'] ?? row['label'],
        'labelEn': row['labelEn'] ?? catalogRow?['label'] ?? row['label'],
        'imageKey': row['imageKey'] ?? code.toLowerCase(),
        'breeds': row['breeds'] ?? catalogRow?['breeds'] ?? const [],
      };
    }).toList();
    _applyPrefill(rows);
    final prefillCodes = _prefillCodes;
    final prefillRows = rows
        .where((r) => prefillCodes.contains(r['code']))
        .toList();
    final speciesStep = <Widget>[
      Text(
        t('কোন প্রাণীর জন্য?', 'Which animal?'),
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 12),
      if (animalsFailed)
        _DashboardError(language: widget.language, onRetry: loadAnimals)
      else if (animals == null)
        const LinearProgressIndicator()
      else if (rows.isEmpty)
        Text(
          t(
            'এখন কোনো প্রাণীর ধরন পাওয়া যাচ্ছে না।',
            'No animal types are available.',
          ),
        )
      else
        LayoutBuilder(
          builder: (context, constraints) => Center(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: widget.pets ? 720 : 520),
              child: _AnimalDiscoveryGrid(
                animals: rows,
                selected: selectedAnimalCode,
                language: widget.language,
                columns: widget.pets
                    ? (constraints.maxWidth >= 600 ? 3 : 2)
                    : 2,
                showSelectionIcon: widget.pets,
                imageHeight: widget.pets
                    ? (constraints.maxWidth >= 600 ? 104 : 88)
                    : (constraints.maxWidth >= 600 ? 96 : 72),
                onSelected: loading ? null : changeSpecies,
              ),
            ),
          ),
        ),
      if (widget.pets) ...[
        const SizedBox(height: 20),
        _BirdInlineSection(
          language: widget.language,
          birds: rows
              .where((row) => row['code'] == 'PET_BIRD')
              .expand((row) => (row['children'] as List? ?? const []))
              .whereType<Map>()
              .map(Map<String, dynamic>.from)
              .toList(),
          onSelected: openBirdInline,
        ),
      ],
      if (prefillRows.isNotEmpty) ...[
        const SizedBox(height: 20),
        Text(
          t('আপনার প্রাণীগুলো', 'Your animals'),
          style: Theme.of(context).textTheme.titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final row in prefillRows)
              _PrefillChip(
                label:
                    (widget.language == AppLanguage.english
                            ? row['labelEn']
                            : row['labelBn'])
                        .toString(),
                selected: species == row['bookingSpecies'],
                enabled: !loading,
                onTap: () => changeSpecies(row),
              ),
          ],
        ),
      ],
    ];
    // ignore: unused_local_variable
    final modeStep = <Widget>[
      Text(
        t('কী ধরনের সেবা চান?', 'What care do you need?'),
        style: Theme.of(context).textTheme.titleLarge,
      ),
      const SizedBox(height: 12),
      for (final entry in modes.entries)
        choice(
          entry.value,
          mode == entry.key,
          () => changeMode(entry.key),
          entry.key == 'HOME_VISIT'
              ? Icons.home_outlined
              : Icons.videocam_outlined,
          imageKey: !widget.pets && entry.key == 'HOME_VISIT' ? 'cow' : null,
          subtitle: entry.key == 'HOME_VISIT'
              ? t(
                  'আপনার অবস্থানের কাছাকাছি ডাক্তার খুঁজুন',
                  'Find a doctor near your location',
                )
              : widget.pets
              ? t('অনলাইনে ডাক্তারের পরামর্শ নিন', 'Consult a doctor online')
              : t('প্রস্তুত ডাক্তার খুঁজুন', 'Find available doctors'),
        ),
    ];
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.pets
              ? t('পোষা প্রাণীর সেবা', 'Pet care')
              : t('খামারের প্রাণীর সেবা', 'Farm animal care'),
        ),
      ),
      body: SafeArea(child: _DashboardScroll(children: speciesStep)),
    );
  }
}

class _AnimalServiceModeScreen extends StatefulWidget {
  const _AnimalServiceModeScreen({
    required this.api,
    required this.language,
    required this.animal,
    required this.species,
    this.farm = false,
  });
  final AuthApi api;
  final AppLanguage language;
  final Map<String, dynamic> animal;
  final String species;
  final bool farm;

  @override
  State<_AnimalServiceModeScreen> createState() =>
      _AnimalServiceModeScreenState();
}

class _AnimalServiceModeScreenState extends State<_AnimalServiceModeScreen> {
  String? mode;
  Map<String, dynamic>? catalog;
  Map<String, dynamic>? area, pin;
  List<Map<String, dynamic>> items = [];
  List<Map<String, dynamic>> suggestedDoctors = [];
  bool loading = false, failed = false;
  String t(String bn, String en) => _authCopy(widget.language, bn, en);
  bool get pets => !widget.farm;

  @override
  void initState() {
    super.initState();
    if (pets) {
      // Design 3.3: online consultation is the default segment.
      mode = 'ONLINE_CONSULTATION';
      WidgetsBinding.instance.addPostFrameCallback((_) => search());
    }
  }

  Future<void> chooseMode(String next) async {
    setState(() {
      mode = next;
      catalog = null;
      area = null;
      pin = null;
      items = [];
      suggestedDoctors = [];
      failed = false;
    });
    if (next != 'HOME_VISIT') {
      await search();
    } else if (widget.farm) {
      await chooseFarmArea();
    } else {
      await chooseLocation();
    }
  }

  Future<void> chooseFarmArea() async {
    final selected = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => _FarmDiscoveryAreaScreen(
          api: widget.api,
          language: widget.language,
        ),
      ),
    );
    if (!mounted || selected == null) return;
    setState(() => area = selected);
    await search();
  }

  /// Home visits ask for area + pin before searching (design 3.3: the
  /// location button lives only on the home-visit segment).
  Future<void> chooseLocation() async {
    final selected = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) =>
            _DiscoveryAreaScreen(api: widget.api, language: widget.language),
      ),
    );
    if (!mounted || selected == null) return;
    final point = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => _DiscoveryPinScreen(language: widget.language),
      ),
    );
    if (!mounted || point == null) return;
    setState(() {
      area = selected;
      pin = point;
    });
    await search();
  }

  Future<void> chooseService() async {
    final selected = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => _DiscoveryCatalogScreen(
          api: widget.api,
          language: widget.language,
          species: widget.species,
          mode: 'HOME_VISIT',
        ),
      ),
    );
    if (!mounted || selected == null) return;
    setState(() => catalog = selected);
    await chooseArea();
  }

  Future<void> chooseArea() async {
    final selected = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) =>
            _DiscoveryAreaScreen(api: widget.api, language: widget.language),
      ),
    );
    if (!mounted || selected == null) return;
    final point = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => _DiscoveryPinScreen(language: widget.language),
      ),
    );
    if (!mounted || point == null) return;
    setState(() {
      area = selected;
      pin = point;
    });
    await search();
  }

  void _openItem(Map<String, dynamic> item) => Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => _DiscoveryDoctorDetail(
        api: widget.api,
        language: widget.language,
        item: item,
        species: widget.species,
        mode: mode!,
        area: area,
        pin: pin,
        animalCode: widget.animal['code'] as String?,
        animalId: widget.animal['id'] as String?,
      ),
    ),
  );

  void _callNow(Map<String, dynamic> item) => Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => DoctorBookingScreen(
        api: widget.api,
        language: widget.language,
        doctorId: item['doctorId'] as String,
        doctorName: item['name']?.toString(),
        instant: true,
        fee: instantFee(item),
        initialSpecies: widget.animal['code'] as String? ?? widget.species,
        service: item['offeringId'] == null
            ? null
            : {
                'id': item['offeringId'],
                'title': item['title'],
                'priceBdt': item['priceBdt'],
              },
      ),
    ),
  );

  void _schedule(Map<String, dynamic> item) => Navigator.of(context).push<void>(
    MaterialPageRoute(
      builder: (_) => _DiscoveryBookingScreen(
        api: widget.api,
        language: widget.language,
        item: item,
        species: widget.species,
        mode: mode!,
        area: area,
        pin: pin,
        animalId: widget.animal['id'] as String?,
      ),
    ),
  );

  Future<void> search() async {
    final currentMode = mode;
    if (currentMode == null ||
        (currentMode == 'HOME_VISIT' &&
            (area == null || (!widget.farm && pin == null)))) {
      return;
    }
    setState(() {
      loading = true;
      failed = false;
    });
    try {
      final data = widget.farm && currentMode == 'HOME_VISIT'
          ? await widget.api.farmAreaPreview(
              widget.species,
              area!['id'] as String,
            )
          : pets
          ? await widget.api.publicDoctorDiscovery(
              species: widget.species,
              mode: currentMode,
              areaId: area?['id'] as String?,
              lat: pin?['lat'] as double?,
              lng: pin?['lng'] as double?,
              catalogId: catalog?['id'] as String?,
            )
          : await widget.api.discoverDoctorServices(
              species: widget.species,
              mode: currentMode,
              areaId: area?['id'] as String?,
              lat: pin?['lat'] as double?,
              lng: pin?['lng'] as double?,
              catalogId: catalog?['id'] as String?,
            );
      if (!mounted) return;
      if (widget.farm) {
        await Navigator.of(context).push<void>(
          MaterialPageRoute(
            builder: (_) => _DiscoveryResultsScreen(
              api: widget.api,
              language: widget.language,
              items: (data['items'] as List? ?? [])
                  .whereType<Map>()
                  .map(Map<String, dynamic>.from)
                  .where(
                    (item) =>
                        currentMode != 'ONLINE_CONSULTATION' ||
                        item['onlineAvailable'] == true ||
                        acceptsBooking(item, 'SCHEDULED'),
                  )
                  .toList(),
              suggestedDoctors: (data['suggestedDoctors'] as List? ?? [])
                  .whereType<Map>()
                  .map(Map<String, dynamic>.from)
                  .toList(),
              species: widget.species,
              mode: currentMode,
              area: area,
              pin: pin,
              animalCode: widget.animal['code'] as String?,
              areaPreview: currentMode == 'HOME_VISIT',
              groupByDoctor: true,
            ),
          ),
        );
        return;
      }
      setState(() {
        items = (data['items'] as List? ?? [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
        suggestedDoctors = (data['suggestedDoctors'] as List? ?? [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
        loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final label =
        (widget.language == AppLanguage.english
                ? widget.animal['labelEn']
                : widget.animal['labelBn'])
            .toString();
    final home = mode == 'HOME_VISIT';
    return Scaffold(
      appBar: AppBar(title: Text(label)),
      body: SafeArea(
        child: _DashboardScroll(
          children: [
            Text(
              t('সেবার ধরন বাছুন', 'Choose care type'),
              style: theme.textTheme.titleLarge,
            ),
            const SizedBox(height: 8),
            Text(t('নির্বাচিত প্রাণী · $label', 'Selected animal · $label')),
            const SizedBox(height: 16),
            if (pets) ...[
              Wrap(
                spacing: 8,
                children: [
                  for (final (value, icon) in const [
                    ('ONLINE_CONSULTATION', Icons.videocam_outlined),
                    ('HOME_VISIT', Icons.home_outlined),
                    ('CLINIC_VISIT', Icons.local_hospital_outlined),
                  ])
                    ChoiceChip(
                      avatar: Icon(icon, size: 18),
                      showCheckmark: false,
                      label: Text(
                        careModeName(
                          value,
                          widget.language == AppLanguage.english,
                        ),
                      ),
                      selected: mode == value,
                      onSelected: loading
                          ? null
                          : (_) {
                              if (mode != value) chooseMode(value);
                            },
                    ),
                ],
              ),
              const SizedBox(height: 12),
              if (home) ...[
                OutlinedButton.icon(
                  onPressed: loading ? null : chooseLocation,
                  icon: const Icon(Icons.location_on_outlined),
                  label: Text(
                    area == null
                        ? t(
                            'হোম ভিজিটের জন্য অবস্থান দিন',
                            'Set location for home visits',
                          )
                        : t('অবস্থান পরিবর্তন করুন', 'Change location'),
                  ),
                ),
                if (area == null)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                      t(
                        'কাছাকাছি হোম ভিজিট দেখতে অবস্থান দিন।',
                        'Set your location to see home visits within range.',
                      ),
                      style: theme.textTheme.bodyMedium,
                    ),
                  ),
              ],
              const SizedBox(height: 12),
              if (loading)
                const Center(child: CircularProgressIndicator())
              else if (failed)
                _DashboardError(language: widget.language, onRetry: search)
              else if (items.isEmpty && suggestedDoctors.isEmpty)
                Text(
                  mode != 'ONLINE_CONSULTATION'
                      ? t(
                          'এই নির্বাচনে কোনো সেবা পাওয়া যায়নি। অন্য বিকল্প বাছুন।',
                          'No matching services. Try another selection.',
                        )
                      : t(
                          'এখন অনলাইনে থাকা কোনো মিল থাকা ডাক্তার পাওয়া যায়নি।',
                          'No matching doctors are online right now.',
                        ),
                )
              else ...[
                _CategoryFilter(
                  items: items,
                  language: widget.language,
                  builder: (items) => Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      for (final item in items)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 8),
                          child: _DiscoveryDoctorCard(
                            api: widget.api,
                            item: item,
                            mode: mode!,
                            language: widget.language,
                            onTap: () => _openItem(item),
                            onCall: mode == 'ONLINE_CONSULTATION'
                                ? () => _callNow(item)
                                : null,
                            onSchedule: mode == 'ONLINE_CONSULTATION'
                                ? () => _schedule(item)
                                : null,
                          ),
                        ),
                    ],
                  ),
                ),
                if (suggestedDoctors.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Text(
                    t('অন্যান্য মিল থাকা ডাক্তার', 'Other matching doctors'),
                    style: theme.textTheme.titleLarge,
                  ),
                  for (final item in suggestedDoctors)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _DiscoveryDoctorCard(
                        api: widget.api,
                        item: item,
                        mode: mode!,
                        language: widget.language,
                        profileOnly: true,
                        onTap: () => Navigator.of(context).push<void>(
                          MaterialPageRoute(
                            builder: (_) => DoctorProfileScreen(
                              api: widget.api,
                              language: widget.language,
                              doctorId: item['doctorId'] as String,
                              profileOnly: true,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ],
            ] else ...[
              _ModeCard(
                icon: Icons.home_outlined,
                title: t('হোম ভিজিট', 'Home visit'),
                subtitle: t(
                  'কাছাকাছি সেবা ও ডাক্তার দেখুন',
                  'Find nearby services and doctors',
                ),
                onTap: loading ? null : () => chooseMode('HOME_VISIT'),
              ),
              _ModeCard(
                icon: Icons.videocam_outlined,
                title: t('অনলাইন কনসালটেশন', 'Online consultation'),
                subtitle: t(
                  'এখনই কল করুন অথবা শিডিউল নিন',
                  'Call now or book a time',
                ),
                onTap: loading ? null : () => chooseMode('ONLINE_CONSULTATION'),
              ),
              _ModeCard(
                icon: Icons.local_hospital_outlined,
                title: t('ক্লিনিক সার্ভিস', 'Clinic service'),
                subtitle: t(
                  'ডাক্তারের চেম্বারে গিয়ে সেবা নিন',
                  'Visit the doctor at the clinic',
                ),
                onTap: loading ? null : () => chooseMode('CLINIC_VISIT'),
              ),
              if (loading)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                ),
              if (failed)
                _DashboardError(language: widget.language, onRetry: search),
            ],
          ],
        ),
      ),
    );
  }
}

/// Select the administrative area used for a preliminary farm visit search.
class _FarmDiscoveryAreaScreen extends StatefulWidget {
  const _FarmDiscoveryAreaScreen({required this.api, required this.language});
  final AuthApi api;
  final AppLanguage language;

  @override
  State<_FarmDiscoveryAreaScreen> createState() =>
      _FarmDiscoveryAreaScreenState();
}

class _FarmDiscoveryAreaScreenState extends State<_FarmDiscoveryAreaScreen> {
  static const levels = ['DISTRICT', 'UPAZILA', 'UNION'];
  final lists = List<List<Map<String, dynamic>>?>.filled(3, null);
  final selected = List<Map<String, dynamic>?>.filled(3, null);
  int request = 0;
  int? loadingLevel, failedLevel;
  String t(String bn, String en) => _authCopy(widget.language, bn, en);
  String getLabel(Map<String, dynamic> item) =>
      (widget.language == AppLanguage.bengali
              ? item['nameBn'] ?? item['name']
              : item['name'] ?? item['nameBn'])
          .toString();

  @override
  void initState() {
    super.initState();
    load(0);
  }

  Future<void> load(int level) async {
    final id = ++request;
    setState(() {
      loadingLevel = level;
      failedLevel = null;
      lists[level] = null;
    });
    try {
      final data = await widget.api.farmDiscoveryLocations(
        levels[level],
        parentId: level == 0 ? null : selected[level - 1]?['id'] as String?,
      );
      if (!mounted || id != request) return;
      setState(() {
        lists[level] = (data['items'] as List? ?? [])
            .whereType<Map>()
            .map(Map<String, dynamic>.from)
            .toList();
        loadingLevel = null;
      });
    } catch (_) {
      if (mounted && id == request) {
        setState(() {
          loadingLevel = null;
          failedLevel = level;
        });
      }
    }
  }

  void select(int level, String? id) {
    if (id == null) return;
    final item = lists[level]!.firstWhere((row) => row['id'] == id);
    if (level == 2) {
      Navigator.of(context).pop(item);
      return;
    }
    setState(() {
      selected[level] = item;
      for (var i = level + 1; i < 3; i++) {
        selected[i] = null;
        lists[i] = null;
      }
    });
    load(level + 1);
  }

  @override
  Widget build(BuildContext context) {
    final labels = [
      t('জেলা', 'District'),
      t('উপজেলা', 'Upazila'),
      t('ইউনিয়ন', 'Union'),
    ];
    return Scaffold(
      appBar: AppBar(title: Text(t('সেবার এলাকা', 'Service area'))),
      body: SafeArea(
        child: _DashboardScroll(
          children: [
            Text(
              t('আপনার এলাকা বাছুন', 'Choose your area'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            Text(
              t(
                'জেলা, উপজেলা ও ইউনিয়ন বাছলে সম্ভাব্য ডাক্তার দেখানো হবে। বুকিংয়ের সময় সঠিক অবস্থান যাচাই করা হবে।',
                'Choose a district, upazila and union to see potential doctors. Your exact location is checked at booking.',
              ),
            ),
            const SizedBox(height: 12),
            for (var i = 0; i < 3; i++)
              if (i == 0 || selected[i - 1] != null) ...[
                if (loadingLevel == i)
                  const LinearProgressIndicator()
                else if (failedLevel == i)
                  _DashboardError(
                    language: widget.language,
                    onRetry: () => load(i),
                  )
                else if (lists[i]?.isEmpty == true)
                  Text(
                    t(
                      'এই স্তরে কোনো এলাকা পাওয়া যায়নি।',
                      'No areas found at this level.',
                    ),
                  )
                else
                  DropdownButtonFormField<String>(
                    key: ValueKey(
                      'farm-area-$i-${i == 0 ? '' : selected[i - 1]?['id']}',
                    ),
                    initialValue: selected[i]?['id'] as String?,
                    isExpanded: true,
                    decoration: InputDecoration(labelText: labels[i]),
                    items: [
                      for (final item in lists[i] ?? <Map<String, dynamic>>[])
                        DropdownMenuItem<String>(
                          value: item['id'] as String,
                          child: Text(
                            getLabel(item),
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: lists[i] == null
                        ? null
                        : (value) => select(i, value),
                  ),
                const SizedBox(height: 12),
              ],
          ],
        ),
      ),
    );
  }
}

class _ModeCard extends StatelessWidget {
  const _ModeCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });
  final IconData icon;
  final String title, subtitle;
  final VoidCallback? onTap;
  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: _DashboardPanel(
        onTap: onTap,
        child: Row(
          children: [
            DecoratedBox(
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: BorderRadius.circular(14),
              ),
              child: SizedBox.square(
                dimension: 48,
                child: Icon(icon, color: colors.onPrimaryContainer),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: theme.textTheme.titleMedium),
                  const SizedBox(height: 4),
                  Text(subtitle, style: theme.textTheme.bodyMedium),
                ],
              ),
            ),
            Icon(Icons.chevron_right, color: colors.primary),
          ],
        ),
      ),
    );
  }
}

String careModeName(String mode, bool english) => switch (mode) {
  'HOME_VISIT' => english ? 'Home visit' : 'হোম ভিজিট',
  'CLINIC_VISIT' => english ? 'Clinic service' : 'ক্লিনিক সার্ভিস',
  'ONLINE_CONSULTATION' => english ? 'Online consultation' : 'অনলাইন কনসালটেশন',
  _ => english ? 'Emergency' : 'জরুরি সেবা',
};

String careCategoryName(String category, bool english) => switch (category) {
  'CONSULTATION' => english ? 'Consultation' : 'পরামর্শ',
  'VACCINATION' => english ? 'Vaccination' : 'টিকা',
  'DEWORMING' => english ? 'Deworming' : 'কৃমিনাশক',
  'SURGERY' => english ? 'Surgery' : 'অপারেশন',
  'TREATMENT' => english ? 'Treatment' : 'চিকিৎসা',
  'FIELD' => english ? 'Field services' : 'মাঠ পর্যায়ের সেবা',
  _ => english ? 'Other' : 'অন্যান্য',
};

/// Whether an online service takes [kind] (`SCHEDULED` or `INSTANT`).
/// An empty list means the doctor has not limited it.
bool acceptsBooking(Map service, String kind) {
  final modes = service['bookingModes'] as List? ?? const [];
  return modes.isEmpty || modes.contains(kind);
}

/// The "call now" fee; services without a separate one use the scheduled fee.
String? instantFee(Map? service) =>
    (service?['instantPriceBdt'] ?? service?['priceBdt'])?.toString();

/// "বৃহঃ ৩১ ডিসেম্বর" for a `yyyy-MM-dd` date.
String planDateLabel(String key, bool english) {
  final d = DateTime.parse('${key}T00:00:00Z');
  const bnDays = ['সোম', 'মঙ্গল', 'বুধ', 'বৃহঃ', 'শুক্র', 'শনি', 'রবি'];
  const enDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
  const bnMonths = [
    'জানুয়ারি', 'ফেব্রুয়ারি', 'মার্চ', 'এপ্রিল', 'মে', 'জুন', //
    'জুলাই', 'আগস্ট', 'সেপ্টেম্বর', 'অক্টোবর', 'নভেম্বর', 'ডিসেম্বর',
  ];
  const enMonths = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  return english
      ? '${enDays[d.weekday - 1]} ${d.day} ${enMonths[d.month - 1]}'
      : '${bnDays[d.weekday - 1]} ${_numLabel(d.day, false)} ${bnMonths[d.month - 1]}';
}

/// Narrows results to one service category when more than one is offered.
class _CategoryFilter extends StatefulWidget {
  const _CategoryFilter({
    required this.items,
    required this.language,
    required this.builder,
  });
  final List<Map<String, dynamic>> items;
  final AppLanguage language;
  final Widget Function(List<Map<String, dynamic>>) builder;
  @override
  State<_CategoryFilter> createState() => _CategoryFilterState();
}

class _CategoryFilterState extends State<_CategoryFilter> {
  String? chosen;
  String of(Map item) => item['category']?.toString() ?? '';

  @override
  Widget build(BuildContext context) {
    final english = widget.language == AppLanguage.english;
    final categories = {for (final item in widget.items) of(item)};
    final selected = categories.contains(chosen) ? chosen : null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (categories.length > 1) ...[
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                label: Text(english ? 'All services' : 'সব সেবা'),
                selected: selected == null,
                onSelected: (_) => setState(() => chosen = null),
              ),
              for (final category in categories)
                ChoiceChip(
                  label: Text(careCategoryName(category, english)),
                  selected: selected == category,
                  onSelected: (_) => setState(() => chosen = category),
                ),
            ],
          ),
          const SizedBox(height: 12),
        ],
        widget.builder(
          selected == null
              ? widget.items
              : widget.items.where((i) => of(i) == selected).toList(),
        ),
      ],
    );
  }
}

/// Shows each doctor once, with the modes available at the chosen location.
class _DiscoveryResultsScreen extends StatelessWidget {
  const _DiscoveryResultsScreen({
    required this.api,
    required this.language,
    required this.items,
    required this.species,
    required this.mode,
    this.suggestedDoctors = const [],
    this.area,
    this.pin,
    this.animalCode,
    this.animalId,
    this.areaPreview = false,
    this.groupByDoctor = false,
  });
  final AuthApi api;
  final AppLanguage language;
  final List<Map<String, dynamic>> items;
  final List<Map<String, dynamic>> suggestedDoctors;
  final String species, mode;
  final Map<String, dynamic>? area, pin;
  final String? animalCode;
  final String? animalId;
  final bool areaPreview, groupByDoctor;
  String t(String bn, String en) => _authCopy(language, bn, en);

  List<List<Map<String, dynamic>>> get groups => groupsOf(items);

  List<List<Map<String, dynamic>>> groupsOf(List<Map<String, dynamic>> items) {
    if (!groupByDoctor) {
      return [
        for (final item in items) [item],
      ];
    }
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final item in items) {
      final id = item['doctorId']?.toString() ?? item['offeringId'].toString();
      (grouped[id] ??= []).add(item);
    }
    return grouped.values.toList();
  }

  void _openGroup(BuildContext context, List<Map<String, dynamic>> group) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => group.length > 1
              ? _DiscoveryResultsScreen(
                  api: api,
                  language: language,
                  items: group,
                  species: species,
                  mode: mode,
                  area: area,
                  pin: pin,
                  animalCode: animalCode,
                  areaPreview: areaPreview,
                  animalId: animalId,
                )
              : _DiscoveryDoctorDetail(
                  api: api,
                  language: language,
                  item: group.first,
                  species: species,
                  mode: mode,
                  area: area,
                  pin: pin,
                  animalCode: animalCode,
                  animalId: animalId,
                ),
        ),
      );

  void _openSuggested(BuildContext context, Map<String, dynamic> item) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => DoctorProfileScreen(
            api: api,
            language: language,
            doctorId: item['doctorId'] as String,
            profileOnly: true,
          ),
        ),
      );

  /// "এখনই কল করুন": the same instant-request screen the detail page opens.
  void _callNow(BuildContext context, Map<String, dynamic> item) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (_) => DoctorBookingScreen(
            api: api,
            language: language,
            doctorId: item['doctorId'] as String,
            doctorName: item['name']?.toString(),
            instant: true,
            fee: instantFee(item),
            initialSpecies: animalCode ?? species,
            service: item['offeringId'] == null
                ? null
                : {
                    'id': item['offeringId'],
                    'title': item['title'],
                    'priceBdt': item['priceBdt'],
                  },
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(
        groupByDoctor
            ? t('ডাক্তারদের তালিকা', 'Doctors')
            : t('সেবাদাতার তালিকা', 'Doctor results'),
      ),
    ),
    body: SafeArea(
      child: _DashboardScroll(
        children: [
          Text(
            groupByDoctor
                ? t('মিল থাকা ডাক্তার', 'Matching doctors')
                : mode == 'EMERGENCY_CALL'
                ? t('জরুরি সেবার ডাক্তার', 'Emergency doctors')
                : t('এই সেবার ডাক্তার', 'Doctors offering this service'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          if (areaPreview)
            Text(
              t(
                'এলাকাভিত্তিক সম্ভাব্য ডাক্তার। বুকিংয়ের সময় সঠিক অবস্থান ও সেবার সীমা যাচাই হবে।',
                'Potential doctors for this area. The exact location and service range are checked at booking.',
              ),
            )
          else if (mode == 'HOME_VISIT' && items.isNotEmpty)
            Text(
              t(
                'অনুমোদিত সেবা-সীমার মধ্যে, নিকটতম আগে।',
                'Within approved service range, nearest first.',
              ),
            ),
          const SizedBox(height: 12),
          if (items.isEmpty && suggestedDoctors.isNotEmpty)
            Text(
              t(
                'এখন জরুরি বুকিংয়ের জন্য কোনো ডাক্তার প্রস্তুত নেই। নিচে মিল থাকা অনুমোদিত প্রোফাইল দেখুন।',
                'No doctors are ready for emergency booking right now. Matching verified profiles are listed below.',
              ),
            ),
          if (items.isEmpty && suggestedDoctors.isEmpty) ...[
            Text(
              groupByDoctor && mode == 'ONLINE_CONSULTATION'
                  ? t(
                      'এখন অনলাইনে থাকা কোনো মিল থাকা ডাক্তার পাওয়া যায়নি।',
                      'No matching doctors are online right now.',
                    )
                  : t(
                      'এই নির্বাচনে কোনো সেবা পাওয়া যায়নি। অন্য বিকল্প বাছুন।',
                      'No matching services. Try another selection.',
                    ),
            ),
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(t('নির্বাচন পরিবর্তন করুন', 'Change selection')),
            ),
          ],
          if (mode == 'EMERGENCY_CALL')
            _EmergencyDoctorGrid(
              tiles: [
                for (final group in groups)
                  _EmergencyDoctorTile(
                    api: api,
                    language: language,
                    item: group.first,
                    serviceCount: group.length,
                    onOpen: () => _openGroup(context, group),
                    onCall: group.length == 1
                        ? () => _callNow(context, group.first)
                        : null,
                  ),
              ],
            )
          else
            _CategoryFilter(
              items: items,
              language: language,
              builder: (items) => Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (final group in groupsOf(items))
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: _DiscoveryDoctorCard(
                        api: api,
                        item: group.first,
                        mode: mode,
                        language: language,
                        serviceCount: group.length,
                        onCall:
                            mode == 'ONLINE_CONSULTATION' && group.length == 1
                            ? () => _callNow(context, group.first)
                            : null,
                        onSchedule:
                            mode == 'ONLINE_CONSULTATION' && group.length == 1
                            ? () => Navigator.of(context).push<void>(
                                MaterialPageRoute(
                                  builder: (_) => _DiscoveryBookingScreen(
                                    api: api,
                                    language: language,
                                    item: group.first,
                                    species: species,
                                    mode: mode,
                                    area: area,
                                    pin: pin,
                                    animalId: animalId,
                                  ),
                                ),
                              )
                            : null,
                        onTap: () => Navigator.of(context).push<void>(
                          MaterialPageRoute(
                            builder: (_) => group.length > 1
                                ? _DiscoveryResultsScreen(
                                    api: api,
                                    language: language,
                                    items: group,
                                    species: species,
                                    mode: mode,
                                    area: area,
                                    pin: pin,
                                    animalCode: animalCode,
                                    areaPreview: areaPreview,
                                    animalId: animalId,
                                  )
                                : _DiscoveryDoctorDetail(
                                    api: api,
                                    language: language,
                                    item: group.first,
                                    species: species,
                                    mode: mode,
                                    area: area,
                                    pin: pin,
                                    animalCode: animalCode,
                                    animalId: animalId,
                                  ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          if (suggestedDoctors.isNotEmpty) ...[
            const SizedBox(height: 12),
            Text(
              t('অন্যান্য মিল থাকা ডাক্তার', 'Other matching doctors'),
              style: Theme.of(context).textTheme.titleLarge,
            ),
            if (mode == 'EMERGENCY_CALL')
              _EmergencyDoctorGrid(
                tiles: [
                  for (final item in suggestedDoctors)
                    _EmergencyDoctorTile(
                      api: api,
                      language: language,
                      item: item,
                      profileOnly: true,
                      onOpen: () => _openSuggested(context, item),
                    ),
                ],
              )
            else
              for (final item in suggestedDoctors)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: _DiscoveryDoctorCard(
                    api: api,
                    item: item,
                    mode: mode,
                    language: language,
                    profileOnly: true,
                    onTap: () => Navigator.of(context).push<void>(
                      MaterialPageRoute(
                        builder: (_) => DoctorProfileScreen(
                          api: api,
                          language: language,
                          doctorId: item['doctorId'] as String,
                          profileOnly: true,
                        ),
                      ),
                    ),
                  ),
                ),
          ],
        ],
      ),
    ),
  );
}

class _DiscoveryDoctorCard extends StatelessWidget {
  const _DiscoveryDoctorCard({
    required this.api,
    required this.item,
    required this.mode,
    required this.language,
    required this.onTap,
    this.profileOnly = false,
    this.serviceCount = 1,
    this.onCall,
    this.onSchedule,
  });
  final AuthApi api;
  final Map<String, dynamic> item;
  final String mode;
  final AppLanguage language;
  final VoidCallback onTap;
  final bool profileOnly;
  final int serviceCount;
  final VoidCallback? onCall;
  final VoidCallback? onSchedule;
  String t(String bn, String en) => _authCopy(language, bn, en);

  @override
  Widget build(BuildContext context) => _SeenProvider(
    api: api,
    kind: 'DOCTOR',
    id: item['doctorId']?.toString(),
    child: _card(context),
  );

  Widget _card(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final raw = item['photoUrl']?.toString() ?? '';
    final uri = raw.startsWith('/') ? '${api.baseUrl}$raw' : raw;
    final photo = Uri.tryParse(uri);
    final ratingCount = item['ratingCount'] as num? ?? 0;
    final coverage = item['emergencyCoverage'];
    final price = num.tryParse(item['priceBdt']?.toString() ?? '');
    final fee = price != null && price > 0
        ? '৳${bookingMoney(price, language == AppLanguage.english)}'
        : null;
    final onlineNow =
        item['online'] == true ||
        item['isOnline'] == true ||
        item['onlineAvailable'] == true;
    final instantReady = item['instantAvailable'] == true;
    final english = language == AppLanguage.english;
    final canSchedule = acceptsBooking(item, 'SCHEDULED');
    final canCall = acceptsBooking(item, 'INSTANT');
    final homeDates = (item['homeDates'] as List? ?? [])
        .whereType<String>()
        .toList();
    final clinicPlace = [
      item['clinicName'],
      item['clinicAddress'],
    ].whereType<String>().join(', ');
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  CircleAvatar(
                    radius: 56,
                    backgroundColor: colors.primaryContainer,
                    child:
                        photo != null &&
                            ['https', 'http'].contains(photo.scheme)
                        ? ClipOval(
                            child: Image(
                              image: publicMediaImage(uri),
                              width: 112,
                              height: 112,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Icon(
                                Icons.person_outline,
                                size: 56,
                                color: colors.onPrimaryContainer,
                              ),
                            ),
                          )
                        : Icon(
                            Icons.person_outline,
                            size: 56,
                            color: colors.onPrimaryContainer,
                          ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          item['name']?.toString() ?? t('ডাক্তার', 'Doctor'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (item['verified'] == true) ...[
                        const SizedBox(width: 6),
                        Icon(
                          Icons.verified,
                          size: 18,
                          color: colors.primary,
                          semanticLabel: t('যাচাই করা', 'Verified'),
                        ),
                      ],
                    ],
                  ),
                  if (item['degree'] != null || item['specialization'] != null)
                    Text(
                      [
                        if (item['degree'] != null) item['degree'].toString(),
                        if (item['specialization'] != null)
                          item['specialization'].toString(),
                      ].join(' · '),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  const SizedBox(height: 6),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 12,
                    runSpacing: 4,
                    children: [
                      if (fee != null &&
                          (mode != 'ONLINE_CONSULTATION' || profileOnly))
                        _DiscoveryStatusTag(
                          icon: Icons.payments_outlined,
                          label: fee,
                          color: colors.primary,
                        ),
                      if (onlineNow)
                        _DiscoveryStatusTag(
                          icon: Icons.circle,
                          label: t('এখন আছেন', 'Available now'),
                          color: colors.primary,
                        ),
                      if (item['distanceKm'] is num)
                        _DiscoveryStatusTag(
                          icon: Icons.location_on_outlined,
                          label:
                              '${(item['distanceKm'] as num).toStringAsFixed(1)} km',
                          color: colors.primary,
                        ),
                      if (item['rating'] != null)
                        _DiscoveryStatusTag(
                          icon: Icons.star_rounded,
                          label: ratingCount > 0
                              ? '${item['rating']} ($ratingCount)'
                              : t('রেটিং নেই', 'No ratings'),
                          color: colors.secondary,
                        ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              Divider(height: 1, color: colors.outlineVariant),
              const SizedBox(height: 12),
              if (profileOnly)
                Text(
                  switch (item['availabilityReason']) {
                    'BUSY' => t(
                      'বর্তমানে অন্য জরুরি সেবায় ব্যস্ত',
                      'Currently handling an emergency',
                    ),
                    'OFFLINE' => t('এখন অফলাইন', 'Currently offline'),
                    _ => t(
                      'জরুরি বুকিং এখন চালু নেই',
                      'Emergency booking is not enabled',
                    ),
                  },
                  style: theme.textTheme.bodyMedium?.copyWith(
                    color: colors.onSurfaceVariant,
                  ),
                )
              else if (serviceCount > 1)
                Text(
                  t('$serviceCountটি সেবা', '$serviceCount services'),
                  style: theme.textTheme.titleMedium,
                )
              else ...[
                Text(
                  item['offeringId'] == null && mode == 'EMERGENCY_CALL'
                      ? t(
                          'জরুরি অনলাইন পরামর্শ',
                          'Emergency online consultation',
                        )
                      : item['title']?.toString() ?? '',
                  style: theme.textTheme.titleMedium,
                ),
                if (mode == 'EMERGENCY_CALL' && coverage != null) ...[
                  const SizedBox(height: 6),
                  Text(
                    '${t('অনুমোদিত ক্ষেত্র', 'Approved scopes')} · $coverage/${item['emergencyTotal']}',
                    style: theme.textTheme.labelLarge?.copyWith(
                      color: colors.primary,
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                if (mode == 'ONLINE_CONSULTATION') ...[
                  if (canSchedule)
                    _FeeLine(
                      icon: Icons.schedule,
                      label: t('শিডিউল নিন', 'Scheduled'),
                      amount: bookingMoney(item['priceBdt'], english),
                    ),
                  if (canCall && instantReady)
                    _FeeLine(
                      icon: Icons.bolt,
                      label: t('এখনই কল', 'Call now'),
                      amount: bookingMoney(instantFee(item), english),
                    ),
                ] else
                  Text(
                    '৳${bookingMoney(item['priceBdt'], english)}',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: colors.primary,
                    ),
                  ),
              ],
              if (homeDates.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  '${t('আপনার এলাকায় আসবেন', 'Visits your area')}: ${homeDates.take(3).map((d) => planDateLabel(d, english)).join(', ')}',
                  style: theme.textTheme.bodyMedium,
                ),
              ],
              if (clinicPlace.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  '${t('চেম্বার', 'Clinic')}: $clinicPlace',
                  style: theme.textTheme.bodyMedium,
                ),
              ],
              const SizedBox(height: 4),
              Text(
                serviceCount > 1
                    ? t('সেবাগুলো দেখুন', 'View services')
                    : t('প্রোফাইল দেখুন', 'View profile'),
                style: theme.textTheme.labelLarge,
              ),
              if (!profileOnly &&
                  mode == 'ONLINE_CONSULTATION' &&
                  (onCall != null || onSchedule != null)) ...[
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final buttons = [
                      if (onSchedule != null)
                        OutlinedButton(
                          onPressed: canSchedule ? onSchedule : null,
                          child: Text(t('শিডিউল নিন', 'Schedule')),
                        ),
                      if (onCall != null && instantReady && canCall)
                        FilledButton.icon(
                          onPressed: onCall,
                          icon: const Icon(Icons.bolt, size: 18),
                          label: Text(t('এখনই কল করুন', 'Call now')),
                        ),
                    ];
                    // Two Bengali labels need room, more so with large text.
                    final stacked =
                        constraints.maxWidth <
                        MediaQuery.textScalerOf(context).scale(300);
                    return Flex(
                      direction: stacked ? Axis.vertical : Axis.horizontal,
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: stacked
                          ? CrossAxisAlignment.stretch
                          : CrossAxisAlignment.center,
                      spacing: 8,
                      children: stacked
                          ? buttons
                          : [for (final b in buttons) Expanded(child: b)],
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Emergency doctors two to a row; one per row when the screen is very narrow.
class _EmergencyDoctorGrid extends StatelessWidget {
  const _EmergencyDoctorGrid({required this.tiles});
  final List<Widget> tiles;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth < 340) {
        return Column(
          children: [
            for (final tile in tiles)
              Padding(padding: const EdgeInsets.only(bottom: 12), child: tile),
          ],
        );
      }
      return Column(
        children: [
          for (var i = 0; i < tiles.length; i += 2)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              // IntrinsicHeight: both cards of a row take the taller one's height.
              child: IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(child: tiles[i]),
                    const SizedBox(width: 12),
                    Expanded(
                      child: i + 1 < tiles.length
                          ? tiles[i + 1]
                          : const SizedBox.shrink(),
                    ),
                  ],
                ),
              ),
            ),
        ],
      );
    },
  );
}

/// A compact emergency-doctor card: glowing "online" badge on top, photo, name,
/// rating, the fee for the chosen animal and an "call now" button that is
/// disabled while the doctor is offline or busy.
class _EmergencyDoctorTile extends StatelessWidget {
  const _EmergencyDoctorTile({
    required this.api,
    required this.language,
    required this.item,
    required this.onOpen,
    this.onCall,
    this.profileOnly = false,
    this.serviceCount = 1,
  });
  final AuthApi api;
  final AppLanguage language;
  final Map<String, dynamic> item;
  final VoidCallback onOpen;
  final VoidCallback? onCall;
  final bool profileOnly;
  final int serviceCount;
  String t(String bn, String en) => _authCopy(language, bn, en);

  @override
  Widget build(BuildContext context) => _SeenProvider(
    api: api,
    kind: 'DOCTOR',
    id: item['doctorId']?.toString(),
    child: _card(context),
  );

  Widget _card(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    const live = Color(0xFF1FA463);
    final raw = item['photoUrl']?.toString() ?? '';
    final uri = raw.startsWith('/') ? '${api.baseUrl}$raw' : raw;
    final photo = Uri.tryParse(uri);
    final ratingCount = item['ratingCount'] as num? ?? 0;
    final price = num.tryParse(item['priceBdt']?.toString() ?? '');
    final flag = item['online'] ?? item['isOnline'];
    // The server lists only doctors who are ready for emergency calls; an
    // explicit online=false, or a doctor shown for profile only, is not.
    final active = !profileOnly && flag != false;
    final statusLabel = active
        ? t('অনলাইন সক্রিয়', 'Online now')
        : item['availabilityReason'] == 'BUSY'
        ? t('ব্যস্ত আছেন', 'Busy')
        : t('অফলাইন', 'Offline');
    final canCall = active && onCall != null;
    return Card(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onOpen,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: active
                          ? live.withValues(alpha: 0.14)
                          : colors.surfaceContainerHighest,
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 9,
                          height: 9,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: active ? live : colors.outline,
                            boxShadow: active
                                ? [
                                    BoxShadow(
                                      color: live.withValues(alpha: 0.6),
                                      blurRadius: 8,
                                      spreadRadius: 2,
                                    ),
                                  ]
                                : null,
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            statusLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: theme.textTheme.labelMedium?.copyWith(
                              fontWeight: FontWeight.w700,
                              color: active
                                  ? const Color(0xFF0B6B3A)
                                  : colors.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  CircleAvatar(
                    radius: 30,
                    backgroundColor: colors.primaryContainer,
                    child:
                        photo != null &&
                            ['https', 'http'].contains(photo.scheme)
                        ? ClipOval(
                            child: Image(
                              image: publicMediaImage(uri),
                              width: 60,
                              height: 60,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Icon(
                                Icons.person_outline,
                                color: colors.onPrimaryContainer,
                              ),
                            ),
                          )
                        : Icon(
                            Icons.person_outline,
                            color: colors.onPrimaryContainer,
                          ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Flexible(
                        child: Text(
                          item['name']?.toString() ?? t('ডাক্তার', 'Doctor'),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      if (item['verified'] == true) ...[
                        const SizedBox(width: 4),
                        Icon(Icons.verified, size: 16, color: colors.primary),
                      ],
                    ],
                  ),
                  if (item['degree'] != null || item['specialization'] != null)
                    Text(
                      [
                        if (item['degree'] != null) item['degree'].toString(),
                        if (item['specialization'] != null)
                          item['specialization'].toString(),
                      ].join(' · '),
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  const SizedBox(height: 6),
                  if (item['rating'] != null)
                    _DiscoveryStatusTag(
                      icon: Icons.star_rounded,
                      label: ratingCount > 0
                          ? '${item['rating']} ($ratingCount)'
                          : t('রেটিং নেই', 'No ratings'),
                      color: colors.secondary,
                    ),
                  if (price != null && price > 0) ...[
                    const SizedBox(height: 6),
                    Text(
                      '৳${bookingMoney(item['priceBdt'], language == AppLanguage.english)}',
                      style: theme.textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: colors.primary,
                      ),
                    ),
                  ],
                ],
              ),
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (profileOnly) ...[
                    const SizedBox(height: 6),
                    Text(
                      switch (item['availabilityReason']) {
                        'BUSY' => t(
                          'বর্তমানে অন্য জরুরি সেবায় ব্যস্ত',
                          'Currently handling an emergency',
                        ),
                        'OFFLINE' => t('এখন অফলাইন', 'Currently offline'),
                        _ => t(
                          'জরুরি বুকিং এখন চালু নেই',
                          'Emergency booking is not enabled',
                        ),
                      },
                      textAlign: TextAlign.center,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: serviceCount > 1
                          ? onOpen
                          : (canCall ? onCall : null),
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(horizontal: 8),
                        minimumSize: const Size.fromHeight(42),
                      ),
                      icon: Icon(
                        serviceCount > 1 ? Icons.list_alt : Icons.call,
                        size: 16,
                      ),
                      label: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          serviceCount > 1
                              ? t(
                                  '$serviceCountটি সেবা দেখুন',
                                  'See $serviceCount services',
                                )
                              : t('এখনই কল করুন', 'Call now'),
                          maxLines: 1,
                        ),
                      ),
                    ),
                  ),
                  if (serviceCount <= 1)
                    TextButton(
                      onPressed: onOpen,
                      child: Text(t('প্রোফাইল দেখুন', 'View profile')),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FeeLine extends StatelessWidget {
  const _FeeLine({
    required this.icon,
    required this.label,
    required this.amount,
  });
  final IconData icon;
  final String label, amount;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 6),
          Expanded(child: Text(label, style: theme.textTheme.bodyMedium)),
          Text(
            '৳$amount',
            style: theme.textTheme.titleMedium?.copyWith(
              color: theme.colorScheme.primary,
            ),
          ),
        ],
      ),
    );
  }
}

class _DiscoveryStatusTag extends StatelessWidget {
  const _DiscoveryStatusTag({
    required this.icon,
    required this.label,
    required this.color,
  });
  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: [
        WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Padding(
            padding: const EdgeInsetsDirectional.only(end: 4),
            child: Icon(icon, size: 14, color: color),
          ),
        ),
        TextSpan(text: label),
      ],
    ),
    style: Theme.of(context).textTheme.bodySmall?.copyWith(color: color),
  );
}

class _DiscoveryCatalogScreen extends StatefulWidget {
  const _DiscoveryCatalogScreen({
    required this.api,
    required this.language,
    required this.species,
    required this.mode,
  });
  final AuthApi api;
  final AppLanguage language;
  final String species, mode;
  @override
  State<_DiscoveryCatalogScreen> createState() =>
      _DiscoveryCatalogScreenState();
}

class _DiscoveryCatalogScreenState extends State<_DiscoveryCatalogScreen> {
  List<Map<String, dynamic>>? items;
  bool failed = false;
  String t(String bn, String en) => _authCopy(widget.language, bn, en);
  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    setState(() {
      failed = false;
      items = null;
    });
    try {
      final data = await widget.api.discoveryCatalog(
        widget.species,
        widget.mode,
      );
      if (mounted) {
        setState(
          () => items = (data['items'] as List)
              .whereType<Map>()
              .map(Map<String, dynamic>.from)
              .toList(),
        );
      }
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(t('সেবা বাছুন', 'Choose service'))),
    body: SafeArea(
      child: _DashboardScroll(
        children: [
          if (failed)
            _DashboardError(language: widget.language, onRetry: load)
          else if (items == null)
            const Center(child: CircularProgressIndicator())
          else if (items!.isEmpty)
            Text(
              t(
                'এই বিভাগে এখন কোনো সেবা প্রকাশিত নেই।',
                'No services are published in this category yet.',
              ),
            )
          else
            for (final item in items!)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: _DashboardPanel(
                  onTap: () => Navigator.of(context).pop(item),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          item['titleBn'].toString(),
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                      ),
                      Icon(
                        Icons.chevron_right,
                        color: Theme.of(context).colorScheme.primary,
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    ),
  );
}

class _DiscoveryAreaScreen extends StatefulWidget {
  const _DiscoveryAreaScreen({required this.api, required this.language});
  final AuthApi api;
  final AppLanguage language;
  @override
  State<_DiscoveryAreaScreen> createState() => _DiscoveryAreaScreenState();
}

class _DiscoveryAreaScreenState extends State<_DiscoveryAreaScreen> {
  final query = TextEditingController();
  List<Map<String, dynamic>>? items;
  bool busy = false, failed = false;
  String t(String bn, String en) => _authCopy(widget.language, bn, en);
  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  Future<void> search() async {
    if (busy || query.text.trim().length < 2) return;
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      failed = false;
      items = null;
    });
    try {
      final data = await widget.api.discoveryAreas(query.text.trim());
      if (mounted) {
        setState(
          () => items = (data['items'] as List)
              .whereType<Map>()
              .map(Map<String, dynamic>.from)
              .toList(),
        );
      }
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(t('সেবার এলাকা', 'Service area'))),
    body: SafeArea(
      child: _DashboardScroll(
        children: [
          TextField(
            controller: query,
            decoration: InputDecoration(
              labelText: t('উপজেলার নাম', 'Upazila name'),
            ),
            onSubmitted: (_) => search(),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: busy ? null : search,
            child: Text(t('খুঁজুন', 'Search')),
          ),
          if (busy) const Center(child: CircularProgressIndicator()),
          if (failed)
            Text(
              t(
                'এলাকা খোঁজা যায়নি। আবার চেষ্টা করুন।',
                'Area search failed. Try again.',
              ),
            ),
          if (items?.isEmpty == true)
            Text(t('কোনো এলাকা পাওয়া যায়নি।', 'No areas found.')),
          for (final item in items ?? <Map<String, dynamic>>[])
            ListTile(
              title: Text(
                item[widget.language == AppLanguage.bengali ? 'nameBn' : 'name']
                        ?.toString() ??
                    item['name'].toString(),
              ),
              subtitle: Text(
                (item['parent'] as Map?)?[widget.language == AppLanguage.bengali
                            ? 'nameBn'
                            : 'name']
                        ?.toString() ??
                    '',
              ),
              onTap: () => Navigator.of(context).pop(item),
            ),
        ],
      ),
    ),
  );
}

class _DiscoveryDoctorDetail extends StatelessWidget {
  const _DiscoveryDoctorDetail({
    required this.api,
    required this.language,
    required this.item,
    required this.species,
    required this.mode,
    this.area,
    this.pin,
    this.animalCode,
    this.animalId,
  });
  final AuthApi api;
  final AppLanguage language;
  final Map<String, dynamic> item;
  final String species, mode;
  final Map<String, dynamic>? area, pin;
  final String? animalCode;
  final String? animalId;
  String t(String bn, String en) => _authCopy(language, bn, en);
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(t('সেবাদাতার তথ্য', 'Doctor details'))),
    body: SafeArea(
      child: _DashboardScroll(
        children: [
          Text(
            item['name']?.toString() ?? t('ডাক্তার', 'Doctor'),
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          if (item['degree'] != null) Text(item['degree'].toString()),
          const SizedBox(height: 20),
          _DashboardPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item['offeringId'] == null && mode == 'EMERGENCY_CALL'
                      ? t(
                          'জরুরি অনলাইন পরামর্শ',
                          'Emergency online consultation',
                        )
                      : item['title'].toString(),
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                Text(
                  '৳${bookingMoney(item['priceBdt'], language == AppLanguage.english)}',
                ),
                if (area != null)
                  Text(
                    '${t('এলাকা', 'Area')}: ${area!['nameBn'] ?? area!['name']}',
                  ),
                if (item['clinicAddress'] is String)
                  Text(
                    '${t('চেম্বার', 'Clinic')}: ${[item['clinicName'], item['clinicAddress']].whereType<String>().join(', ')}',
                  ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          OutlinedButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => DoctorProfileScreen(
                  api: api,
                  language: language,
                  doctorId: item['doctorId'] as String,
                ),
              ),
            ),
            child: Text(t('ডাক্তারের প্রোফাইল', 'Doctor profile')),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => mode == 'EMERGENCY_CALL'
                    ? DoctorBookingScreen(
                        api: api,
                        language: language,
                        doctorId: item['doctorId'] as String,
                        doctorName: item['name']?.toString(),
                        instant: true,
                        fee: item['priceBdt']?.toString(),
                        initialSpecies: animalCode ?? species,
                        service: item['offeringId'] == null
                            ? null
                            : {
                                'id': item['offeringId'],
                                'title': item['title'],
                                'priceBdt': item['priceBdt'],
                              },
                      )
                    : _DiscoveryBookingScreen(
                        api: api,
                        language: language,
                        item: item,
                        species: species,
                        mode: mode,
                        area: area,
                        pin: pin,
                        animalId: animalId,
                      ),
              ),
            ),
            child: Text(
              mode == 'EMERGENCY_CALL'
                  ? t('জরুরি পরামর্শ নিন', 'Request emergency consultation')
                  : t('বুকিং করুন', 'Book service'),
            ),
          ),
        ],
      ),
    ),
  );
}

class _DiscoveryBookingScreen extends StatefulWidget {
  const _DiscoveryBookingScreen({
    required this.api,
    required this.language,
    required this.item,
    required this.species,
    required this.mode,
    this.area,
    this.pin,
    this.animalId,
  });
  final AuthApi api;
  final AppLanguage language;
  final Map<String, dynamic> item;
  final String species, mode;
  final Map<String, dynamic>? area, pin;
  final String? animalId;
  @override
  State<_DiscoveryBookingScreen> createState() =>
      _DiscoveryBookingScreenState();
}

class _DiscoveryBookingScreenState extends State<_DiscoveryBookingScreen> {
  final problem = TextEditingController();
  final address = TextEditingController();
  final latitude = TextEditingController();
  final longitude = TextEditingController();
  bool locationConfirmed = false;
  List<String> slots = [];
  late Map<String, dynamic>? area = widget.area;
  Map<String, dynamic>? quote, booking;
  String? selected, day, error, paymentUrl;
  bool loading = true, busy = false;
  String t(String bn, String en) => _authCopy(widget.language, bn, en);
  bool get urgent => widget.mode == 'EMERGENCY_CALL';
  bool get home => widget.mode == 'HOME_VISIT';
  String get offeringId => widget.item['offeringId'] as String;
  String? get animalId => widget.animalId;
  @override
  void initState() {
    super.initState();
    latitude.text = widget.pin?['lat']?.toString() ?? '';
    longitude.text = widget.pin?['lng']?.toString() ?? '';
    // Without a doctor id the page was opened from a profile, which has counted the tap already.
    ProviderTraffic.of(widget.api)
        .contacted('DOCTOR', widget.item['doctorId']?.toString());
    load();
  }

  @override
  void dispose() {
    problem.dispose();
    address.dispose();
    latitude.dispose();
    longitude.dispose();
    super.dispose();
  }

  Future<void> load() async {
    setState(() {
      loading = true;
      error = null;
    });
    try {
      final q = await widget.api.serviceBookingQuote(
        offeringId,
        widget.species,
      );
      final s = urgent || (home && area == null)
          ? null
          : await widget.api.serviceBookingSlots(
              offeringId,
              areaId: home ? area!['id'] as String? : null,
            );
      if (!mounted) return;
      setState(() {
        quote = q;
        slots = (s?['slots'] as List? ?? [])
            .whereType<Map>()
            .map((x) => x['start'])
            .whereType<String>()
            .toList();
        day = slots.isEmpty ? null : dayOf(slots.first);
        selected = null;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => error = t(
            'বুকিংয়ের তথ্য আনা যায়নি। আবার চেষ্টা করুন।',
            'Could not load booking details. Try again.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => loading = false);
    }
  }

  Future<void> submit() async {
    if (busy || booking != null) return;
    if (problem.text.trim().length < 2 || (!urgent && selected == null)) {
      setState(
        () => error = t(
          'সমস্যার বিবরণ ও প্রযোজ্য হলে সময় বাছুন।',
          'Enter a description and select a time if required.',
        ),
      );
      return;
    }
    final lat = double.tryParse(latitude.text.trim());
    final lng = double.tryParse(longitude.text.trim());
    if (home &&
        (area?['id'] is! String ||
            address.text.trim().isEmpty ||
            !locationConfirmed ||
            lat == null ||
            lng == null ||
            !lat.isFinite ||
            !lng.isFinite ||
            lat.abs() > 90 ||
            lng.abs() > 180 ||
            (lat == 0 && lng == 0))) {
      setState(
        () => error = t(
          'ঠিকানা ও মানচিত্রের অবস্থান দিয়ে নিশ্চিত করুন।',
          'Enter and confirm the service address and coordinates.',
        ),
      );
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final result = await widget.api.createServiceBooking({
        'offeringId': offeringId,
        'species': widget.species,
        'problemOrSymptom': problem.text.trim(),
        if (animalId != null) 'animalId': animalId,
        if (animalId != null) 'metadata': {'context': 'HEAT'},
        if (!urgent) 'timing': 'SCHEDULED',
        if (!urgent) 'scheduledStart': selected,
        if (home) 'areaId': area!['id'],
        if (home) 'locationText': address.text.trim(),
        if (home) 'serviceLat': lat,
        if (home) 'serviceLng': lng,
        'payWith': 'GATEWAY',
      });
      if (!mounted) return;
      setState(() {
        booking = Map<String, dynamic>.from(result['booking'] as Map);
        paymentUrl = (result['payment'] as Map?)?['redirectUrl'] as String?;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(
          () => error =
              friendlyTelemedError(e, widget.language == AppLanguage.english) ??
              switch (e.code) {
                'OUT_OF_RADIUS' => t(
                  'এই অবস্থান ডাক্তারের সেবা-সীমার বাইরে। অন্য ডাক্তার বা অবস্থান বাছুন।',
                  'This location is outside the doctor’s service range. Choose another doctor or location.',
                ),
                'OUT_OF_AREA' => t(
                  'ডাক্তার এই এলাকায় হোম ভিজিট দেন না। অন্য এলাকা বা ডাক্তার বাছুন।',
                  'This doctor does not visit this area. Choose another area or doctor.',
                ),
                'PIN_REQUIRED' => t(
                  'সঠিক অবস্থান দিন এবং আবার চেষ্টা করুন।',
                  'Set the exact location and try again.',
                ),
                _ => t(
                  'বুকিং করা যায়নি। আবার চেষ্টা করার আগে বুকিং তালিকা দেখুন।',
                  'Booking could not be completed. Check your bookings before retrying.',
                ),
              },
        );
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error = t(
            'বুকিং করা যায়নি। আবার চেষ্টা করার আগে বুকিং তালিকা দেখুন।',
            'Booking could not be completed. Check your bookings before retrying.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> chooseBookingLocation() async {
    final point = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => _DiscoveryPinScreen(
          language: widget.language,
          initial: latitude.text.isEmpty
              ? null
              : {'lat': latitude.text, 'lng': longitude.text},
        ),
      ),
    );
    if (!mounted || point == null) return;
    setState(() {
      latitude.text = point['lat'].toString();
      longitude.text = point['lng'].toString();
      locationConfirmed = false;
    });
  }

  Future<void> chooseArea() async {
    final next = await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) =>
            _DiscoveryAreaScreen(api: widget.api, language: widget.language),
      ),
    );
    if (!mounted || next == null) return;
    area = next;
    await load();
  }

  /// Bangladesh calendar date of a slot, as `yyyy-MM-dd`.
  String dayOf(String value) =>
      DateTime.parse(value)
          .toUtc()
          .add(const Duration(hours: 6))
          .toIso8601String()
          .substring(0, 10);

  Future<void> openPayment() async {
    final url = paymentUrl;
    if (url == null) return;
    try {
      final uri = Uri.tryParse(url);
      if (uri == null ||
          uri.scheme != 'https' ||
          uri.host.isEmpty ||
          uri.userInfo.isNotEmpty) {
        throw const FormatException('Invalid payment URL');
      }
      await const MethodChannel('pranidoctor/payment')
          .invokeMethod<void>('open', url);
    } catch (_) {
      if (mounted) {
        setState(
          () => error = t('পেমেন্ট খোলা যায়নি।', 'Could not open payment.'),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(t('বুকিং নিশ্চিত করুন', 'Review booking'))),
    body: SafeArea(
      child: _DashboardScroll(
        children: [
          Text(
            (widget.item['title'] ?? '').toString(),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text(
            (widget.item['name']?.toString() ?? '').isEmpty
                ? t('ডাক্তার', 'Doctor')
                : widget.item['name'].toString(),
          ),
          const SizedBox(height: 16),
          if (loading)
            const Center(child: CircularProgressIndicator())
          else if (booking != null) ...[
            Text(
              t('বুকিং রেকর্ড তৈরি হয়েছে', 'Booking record created'),
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text('${t('অবস্থা', 'Status')}: ${booking!['status']}'),
            Text('${t('বুকিং নম্বর', 'Booking ID')}: ${booking!['id']}'),
            if (home)
              LiveBookingTracking(
                api: widget.api,
                language: widget.language,
                bookingId: booking!['id'].toString(),
              ),
            if (paymentUrl != null)
              FilledButton(
                onPressed: openPayment,
                child: Text(t('পেমেন্ট করুন', 'Continue to payment')),
              ),
          ] else if (quote != null) ...[
            Text('${t('মোট ফি', 'Total fee')}: ৳${quote!['totalBdt']}'),
            Text('${t('আগাম পরিশোধ', 'Prepayment')}: ৳${quote!['prepayBdt']}'),
            const SizedBox(height: 16),
            if (!urgent) ...[
              Text(
                t('সময় নির্বাচন করুন', 'Choose a time'),
                style: Theme.of(context).textTheme.titleMedium,
              ),
              if (home && widget.area == null) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: busy ? null : chooseArea,
                  icon: const Icon(Icons.location_on_outlined),
                  label: Text(
                    area == null
                        ? t('আগে আপনার এলাকা বাছুন', 'Choose your area first')
                        : (area!['nameBn'] ?? area!['name']).toString(),
                  ),
                ),
              ],
              if (slots.isEmpty && !(home && area == null))
                Text(
                  home
                      ? t(
                          'এই এলাকায় ডাক্তারের কোনো ফাঁকা সময় নেই।',
                          'The doctor has no free time in this area.',
                        )
                      : t(
                          'এখন কোনো সময় পাওয়া যাচ্ছে না।',
                          'No times available.',
                        ),
                ),
              if (slots.isNotEmpty) ...[
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  key: ValueKey(slots.first),
                  initialValue: day,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: t('তারিখ', 'Date')),
                  items: [
                    for (final d in {for (final s in slots) dayOf(s)})
                      DropdownMenuItem(
                        value: d,
                        child: Text(
                          planDateLabel(
                            d,
                            widget.language == AppLanguage.english,
                          ),
                        ),
                      ),
                  ],
                  onChanged: busy
                      ? null
                      : (d) => setState(() {
                          day = d;
                          selected = null;
                        }),
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: [
                    for (final slot in slots.where((s) => dayOf(s) == day))
                      ChoiceChip(
                        label: Text(
                          _timeLabel(
                            _toDhaka(DateTime.parse(slot)),
                            widget.language == AppLanguage.english,
                          ),
                        ),
                        selected: selected == slot,
                        onSelected: busy
                            ? null
                            : (_) => setState(() => selected = slot),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
              ],
            ],
            if (widget.item['clinicAddress'] is String)
              Padding(
                padding: const EdgeInsets.only(bottom: 12),
                child: Text(
                  '${t('চেম্বার', 'Clinic')}: ${[widget.item['clinicName'], widget.item['clinicAddress']].whereType<String>().join(', ')}',
                ),
              ),
            TextField(
              controller: problem,
              maxLines: 3,
              maxLength: 4000,
              decoration: InputDecoration(
                labelText: t('সমস্যার সংক্ষিপ্ত বিবরণ', 'Describe the problem'),
              ),
            ),
            if (home) ...[
              if (area != null)
                Text(
                  '${t('সেবার এলাকা', 'Service area')}: ${area!['nameBn'] ?? area!['name']}',
                ),
              TextField(
                controller: address,
                maxLength: 2000,
                onChanged: (_) => setState(() => locationConfirmed = false),
                decoration: InputDecoration(
                  labelText: t('সেবার ঠিকানা', 'Service address'),
                ),
              ),
              if (widget.pin == null) ...[
                OutlinedButton.icon(
                  onPressed: chooseBookingLocation,
                  icon: const Icon(Icons.location_on_outlined),
                  label: Text(
                    latitude.text.isEmpty
                        ? t('সঠিক অবস্থান দিন', 'Set exact location')
                        : t('অবস্থান পরিবর্তন করুন', 'Change location'),
                  ),
                ),
                if (latitude.text.isNotEmpty)
                  Text('${latitude.text}, ${longitude.text}'),
              ] else
                Text(
                  t(
                    'অনুসন্ধানে নিশ্চিত করা অবস্থান ব্যবহার করা হচ্ছে। পরিবর্তন করতে অনুসন্ধানে ফিরে যান।',
                    'Using the location confirmed in search. Return to search to change it.',
                  ),
                ),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: locationConfirmed,
                onChanged: (v) =>
                    setState(() => locationConfirmed = v ?? false),
                title: Text(
                  t(
                    'অবস্থানটি সেবার ঠিকানার সঙ্গে মেলে',
                    'These coordinates match the service address',
                  ),
                ),
              ),
            ],
            FilledButton(
              onPressed: busy ? null : submit,
              child: Text(t('বুকিং নিশ্চিত করুন', 'Confirm booking')),
            ),
          ] else if (!loading)
            FilledButton(
              onPressed: load,
              child: Text(t('আবার চেষ্টা করুন', 'Retry')),
            ),
          if (busy) const Center(child: CircularProgressIndicator()),
          if (error != null)
            Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
        ],
      ),
    ),
  );
}

class _DiscoveryPinScreen extends StatefulWidget {
  const _DiscoveryPinScreen({required this.language, this.initial});
  final AppLanguage language;
  final Map<String, dynamic>? initial;
  @override
  State<_DiscoveryPinScreen> createState() => _DiscoveryPinScreenState();
}

class _DiscoveryPinScreenState extends State<_DiscoveryPinScreen> {
  late final lat = TextEditingController(
    text: widget.initial?['lat']?.toString(),
  );
  late final lng = TextEditingController(
    text: widget.initial?['lng']?.toString(),
  );
  bool busy = false, showCoordinates = false;
  String? error;
  String t(String bn, String en) => _authCopy(widget.language, bn, en);
  @override
  void dispose() {
    lat.dispose();
    lng.dispose();
    super.dispose();
  }

  Future<void> locate() async {
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final p = await const MethodChannel('pranidoctor/service-location')
          .invokeMapMethod<String, dynamic>('current');
      if (!mounted || p == null) return;
      setState(() {
        lat.text = p['lat'].toString();
        lng.text = p['lng'].toString();
        showCoordinates = true;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => error = t(
            'অবস্থান পাওয়া যায়নি। অনুমতি দেখুন অথবা স্থানাঙ্ক লিখুন।',
            'Location unavailable. Check permission or enter coordinates.',
          ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void confirm() {
    final a = double.tryParse(lat.text.trim()),
        b = double.tryParse(lng.text.trim());
    if (a == null ||
        b == null ||
        !a.isFinite ||
        !b.isFinite ||
        a.abs() > 90 ||
        b.abs() > 180 ||
        (a == 0 && b == 0)) {
      setState(
        () => error = t('সঠিক স্থানাঙ্ক দিন।', 'Enter valid coordinates.'),
      );
      return;
    }
    Navigator.of(context).pop({'lat': a, 'lng': b});
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(t('সেবার অবস্থান', 'Service location'))),
    body: SafeArea(
      child: _DashboardScroll(
        children: [
          Text(
            t('কোথায় সেবা চান?', 'Where do you need care?'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text(
            t(
              'এই অবস্থান দিয়ে সেবার সীমার মধ্যে থাকা ডাক্তার খোঁজা হবে। আপনি সেবার ঠিকানায় থাকলে বর্তমান অবস্থান নিন।',
              'We use this location to find doctors within service range. Use current location when you are at the service address.',
            ),
          ),
          OutlinedButton.icon(
            onPressed: busy ? null : locate,
            icon: const Icon(Icons.my_location),
            label: Text(t('বর্তমান অবস্থান নিন', 'Use current location')),
          ),
          if (busy) const LinearProgressIndicator(),
          ExpansionTile(
            tilePadding: EdgeInsets.zero,
            title: Text(
              t('স্থানাঙ্ক লিখুন বা যাচাই করুন', 'Enter or review coordinates'),
            ),
            key: ValueKey(showCoordinates),
            initiallyExpanded: widget.initial != null || showCoordinates,
            children: [
              for (final field in [
                (lat, t('অক্ষাংশ', 'Latitude')),
                (lng, t('দ্রাঘিমাংশ', 'Longitude')),
              ])
                Padding(
                  padding: const EdgeInsets.only(top: 12),
                  child: TextField(
                    controller: field.$1,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    decoration: InputDecoration(labelText: field.$2),
                  ),
                ),
            ],
          ),
          if (error != null)
            Text(
              error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          FilledButton(
            onPressed: busy ? null : confirm,
            child: Text(t('অবস্থান নিশ্চিত করুন', 'Confirm location')),
          ),
        ],
      ),
    ),
  );
}
