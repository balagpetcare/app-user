import 'package:material_ui/material_ui.dart';

import '../../auth/auth_api.dart' show ApiException;

import '../data/ration_api.dart';
import '../data/ration_errors.dart';
import '../models/ration_models.dart';

class RationController extends ChangeNotifier {
  RationController(this.api, this.session, this.userId) : _owner = userId() {
    session.addListener(_sessionChanged);
  }
  final RationApi api;
  final Listenable session;
  final String? Function() userId;
  String? _owner;
  int _generation = 0;
  bool _disposed = false;
  bool busy = false;
  bool weightJump = false;
  RationFailure? failure;
  List<Json> animals = [];
  List<FeedIngredient> catalogue = [];
  FarmFeedList? library;
  Json? animal, weight;
  RationResult? result;
  int step = 1;
  String purpose = '';
  String breed = 'CROSSBRED';
  double? milk, fat, gestation, age, gain;
  final selected = <String>{};
  final excluded = <String>{};
  final own = <String>{};
  final prices = <String, double>{};
  final customFeeds = <Json>[];
  final stock = <String, Json>{};

  void _emit() {
    if (!_disposed) notifyListeners();
  }

  void update() => _emit();
  void _sessionChanged() {
    if (_owner == userId()) return;
    _owner = userId();
    _generation++;
    busy = false;
    weightJump = false;
    failure = null;
    animals = [];
    catalogue = [];
    library = null;
    animal = null;
    weight = null;
    result = null;
    step = 1;
    purpose = '';
    breed = 'CROSSBRED';
    milk = null;
    fat = null;
    gestation = null;
    age = null;
    gain = null;
    selected.clear();
    excluded.clear();
    own.clear();
    prices.clear();
    customFeeds.clear();
    stock.clear();
    _emit();
  }

  @override
  void dispose() {
    _disposed = true;
    _generation++;
    session.removeListener(_sessionChanged);
    super.dispose();
  }

  Future<T?> run<T>(Future<T> Function() work) async {
    if (busy || _owner == null) return null;
    final generation = _generation, owner = _owner;
    bool valid() =>
        !_disposed && generation == _generation && owner == userId();
    busy = true;
    failure = null;
    _emit();
    try {
      final value = await work();
      return valid() ? value : null;
    } catch (e) {
      if (valid()) failure = RationFailure.from(e);
      rethrow;
    } finally {
      if (valid()) {
        busy = false;
        _emit();
      }
    }
  }

  Future<void> load() async {
    try {
      final data = await run(
        () async => (
          await api.animals(),
          await api.ingredients(),
          await api.farmList(),
        ),
      );
      if (data == null) return;
      animals = data.$1;
      catalogue = data.$2;
      library = data.$3;
      selected
        ..clear()
        ..addAll(library!.allCodes);
      customFeeds
        ..clear()
        ..addAll(library!.custom);
      own
        ..clear()
        ..addAll(stringsOf(library!.raw['own']));
      prices
        ..clear()
        ..addEntries(
          objectOf(library!.raw['prices']).entries
              .where((e) => numberOf(e.value) != null)
              .map((e) => MapEntry(e.key, numberOf(e.value)!)),
        );
      _emit();
    } catch (_) {
      /* failure is exposed to the view */
    }
  }

  String? get animalId => textOf(animal?['id']);
  String get animalName =>
      textOf(animal?['name']) ?? textOf(animal?['tagNumber']) ?? animalId ?? '';
  bool get libraryEmpty => (library?.allCodes.isEmpty ?? false);

