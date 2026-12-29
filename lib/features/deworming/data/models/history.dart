import 'json.dart';

class DewormEvent {
  const DewormEvent({
    required this.id,
    required this.targetCode,
    required this.targetNameBn,
    required this.administeredOnKey,
    required this.weightKg,
    required this.doseText,
    required this.productId,
    required this.batchNo,
    required this.coveredCount,
    required this.source,
    required this.verification,
    required this.notes,
    required this.datePrecision,
    required this.ownerTypedName,
    required this.reportedTimesLastYear,
  });
  final String id,
      targetCode,
      targetNameBn,
      administeredOnKey,
      source,
      verification,
      datePrecision;
  final num? weightKg;
  final String? doseText, productId, batchNo, notes, ownerTypedName;
  final int? coveredCount, reportedTimesLastYear;
  factory DewormEvent.fromJson(DewormJson j) => DewormEvent(
    id: j['id'] as String,
    targetCode: j['targetCode'] as String,
    targetNameBn: j['targetNameBn'] as String,
    administeredOnKey: j['administeredOnKey'] as String,
    weightKg: j['weightKg'] as num?,
    doseText: j['doseText'] as String?,
    productId: j['productId'] as String?,
    batchNo: j['batchNo'] as String?,
    coveredCount: j['coveredCount'] as int?,
    source: j['source'] as String,
    verification: j['verification'] as String,
    notes: j['notes'] as String?,
    datePrecision: j['datePrecision'] as String,
    ownerTypedName: j['ownerTypedName'] as String?,
    reportedTimesLastYear: j['reportedTimesLastYear'] as int?,
  );
  DewormJson toJson() => {
    'id': id,
    'targetCode': targetCode,
    'targetNameBn': targetNameBn,
    'administeredOnKey': administeredOnKey,
    'weightKg': weightKg,
    'doseText': doseText,
    'productId': productId,
    'batchNo': batchNo,
    'coveredCount': coveredCount,
    'source': source,
    'verification': verification,
    'notes': notes,
    'datePrecision': datePrecision,
    'ownerTypedName': ownerTypedName,
    'reportedTimesLastYear': reportedTimesLastYear,
  };
}

class DewormEvents {
  const DewormEvents(this.events);
  final List<DewormEvent> events;
  factory DewormEvents.fromJson(DewormJson j) =>
      DewormEvents(dewormJsonList(j['events'], DewormEvent.fromJson));
  DewormJson toJson() => {'events': events.map((e) => e.toJson()).toList()};
}

class DewormTarget {
  const DewormTarget(this.code, this.nameBn, this.nameEn);
  final String code, nameBn, nameEn;
  factory DewormTarget.fromJson(DewormJson j) => DewormTarget(
    j['code'] as String,
    j['nameBn'] as String,
    j['nameEn'] as String,
  );
  DewormJson toJson() => {'code': code, 'nameBn': nameBn, 'nameEn': nameEn};
}

class DewormHistory {
  const DewormHistory(this.targets, this.events, this.declaration);
  final List<DewormTarget> targets;
  final List<DewormEvent> events;
  final String? declaration;
  factory DewormHistory.fromJson(DewormJson j) => DewormHistory(
    dewormJsonList(j['targets'], DewormTarget.fromJson),
    dewormJsonList(j['events'], DewormEvent.fromJson),
    j['declaration'] as String?,
  );
  DewormJson toJson() => {
    'targets': targets.map((e) => e.toJson()).toList(),
    'events': events.map((e) => e.toJson()).toList(),
    'declaration': declaration,
  };
}
