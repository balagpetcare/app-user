part of '../../main.dart';

/// Defensive JSON reader. Every value that the server may omit comes back as
/// an empty string instead of throwing, so a partial payload still renders.
class FarmJson {
  const FarmJson._();

  static Map<String, dynamic> map(Object? value) =>
      value is Map ? Map<String, dynamic>.from(value) : <String, dynamic>{};

  static List<Map<String, dynamic>> rows(Object? value, [String? key]) {
    final source = key == null ? value : map(value)[key];
    if (source is! List) return const [];
    return source.whereType<Map>().map(Map<String, dynamic>.from).toList();
  }

  static String text(Object? value, [String fallback = '']) {
    final s = value?.toString().trim() ?? '';
    return s.isEmpty || s == 'null' ? fallback : s;
  }

  static String? optional(Object? value) => switch (text(value)) {
    '' => null,
    final s => s,
  };

  static double? number(Object? value) => switch (value) {
    num n => n.toDouble(),
    String s => double.tryParse(s),
    _ => null,
  };

  static int? integer(Object? value) => number(value)?.round();

  static bool flag(Object? value) =>
      value == true || value == 'true' || value == 1;

  static List<double> numbers(Object? value) =>
      value is List ? value.map(number).whereType<double>().toList() : const [];
}

/// Read-only gateway the farm screens talk to. Implemented by
/// [LiveFarmDataSource] (real API) and by the debug fixtures.
abstract class FarmDataSource {
  /// `GET /site` — the account's single farm with its sections.
  Future<Map<String, dynamic>> site();

  /// `GET /farm-ops/my-farms` — farms the signed-in account can open.
  Future<Map<String, dynamic>> myFarms();

  /// `GET /farm-ops/farms/:id/<part>` for a named part.
  Future<Map<String, dynamic>> farm(String farmId, String part);

  /// `POST /farm-ops/farms/:id/<path>`.
  Future<Map<String, dynamic>> post(
    String farmId,
    String path, [
    Map<String, dynamic>? body,
  ]);

  /// `PATCH`/`PUT`/`DELETE` on a farm part.
  Future<Map<String, dynamic>> write(
    String method,
    String farmId,
    String path, [
    Map<String, dynamic>? body,
  ]);

  /// `/animals/:id/<part>`.
  Future<Map<String, dynamic>> animal(String animalId, String part);

  /// Any other allow-listed mobile route, e.g. `/deworming/animals/:id/plan`.
  Future<Map<String, dynamic>> route(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]);
}

/// The feed catalogue, kept on the phone. `/feed/ingredients` only changes when
/// an admin edits it, so every successful load is written here and read back
/// before the network is tried: the checker keeps working with no connection,
/// and nothing about it is stored on the server.
class FarmFeedCache {
  const FarmFeedCache._();
  static const _key = 'farm.feed-catalogue.v2';

  static Future<List<Map<String, dynamic>>> read() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_key);
    if (raw == null || raw.isEmpty) return const [];
    try {
      return FarmJson.rows(jsonDecode(raw), 'items');
    } catch (_) {
      return const [];
    }
  }

  static Future<void> write(List<Map<String, dynamic>> items) async {
    if (items.isEmpty) return;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _key,
      jsonEncode({
        'at': DateTime.now().toUtc().toIso8601String(),
        'items': items,
      }),
    );
  }
}

extension FarmFeedCatalogue on FarmDataSource {
  /// `/feed/ingredients` — the copy on the phone answers first, the network
  /// replaces it when it does. Throws only when there is no copy at all, so the
  /// screen can still say plainly that nothing could be loaded.
  Future<(List<Map<String, dynamic>>, bool)> feedCatalogue() async {
    final cached = await FarmFeedCache.read();
    try {
      final items = FarmJson.rows(
        await route('GET', '/feed/ingredients'),
        'items',
      );
      if (items.isEmpty)
        throw StateError('The feed catalogue came back empty.');
      await FarmFeedCache.write(items);
      return (items, false);
    } catch (_) {
      if (cached.isEmpty) rethrow;
      return (cached, true);
    }
  }
}

class LiveFarmDataSource implements FarmDataSource {
  LiveFarmDataSource(this.api);
  final AuthApi api;

  @override
  Future<Map<String, dynamic>> site() =>
      api.planningRequest('GET', '/site').then(FarmJson.map);

  @override
  Future<Map<String, dynamic>> myFarms() =>
      api.planningRequest('GET', '/farm-ops/my-farms').then(FarmJson.map);

  @override
  Future<Map<String, dynamic>> farm(String farmId, String part) => api
      .planningRequest('GET', '/farm-ops/farms/${_id(farmId)}/$part')
      .then(FarmJson.map);

