part of '../../main.dart';

String _registryLabel(Map<String, dynamic> item, AppLanguage language) =>
    (item[language == AppLanguage.bengali ? 'labelBn' : 'labelEn'] ??
            item[language == AppLanguage.bengali ? 'nameBn' : 'nameEn'] ??
            item['name'] ??
            item['code'] ??
            '')
        .toString();

List<Map<String, dynamic>> _registryList(dynamic value) {
  if (value is! List) throw const FormatException('Invalid list.');
  return value.map((item) => Map<String, dynamic>.from(item as Map)).toList();
}

class RegistryScreen extends StatefulWidget {
  const RegistryScreen({
    required this.controller,
    required this.farms,
    super.key,
  });
  final AppController controller;
  final bool farms;
  @override
  State<RegistryScreen> createState() => _RegistryScreenState();
}

class _RegistryScreenState extends State<RegistryScreen> {
  List<Map<String, dynamic>> items = [];
  bool loading = false;
  bool failed = false;
  int generation = 0;
  String? ownerId;
  String search = '';
  Set<String> identifierMatches = {};
  AppLanguage get language => widget.controller.language;
  String tr(String bn, String en) => _authCopy(language, bn, en);
  String get collection => widget.farms ? 'farms' : 'animals';
  String get title => T.of(language, widget.farms ? 'farm' : 'animals');

  @override
  void initState() {
    super.initState();
    load();
  }

  Future<void> load() async {
    final userId = widget.controller.user?.id;
    if (userId == null) {
      if (mounted) {
        setState(() {
          items = [];
          ownerId = null;
          search = '';
          identifierMatches = {};
          loading = false;
          failed = false;
          generation++;
        });
      }
      return;
    }
    final request = ++generation;
    setState(() {
      if (ownerId != userId) {
        items = [];
        search = '';
        identifierMatches = {};
      }
      ownerId = userId;
      loading = true;
      failed = false;
    });
    try {
      final data = await widget.controller.authApi.registryGet('/$collection');
      final values = _registryList(data[collection]);
      if (!mounted ||
          request != generation ||
          widget.controller.user?.id != userId) {
        return;
      }
      setState(() {
        items = values;
        loading = false;
      });
    } catch (error) {
      await widget.controller.expireSessionFor(userId, error);
      if (mounted && request == generation) {
        setState(() {
          loading = false;
          failed = true;
        });
      }
    }
  }

