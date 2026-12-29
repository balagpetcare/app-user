import 'json.dart';

enum DewormDeclaration { noneGiven, someGiven, unknown }

enum DewormSubjectKind { animals, flocks }

extension DewormDeclarationWire on DewormDeclaration {
  String get wire => switch (this) {
    DewormDeclaration.noneGiven => 'NONE_GIVEN',
    DewormDeclaration.someGiven => 'SOME_GIVEN',
    DewormDeclaration.unknown => 'UNKNOWN',
  };
}

class DewormEventInput {
  const DewormEventInput({
    required this.targetCode,
    required this.administeredOnKey,
    this.weightKg,
    this.doseText,
    this.productId,
    this.batchNo,
    this.administeredByName,
    this.coveredCount,
    this.notes,
    this.datePrecision,
    this.ownerTypedName,
    this.reportedTimesLastYear,
  });
  final String targetCode, administeredOnKey;
  final num? weightKg;
  final String? doseText,
      productId,
      batchNo,
      administeredByName,
      notes,
      datePrecision,
      ownerTypedName;
  final int? coveredCount, reportedTimesLastYear;
  factory DewormEventInput.fromJson(DewormJson j) => DewormEventInput(
    targetCode: j['targetCode'] as String,
    administeredOnKey: j['administeredOnKey'] as String,
    weightKg: j['weightKg'] as num?,
    doseText: j['doseText'] as String?,
    productId: j['productId'] as String?,
    batchNo: j['batchNo'] as String?,
    administeredByName: j['administeredByName'] as String?,
    coveredCount: j['coveredCount'] as int?,
    notes: j['notes'] as String?,
    datePrecision: j['datePrecision'] as String?,
    ownerTypedName: j['ownerTypedName'] as String?,
    reportedTimesLastYear: j['reportedTimesLastYear'] as int?,
  );
  DewormJson toJson() => {
    'targetCode': targetCode,
    'administeredOnKey': administeredOnKey,
    if (weightKg != null) 'weightKg': weightKg,
    if (doseText != null) 'doseText': doseText,
    if (productId != null) 'productId': productId,
    if (batchNo != null) 'batchNo': batchNo,
    if (administeredByName != null) 'administeredByName': administeredByName,
    if (coveredCount != null) 'coveredCount': coveredCount,
    if (notes != null) 'notes': notes,
    if (datePrecision != null) 'datePrecision': datePrecision,
    if (ownerTypedName != null) 'ownerTypedName': ownerTypedName,
    if (reportedTimesLastYear != null)
      'reportedTimesLastYear': reportedTimesLastYear,
  };
}

class DewormHistoryInput {
  const DewormHistoryInput({
    this.targetCode,
    this.when,
    this.dateKey,
    this.typedName,
    this.timesLastYear,
  });
  final String? targetCode, when, dateKey, typedName;
  final int? timesLastYear;
  factory DewormHistoryInput.fromJson(DewormJson j) => DewormHistoryInput(
    targetCode: j['targetCode'] as String?,
    when: j['when'] as String?,
    dateKey: j['dateKey'] as String?,
    typedName: j['typedName'] as String?,
    timesLastYear: j['timesLastYear'] as int?,
  );
  DewormJson toJson() => {
    if (targetCode != null) 'targetCode': targetCode,
    if (when != null) 'when': when,
    if (dateKey != null) 'dateKey': dateKey,
    if (typedName != null) 'typedName': typedName,
    if (timesLastYear != null) 'timesLastYear': timesLastYear,
  };
}

class DewormCompletionInput {
  const DewormCompletionInput({
    required this.taskId,
    required this.proofUploadId,
    this.productId,
    this.typedName,
    this.weightKg,
  });
  final String taskId, proofUploadId;
  final String? productId, typedName;
  final num? weightKg;
  factory DewormCompletionInput.fromJson(DewormJson j) => DewormCompletionInput(
    taskId: j['taskId'] as String,
    proofUploadId: j['proofUploadId'] as String,
    productId: j['productId'] as String?,
    typedName: j['typedName'] as String?,
    weightKg: j['weightKg'] as num?,
  );
  DewormJson toJson() => {
    'taskId': taskId,
    'proofUploadId': proofUploadId,
    if (productId != null) 'productId': productId,
    if (typedName != null) 'typedName': typedName,
    if (weightKg != null) 'weightKg': weightKg,
  };
}