  @override
  Future<Map<String, dynamic>> post(
    String farmId,
    String path, [
    Map<String, dynamic>? body,
  ]) => api
      .planningRequest(
        'POST',
        '/farm-ops/farms/${_id(farmId)}/$path',
        body: body,
      )
      .then(FarmJson.map);

  @override
  Future<Map<String, dynamic>> write(
    String method,
    String farmId,
    String path, [
    Map<String, dynamic>? body,
  ]) => api
      .planningRequest(
        method,
        '/farm-ops/farms/${_id(farmId)}/$path',
        body: body,
      )
      .then(FarmJson.map);

  @override
  Future<Map<String, dynamic>> animal(String animalId, String part) => api
      .planningRequest('GET', '/animals/${_id(animalId)}/$part')
      .then(FarmJson.map);

  @override
  Future<Map<String, dynamic>> route(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) => api.planningRequest(method, path, body: body).then(FarmJson.map);

  static String _id(String value) {
    if (value.trim().isEmpty) {
      // A blank farm/animal id would otherwise build a malformed path
      // (e.g. "/farm-ops/farms//animals") that the route allow-list in
      // AuthApi.planningRequest always rejects with a generic
      // ArgumentError, which then shows the misleading "update the app"
      // message. Fail with a specific error instead so it's diagnosable.
      // ignore: avoid_print
      print('[LiveFarmDataSource] blank id passed to a farm/animal request');
      throw StateError('Missing farm/animal id.');
    }
    return Uri.encodeComponent(value);
  }
}

// ------------------------------------------------------------------- models

class FarmSectionInfo {
  FarmSectionInfo(this.raw);
  final Map<String, dynamic> raw;

  String get id => FarmJson.text(raw['id'] ?? raw['farmId']);
  String get type => FarmJson.text(raw['type'] ?? raw['farmType'], 'OTHER');
  String get subtype => FarmJson.text(raw['subType'] ?? raw['subtype']);
  bool get archived =>
      FarmJson.flag(raw['archived']) ||
      FarmJson.text(raw['status']) == 'ARCHIVED' ||
      raw['active'] == false;
  int get animalCount => FarmJson.integer(raw['animalCount']) ?? 0;
  bool get isCattle => type.contains('CATTLE') || type == 'COW';

  /// `subKind.labelBn/labelEn` is the server's own wording for the sub type;
  /// the section's own `name` is the fallback, then a built label.
  String name(AppLanguage language) {
    final bn = language != AppLanguage.english;
    final sub = FarmJson.map(raw['subKind']);
    final kind = FarmJson.map(raw['kind']);
    final serverLabel = FarmJson.text(
      bn
          ? (sub['labelBn'] ?? kind['labelBn'])
          : (sub['labelEn'] ?? kind['labelEn']),
    );
    if (serverLabel.isNotEmpty && subtype.isNotEmpty) return serverLabel;
    final own = FarmJson.text(raw[bn ? 'nameBn' : 'nameEn'] ?? raw['name']);
    if (own.isNotEmpty) return own;
    return _sectionLabel(type, subtype, language);
  }
}

String _sectionLabel(String type, String subtype, AppLanguage language) {
  final bn = language != AppLanguage.english;
  final base = switch (type) {
    'CATTLE' || 'COW' => bn ? 'গরু' : 'Cattle',
    'GOAT' || 'SHEEP' => bn ? 'ছাগল / ভেড়া' : 'Goat / sheep',
    'POULTRY' || 'CHICKEN' => bn ? 'মুরগি' : 'Poultry',
    'DUCK' => bn ? 'হাঁস' : 'Duck',
    _ => type,
  };
  final kind = switch (subtype) {
    'DAIRY' => bn ? 'ডেইরি' : 'Dairy',
    'FATTENING' => bn ? 'মোটাতাজা' : 'Fattening',
    'LAYER' => bn ? 'লেয়ার' : 'Layer',
    'BROILER' => bn ? 'ব্রয়লার' : 'Broiler',
    'BREEDING' => bn ? 'প্রজনন' : 'Breeding',
    _ => '',
  };
  return kind.isEmpty ? base : '$base — $kind';
}

class FarmSite {
  FarmSite(this.raw, {String? role})
    : _role = role ?? FarmJson.text(raw['role']);