  Set<String> selectedForStep(int page) => selected
      .where(
        (code) =>
            catalogue.any((f) => f.code == code && inGroup(f.group, page)),
      )
      .toSet();
  RationRequest get request => RationRequest(
    animalId!,
    RationAnimalInput(
      purpose: purpose,
      breedGroup: breed,
      milkKgPerDay: purpose == 'DAIRY' ? milk : null,
      milkFatPercent: purpose == 'DAIRY' ? fat : null,
      gestationDay: purpose == 'DRY_PREGNANT' ? gestation : null,
      ageMonths: age,
      targetAdgKg: purpose == 'FATTENING' || purpose == 'GROWING' ? gain : null,
    ),
    ingredientCodes: usableCodes.length <= 40 ? usableCodes : const [],
    excludedCodes: excluded.toList(),
  );
  List<String> get usableCodes => selected
      .where(
        (code) =>
            !excluded.contains(code) &&
            !(library?.unavailable.contains(code) ?? false),
      )
      .toList();
  bool inGroup(String? group, int page) => switch (page) {
    5 => group == 'GREEN_FODDER' || group == 'SILAGE',
    6 => group == 'DRY_ROUGHAGE',
    7 =>
      group == 'ENERGY_CONCENTRATE' ||
          group == 'PROTEIN_CONCENTRATE' ||
          group == 'BYPRODUCT',
    8 => group == 'COMPOUND_FEED' || group == 'MINERAL' || group == 'ADDITIVE',
    _ => false,
  };

  /// Step 4 shows the farm's library in two blocks: roughage (0) and
  /// concentrate (1) — the same split the API uses for the concentrate lock.
  static const roughageGroups = {
    'GREEN_FODDER',
    'SILAGE',
    'DRY_ROUGHAGE',
    'ROUGHAGE',
  };
  bool inBlock(FeedIngredient f, int block) =>
      (roughageGroups.contains(f.group)) == (block == 0);
  List<FeedIngredient> blockFeeds(int block) => catalogue
      .where((f) => inBlock(f, block) && selected.contains(f.code))
      .toList();

  bool isTicked(String code) =>
      selected.contains(code) && !excluded.contains(code);
  int get tickedCount => usableCodes.length;
  int blockTicked(int block) =>
      blockFeeds(block).where((f) => isTicked(f.code)).length;
  void tickBlock(int block, bool tick) {
    for (final f in blockFeeds(block)) {
      includeFeed(f.code, tick);
    }
  }

  bool hasGroup(int page) => catalogue.any(
    (f) => usableCodes.contains(f.code) && inGroup(f.group, page),
  );
  void includeFeed(String code, bool include) {
    if (include) {
      selected.add(code);
      excluded.remove(code);
    } else if (library?.allCodes.contains(code) == true) {
      excluded.add(code);
    } else {
      selected.remove(code);
    }
    _emit();
  }

  void go(int value) {
    step = value;
    failure = null;
    _emit();
  }

  Future<void> chooseAnimal(Json value) async {
    if (animalId != value['id']) {
      excluded.clear();
      age = null;
      result = null;
    }
    animal = value;
    age ??= numberOf(value['ageMonths']);
    weight = null;
    _emit();
    await readWeight();
  }

  Future<void> readWeight() async {
    final id = animalId;
    if (id == null) return;
    try {
      final data = await run(
        () => api.weight(id, fattening: purpose == 'FATTENING'),
      );
      if (data != null && animalId == id) {
        weight = objectOf(data['current']);
        _emit();
      }
    } catch (_) {}
  }

  Future<bool> recordWeight(double kg, {bool acknowledge = false}) async {
    final id = animalId;
    if (id == null) return false;
    try {
      weightJump = false;
      final data = await run(
        () => acknowledge
            ? api.auth.confirmAnimalWeight(id, kg)
            : api.weight(id, kg: kg),
      );
      if (data == null || animalId != id) return false;
      weight = objectOf(data['current']);
      _emit();
      return weight?['status'] == 'OK';
    } catch (e) {
      weightJump = e is ApiException && e.code == 'WEIGHT_JUMP';
      return false;
    }
  }

  /// Tape estimate from the server; null when the tape cannot be used.
  Future<Json?> previewTape(double heartGirthCm, double bodyLengthCm) async {
    final id = animalId;
    if (id == null) return null;
    try {
      final data = await run(
        () => api.weightPreview(
          id,
          heartGirthCm: heartGirthCm,
          bodyLengthCm: bodyLengthCm,
        ),
      );
      return data;
    } catch (_) {
      return null;
    }
  }

