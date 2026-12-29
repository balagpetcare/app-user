import 'json.dart';

class DewormSetup {
  const DewormSetup(this.subjectKind, this.subjectId, this.historyDeclaration);
  final String subjectKind;
  final String subjectId;
  final String? historyDeclaration;

  factory DewormSetup.fromJson(DewormJson j) => DewormSetup(
    j['subjectKind'] as String,
    j['subjectId'] as String,
    j['historyDeclaration'] as String?,
  );
  DewormJson toJson() => {
    'subjectKind': subjectKind,
    'subjectId': subjectId,
    'historyDeclaration': historyDeclaration,
  };
}

class DewormWeight {
  const DewormWeight(this.kg, this.measuredOnKey);
  final num kg;
  final String measuredOnKey;
  factory DewormWeight.fromJson(DewormJson j) =>
      DewormWeight(j['kg'] as num, j['measuredOnKey'] as String);
  DewormJson toJson() => {'kg': kg, 'measuredOnKey': measuredOnKey};
}

class DewormPlanItem {
  const DewormPlanItem({
    required this.id,
    required this.targetCode,
    required this.targetNameBn,
    required this.treatmentNo,
    required this.plannedOnKey,
    required this.windowEndKey,
    required this.state,
    required this.instructionsBn,
    required this.vetNoteBn,
    required this.needsWeight,
    required this.labelChecksBn,
  });
  final String id, targetCode, targetNameBn, plannedOnKey, state;
  final int? treatmentNo;
  final String? windowEndKey, instructionsBn, vetNoteBn;
  final bool needsWeight;
  final List<String> labelChecksBn;
  factory DewormPlanItem.fromJson(DewormJson j) => DewormPlanItem(
    id: j['id'] as String,
    targetCode: j['targetCode'] as String,
    targetNameBn: j['targetNameBn'] as String,
    treatmentNo: j['treatmentNo'] as int?,
    plannedOnKey: j['plannedOnKey'] as String,
    windowEndKey: j['windowEndKey'] as String?,
    state: j['state'] as String,
    instructionsBn: j['instructionsBn'] as String?,
    vetNoteBn: j['vetNoteBn'] as String?,
    needsWeight: j['needsWeight'] as bool,
    labelChecksBn: (j['labelChecksBn'] as List).cast<String>(),
  );
  DewormJson toJson() => {
    'id': id,
    'targetCode': targetCode,
    'targetNameBn': targetNameBn,
    'treatmentNo': treatmentNo,
    'plannedOnKey': plannedOnKey,
    'windowEndKey': windowEndKey,
    'state': state,
    'instructionsBn': instructionsBn,
    'vetNoteBn': vetNoteBn,
    'needsWeight': needsWeight,
    'labelChecksBn': labelChecksBn,
  };
}

class DewormPlan {
  const DewormPlan({
    required this.available,
    required this.vetApproved,
    required this.reviewPending,
    required this.needsHistoryAnswer,
    required this.needsGroupSelection,
    required this.needsLactationAnswer,
    required this.authorizedAt,
    required this.vetNoteBn,
    required this.weight,
    required this.items,
  });
  final bool available,
      vetApproved,
      reviewPending,
      needsHistoryAnswer,
      needsGroupSelection,
      needsLactationAnswer;
  final String? authorizedAt, vetNoteBn;
  final DewormWeight? weight;
  final List<DewormPlanItem> items;
  factory DewormPlan.fromJson(DewormJson j) => DewormPlan(
    available: j['available'] as bool,
    vetApproved: j['vetApproved'] as bool,
    reviewPending: j['reviewPending'] as bool,
    needsHistoryAnswer: j['needsHistoryAnswer'] as bool,
    needsGroupSelection: j['needsGroupSelection'] as bool,
    needsLactationAnswer: j['needsLactationAnswer'] as bool,
    authorizedAt: j['authorizedAt'] as String?,
    vetNoteBn: j['vetNoteBn'] as String?,
    weight: j['weight'] == null
        ? null
        : DewormWeight.fromJson(dewormJsonObject(j['weight'])),
    items: dewormJsonList(j['items'], DewormPlanItem.fromJson),
  );
  DewormJson toJson() => {
    'available': available,
    'vetApproved': vetApproved,
    'reviewPending': reviewPending,
    'needsHistoryAnswer': needsHistoryAnswer,
    'needsGroupSelection': needsGroupSelection,
    'needsLactationAnswer': needsLactationAnswer,
    'authorizedAt': authorizedAt,
    'vetNoteBn': vetNoteBn,
    'weight': weight?.toJson(),
    'items': items.map((e) => e.toJson()).toList(),
  };
}