  Future<void> create() async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute<bool>(
        builder: (_) =>
            RegistryForm(controller: widget.controller, farms: widget.farms),
      ),
    );
    if (saved == true && mounted) {
      await load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              tr('সফলভাবে সংরক্ষিত হয়েছে।', 'Saved successfully.'),
            ),
          ),
        );
      }
    }
  }

  Future<void> details(Map<String, dynamic> item) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute<void>(
        builder: (_) => widget.farms
            ? RegistryDetails(
                controller: widget.controller,
                farms: true,
                item: item,
              )
            : AnimalProfileScreen(
                controller: widget.controller,
                animalId: item['id'] as String,
                farmId: item['farmId'] as String?,
              ),
      ),
    );
    if (mounted) await load();
  }

  Future<void> searchAnimals() async {
    final form = await _planForm(
      context,
      widget.controller,
      tr('প্রাণী খুঁজুন', 'Find animal'),
      [
        _PlanField(
          'value',
          tr('নাম বা পরিচয় নম্বর', 'Name or identifier'),
          initial: search,
          required: true,
        ),
      ],
    );
    if (form == null || !mounted) return;
    final value = form['value']!;
    final owner = widget.controller.user?.id;
    try {
      final result = await widget.controller.authApi.planningRequest(
        'GET',
        '/animal-identifiers/search?value=${Uri.encodeQueryComponent(value)}',
      );
      if (!mounted || owner != widget.controller.user?.id) return;
      setState(() {
        search = value;
        identifierMatches = (result['animalIds'] as List? ?? [])
            .map((v) => v.toString())
            .toSet();
      });
    } catch (error) {
      await widget.controller.expireSessionFor(owner, error);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            tr('পরিচয় নম্বর খোঁজা যায়নি।', 'Could not search identifiers.'),
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = widget.controller.user;
    final query = search.toLowerCase();
    final visibleItems = query.isEmpty
        ? items
        : items.where((item) {
            return identifierMatches.contains(item['id']) ||
                [item['name'], item['tagNumber'], item['id']].any(
                  (v) => v?.toString().toLowerCase().contains(query) ?? false,
                );
          }).toList();
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: _DashboardScroll(
        children: [
          Text(title, style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 8),
          Text(
            widget.farms
                ? tr(
                    'আপনার খামারের তথ্য ও বিভাগ পরিচালনা করুন।',
                    'Manage your farm sections.',
                  )
                : tr(
                    'আপনার নিবন্ধিত প্রাণীর তথ্য দেখুন।',
                    'View your registered animals.',
                  ),
          ),
          const SizedBox(height: 20),
          if (user == null)
            _DashboardPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    tr(
                      'তথ্য দেখতে লগইন করুন।',
                      'Sign in to view your records.',
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: () async {
                      await Navigator.push<AuthUser>(
                        context,
                        MaterialPageRoute<AuthUser>(
                          builder: (_) =>
                              AuthScreen(controller: widget.controller),
                        ),
                      );
                      if (mounted) await load();
                    },
                    child: Text(tr('লগইন', 'Sign in')),
                  ),
                ],
              ),
            )
          else ...[
            FilledButton.icon(
              onPressed: create,
              icon: const Icon(Icons.add),
              label: Text(
                widget.farms
                    ? tr('খামার যোগ করুন', 'Add farm')
                    : tr('প্রাণী নিবন্ধন', 'Register animal'),
              ),
            ),
            if (!widget.farms) ...[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                children: [
                  OutlinedButton.icon(
                    onPressed: searchAnimals,
                    icon: const Icon(Icons.search),
                    label: Text(tr('প্রাণী খুঁজুন', 'Find animal')),
                  ),
                  if (search.isNotEmpty)
                    TextButton(
                      onPressed: () => setState(() {
                        search = '';
                        identifierMatches = {};
                      }),
                      child: Text(tr('খোঁজা মুছুন', 'Clear search')),
                    ),
                ],
              ),
              if (search.isNotEmpty) Text(search),
            ],
            const SizedBox(height: 20),
            if (loading && items.isEmpty)
              const Center(child: CircularProgressIndicator()),
            if (failed) _DashboardError(language: language, onRetry: load),
            if (!loading && !failed && items.isEmpty)
              _DashboardPanel(
                child: Text(
                  widget.farms
                      ? tr('এখনো কোনো খামার নেই।', 'No farms registered yet.')
                      : tr(
                          'এখনো কোনো প্রাণী নিবন্ধিত হয়নি।',
                          'No animals registered yet.',
                        ),
                ),
              ),
            if (search.isNotEmpty && visibleItems.isEmpty)
              Text(tr('কোনো প্রাণী পাওয়া যায়নি।', 'No matching animals.')),
            for (final item in visibleItems) ...[
              _DashboardPanel(
                child: _DashboardAction(
                  icon: widget.farms
                      ? Icons.agriculture_outlined
                      : Icons.pets_outlined,
                  title: item['name']?.toString().trim().isNotEmpty == true
                      ? item['name'].toString()
                      : _registryLabel(
                          Map<String, dynamic>.from(
                            item['species'] as Map? ?? {},
                          ),
                          language,
                        ),
                  subtitle: widget.farms
                      ? (item['locationLabel'] ?? '').toString()
                      : _registryLabel(
                          Map<String, dynamic>.from(
                            item['species'] as Map? ?? {},
                          ),
                          language,
                        ),
                  onTap: () => details(item),
                ),
              ),
              const SizedBox(height: 12),
            ],
          ],
        ],
      ),
    );
  }
}