  Future<bool> recordTape(
    double kg, {
    required double heartGirthCm,
    required double bodyLengthCm,
    bool acknowledge = false,
  }) async {
    final id = animalId;
    if (id == null) return false;
    try {
      weightJump = false;
      final data = await run(
        () => api.recordTape(
          id,
          weightKg: kg,
          heartGirthCm: heartGirthCm,
          bodyLengthCm: bodyLengthCm,
          acknowledgeJump: acknowledge,
        ),
      );
      if (data == null || animalId != id) return false;
      weight = objectOf(data['current']);
      _emit();
      return weight?['status'] == 'OK';
    } catch (e) {
      weightJump = e is ApiException && e.code == 'WEIGHT_JUMP';
      return false;
    }
  }

  /// Stock per feed code, for the amounts shown beside each feed in step 4.
  Future<void> loadStock() async {
    if (stock.isNotEmpty) return;
    try {
      final data = await run(api.store);
      if (data == null) return;
      for (final item in objectsOf(data['items'])) {
        final code = textOf(item['code']);
        if (code != null) stock[code] = item;
      }
      _emit();
    } catch (_) {}
  }

  Future<bool> persistLibrary() async {
    final previous = library;
    if (previous == null) return false;
    final codes = selected.where((c) => !c.startsWith('CUSTOM_')).toList();
    final all = selected.toSet();
    final raw = <String, dynamic>{
      ...previous.toJson(),
      'codes': codes,
      'custom': customFeeds.where((c) => all.contains(c['code'])).toList(),
      'prices': {
        for (final e in prices.entries)
          if (codes.contains(e.key)) e.key: e.value,
      },
      'own': own.where(all.contains).toList(),
      'buy': [
        ...stringsOf(previous.raw['buy'])
            .where((c) => all.contains(c) && !own.contains(c)),
        ...codes.where(
          (c) => !previous.allCodes.contains(c) && !own.contains(c),
        ),
      ],
      for (final key in ['preferred', 'limited', 'unavailable'])
        key: stringsOf(previous.raw[key]).where(all.contains).toList(),
    };
    try {
      final data = await run(
        () => api.saveFarmList(FarmFeedList.fromJson(raw)),
      );
      if (data == null) return false;
      library = data;
      _emit();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> calculate() async {
    if (usableCodes.isEmpty || excluded.length > 40) {
      failure = const RationFailure(
        'ব্যবহারযোগ্য খাবার বাছাই করুন অথবা বাদ দেওয়া খাবারের সংখ্যা কমান।',
        'Choose usable feeds or reduce the number of excluded feeds.',
        RationRecovery.validation,
      );
      _emit();
      return false;
    }
    if (animalId == null) return false;
    try {
      final data = await run(() => api.calculate(request));
      if (data == null) return false;
      result = data;
      _emit();
      return true;
    } catch (_) {
      return false;
    }
  }

  Future<bool> addAndCalculate(List<String> codes) async {
    try {
      final data = await run(() => api.addFeeds(codes));
      if (data == null) return false;
      library = data;
      selected
        ..clear()
        ..addAll(data.allCodes);
      excluded.removeWhere((c) => data.allCodes.contains(c));
      return await calculate();
    } catch (_) {
      return false;
    }
  }

  Future<void> save(
    RationTier tier, {
    Json? emergency,
    bool draft = false,
  }) async {
    final response = await run(
      () => api.save(request, tier, emergency: emergency, draft: draft),
    );
    if (response == null) throw StateError('Session changed');
  }
}

/// Purpose codes the server accepts, with the short label used on cards.
const rationPurposes = [
  'FATTENING',
  'DAIRY',
  'DRY_PREGNANT',
  'DRY_OPEN',
  'GROWING',
];