  /// Builds the account view from `GET /site` — `{site, sections}`, where `site`
  /// is null until the first section exists — plus the role resolved from
  /// `GET /farm-ops/my-farms` (owners get `OWNER` because `/site` only ever
  /// holds the owner's own farm).
  factory FarmSite.account(
    Map<String, dynamic> payload, {
    required String role,
    Map<String, dynamic> overview = const {},
  }) {
    final site = FarmJson.map(payload['site']);
    final sections = payload['sections'];
    // A section can exist before the site row's own name is saved, so the
    // sections decide whether this account has a farm at all.
    final firstSection = FarmJson.rows(sections).isEmpty
        ? const <String, dynamic>{}
        : FarmJson.rows(sections).first;
    // `/site` carries no totals and no member count; `GET /site/overview`
    // sums them, and the app never adds figures itself.
    final totals = FarmJson.map(overview['totals']);
    return FarmSite({
      ...site,
      if (site['id'] == null && firstSection['id'] != null)
        'id': firstSection['id'],
      if (FarmJson.text(site['name']).isEmpty &&
          FarmJson.text(overview['farmName']).isNotEmpty)
        'name': overview['farmName'],
      'sections': sections,
      'role': role,
      'animalCount': totals['animals'],
      'memberCount': totals['members'],
    }, role: role);
  }

  final Map<String, dynamic> raw;
  final String _role;

  String get id => FarmJson.text(raw['id'] ?? raw['siteId'] ?? raw['farmId']);
  String get name => FarmJson.text(raw['name']);
  String get role => _role.isEmpty ? 'WORKER' : _role.toUpperCase();
  String? get address => FarmJson.optional(
    raw['addressText'] ??
        raw['locationLabel'] ??
        (raw['address'] is Map
            ? FarmJson.map(raw['address'])['villageName']
            : raw['address']),
  );
  List<FarmSectionInfo> get sections =>
      FarmJson.rows(raw, 'sections').map(FarmSectionInfo.new).toList();
  List<FarmSectionInfo> get activeSections =>
      sections.where((s) => !s.archived).toList();
  int? get animalCount => FarmJson.integer(raw['animalCount']);
  int? get staffCount =>
      FarmJson.integer(raw['memberCount'] ?? raw['staffCount']);

  bool get isOwner => role == 'OWNER';
  bool get isManager => role == 'MANAGER' || role == 'SITE_MANAGER';

  /// Finance is owner- and manager-led; the server enforces the same split
  /// (`VIEW_COSTS` in `farm-ops.rules.ts`), so a worker never sees money.
  bool get financeVisible => isOwner || isManager;
  bool get canApprove => isOwner;
}

/// One line in an alert list, task list, activity feed or quick action row.
class FarmItem {
  FarmItem(this.raw);
  final Map<String, dynamic> raw;

  String get id => FarmJson.text(raw['id'] ?? raw['code']);
  String get title => FarmJson.text(
    raw['title'] ?? raw['name'] ?? raw['label'] ?? raw['textBn'],
  );
  String? get subtitle => FarmJson.optional(
    raw['subtitle'] ?? raw['detail'] ?? raw['body'] ?? raw['description'],
  );

  /// `target` is a route key (`tasks`, `close`, `payroll`), not a label, so it
  /// never becomes button text.
  String? get action => FarmJson.optional(raw['actionLabel'] ?? raw['action']);
  String? get value =>
      FarmJson.optional(raw['valueText'] ?? raw['value'] ?? raw['amountText']);
  String? get chip => FarmJson.optional(raw['chip'] ?? raw['statusLabel']);

  /// Server alerts carry `severity: 'HIGH' | 'INFO'`; `textBn` is already
  /// Bengali, so an English UI still shows the server's wording.
  String get tone => FarmJson.text(
    raw['tone'] ??
        raw['status'] ??
        switch (FarmJson.text(raw['severity'])) {
          'HIGH' => 'error',
          'INFO' => 'info',
          _ => '',
        },
    'neutral',
  );
  String? get icon =>
      FarmJson.optional(raw['icon'] ?? _iconForTarget(raw['target']));

  static String? _iconForTarget(Object? target) =>
      switch (FarmJson.text(target)) {
        'tasks' => 'task',
        'approvals' => 'approval',
        'daily' => 'milk',
        'close' => 'money',
        'payroll' => 'money',
        _ => null,
      };
  String? get avatar => FarmJson.optional(raw['initial'] ?? raw['who']);
  bool get urgent => FarmJson.flag(raw['urgent']) || tone == 'error';
}

class FarmAnimalRow {
  FarmAnimalRow(this.raw);
  final Map<String, dynamic> raw;

