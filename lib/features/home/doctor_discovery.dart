part of '../../main.dart';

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
  });
  final List<Map<String, dynamic>> animals;
  final String? selected;
  final AppLanguage language;
  final ValueChanged<Map<String, dynamic>>? onSelected;
  final int columns;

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
                                height: 64,
                                width: double.infinity,
                                child: _illustration(
                                  context,
                                  animals[i]['imageKey'],
                                ),
                              ),
                              if (selected == animals[i]['code'])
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
    return Image.asset(
      'assets/images/animals/$key.png',
      fit: BoxFit.contain,
      excludeFromSemantics: true,
      errorBuilder: (_, _, _) => fallback,
    );
  }
}

class _EmergencyDoctorSearchState extends State<EmergencyDoctorSearch> {
  List<Map<String, dynamic>>? animals;
  Map<String, dynamic>? selected;
  bool failed = false, searching = false;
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
      final result = await widget.api.telemedRequest(
        'GET',
        '/api/telemed/instant/species',
      );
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

  Future<void> search() async {
    final animal = selected;
    if (animal == null || searching) return;
    setState(() {
      searching = true;
      failed = false;
    });
    try {
      final data = await widget.api.discoverDoctorServices(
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
            species: animal['bookingSpecies'] as String,
            animalCode: animal['code'] as String,
            mode: 'EMERGENCY_CALL',
          ),
        ),
      );
    } catch (_) {
      if (mounted) setState(() => failed = true);
    } finally {
      if (mounted) setState(() => searching = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(t('জরুরি অনলাইন পরামর্শ', 'Emergency consultation')),
    ),
    body: SafeArea(
      child: _DashboardScroll(
        children: [
          Card(
            color: Theme.of(context).colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    backgroundColor: Theme.of(context).colorScheme.primary,
                    foregroundColor: Theme.of(context).colorScheme.onPrimary,
                    child: const Icon(Icons.bolt_outlined),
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
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          t(
                            'এখন জরুরি সেবা নিতে প্রস্তুত ডাক্তারদের খুঁজুন।',
                            'Find doctors currently available for emergency care.',
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          Text(
            t('প্রাণীর ধরন', 'Animal type'),
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 16),
          if (failed)
            _DashboardError(language: widget.language, onRetry: load)
          else if (animals == null)
            const LinearProgressIndicator()
          else if (animals!.isEmpty)
            Text(
              t(
                'এখন কোনো প্রাণীর ধরন পাওয়া যাচ্ছে না।',
                'No animal types are available.',
              ),
            )
          else
            for (final group in ['FARM', 'PET'])
              if (animals!.any((a) => a['group'] == group)) ...[
                Padding(
                  padding: const EdgeInsets.only(bottom: 8, top: 8),
                  child: Text(
                    group == 'FARM'
                        ? t('খামারের প্রাণী', 'Farm animals')
                        : t('পোষা প্রাণী', 'Pets'),
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                ),
                _AnimalDiscoveryGrid(
                  animals: animals!.where((a) => a['group'] == group).toList(),
                  selected: selected?['code'] as String?,
                  language: widget.language,
                  onSelected: searching
                      ? null
                      : (animal) => setState(() => selected = animal),
                ),
              ],
          const SizedBox(height: 20),
          FilledButton.icon(
            onPressed: selected == null || searching || failed ? null : search,
            icon: const Icon(Icons.search),
            label: Text(t('প্রস্তুত ডাক্তার খুঁজুন', 'Find available doctors')),
          ),
          if (searching) const LinearProgressIndicator(),
        ],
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
  bool animalsFailed = false;
  Map<String, dynamic>? area, pin;
  Map<String, dynamic>? catalog;
  bool loading = false, failed = false;
  String t(String bn, String en) => _authCopy(widget.language, bn, en);
  bool get onsite => mode == 'HOME_VISIT';

  @override
  void initState() {
    super.initState();
    loadAnimals();
  }

  Future<void> loadAnimals() async {
    setState(() {
      animalsFailed = false;
      animals = null;
    });
    try {
      final data = await widget.api.telemedRequest(
        'GET',
        '/api/telemed/instant/species',
      );
      final group = widget.pets ? 'PET' : 'FARM';
      final rows = (data['species'] as List? ?? [])
          .whereType<Map>()
          .map(Map<String, dynamic>.from)
          .where((row) => row['group'] == group)
          .toList();
      if (mounted) setState(() => animals = rows);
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

  void changeSpecies(Map<String, dynamic> value) {
    setState(() {
      species = value['bookingSpecies'] as String;
      selectedAnimalCode = value['code'] as String;
      catalog = null;
    });
    if (!widget.pets && mode == 'EMERGENCY_CALL') search();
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
              'assets/images/animals/$imageKey.png',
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
      else if (animals!.isEmpty)
        Text(
          t(
            'এখন কোনো প্রাণীর ধরন পাওয়া যাচ্ছে না।',
            'No animal types are available.',
          ),
        )
      else
        _AnimalDiscoveryGrid(
          animals: animals!,
          selected: selectedAnimalCode,
          language: widget.language,
          columns: widget.pets ? 2 : 3,
          onSelected: loading ? null : changeSpecies,
        ),
    ];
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
              : t(
                  'এখন প্রস্তুত জরুরি ডাক্তার খুঁজুন',
                  'Find an available emergency doctor',
                ),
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
      body: SafeArea(
        child: _DashboardScroll(
          children: [
            if (widget.pets) ...speciesStep else ...modeStep,
            const SizedBox(height: 16),
            if (widget.pets && species != null) ...modeStep,
            if (!widget.pets && mode != null) ...speciesStep,
            if ((widget.pets || onsite) && species != null && mode != null) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: loading ? null : chooseCatalog,
                icon: const Icon(Icons.list_alt_outlined),
                label: Text(
                  catalog?[widget.language == AppLanguage.english
                              ? 'titleEn'
                              : 'titleBn']
                          ?.toString() ??
                      (widget.pets
                          ? t('সেবা বাছুন', 'Choose service')
                          : t(
                              'অপারেশন বা নির্দিষ্ট সেবা বাছুন',
                              'Choose surgery or a specific service',
                            )),
                ),
              ),
              if (!widget.pets && catalog != null)
                TextButton(
                  onPressed: () => setState(() {
                    catalog = null;
                  }),
                  child: Text(t('সাধারণ ভিজিট দেখুন', 'Show general visits')),
                ),
            ],
            if (onsite && species != null) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: loading ? null : chooseArea,
                icon: const Icon(Icons.location_on_outlined),
                label: Text(
                  area?['nameBn']?.toString() ??
                      area?['name']?.toString() ??
                      t('সেবার এলাকা বাছুন', 'Choose service area'),
                ),
              ),
              if (area != null)
                OutlinedButton.icon(
                  onPressed: loading ? null : choosePin,
                  icon: Icon(
                    pin == null
                        ? Icons.my_location
                        : Icons.check_circle_outline,
                  ),
                  label: Text(
                    pin == null
                        ? t(
                            'সেবার অবস্থান চিহ্নিত করুন',
                            'Set service location',
                          )
                        : t(
                            'অবস্থান নিশ্চিত · পরিবর্তন',
                            'Location confirmed · Change',
                          ),
                  ),
                ),
            ],
            const SizedBox(height: 16),
            FilledButton(
              onPressed:
                  loading ||
                      species == null ||
                      mode == null ||
                      (onsite && (area == null || pin == null))
                  ? null
                  : search,
              child: Text(t('ডাক্তার খুঁজুন', 'Find doctors')),
            ),
            if (loading)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (failed)
              _DashboardError(language: widget.language, onRetry: search),
          ],
        ),
      ),
    );
  }
}

class _DiscoveryResultsScreen extends StatelessWidget {
  const _DiscoveryResultsScreen({
    required this.api,
    required this.language,
    required this.items,
    required this.species,
    required this.mode,
    this.area,
    this.pin,
    this.animalCode,
  });
  final AuthApi api;
  final AppLanguage language;
  final List<Map<String, dynamic>> items;
  final String species, mode;
  final Map<String, dynamic>? area, pin;
  final String? animalCode;
  String t(String bn, String en) => _authCopy(language, bn, en);

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: Text(t('সেবাদাতার তালিকা', 'Doctor results'))),
    body: SafeArea(
      child: _DashboardScroll(
        children: [
          Text(
            t('এই সেবার ডাক্তার', 'Doctors offering this service'),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          if (mode == 'HOME_VISIT' && items.isNotEmpty)
            Text(
              t(
                'অনুমোদিত সেবা-সীমার মধ্যে, নিকটতম আগে।',
                'Within approved service range, nearest first.',
              ),
            ),
          const SizedBox(height: 12),
          if (items.isEmpty) ...[
            Text(
              t(
                'এই নির্বাচনে কোনো সেবা পাওয়া যায়নি। অন্য বিকল্প বাছুন।',
                'No matching services. Try another selection.',
              ),
            ),
            OutlinedButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(t('নির্বাচন পরিবর্তন করুন', 'Change selection')),
            ),
          ],
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: _DiscoveryDoctorCard(
                api: api,
                item: item,
                mode: mode,
                language: language,
                onTap: () => Navigator.of(context).push<void>(
                  MaterialPageRoute(
                    builder: (_) => _DiscoveryDoctorDetail(
                      api: api,
                      language: language,
                      item: item,
                      species: species,
                      mode: mode,
                      area: area,
                      pin: pin,
                      animalCode: animalCode,
                    ),
                  ),
                ),
              ),
            ),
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
  });
  final AuthApi api;
  final Map<String, dynamic> item;
  final String mode;
  final AppLanguage language;
  final VoidCallback onTap;
  String t(String bn, String en) => _authCopy(language, bn, en);

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final raw = item['photoUrl']?.toString() ?? '';
    final uri = raw.startsWith('/') ? '${api.baseUrl}$raw' : raw;
    final photo = Uri.tryParse(uri);
    final ratingCount = item['ratingCount'] as num? ?? 0;
    final coverage = item['emergencyCoverage'];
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
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: colors.primaryContainer,
                    child:
                        photo != null &&
                            ['https', 'http'].contains(photo.scheme)
                        ? ClipOval(
                            child: Image(
                              image: publicMediaImage(uri),
                              width: 56,
                              height: 56,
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
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          item['name']?.toString() ?? t('ডাক্তার', 'Doctor'),
                          style: theme.textTheme.titleLarge,
                        ),
                        if (item['degree'] != null)
                          Text(
                            item['degree'].toString(),
                            style: theme.textTheme.bodyMedium,
                          ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Icon(
                              Icons.star_outline,
                              size: 18,
                              color: colors.primary,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                ratingCount > 0
                                    ? '${item['rating']} ($ratingCount)'
                                    : t('এখনও রেটিং নেই', 'No ratings yet'),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right, color: colors.onSurfaceVariant),
                ],
              ),
              const SizedBox(height: 12),
              Divider(height: 1, color: colors.outlineVariant),
              const SizedBox(height: 12),
              Text(
                item['offeringId'] == null && mode == 'EMERGENCY_CALL'
                    ? t('জরুরি অনলাইন পরামর্শ', 'Emergency online consultation')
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
              Text(
                '৳${item['priceBdt']}',
                style: theme.textTheme.titleMedium?.copyWith(
                  color: colors.primary,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                t('প্রোফাইল দেখুন', 'View profile'),
                style: theme.textTheme.labelLarge,
              ),
            ],
          ),
        ),
      ),
    );
  }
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
  });
  final AuthApi api;
  final AppLanguage language;
  final Map<String, dynamic> item;
  final String species, mode;
  final Map<String, dynamic>? area, pin;
  final String? animalCode;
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
                Text('৳${item['priceBdt']}'),
                if (area != null)
                  Text(
                    '${t('এলাকা', 'Area')}: ${area!['nameBn'] ?? area!['name']}',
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
  });
  final AuthApi api;
  final AppLanguage language;
  final Map<String, dynamic> item;
  final String species, mode;
  final Map<String, dynamic>? area, pin;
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
  Map<String, dynamic>? quote, booking;
  String? selected, error, paymentUrl;
  bool loading = true, busy = false;
  String t(String bn, String en) => _authCopy(widget.language, bn, en);
  bool get urgent => widget.mode == 'EMERGENCY_CALL';
  bool get home => widget.mode == 'HOME_VISIT';
  String get offeringId => widget.item['offeringId'] as String;
  @override
  void initState() {
    super.initState();
    latitude.text = widget.pin?['lat']?.toString() ?? '';
    longitude.text = widget.pin?['lng']?.toString() ?? '';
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
      final s = urgent
          ? null
          : await widget.api.serviceBookingSlots(offeringId);
      if (!mounted) return;
      setState(() {
        quote = q;
        slots = (s?['slots'] as List? ?? [])
            .whereType<Map>()
            .map((x) => x['start'])
            .whereType<String>()
            .toList();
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
        (widget.area?['id'] is! String ||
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
        if (!urgent) 'timing': 'SCHEDULED',
        if (!urgent) 'scheduledStart': selected,
        if (home) 'areaId': widget.area!['id'],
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

  String timeLabel(String value) {
    final d = DateTime.parse(value).toUtc().add(const Duration(hours: 6));
    const en = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];
    const bn = ['রবি', 'সোম', 'মঙ্গল', 'বুধ', 'বৃহস্পতি', 'শুক্র', 'শনি'];
    final day = (widget.language == AppLanguage.english
        ? en
        : bn)[d.weekday % 7];
    return '$day ${d.day}/${d.month} · ${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
  }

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
            widget.item['title'].toString(),
            style: Theme.of(context).textTheme.titleLarge,
          ),
          Text(widget.item['name']?.toString() ?? t('ডাক্তার', 'Doctor')),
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
              if (slots.isEmpty)
                Text(
                  t('এখন কোনো সময় পাওয়া যাচ্ছে না।', 'No times available.'),
                ),
              for (final slot in slots)
                ListTile(
                  selected: selected == slot,
                  leading: Icon(
                    selected == slot
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                  ),
                  onTap: busy ? null : () => setState(() => selected = slot),
                  title: Text(timeLabel(slot)),
                ),
            ],
            TextField(
              controller: problem,
              maxLines: 3,
              maxLength: 4000,
              decoration: InputDecoration(
                labelText: t('সমস্যার সংক্ষিপ্ত বিবরণ', 'Describe the problem'),
              ),
            ),
            if (home) ...[
              Text(
                '${t('সেবার এলাকা', 'Service area')}: ${widget.area?['nameBn'] ?? widget.area?['name']}',
              ),
              TextField(
                controller: address,
                maxLength: 2000,
                onChanged: (_) => setState(() => locationConfirmed = false),
                decoration: InputDecoration(
                  labelText: t('সেবার ঠিকানা', 'Service address'),
                ),
              ),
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