class RegistryDetails extends StatelessWidget {
  const RegistryDetails({
    required this.controller,
    required this.farms,
    required this.item,
    super.key,
  });
  final AppController controller;
  final bool farms;
  final Map<String, dynamic> item;
  @override
  Widget build(BuildContext context) {
    final language = controller.language;
    String tr(String bn, String en) => _authCopy(language, bn, en);
    final species = Map<String, dynamic>.from(item['species'] as Map? ?? {});
    final kind = item['kind'] is Map
        ? Map<String, dynamic>.from(item['kind'] as Map)
        : <String, dynamic>{};
    return Scaffold(
      appBar: AppBar(
        title: Text(
          farms
              ? tr('খামারের তথ্য', 'Farm details')
              : tr('প্রাণীর তথ্য', 'Animal details'),
        ),
      ),
      body: _DashboardScroll(
        children: [
          _DashboardPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  farms ? Icons.agriculture_outlined : Icons.pets_outlined,
                  size: 36,
                  color: Theme.of(context).colorScheme.primary,
                ),
                const SizedBox(height: 12),
                Text(
                  (item['name'] as String?)?.isNotEmpty == true
                      ? item['name'] as String
                      : _registryLabel(species, language),
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 8),
                Text(
                  farms
                      ? _registryLabel(kind, language)
                      : _registryLabel(species, language),
                ),
                if (farms && item['locationLabel'] != null)
                  Text(item['locationLabel'].toString()),
                if (!farms && item['sex'] != null)
                  Text(_sexLabel(item['sex'].toString(), language)),
                if (!farms && item['ageMonths'] != null)
                  Text(
                    tr(
                      'বয়স (মাস): ${item['ageMonths']}',
                      'Age (months): ${item['ageMonths']}',
                    ),
                  ),
                if (!farms && item['tagNumber'] != null)
                  Text('ID: ${item['tagNumber']}'),
                if (!farms && item['notes'] != null)
                  Text(item['notes'].toString()),
              ],
            ),
          ),
          if (farms) ...[
            const SizedBox(height: 20),
            FilledButton.icon(
              onPressed: () => Navigator.push<bool>(
                context,
                MaterialPageRoute<bool>(
                  builder: (_) => RegistryForm(
                    controller: controller,
                    farms: false,
                    farmId: item['id'] as String,
                  ),
                ),
              ),
              icon: const Icon(Icons.add),
              label: Text(
                tr('এই খামারে প্রাণী যোগ', 'Add animal to this farm'),
              ),
            ),
          ],
        ],
      ),
    );
  }
}

String _sexLabel(String value, AppLanguage language) => switch (value) {
  'MALE' => _authCopy(language, 'পুরুষ', 'Male'),
  'FEMALE' => _authCopy(language, 'মাদি', 'Female'),
  _ => _authCopy(language, 'অজানা', 'Unknown'),
};

class RegistryForm extends StatefulWidget {
  const RegistryForm({
    required this.controller,
    required this.farms,
    this.farmId,
    this.asRequest = false,
    this.onCreated,
    super.key,
  });
  final AppController controller;
  final bool farms;
  final String? farmId;
  final bool asRequest;

  /// Runs after the record is saved and before the form closes.
  final Future<void> Function(
    BuildContext context,
    String id,
    String speciesCode,
  )?
  onCreated;
  @override
  State<RegistryForm> createState() => _RegistryFormState();
}

