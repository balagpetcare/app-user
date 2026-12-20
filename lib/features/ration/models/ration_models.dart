typedef Json = Map<String, dynamic>;

Json objectOf(dynamic value) =>
    value is Map ? Map<String, dynamic>.from(value) : {};
List<Json> objectsOf(dynamic value) => value is List
    ? value.whereType<Map>().map((v) => Map<String, dynamic>.from(v)).toList()
    : [];
List<String> stringsOf(dynamic value) =>
    value is List ? value.whereType<String>().toList() : [];
double? numberOf(dynamic value) =>
    value is num && value.isFinite ? value.toDouble() : null;
String? textOf(dynamic value) => value is String ? value : null;

enum RationTier { economy, balanced, high }

extension RationTierWire on RationTier {
  String get wire => name.toUpperCase();
  static RationTier? parse(dynamic value) {
    for (final tier in RationTier.values) {
      if (tier.wire == value) return tier;
    }
    return null;
  }
}

class RationAnimalInput {
  const RationAnimalInput({
    required this.purpose,
    required this.breedGroup,
    this.milkKgPerDay,
    this.milkFatPercent,
    this.ageMonths,
    this.gestationDay,
    this.targetAdgKg,
  });
  final String purpose, breedGroup;
  final double? milkKgPerDay,
      milkFatPercent,
      ageMonths,
      gestationDay,
      targetAdgKg;
  Json toJson() => {
    'purpose': purpose,
    'breedGroup': breedGroup,
    'milkKgPerDay': ?milkKgPerDay,
    'milkFatPercent': ?milkFatPercent,
    'ageMonths': ?ageMonths,
    'gestationDay': ?gestationDay,
    'targetAdgKg': ?targetAdgKg,
  };
}

class RationRequest {
  const RationRequest(
    this.livestockId,
    this.animal, {
    this.ingredientCodes = const [],
    this.excludedCodes = const [],
  });
  final String livestockId;
  final RationAnimalInput animal;
  final List<String> ingredientCodes;
  final List<String> excludedCodes;
  Json toJson({RationTier? tier, Json? emergency}) => {
    'livestockId': livestockId,
    'animal': animal.toJson(),
    'ingredientCodes': ingredientCodes,
    if (excludedCodes.isNotEmpty) 'excludedCodes': excludedCodes,
    'tier': ?tier?.wire,
    'emergency': ?emergency,
  };
}

class FeedIngredient {
  FeedIngredient.fromJson(Json j)
    : code = textOf(j['code']) ?? '',
      nameBn = textOf(j['nameBn']),
      nameEn = textOf(j['nameEn']),
      group = textOf(j['group']),
      price = numberOf(j['mainPriceBdtPerKg']);
  final String code;
  final String? nameBn, nameEn, group;
  final double? price;
  String label(bool bn) => (bn ? nameBn ?? nameEn : nameEn ?? nameBn) ?? code;
}

class FarmFeedList {
  FarmFeedList.fromJson(this.raw)
    : codes = stringsOf(raw['codes']),
      custom = objectsOf(raw['custom']);
  final Json raw;
  final List<String> codes;
  final List<Json> custom;
  List<String> get allCodes => [
    ...codes,
    ...custom.map((v) => textOf(v['code'])).whereType<String>(),
  ];
  List<String> get unavailable => stringsOf(raw['unavailable']);
  double? price(String code) => numberOf(objectOf(raw['prices'])[code]);
  Json toJson() => {
    for (final key in [
      'codes',
      'custom',
      'prices',
      'own',
      'buy',
      'preferred',
      'limited',
      'unavailable',
    ])
      if (raw.containsKey(key)) key: raw[key],
  };
}

class RationLine {
  RationLine.fromJson(Json j)
    : code = textOf(j['code']) ?? '',
      nameBn = textOf(j['nameBn']),
      nameEn = textOf(j['nameEn']),
      klass = textOf(j['klass']),
      asFedKg = numberOf(j['asFedKg']),
      percentDm = numberOf(j['percentDm']);
  final String code;
  final String? nameBn, nameEn, klass;
  final double? asFedKg, percentDm;
  String label(bool bn) => (bn ? nameBn ?? nameEn : nameEn ?? nameBn) ?? code;
}

class RationOption {
  RationOption.fromJson(Json j)
    : tier = RationTierWire.parse(j['tier']),
      qualified =
          j['qualified'] == true && objectOf(j['safety'])['blocked'] != true,
      result = objectOf(j['result']),
      safety = objectOf(j['safety']),
      pros = stringsOf(j['pros']),
      cons = stringsOf(j['cons']);
  final RationTier? tier;
  final bool qualified;
  final Json result, safety;
  final List<String> pros, cons;
  List<RationLine> get lines =>
      objectsOf(result['lines']).map(RationLine.fromJson).toList();
  double? get dailyCost => numberOf(objectOf(result['totals'])['costTk']);
  double? get roughage => numberOf(safety['roughagePercentDm']);
  double? get concentrate => numberOf(safety['concentratePercentDm']);
}

class RationAdvice {
  RationAdvice.fromJson(Json j)
    : kind = textOf(j['kind']),
      messageBn = textOf(j['messageBn']),
      maxMilk = numberOf(j['maxMilkKgPerDay']),
      feeds = objectsOf(j['addFeeds']);
  final String? kind, messageBn;
  final double? maxMilk;
  final List<Json> feeds;
}

class RationResult {
  RationResult.fromJson(Json j)
    : raw = j,
      options = objectsOf(objectOf(j['rations'])['rations'])
          .map(RationOption.fromJson)
          .where((o) => o.qualified && o.tier != null)
          .toList(),
      advice = j['advice'] is Map
          ? RationAdvice.fromJson(objectOf(j['advice']))
          : null;
  final Json raw;
  final List<RationOption> options;
  final RationAdvice? advice;
  Json? nutrition(RationTier tier) {
    final value = objectOf(raw['nutrition'])[tier.wire];
    return value is Map ? objectOf(value) : null;
  }

  List<Json> get fixedProducts =>
      objectsOf(objectOf(raw['pdProducts'])['fixed']);
  List<Json> get productWarnings =>
      objectsOf(objectOf(raw['pdProducts'])['warnings']);
}

class ActiveRation {
  ActiveRation.fromJson(Json j)
    : plan = j['plan'] is Map ? objectOf(j['plan']) : null,
      review = objectOf(j['review']),
      lock = objectOf(j['lock']),
      changeover = j['changeover'] == true,
      lockReasons = objectOf(j['lockReasons']);
  final Json? plan;
  final Json review, lock;
  final bool changeover;
  final Json lockReasons;
}
