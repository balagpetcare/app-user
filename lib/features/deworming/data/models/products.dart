import 'json.dart';

class DewormDose {
  const DewormDose._(
    this.ok,
    this.amountBn,
    this.basisBn,
    this.reason,
    this.messageBn,
  );
  final bool ok;
  final String? amountBn, basisBn, reason, messageBn;
  factory DewormDose.fromJson(DewormJson j) {
    final ok = j['ok'] as bool;
    return ok
        ? DewormDose._(
            true,
            j['amountBn'] as String,
            j['basisBn'] as String,
            null,
            null,
          )
        : DewormDose._(
            false,
            null,
            null,
            j['reason'] as String,
            j['messageBn'] as String,
          );
  }
  DewormJson toJson() => ok
      ? {'ok': true, 'amountBn': amountBn, 'basisBn': basisBn}
      : {'ok': false, 'reason': reason, 'messageBn': messageBn};
}

class DewormBrand {
  const DewormBrand({
    required this.id,
    required this.brandNameEn,
    required this.brandNameBn,
    required this.companyNameBn,
    required this.dosageForm,
    required this.strengthText,
    required this.routeBn,
    required this.labelDoseText,
    required this.reproNoteBn,
    required this.dose,
    required this.meatDays,
    required this.milkHours,
    required this.eggDays,
    required this.priceBdt,
    required this.priceAsOfKey,
    required this.packLabel,
    required this.imageUrl,
  });
  final String id, brandNameEn, brandNameBn;
  final String? companyNameBn,
      dosageForm,
      strengthText,
      routeBn,
      labelDoseText,
      reproNoteBn,
      priceAsOfKey,
      packLabel,
      imageUrl;
  final DewormDose? dose;
  // Withdrawal values may be numeric, PROHIBITED, or null.
  final Object? meatDays, milkHours, eggDays;
  final num? priceBdt;
  factory DewormBrand.fromJson(DewormJson j) => DewormBrand(
    id: j['id'] as String,
    brandNameEn: j['brandNameEn'] as String,
    brandNameBn: j['brandNameBn'] as String,
    companyNameBn: j['companyNameBn'] as String?,
    dosageForm: j['dosageForm'] as String?,
    strengthText: j['strengthText'] as String?,
    routeBn: j['routeBn'] as String?,
    labelDoseText: j['labelDoseText'] as String?,
    reproNoteBn: j['reproNoteBn'] as String?,
    dose: j['dose'] == null
        ? null
        : DewormDose.fromJson(dewormJsonObject(j['dose'])),
    meatDays: _withdrawalValue(j['meatDays']),
    milkHours: _withdrawalValue(j['milkHours']),
    eggDays: _withdrawalValue(j['eggDays']),
    priceBdt: j['priceBdt'] as num?,
    priceAsOfKey: j['priceAsOfKey'] as String?,
    packLabel: j['packLabel'] as String?,
    imageUrl: j['imageUrl'] as String?,
  );
  static Object? _withdrawalValue(dynamic value) {
    if (value == null || value is num || value == 'PROHIBITED') {
      return value as Object?;
    }
    throw const FormatException('Invalid withdrawal value.');
  }

  DewormJson toJson() => {
    'id': id,
    'brandNameEn': brandNameEn,
    'brandNameBn': brandNameBn,
    'companyNameBn': companyNameBn,
    'dosageForm': dosageForm,
    'strengthText': strengthText,
    'routeBn': routeBn,
    'labelDoseText': labelDoseText,
    'reproNoteBn': reproNoteBn,
    'dose': dose?.toJson(),
    'meatDays': meatDays,
    'milkHours': milkHours,
    'eggDays': eggDays,
    'priceBdt': priceBdt,
    'priceAsOfKey': priceAsOfKey,
    'packLabel': packLabel,
    'imageUrl': imageUrl,
  };
}

class DewormProducts {
  const DewormProducts(this.weightKg, this.brands, this.reason);
  final num? weightKg;
  final List<DewormBrand> brands;
  final String? reason;
  factory DewormProducts.fromJson(DewormJson j) => DewormProducts(
    j['weightKg'] as num?,
    dewormJsonList(j['brands'], DewormBrand.fromJson),
    j['reason'] as String?,
  );
  DewormJson toJson() => {
    'weightKg': weightKg,
    'brands': brands.map((e) => e.toJson()).toList(),
    'reason': reason,
  };
}
