import 'json.dart';

class DewormDoseCard {
  const DewormDoseCard(
    this.nameEn,
    this.companyBn,
    this.amountBn,
    this.weightKg,
    this.routeBn,
  );
  final String nameEn;
  final String? companyBn, amountBn, routeBn;
  final num? weightKg;
  factory DewormDoseCard.fromJson(DewormJson j) => DewormDoseCard(
    j['nameEn'] as String,
    j['companyBn'] as String?,
    j['amountBn'] as String?,
    j['weightKg'] as num?,
    j['routeBn'] as String?,
  );
  DewormJson toJson() => {
    'nameEn': nameEn,
    'companyBn': companyBn,
    'amountBn': amountBn,
    'weightKg': weightKg,
    'routeBn': routeBn,
  };
}

class DewormCareTask {
  const DewormCareTask({
    required this.id,
    required this.titleBn,
    required this.detailBn,
    required this.noteBn,
    required this.dueKey,
    required this.windowEndKey,
    required this.state,
    required this.approved,
    required this.action,
    required this.productHintBn,
    required this.doseCard,
  });
  final String id, titleBn, dueKey, state, action;
  final String? detailBn, windowEndKey, productHintBn;
  final List<String> noteBn;
  final bool approved;
  final DewormDoseCard? doseCard;
  factory DewormCareTask.fromJson(DewormJson j) {
    if (j['kind'] != 'DEWORM') {
      throw const FormatException('Expected deworm task.');
    }
    return DewormCareTask(
      id: j['id'] as String,
      titleBn: j['titleBn'] as String,
      detailBn: j['detailBn'] as String?,
      noteBn: (j['noteBn'] as List).cast<String>(),
      dueKey: j['dueKey'] as String,
      windowEndKey: j['windowEndKey'] as String?,
      state: j['state'] as String,
      approved: j['approved'] as bool,
      action: j['action'] as String,
      productHintBn: j['productHintBn'] as String?,
      doseCard: j['doseCard'] == null
          ? null
          : DewormDoseCard.fromJson(dewormJsonObject(j['doseCard'])),
    );
  }
  DewormJson toJson() => {
    'id': id,
    'kind': 'DEWORM',
    'titleBn': titleBn,
    'detailBn': detailBn,
    'noteBn': noteBn,
    'dueKey': dueKey,
    'windowEndKey': windowEndKey,
    'state': state,
    'approved': approved,
    'action': action,
    'productHintBn': productHintBn,
    'doseCard': doseCard?.toJson(),
  };
}

class DewormCareBucket {
  const DewormCareBucket(this.key, this.tasks);
  final String key;
  final List<DewormCareTask> tasks;
  factory DewormCareBucket.fromJson(DewormJson j) => DewormCareBucket(
    j['key'] as String,
    (j['tasks'] as List)
        .map(dewormJsonObject)
        .where((t) => t['kind'] == 'DEWORM')
        .map(DewormCareTask.fromJson)
        .toList(),
  );
  DewormJson toJson() => {
    'key': key,
    'tasks': tasks.map((e) => e.toJson()).toList(),
  };
}

class DewormCare {
  const DewormCare(
    this.animalId,
    this.todayKey,
    this.setup,
    this.buckets,
    this.counts,
    this.checkin,
    this.heldForUnwell,
    this.heldForNoReport,
    this.newAnimalNotice,
  );
  final String animalId, todayKey;
  final List<DewormJson> setup;
  final List<DewormCareBucket> buckets;
  final Map<String, dynamic> counts;
  final DewormJson? checkin, newAnimalNotice;
  final int heldForUnwell, heldForNoReport;
  Iterable<DewormCareTask> get tasks => buckets.expand((b) => b.tasks);
  factory DewormCare.fromJson(DewormJson j) => DewormCare(
    j['animalId'] as String,
    j['todayKey'] as String,
    (j['setup'] as List).map(dewormJsonObject).toList(),
    dewormJsonList(j['buckets'], DewormCareBucket.fromJson),
    dewormJsonObject(j['counts']),
    j['checkin'] == null ? null : dewormJsonObject(j['checkin']),
    j['heldForUnwell'] as int,
    j['heldForNoReport'] as int,
    j['newAnimalNotice'] == null
        ? null
        : dewormJsonObject(j['newAnimalNotice']),
  );
  DewormJson toJson() => {
    'animalId': animalId,
    'todayKey': todayKey,
    'setup': setup,
    'buckets': buckets.map((e) => e.toJson()).toList(),
    'counts': counts,
    'checkin': checkin,
    'heldForUnwell': heldForUnwell,
    'heldForNoReport': heldForNoReport,
    'newAnimalNotice': newAnimalNotice,
  };
}

class DewormCompletion {
  const DewormCompletion(this.taskId, this.completed);
  final String taskId;
  final bool completed;
  factory DewormCompletion.fromJson(DewormJson j) =>
      DewormCompletion(j['taskId'] as String, j['completed'] as bool);
  DewormJson toJson() => {'taskId': taskId, 'completed': completed};
}