  String get id =>
      FarmJson.text(raw['id'] ?? raw['animalId'] ?? raw['livestockId']);
  String get name =>
      FarmJson.text(raw['name'] ?? raw['tagNumber'] ?? raw['tag']);
  String? get tag => FarmJson.optional(raw['tagNumber'] ?? raw['tag']);
  String get stage => FarmJson.text(raw['stage'] ?? raw['stageLabel']);
  String get stageLabelEn => FarmJson.text(raw['stageLabelEn']);
  String? get chip =>
      FarmJson.optional(raw['badge'] ?? raw['statusLabel'] ?? raw['stage']);
  String? get photoUrl => FarmJson.optional(raw['photoUrl']);
  List<String> get flags =>
      (raw['flags'] is List ? raw['flags'] as List : const [])
          .map((v) => v.toString())
          .toList();
  double? get weight => FarmJson.number(raw['weightKg'] ?? raw['weight']);
  String? get weightNote => FarmJson.optional(raw['weightNote']);
  double? get milkToday =>
      FarmJson.number(raw['milkLitresToday'] ?? raw['milkToday']);
  String? get note => FarmJson.optional(
    raw['note'] ?? raw['subtitle'] ?? raw['suggestionReasonBn'],
  );
}

class FarmDoseItem {
  FarmDoseItem(this.raw);
  final Map<String, dynamic> raw;

  String get animalId => FarmJson.text(raw['animalId'] ?? raw['id']);
  String get name => FarmJson.text(raw['name'] ?? raw['animalName']);
  String? get tag => FarmJson.optional(raw['tagNumber'] ?? raw['tag']);
  String get status => FarmJson.text(raw['status'], 'OK');
  String? get statusLabel => FarmJson.optional(raw['statusLabel']);
  bool get included =>
      raw['included'] == null || FarmJson.flag(raw['included']);
  String? get excludedReason => FarmJson.optional(
    raw['excludedReason'] ?? raw['skipReason'] ?? raw['reason'],
  );
  bool get selected => FarmJson.flag(raw['selected']);
}

class FarmCourseStep {
  FarmCourseStep(this.raw);
  final Map<String, dynamic> raw;

  String get label => FarmJson.text(raw['label'] ?? raw['step']);
  String get state => FarmJson.text(raw['state'] ?? raw['status'], 'PENDING');
  String? get date => FarmJson.optional(raw['dateText'] ?? raw['date']);
  bool get done => state == 'DONE' || FarmJson.flag(raw['done']);
  bool get late => state == 'LATE' || FarmJson.flag(raw['late']);
}

/// Common shape for scheduled care rows (deworming doses, vaccine courses).
class FarmCareRow {
  FarmCareRow(this.raw);
  final Map<String, dynamic> raw;

  String get id => FarmJson.text(raw['id']);
  String get title =>
      FarmJson.text(raw['title'] ?? raw['name'] ?? raw['vaccineName']);
  String? get subtitle =>
      FarmJson.optional(raw['subtitle'] ?? raw['courseLabel'] ?? raw['detail']);
  String get state => FarmJson.text(raw['state'] ?? raw['status'], 'OK');
  String? get dueText => FarmJson.optional(raw['dueText'] ?? raw['whenText']);
  String? get approvedBy =>
      FarmJson.optional(raw['approvedBy'] ?? raw['approvalLabel']);
  List<FarmCourseStep> get steps =>
      FarmJson.rows(raw, 'steps').map(FarmCourseStep.new).toList();
}

class FarmProductRow {
  FarmProductRow(this.raw);
  final Map<String, dynamic> raw;

  String get id => FarmJson.text(raw['id'] ?? raw['productId']);
  String get name => FarmJson.text(
    raw['name'] ?? raw['brandNameBn'] ?? raw['brandName'] ?? raw['brandNameEn'],
  );
  String? get company => FarmJson.optional(
    raw['company'] ?? raw['companyNameBn'] ?? raw['manufacturer'],
  );
  String? get pack =>
      FarmJson.optional(raw['packSize'] ?? raw['pack'] ?? raw['packLabel']);
  String? get strength =>
      FarmJson.optional(raw['strength'] ?? raw['strengthText'] ?? raw['form']);
  bool get outOfStock =>
      FarmJson.flag(raw['outOfStock']) || FarmJson.integer(raw['stock']) == 0;
  bool get hasStock => FarmJson.flag(raw['inStock']) || !outOfStock;
  String? get imageUrl => FarmJson.optional(raw['imageUrl']);
}

class FarmChartPoint {
  FarmChartPoint(this.label, this.value);
  final String label;
  final double value;
}

/// Value with the label the server attached to it, so the app never invents a
/// unit or a money format.
class FarmMetric {
  FarmMetric({required this.value, this.note});
  final String value;
  final String? note;

  static FarmMetric of(Object? raw) {
    if (raw is Map) {
      return FarmMetric(
        value: FarmJson.text(raw['valueText'] ?? raw['value'], '—'),
        note: FarmJson.optional(raw['note'] ?? raw['caption']),
      );
    }
    return FarmMetric(value: FarmJson.text(raw, '—'));
  }
}