class _RegistryFormState extends State<RegistryForm> {
  final name = TextEditingController();
  final address = TextEditingController();
  final village = TextEditingController();
  final age = TextEditingController();
  final tag = TextEditingController();
  List<Map<String, dynamic>> catalog = [];
  List<Map<String, dynamic>> sections = [];
  String? sectionId;
  Map<String, dynamic>? selected;
  String? subtype;
  String? breed;
  String sex = 'UNKNOWN';
  Map<String, dynamic>? union;
  List<Map<String, dynamic>> unions = [];
  final photos = <String, Map<String, dynamic>>{};
  final uploaded = <String, String>{};
  bool loading = true;
  bool busy = false;
  bool failed = false;
  bool searching = false;
  String? error;
  AppLanguage get language => widget.controller.language;
  String tr(String bn, String en) => _authCopy(language, bn, en);
  AuthApi get api => widget.controller.authApi;

  @override
  void initState() {
    super.initState();
    loadCatalog();
  }

  Future<void> loadCatalog() async {
    setState(() {
      loading = true;
      failed = false;
    });
    try {
      final path = widget.farms
          ? '/farm-types'
          : '/animal-catalog${widget.farmId == null ? '' : '?farmId=${Uri.encodeQueryComponent(widget.farmId!)}'}';
      final data = await api.registryGet(path);
      final values = _registryList(data[widget.farms ? 'types' : 'species']);
      final site = !widget.farms && widget.farmId == null
          ? await api.planningRequest('GET', '/site')
          : <String, dynamic>{};
      if (mounted) {
        setState(() {
          catalog = values;
          sections = _planRows(site['sections']);
          loading = false;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(() {
          loading = false;
          failed = true;
        });
      }
    }
  }

  Future<void> searchUnion() async {
    final query = await showDialog<String>(
      context: context,
      builder: (_) => _LocationSearchDialog(language: language),
    );
    if (query == null || !mounted) return;
    setState(() {
      searching = true;
      error = null;
    });
    try {
      final data = await api.registryGet(
        '/locations/search?q=${Uri.encodeQueryComponent(query)}&level=UNION',
      );
      final values = _registryList(data['items']);
      if (mounted) {
        setState(() {
          unions = values;
          union = null;
        });
      }
    } catch (_) {
      if (mounted) {
        setState(
          () => error = tr('ইউনিয়ন খোঁজা যায়নি।', 'Could not search unions.'),
        );
      }
    } finally {
      if (mounted) setState(() => searching = false);
    }
  }

  Future<void> pickPhoto(String angle) async {
    try {
      final result = await const MethodChannel('pranidoctor/photo')
          .invokeMapMethod<String, dynamic>('pick');
      if (!mounted || result == null) return;
      if (result['bytes'] is! Uint8List || result['mime'] is! String) {
        throw const FormatException();
      }
      setState(() {
        photos[angle] = result;
        uploaded.remove(angle);
        error = null;
      });
    } catch (_) {
      if (mounted) {
        setState(
          () => error = tr(
            'ছবি নির্বাচন করা যায়নি। JPG, PNG বা WebP ছবি দিন।',
            'Could not select the photo. Choose a JPG, PNG or WebP image.',
          ),
        );
      }
    }
  }

  Future<void> save() async {
    if (busy) return;
    final requiredAngles = selected?['requiredAngles'] is List
        ? List<String>.from(selected!['requiredAngles'] as List)
        : <String>[];
    final minPhotos = (selected?['minPhotos'] as num?)?.toInt() ?? 1;
    if (selected == null ||
        (widget.farms &&
            (name.text.trim().length < 2 ||
                union == null ||
                (_registryList(selected?['subTypes'] ?? []).isNotEmpty &&
                    subtype == null))) ||
        (!widget.farms &&
            (photos.length < minPhotos ||
                !requiredAngles.every(photos.containsKey)))) {
      setState(
        () => error = widget.farms
            ? tr(
                'নাম, খামারের ধরন, প্রযোজ্য উপধরন ও ইউনিয়ন নির্বাচন করুন।',
                'Enter a name and select a farm type, subtype if required, and union.',
              )
            : tr(
                'প্রজাতি ও প্রয়োজনীয় ছবিগুলো নির্বাচন করুন।',
                'Select a species and all required photos.',
              ),
      );
      return;
    }
    final months = age.text.trim().isEmpty
        ? null
        : int.tryParse(age.text.trim());
    if (!widget.farms &&
        age.text.trim().isNotEmpty &&
        (months == null || months < 0 || months > 1200)) {
      setState(
        () => error = tr(
          'বয়স ০ থেকে ১২০০ মাসের মধ্যে দিন।',
          'Enter an age between 0 and 1200 months.',
        ),
      );
      return;
    }
    setState(() {
      busy = true;
      error = null;
    });
    try {
      final Map<String, dynamic> body;
      if (widget.farms) {
        body = {
          'name': name.text.trim(),
          'type': selected!['code'],
          if (subtype != null) 'subType': subtype,
          'unionId': union!['id'],
          if (village.text.trim().isNotEmpty)
            'villageName': village.text.trim(),
          if (address.text.trim().isNotEmpty) 'line1': address.text.trim(),
          'locationLabel': _registryLabel(union!, language),
        };
      } else {
        final photoData = <Map<String, dynamic>>[];
        for (final entry in photos.entries) {
          final file = entry.value;
          final id = uploaded[entry.key] ??= await api.uploadAnimalPhoto(
            file['bytes'] as Uint8List,
            file['mime'] as String,
          );
          photoData.add({'angle': entry.key, 'mediaAssetId': id});
        }
        body = {
          'speciesCode': selected!['code'],
          'sex': sex,
          'photos': photoData,
          if (selected!['kind'] != 'PET' &&
              (widget.farmId ?? sectionId) != null)
            'farmId': widget.farmId ?? sectionId,
          if (breed != null) 'breedCode': breed,
          if (name.text.trim().isNotEmpty) 'name': name.text.trim(),
          'ageMonths': ?months,
          if (tag.text.trim().isNotEmpty) 'tagNumber': tag.text.trim(),
        };
      }
      if (widget.asRequest && widget.farmId != null) {
        await api.planningRequest(
          'POST',
          _planPath(widget.farmId!, 'requests'),
          body: {'kind': 'ANIMAL_CREATE', 'payload': body},
        );
      } else {
        final created = await api.createRegistryRecord(
          widget.farms ? 'farms' : 'animals',
          body,
        );
        final row = created['animal'];
        final id = row is Map ? row['id']?.toString() ?? '' : '';
        if (widget.onCreated != null && id.isNotEmpty && mounted) {
          await widget.onCreated!(
            context,
            id,
            selected!['code']?.toString() ?? '',
          );
        }
      }
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        setState(
          () => error = e is ApiException && e.statusCode == 409
              ? tr(
                  'এই তথ্য আগে থেকেই আছে। তথ্য যাচাই করুন।',
                  'This record already exists. Check your details.',
                )
              : tr(
                  'সংরক্ষণ করা যায়নি। তথ্য ও সংযোগ যাচাই করে চেষ্টা করুন।',
                  'Could not save. Check your details and connection, then try again.',
                ),
        );
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  void dispose() {
    for (final field in [name, address, village, age, tag]) {
      field.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final angles = selected?['requiredAngles'] is List
        ? List<String>.from(selected!['requiredAngles'] as List)
        : <String>[];
    final options = widget.farms
        ? _registryList(selected?['subTypes'] ?? [])
        : _registryList(selected?['breeds'] ?? []);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.farms
              ? tr('খামার নিবন্ধন', 'Register farm')
              : tr('প্রাণী নিবন্ধন', 'Register animal'),
        ),
      ),
      body: _AccountFrame(
        children: [
          Text(
            widget.farms
                ? tr('খামারের তথ্য', 'Farm details')
                : tr('প্রাণীর তথ্য', 'Animal details'),
            style: Theme.of(context).textTheme.headlineSmall,
          ),
          const SizedBox(height: 20),
          if (loading)
            const Center(child: CircularProgressIndicator())
          else if (failed)
            _DashboardError(language: language, onRetry: loadCatalog)
          else ...[
            DropdownButtonFormField<String>(
              initialValue: selected?['code'] as String?,
              isExpanded: true,
              decoration: InputDecoration(
                labelText: widget.farms
                    ? tr('খামারের ধরন', 'Farm type')
                    : tr('প্রজাতি', 'Species'),
              ),
              items: [
                for (final item in catalog)
                  DropdownMenuItem(
                    value: item['code'] as String,
                    child: Text(_registryLabel(item, language)),
                  ),
              ],
              onChanged: busy
                  ? null
                  : (value) => setState(() {
                      selected = catalog.firstWhere(
                        (item) => item['code'] == value,
                      );
                      subtype = breed = null;
                      photos.clear();
                      uploaded.clear();
                      error = null;
                    }),
            ),
            if (options.isNotEmpty) ...[
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                key: ValueKey(selected?['code']),
                initialValue: widget.farms ? subtype : breed,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: widget.farms
                      ? tr('উপধরন', 'Subtype')
                      : tr('জাত (ঐচ্ছিক)', 'Breed (optional)'),
                ),
                items: [
                  for (final item in options)
                    DropdownMenuItem(
                      value: item['code'] as String,
                      child: Text(_registryLabel(item, language)),
                    ),
                ],
                onChanged: busy
                    ? null
                    : (value) => setState(() {
                        if (widget.farms) {
                          subtype = value;
                        } else {
                          breed = value;
                        }
                      }),
              ),
            ],
            const SizedBox(height: 12),
            if (!widget.farms &&
                widget.farmId == null &&
                selected?['kind'] == 'LARGE' &&
                sections.isNotEmpty) ...[
              DropdownButtonFormField<String>(
                initialValue: sectionId,
                isExpanded: true,
                decoration: InputDecoration(
                  labelText: tr('খামারের বিভাগ', 'Farm section'),
                ),
                items: [
                  for (final s in sections)
                    DropdownMenuItem(
                      value: s['id'] as String,
                      child: Text(_planText(s['name'])),
                    ),
                ],
                onChanged: busy ? null : (v) => setState(() => sectionId = v),
              ),
              const SizedBox(height: 12),
            ],
            TextField(
              controller: name,
              maxLength: widget.farms ? 160 : 120,
              decoration: InputDecoration(
                counterText: '',
                labelText: widget.farms
                    ? tr('খামারের নাম', 'Farm name')
                    : tr('প্রাণীর নাম (ঐচ্ছিক)', 'Animal name (optional)'),
              ),
            ),
            if (widget.farms) ...[
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: searching || busy ? null : searchUnion,
                icon: const Icon(Icons.location_on_outlined),
                label: Text(
                  union == null
                      ? tr('ইউনিয়ন খুঁজুন', 'Find union')
                      : _registryLabel(union!, language),
                ),
              ),
              if (unions.isNotEmpty)
                DropdownButtonFormField<String>(
                  key: ValueKey(unions),
                  initialValue: union?['id'] as String?,
                  isExpanded: true,
                  decoration: InputDecoration(
                    labelText: tr('ইউনিয়ন', 'Union'),
                  ),
                  items: [
                    for (final item in unions)
                      DropdownMenuItem(
                        value: item['id'] as String,
                        child: Text(_registryLabel(item, language)),
                      ),
                  ],
                  onChanged: busy
                      ? null
                      : (value) => setState(
                          () => union = unions.firstWhere(
                            (item) => item['id'] == value,
                          ),
                        ),
                ),
              const SizedBox(height: 12),
              TextField(
                controller: village,
                decoration: InputDecoration(
                  labelText: tr('গ্রামের নাম (ঐচ্ছিক)', 'Village (optional)'),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: address,
                decoration: InputDecoration(
                  labelText: tr('ঠিকানা (ঐচ্ছিক)', 'Address (optional)'),
                ),
              ),
            ] else ...[
              DropdownButtonFormField<String>(
                initialValue: sex,
                decoration: InputDecoration(labelText: tr('লিঙ্গ', 'Sex')),
                items: [
                  for (final s in ['UNKNOWN', 'MALE', 'FEMALE'])
                    DropdownMenuItem(
                      value: s,
                      child: Text(_sexLabel(s, language)),
                    ),
                ],
                onChanged: busy
                    ? null
                    : (value) => setState(() => sex = value ?? sex),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: age,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: tr(
                    'বয়স, মাসে (ঐচ্ছিক)',
                    'Age in months (optional)',
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: tag,
                decoration: InputDecoration(
                  labelText: tr(
                    'ট্যাগ নম্বর (ঐচ্ছিক)',
                    'Tag number (optional)',
                  ),
                ),
              ),
              const SizedBox(height: 20),
              Text(
                tr('প্রাণীর ছবি', 'Animal photos'),
                style: Theme.of(context).textTheme.titleLarge,
              ),
              Text(
                tr(
                  'প্রজাতি অনুযায়ী প্রয়োজনীয় কোণের ছবি যোগ করুন।',
                  'Add photos from the angles required for this species.',
                ),
              ),
              for (final angle in {...angles, 'OTHER'}) ...[
                const SizedBox(height: 8),
                if (photos[angle]?['bytes'] is Uint8List)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.memory(
                      photos[angle]!['bytes'] as Uint8List,
                      height: 100,
                      fit: BoxFit.contain,
                    ),
                  ),
                OutlinedButton.icon(
                  onPressed: busy ? null : () => pickPhoto(angle),
                  icon: const Icon(Icons.add_photo_alternate_outlined),
                  label: Text(_angleLabel(angle, language)),
                ),
              ],
            ],
            if (error != null) ...[
              const SizedBox(height: 12),
              Text(
                error!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 24),
            FilledButton(
              onPressed: busy ? null : save,
              child: busy
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(tr('সংরক্ষণ করুন', 'Save')),
            ),
          ],
        ],
      ),
    );
  }
}

String _angleLabel(String angle, AppLanguage language) {
  final labels = {
    'LEFT': ('বাম দিক', 'Left'),
    'RIGHT': ('ডান দিক', 'Right'),
    'FRONT': ('সামনে', 'Front'),
    'REAR': ('পেছনে', 'Rear'),
    'TOP': ('ওপর', 'Top'),
    'BOTTOM': ('নিচে', 'Bottom'),
    'OTHER': ('অন্যান্য', 'Other'),
  };
  final label = labels[angle] ?? (angle, angle);
  return _authCopy(language, label.$1, label.$2);
}

class _LocationSearchDialog extends StatefulWidget {
  const _LocationSearchDialog({required this.language});
  final AppLanguage language;
  @override
  State<_LocationSearchDialog> createState() => _LocationSearchDialogState();
}

class _LocationSearchDialogState extends State<_LocationSearchDialog> {
  final query = TextEditingController();
  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    String tr(String bn, String en) => _authCopy(widget.language, bn, en);
    return AlertDialog(
      title: Text(tr('ইউনিয়ন খুঁজুন', 'Find union')),
      content: TextField(
        controller: query,
        autofocus: true,
        maxLength: 120,
        decoration: InputDecoration(
          labelText: tr('ইউনিয়নের নাম', 'Union name'),
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(tr('বাতিল', 'Cancel')),
        ),
        FilledButton(
          onPressed: () {
            if (query.text.trim().isNotEmpty) {
              Navigator.pop(context, query.text.trim());
            }
          },
          child: Text(tr('খুঁজুন', 'Search')),
        ),
      ],
    );
  }
}
