// Debug preview and widget tests only. Every value below is sample data, not
// this account's real herd; what is real is the shape. Each map carries exactly
// the keys the live `/farm-ops`, `/feed`, `/deworming`, `/vaccination` and
// `/finance` responses carry, so a screen that reads a key the server never
// sends shows up here as an empty widget instead of being papered over.
import '../features/auth/auth_api.dart' show ApiException;
import '../main.dart';

const _farmId = 'farm-0e14d9ef-6629-4897-98f2-61c68f9ec029';
const _siteId = 'site-48ecb0b3-aedd-4318-b83f-8ed6a4cda231';
const _farmName = 'Bala G Dairy LTD';
const _today = '2026-12-23';
const _month = '2026-12';
const _animalId = 'a1';

/// The five groups `/feed/*` works in, in the order the hub lists them.
const _rationGroups = ['CALF', 'HEIFER', 'GROWING', 'FATTENING', 'DAIRY'];

class FixtureFarmDataSource implements FarmDataSource {
  FixtureFarmDataSource(this.scene);

  /// default | empty | error | owner | manager | worker
  final String scene;

  /// Every call in order, e.g. `POST /farm-ops/farms/<id>/daily`.
  final calls = <String>[];

  /// Request body of every write per call line, so a test can assert the exact
  /// JSON a screen sends — the daily form posts three bodies to one line.
  final bodies = <String, List<Map<String, dynamic>>>{};

  bool get _empty => scene == 'empty';
  bool get _error => scene == 'error';

  String get role => switch (scene) {
    'manager' => 'MANAGER',
    'worker' => 'WORKER',
    _ => 'OWNER',
  };

  Future<Map<String, dynamic>> _fail() async =>
      throw Exception('fixture error');

  Future<Map<String, dynamic>> _return(Map<String, dynamic> data) async {
    final withRole = data.containsKey('role') ? {...data, 'role': role} : data;
    return _empty ? _withoutLists(withRole) : withRole;
  }

  Future<Map<String, dynamic>> _write(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    final line = '$method $path';
    calls.add(line);
    if (body != null) bodies.putIfAbsent(line, () => []).add(body);
    if (_error) return _fail();
    return {'saved': true};
  }

  /// A write: recorded first, then answered. `/feed/section-formula` and
  /// `/feed/analyze` answer with a worked-out result; every other write only
  /// acknowledges.
  Future<Map<String, dynamic>> _writeRoute(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    final line = '$method $path';
    calls.add(line);
    if (body != null) bodies.putIfAbsent(line, () => []).add(body);
    if (_error) return _fail();
    return switch (path.split('?').first) {
      '/feed/section-formula' => _sectionFormulaAnswer(const {}, body: body),
      '/feed/analyze' => _analyzeResult,
      '/feed/quick-check' => _analyzeResult,
      _ => {'saved': true},
    };
  }

  /// The empty scene is the same contract with every list blank: the server
  /// answers, it just has nothing to report.
  static Map<String, dynamic> _withoutLists(Map<String, dynamic> data) => {
    for (final entry in data.entries)
      entry.key: entry.value is List ? <Object>[] : entry.value,
  };

  /// `/site` only ever holds the owner's own farm, so a manager or worker has
  /// no site row and resolves through `/farm-ops/my-farms` instead.
  bool get _memberAccount => !_empty && role != 'OWNER';

  @override
  Future<Map<String, dynamic>> site() async {
    calls.add('GET /site');
    // Account resolution succeeds in every scene, even `error`: what the error
    // scene breaks is the farm's data, not the farm itself.
    if (_empty || _memberAccount) return {'site': null, 'sections': <Object>[]};
    return {
      'site': {
        'id': _siteId,
        'name': _farmName,
        'coverPhotoUrl': null,
        'locationLabel': 'গোপালগঞ্জ সদর, কাজুলিয়া',
        'address': _address,
        'createdAt': '2026-12-12T07:43:53.774Z',
        'updatedAt': '2026-12-12T07:43:53.774Z',
      },
      'sections': [_section],
    };
  }

  @override
  Future<Map<String, dynamic>> myFarms() async {
    calls.add('GET /farm-ops/my-farms');
    if (!_memberAccount) return {'farms': <Object>[]};
    return {
      'farms': [
        {'farmId': _farmId, 'farmName': _farmName, 'role': role},
      ],
    };
  }

  @override
  Future<Map<String, dynamic>> farm(String farmId, String part) async {
    calls.add('GET /farm-ops/farms/$farmId/$part');
    if (_error) return _fail();
    final path = part.split('?').first;
    if (path.startsWith('animals/')) return _return(_profile);
    final data = _parts[path];
    if (data == null) return _empty ? <String, dynamic>{} : {'saved': true};
    return _return(data);
  }

  @override
  Future<Map<String, dynamic>> post(
    String farmId,
    String path, [
    Map<String, dynamic>? body,
  ]) => _write('POST', '/farm-ops/farms/$farmId/$path', body);

  @override
  Future<Map<String, dynamic>> write(
    String method,
    String farmId,
    String path, [
    Map<String, dynamic>? body,
  ]) => _write(method, '/farm-ops/farms/$farmId/$path', body);

  @override
  Future<Map<String, dynamic>> animal(String animalId, String part) async {
    calls.add('GET /animals/$animalId/$part');
    if (_error) return _fail();
    return _return(part == 'profile' ? _profile : <String, dynamic>{});
  }

  @override
  Future<Map<String, dynamic>> route(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    if (method != 'GET') return _writeRoute(method, path, body);
    calls.add('GET $path');
    if (_error) return _fail();
    final key = path.split('?').first;
    if (_empty && key == '/site/overview') return <String, dynamic>{};
    final query =
        Uri.tryParse(path)?.queryParameters ?? const <String, String>{};
    final data = switch (key) {
      '/site/overview' => _overview(role),
      // One route, three answers: the members of a group, the farm's library
      // for it, or the mix that is already saved.
      '/feed/section-formula' => _sectionFormulaAnswer(query),
      '/feed/section-formula/check' => _feedCheck(query['group'] ?? 'DAIRY'),
      final k when k.startsWith('/deworming/animals/') && k.endsWith('/plan') =>
        _dewormPlan,
      final k
          when k.startsWith('/vaccination/animals/') && k.endsWith('/plan') =>
        _vaccinePlan,
      final k
          when k.startsWith('/care-plan/animals/') ||
              k == '/care-plan/new-animal' =>
        _carePlan,
      _ => _routes[key],
    };
    if (data == null) return _empty ? <String, dynamic>{} : {'saved': true};
    return _return(data);
  }

  // ------------------------------------------------------------------- site

  static const _address = {
    'divisionId': 'dhaka',
    'districtId': 'gopalganj',
    'upazilaId': 'gopalganj-sadar',
    'unionId': 'kajulia',
    'villageId': null,
    'villageName': 'কাজুলিয়া',
    'line1': null,
  };

  static const _section = {
    'id': _farmId,
    'name': _farmName,
    'type': 'CATTLE',
    'subType': 'CATTLE_FATTENING',
    'kind': {
      'code': 'CATTLE',
      'labelBn': 'গরুর খামার',
      'labelEn': 'Cattle farm',
      'isFlock': false,
    },
    'subKind': {
      'code': 'CATTLE_FATTENING',
      'labelBn': 'ফ্যাটেনিং',
      'labelEn': 'Fattening',
      'isFlock': false,
    },
    'locationLabel': 'গোপালগঞ্জ সদর, কাজুলিয়া',
    'address': _address,
    'coverPhotoUrl': null,
    'active': true,
    'createdAt': '2026-12-12T07:43:53.774Z',
    'updatedAt': '2026-12-12T07:43:53.774Z',
  };

  static Map<String, dynamic> _overview(String role) => {
    'role': role,
    'farmName': _farmName,
    'sections': [
      {
        'farmId': _farmId,
        'name': _farmName,
        'type': 'CATTLE',
        'subType': 'CATTLE_FATTENING',
        'labelBn': 'ফ্যাটেনিং',
        'labelEn': 'Fattening',
        'role': role,
        'animals': 6,
        'milkTodayL': 16,
        'openTasks': 2,
        'overdueTasks': 1,
        'members': 3,
        'sheds': 2,
        'pendingRequests': 1,
        'monthNetTk': 42500,
      },
    ],
    'totals': {
      'animals': 6,
      'milkTodayL': 16,
      'openTasks': 2,
      'overdueTasks': 1,
      'members': 3,
      'sheds': 2,
      'pendingRequests': 1,
      'monthNetTk': 42500,
    },
    'milkSeries': [
      {'key': '2026-12-17', 'value': 14},
      {'key': '2026-12-18', 'value': 15},
      {'key': '2026-12-19', 'value': 13},
      {'key': '2026-12-20', 'value': 15},
      {'key': '2026-12-21', 'value': 14},
      {'key': '2026-12-22', 'value': 15},
      {'key': '2026-12-23', 'value': 16},
    ],
    'care': {'late': 2, 'due': 4, 'soon': 1},
    'alerts': [
      {
        'code': 'OVERDUE_TASKS',
        'severity': 'HIGH',
        'textBn': '১টি কাজ দেরি হয়েছে',
        'target': 'tasks',
        'farmId': _farmId,
      },
      {
        'code': 'DAY_NOT_CLOSED',
        'severity': 'INFO',
        'textBn': 'আজকের দিন বন্ধ করা হয়নি',
        'target': 'close',
        'farmId': _farmId,
      },
    ],
  };

  // ------------------------------------------------------------------ herd

  static const _animals = <Map<String, dynamic>>[
    {
      'id': _animalId,
      'name': 'লক্ষ্মী',
      'tagNumber': 'BD-0012',
      'sex': 'FEMALE',
      'ageMonths': 60,
      'shedId': null,
      'stage': 'DAIRY_MILKING',
      'suggestedStage': null,
      'suggestionReasonBn': null,
      'allowedStages': ['DAIRY_MILKING', 'DRY', 'HEIFER', 'FATTENING'],
      'photoUrl': null,
    },
    {
      'id': 'a2',
      'name': 'কালী',
      'tagNumber': 'BD-0015',
      'sex': 'FEMALE',
      'ageMonths': 54,
      'shedId': null,
      'stage': 'DAIRY_MILKING',
      'suggestedStage': null,
      'suggestionReasonBn': null,
      'allowedStages': ['DAIRY_MILKING', 'DRY', 'HEIFER', 'FATTENING'],
      'photoUrl': null,
    },
    {
      'id': 'a3',
      'name': 'হিরোআলম',
      'tagNumber': 'BD-0018',
      'sex': 'MALE',
      'ageMonths': 27,
      'shedId': null,
      'stage': 'FATTENING',
      'suggestedStage': null,
      'suggestionReasonBn': null,
      'allowedStages': ['FATTENING', 'GROWING', 'BREEDING_BULL'],
      'photoUrl': null,
    },
    {
      'id': 'a4',
      'name': 'ভজন',
      'tagNumber': 'BD-0021',
      'sex': 'MALE',
      'ageMonths': 30,
      'shedId': null,
      'stage': 'FATTENING',
      'suggestedStage': null,
      'suggestionReasonBn': null,
      'allowedStages': ['FATTENING', 'GROWING', 'BREEDING_BULL'],
      'photoUrl': null,
    },
    {
      'id': 'a5',
      'name': 'সাদা',
      'tagNumber': 'BD-0026',
      'sex': 'FEMALE',
      'ageMonths': 14,
      'shedId': null,
      'stage': 'HEIFER',
      'suggestedStage': null,
      'suggestionReasonBn': null,
      'allowedStages': ['HEIFER', 'FATTENING'],
      'photoUrl': null,
    },
    {
      'id': 'a6',
      'name': 'বিজলী',
      'tagNumber': 'BD-0029',
      'sex': 'FEMALE',
      'ageMonths': 4,
      'shedId': null,
      'stage': 'CALF',
      'suggestedStage': null,
      'suggestionReasonBn': null,
      'allowedStages': ['CALF', 'HEIFER'],
      'photoUrl': null,
    },
  ];

  static const _profile = {
    'role': 'OWNER',
    'allowedStages': ['DAIRY_MILKING', 'DRY', 'HEIFER', 'FATTENING'],
    'ageMonths': 60,
    'animal': {
      'id': _animalId,
      'farmId': _farmId,
      'shedId': null,
      'name': 'লক্ষ্মী',
      'sex': 'FEMALE',
      'status': 'ACTIVE',
      'dateOfBirth': '2021-12-23T00:00:00.000Z',
      'dobIsApproximate': true,
      'tagNumber': 'BD-0012',
      'color': null,
      'notes': '',
      'stage': 'DAIRY_MILKING',
      'species': {'code': 'COW', 'labelBn': 'গরু', 'labelEn': 'Cattle'},
      'breed': {
        'code': 'HOLSTEIN_CROSS',
        'labelBn': 'হলস্টাইন ক্রস',
        'labelEn': 'Holstein Cross',
      },
      'breedNote': null,
      'farm': {'name': _farmName},
      'shed': null,
      'aiServiceRequests': <Object>[],
      'photoUrl': null,
    },
    'identifiers': <Object>[],
    'weight': {
      'current': {
        'status': 'OK',
        'validDays': 30,
        'kg': 420,
        'source': 'KNOWN',
        'measuredAt': '2026-12-18T07:28:30.302Z',
        'ageDays': 5,
        'daysLeft': 25,
      },
      'gain': {'gPerDay': 320, 'basisDays': 31, 'points': 3},
      'history': [
        {
          'id': 'w3',
          'kg': 420,
          'source': 'KNOWN',
          'measuredAt': '2026-12-18T07:28:30.302Z',
        },
        {
          'id': 'w2',
          'kg': 410,
          'source': 'TAPE',
          'measuredAt': '2026-11-18T07:28:30.302Z',
        },
        {
          'id': 'w1',
          'kg': 401,
          'source': 'TAPE',
          'measuredAt': '2026-10-19T07:28:30.302Z',
        },
      ],
    },
    'care': {
      'todayKey': _today,
      'setup': [
        {'engine': 'VACCINE', 'status': 'ACTIVE', 'titleBn': 'টিকা পরিকল্পনা'},
        {
          'engine': 'DEWORM',
          'status': 'ACTIVE',
          'titleBn': 'কৃমিনাশক পরিকল্পনা',
        },
        {'engine': 'FEED', 'status': 'ACTIVE', 'titleBn': 'খাবারের পরিকল্পনা'},
      ],
      'buckets': [
        {
          'key': 'OVERDUE',
          'tasks': [
            {
              'kind': 'VACCINE',
              'titleBn': 'এফএমডি বুস্টার',
              'dueKey': '2026-12-18',
              'state': 'OVERDUE',
            },
          ],
        },
        {
          'key': 'TODAY',
          'tasks': [
            {
              'kind': 'DEWORM',
              'titleBn': 'কৃমির ওষুধ খাওয়ান',
              'dueKey': _today,
              'state': 'DUE',
            },
          ],
        },
        {'key': 'TOMORROW', 'tasks': <Object>[]},
        {'key': 'DAY_AFTER', 'tasks': <Object>[]},
      ],
      'heldForUnwell': 0,
      'heldForNoReport': 0,
    },
    'reproduction': {
      'pregnant': null,
      'lactating': null,
      'conceptionDate': null,
    },
    'reproductionEvents': <Object>[],
    'aiServiceFollowUps': <Object>[],
    'stages': [
      {
        'id': 'st1',
        'stage': 'DAIRY_MILKING',
        'setOn': '2026-11-01T00:00:00.000Z',
        'source': 'OWNER',
      },
    ],
    'milk': <Object>[],
    'treatments': <Object>[],
    'health': <Object>[],
    'ration': {
      'id': 'r1',
      'kind': 'SECTION_FORMULA',
      'tier': 'BALANCED',
      'costPerDayTk': 210.5,
    },
    'ledger': null,
    'history': [
      {
        'id': 'wt:w3',
        'kind': 'WEIGHT',
        'at': '2026-12-18T07:28:30.302Z',
        'dateOnly': false,
        'title': 'ওজন নেওয়া হয়েছে',
        'summary': '420 কেজি · আগের চেয়ে 10 কেজি বেশি',
        'facts': [
          {'label': 'মাপার উপায়', 'value': 'জানা ওজন'},
        ],
        'tone': 'GOOD',
        'by': null,
        'verified': null,
      },
      {
        'id': 'chk:c1',
        'kind': 'CHECKIN',
        'at': '2026-12-16T07:12:08.067Z',
        'dateOnly': false,
        'title': 'আজ সুস্থ আছে',
        'summary': '',
        'facts': <Object>[],
        'tone': 'GOOD',
        'by': 'মালিক',
        'verified': null,
      },
    ],
    'checkinEvents': <Object>[],
    'family': {'calves': <Object>[], 'dams': <Object>[]},
    'daily': <Object>[],
  };

  // ------------------------------------------------------------- farm parts

  static final Map<String, Map<String, dynamic>> _parts = {
    'dashboard': () {
      final overview = _overview('OWNER');
      final totals = FarmJson.map(overview['totals']);
      return {
        'role': 'OWNER',
        'farmName': _farmName,
        'animals': totals['animals'],
        'openTasks': totals['openTasks'],
        'overdueTasks': totals['overdueTasks'],
        'members': totals['members'],
        'sheds': totals['sheds'],
        'milkTodayL': totals['milkTodayL'],
        'pendingRequests': totals['pendingRequests'],
        'monthNetTk': totals['monthNetTk'],
      };
    }(),
    'summary': {
      'role': 'OWNER',
      'farmName': _farmName,
      'animals': 6,
      'openTasks': 2,
      'overdueTasks': 1,
      'members': 3,
      'sheds': 2,
    },
    'alerts': {'role': 'OWNER', 'alerts': _overview('OWNER')['alerts']},
    'animals': {
      'role': 'OWNER',
      'animals': _animals,
      'counts': {'FATTENING': 2, 'CALF': 1, 'HEIFER': 1, 'DAIRY_MILKING': 2},
    },
    'tasks': {
      'role': 'OWNER',
      'todayKey': _today,
      'tasks': [
        {
          'id': 't1',
          'title': 'শেড ২ পরিষ্কার',
          'detail': 'ডেইরি শেড',
          'dueOn': _today,
          'overdue': false,
          'status': 'OPEN',
          'assignedToMemberId': 'm2',
          'assignedToName': 'করিম',
          'animalId': null,
          'shedId': 's2',
          'doneAt': null,
        },
        {
          'id': 't2',
          'title': 'খৈল কিনে আনা',
          'detail': null,
          'dueOn': '2026-12-18',
          'overdue': true,
          'status': 'OPEN',
          'assignedToMemberId': 'm3',
          'assignedToName': 'রুবেল',
          'animalId': null,
          'shedId': null,
          'doneAt': null,
        },
        {
          'id': 't3',
          'title': 'পানির ট্যাংক ধোয়া',
          'detail': null,
          'dueOn': '2026-12-22',
          'overdue': false,
          'status': 'DONE',
          'assignedToMemberId': 'm2',
          'assignedToName': 'করিম',
          'animalId': null,
          'shedId': null,
          'doneAt': '2026-12-22T09:10:00.000Z',
        },
      ],
    },
    'daily': {
      'date': _today,
      'summary': {'milkTotalL': 16},
      'items': [
        {
          'kind': 'MILK',
          'animalName': 'লক্ষ্মী',
          'title': null,
          'session': 'MORNING',
          'quantity': 8,
          'unit': 'লিটার',
          'asPerRation': false,
          'note': null,
          'mine': true,
        },
        {
          'kind': 'FEED',
          'animalName': null,
          'title': null,
          'session': 'MORNING',
          'quantity': null,
          'unit': null,
          'asPerRation': true,
          'note': null,
          'mine': false,
        },
      ],
    },
    'ledger': {
      'role': 'OWNER',
      'month': _month,
      'milkLiters': 470,
      'summary': {
        'incomeTk': 315000,
        'expenseTk': 272500,
        'netTk': 42500,
        'byCategory': [
          {'category': 'FEED', 'amountTk': 140000},
        ],
        'byStageExpense': [
          {'stage': 'FATTENING', 'amountTk': 140000},
        ],
        'costPerLiterTk': 25.4,
        'feedCostPerLiterTk': 18.2,
      },
      'entries': [
        {
          'direction': 'INCOME',
          'labelBn': 'দুধ বিক্রি',
          'category': 'MILK_SALES',
          'date': '2026-12-23',
          'amountTk': 12000,
          'counterparty': 'মিল্ক ভিটা',
          'quantity': 470,
          'unit': 'লিটার',
          'note': null,
        },
        {
          'direction': 'EXPENSE',
          'labelBn': 'গমের ভুষি',
          'category': 'FEED',
          'date': '2026-12-22',
          'amountTk': 8500,
          'counterparty': 'কাজুলিয়া ফিড',
          'quantity': 200,
          'unit': 'কেজি',
          'note': '২০ বস্তা',
        },
      ],
    },
    'rations': {
      'role': 'OWNER',
      'canMakeRation': true,
      'groups': [
        {
          'stage': 'DAIRY_MILKING',
          'labelBn': 'দুধেল ও গর্ভবতী গাভী',
          'total': 2,
          'withRation': 2,
          'withoutRation': 0,
          'costPerDayTk': 421.0,
        },
        {
          'stage': 'FATTENING',
          'labelBn': 'ফ্যাটেনিং',
          'total': 2,
          'withRation': 1,
          'withoutRation': 1,
          'costPerDayTk': 333.18,
        },
        {
          'stage': 'CALF',
          'labelBn': 'বাছুর',
          'total': 1,
          'withRation': 0,
          'withoutRation': 1,
          'costPerDayTk': 0,
        },
      ],
    },
    'sheds': {
      'sheds': [
        {
          'id': 's1',
          'name': 'শেড ১ — দুগ্ধবতী',
          'capacityHead': 16,
          'animalCount': 2,
        },
        {
          'id': 's2',
          'name': 'শেড ২ — ফ্যাটেনিং',
          'capacityHead': 6,
          'animalCount': 4,
        },
      ],
    },
    'requests': {
      'role': 'OWNER',
      'requests': [
        {
          'id': 'r1',
          'kind': 'ANIMAL_CREATE',
          'status': 'PENDING',
          'summary': 'নতুন প্রাণী: কালো ষাঁড় (বাছুর)',
          'decisionNote': null,
          'createdOn': _today,
          'mine': false,
        },
        {
          'id': 'r2',
          'kind': 'STAGE_CHANGE',
          'status': 'APPROVED',
          'summary': 'শ্রেণি বদল: কালী → শুকনো',
          'decisionNote': 'ঠিক আছে',
          'createdOn': '2026-12-21',
          'mine': false,
        },
      ],
    },
    'members': {
      'role': 'OWNER',
      'members': [
        {
          'id': 'm1',
          'phone': '01700000000',
          'displayName': 'বালা গ',
          'role': 'OWNER',
          'status': 'ACTIVE',
        },
        {
          'id': 'm2',
          'phone': '01711111111',
          'displayName': 'করিম',
          'role': 'MANAGER',
          'status': 'ACTIVE',
        },
        {
          'id': 'm3',
          'phone': '01722222222',
          'displayName': 'রুবেল',
          'role': 'WORKER',
          'status': 'INVITED',
        },
      ],
    },
    'care-schedule': {
      'tasks': [
        {
          'id': 'DEWORM:dp1',
          'animalId': 'a3',
          'name': 'হিরোআলম',
          'tagNumber': 'BD-0018',
          'kind': 'DEWORM',
          'titleBn': 'কৃমির ওষুধ খাওয়ান',
          'dueKey': '2026-12-18',
          'state': 'LATE',
        },
        {
          'id': 'VACCINE:vp1',
          'animalId': _animalId,
          'name': 'লক্ষ্মী',
          'tagNumber': 'BD-0012',
          'kind': 'VACCINE',
          'titleBn': 'ক্ষুরারোগ টিকা',
          'dueKey': '2026-12-20',
          'state': 'OVERDUE',
        },
        {
          'id': 'VACCINE:vp1',
          'animalId': 'a2',
          'name': 'কালী',
          'tagNumber': 'BD-0015',
          'kind': 'VACCINE',
          'titleBn': 'তড়কা টিকা',
          'dueKey': _today,
          'state': 'DUE',
        },
        {
          'id': 'VACCINE:vp2',
          'animalId': 'a4',
          'name': 'ভজন',
          'tagNumber': 'BD-0021',
          'kind': 'VACCINE',
          'titleBn': 'বাদলা টিকা',
          'dueKey': '2026-12-30',
          'state': 'UPCOMING',
        },
      ],
      'inspected': 6,
      'unavailable': 1,
      'nextCursor': null,
    },
    'herd-status': {
      'role': 'OWNER',
      'animals': [
        {
          'id': _animalId,
          'name': 'লক্ষ্মী',
          'tagNumber': 'BD-0012',
          'sex': 'FEMALE',
          'stage': 'DAIRY_MILKING',
          'photoUrl': null,
          'weightStatus': 'OK',
          'weightKg': 420,
          'weightAgeDays': 5,
          'pregnant': true,
          'conceptionDate': '2026-10-02',
        },
        {
          'id': 'a3',
          'name': 'হিরোআলম',
          'tagNumber': 'BD-0018',
          'sex': 'MALE',
          'stage': 'FATTENING',
          'photoUrl': null,
          'weightStatus': 'MISSING',
          'weightKg': null,
          'weightAgeDays': null,
          'pregnant': null,
          'conceptionDate': null,
        },
      ],
    },
    'day-close': {
      'closes': [
        {
          'day': '2026-12-22',
          'note': 'বিকালের খাবার বাকি ছিল',
          'summary': {'milkTotalL': 15, 'incomeTk': 11500, 'expenseTk': 8000},
        },
      ],
    },
    'payroll': {
      'role': 'OWNER',
      'month': _month,
      'daysInMonth': 31,
      'lines': [
        {
          'memberId': 'm2',
          'name': 'করিম',
          'role': 'MANAGER',
          'salaryTk': 20000,
          'todayMark': 'PRESENT',
          'present': 22,
          'absent': 1,
          'leave': 1,
          'half': 0,
          'unmarked': 7,
          'unpaidDays': 1,
          'payableTk': 19354.84,
          'deductionTk': 645.16,
          'paidTk': null,
        },
        {
          'memberId': 'm3',
          'name': 'রুবেল',
          'role': 'WORKER',
          'salaryTk': 12000,
          'todayMark': null,
          'present': 20,
          'absent': 0,
          'leave': 0,
          'half': 1,
          'unmarked': 10,
          'unpaidDays': 0.5,
          'payableTk': 11806.45,
          'deductionTk': 193.55,
          'paidTk': null,
        },
      ],
      'totalDueTk': 31161.29,
    },
  };

  // ----------------------------------------------------------------- routes

  static final Map<String, Map<String, dynamic>> _routes = {
    '/farm-ops/my-farms': {'farms': <Object>[]},
    '/farm-types': {
      'types': [
        {
          'code': 'CATTLE',
          'labelBn': 'গরুর খামার',
          'labelEn': 'Cattle farm',
          'unit': 'ANIMAL',
          'subTypes': [
            {
              'code': 'CATTLE_DAIRY',
              'labelBn': 'ডেইরি',
              'labelEn': 'Dairy',
              'hintBn': 'দুধ উৎপাদনের জন্য',
              'hintEn': 'For milk production',
            },
            {
              'code': 'CATTLE_FATTENING',
              'labelBn': 'ফ্যাটেনিং',
              'labelEn': 'Fattening',
              'hintBn': 'মোটাতাজাকরণ ও মাংস উৎপাদন',
              'hintEn': 'Fattening and meat production',
            },
          ],
        },
      ],
    },
    '/feed/today': {
      'farm': {'id': _farmId, 'name': _farmName},
      'date': _today,
      'slots': [
        {
          'index': 0,
          'name': 'সকাল',
          'time': '৭টা',
          'percent': 40,
          'fed': false,
          'fedAt': null,
        },
        {
          'index': 1,
          'name': 'দুপুর',
          'time': '১২টা',
          'percent': 20,
          'fed': false,
          'fedAt': null,
        },
        {
          'index': 2,
          'name': 'বিকেল',
          'time': '৫টা',
          'percent': 40,
          'fed': false,
          'fedAt': null,
        },
      ],
      'groups': [
        {
          'group': 'DAIRY',
          'labelBn': 'দুধেল ও গর্ভবতী গাভী',
          'headCount': 2,
          'saved': true,
          'tier': 'BALANCED',
          'mixKgPerDay': 24,
          'mix': <Object>[],
          'leftOut': 0,
          'animals': <Object>[],
          'uncovered': <Object>[],
        },
        {
          'group': 'CALF',
          'labelBn': 'বাছুর',
          'headCount': 1,
          'saved': false,
          'tier': null,
          'mixKgPerDay': 0,
          'mix': <Object>[],
          'leftOut': 1,
          'animals': <Object>[],
          'uncovered': [
            {
              'animalId': 'a6',
              'label': 'BD-0029',
              'messageBn': 'ওজন যোগ করে খাবারের হিসাব ঠিক করুন',
            },
          ],
        },
      ],
      'milkCalves': <Object>[],
      'milkTotals': {'count': 2, 'litersPerDay': 16, 'starterKgPerDay': 2.4},
    },
    '/feed/store': {
      'today': _today,
      'horizonDays': 7,
      'items': [
        {
          'feedCode': 'BD_WHEAT_BRAN',
          'code': 'BD_WHEAT_BRAN',
          'nameBn': 'গমের ভুষি',
          'klass': 'BYPRODUCT',
          'inStore': true,
          'onHandKg': 40,
          'priceTkPerKg': 38,
          'priceSource': 'MARKET',
          'reorderDays': 5,
          'bagKg': 50,
          'dailyNeedKg': 12,
          'animals': 2,
          'daysLeft': 3,
          'runOutOn': '2026-12-26',
          'status': 'LOW',
          'stockValueTk': 1520,
          'dailyCostTk': 456,
          'needHorizonKg': 84,
          'buyKg': 50,
          'buyBags': 1,
          'buyCostTk': 1900,
          'spend30Tk': 0,
          'bought30Kg': 0,
          'used30Kg': 0,
          'avgPaidTkPerKg': null,
        },
        {
          'feedCode': 'BD_NAPIER_GRASS',
          'code': 'BD_NAPIER_GRASS',
          'nameBn': 'নেপিয়ার ঘাস',
          'klass': 'GREEN_FODDER',
          'inStore': true,
          'onHandKg': 600,
          'priceTkPerKg': 8,
          'priceSource': 'MARKET',
          'reorderDays': 5,
          'bagKg': null,
          'dailyNeedKg': 120,
          'animals': 2,
          'daysLeft': 5,
          'runOutOn': '2026-12-28',
          'status': 'OK',
          'stockValueTk': 4800,
          'dailyCostTk': 960,
          'needHorizonKg': 840,
          'buyKg': 240,
          'buyBags': null,
          'buyCostTk': 1920,
          'spend30Tk': 0,
          'bought30Kg': 0,
          'used30Kg': 0,
          'avgPaidTkPerKg': null,
        },
        {
          'feedCode': 'BD_RICE_POLISH',
          'code': 'BD_RICE_POLISH',
          'nameBn': 'চালের কুঁড়া',
          'klass': 'ENERGY_CONCENTRATE',
          'inStore': true,
          'onHandKg': 55,
          'priceTkPerKg': 32,
          'priceSource': 'MARKET',
          'reorderDays': 5,
          'bagKg': 50,
          'dailyNeedKg': 9,
          'animals': 2,
          'daysLeft': 6,
          'runOutOn': '2026-12-29',
          'status': 'OK',
          'stockValueTk': 1760,
          'dailyCostTk': 288,
          'needHorizonKg': 63,
          'buyKg': 0,
          'buyBags': 0,
          'buyCostTk': 0,
          'spend30Tk': 0,
          'bought30Kg': 0,
          'used30Kg': 0,
          'avgPaidTkPerKg': null,
        },
        {
          'feedCode': 'BD_SOYBEAN_MEAL',
          'code': 'BD_SOYBEAN_MEAL',
          'nameBn': 'সয়াবিন মিল',
          'klass': 'PROTEIN_CONCENTRATE',
          'inStore': true,
          'onHandKg': 30,
          'priceTkPerKg': 62,
          'priceSource': 'MARKET',
          'reorderDays': 5,
          'bagKg': 50,
          'dailyNeedKg': 7,
          'animals': 2,
          'daysLeft': 4,
          'runOutOn': '2026-12-27',
          'status': 'LOW',
          'stockValueTk': 1860,
          'dailyCostTk': 434,
          'needHorizonKg': 49,
          'buyKg': 50,
          'buyBags': 1,
          'buyCostTk': 3100,
          'spend30Tk': 0,
          'bought30Kg': 0,
          'used30Kg': 0,
          'avgPaidTkPerKg': null,
        },
        {
          'feedCode': 'BD_MUSTARD_CAKE',
          'code': 'BD_MUSTARD_CAKE',
          'nameBn': 'সরিষার খৈল',
          'klass': 'PROTEIN_CONCENTRATE',
          'inStore': true,
          'onHandKg': 24,
          'priceTkPerKg': 48,
          'priceSource': 'MARKET',
          'reorderDays': 5,
          'bagKg': 50,
          'dailyNeedKg': 4,
          'animals': 2,
          'daysLeft': 6,
          'runOutOn': '2026-12-29',
          'status': 'OK',
          'stockValueTk': 1152,
          'dailyCostTk': 192,
          'needHorizonKg': 28,
          'buyKg': 0,
          'buyBags': 0,
          'buyCostTk': 0,
          'spend30Tk': 0,
          'bought30Kg': 0,
          'used30Kg': 0,
          'avgPaidTkPerKg': null,
        },
      ],
      'shopping': <Object>[],
      'totals': {
        'animalsOnRation': 2,
        'dailyCostTk': 1416,
        'unpricedFeeds': 0,
        'monthCostEstimateTk': 42480,
        'stockValueTk': 6320,
        'spend30Tk': 0,
        'shoppingCostTk': 3820,
        'outCount': 0,
        'lowCount': 1,
        'coverageDays': 3,
        'coverageFeedBn': 'গমের ভুষি',
      },
    },
    '/feed/shopping': {
      'items': [
        {
          'code': 'BD_WHEAT_BRAN',
          'nameBn': 'গমের ভুষি',
          'inStore': true,
          'onHandKg': 40,
          'dailyNeedKg': 12,
          'animals': 2,
          'daysLeft': 3,
          'runOutOn': '2026-12-26',
          'status': 'LOW',
          'needHorizonKg': 84,
          'buyKg': 50,
          'buyBags': 1,
          'buyCostTk': 1900,
        },
      ],
      'totalCostTk': 1900,
      'totalKnown': true,
    },
    // `/feed/section-formula` is answered from the query string in `route()`.
    '/feed/farm-plan': _farmPlan(),
    '/feed/ingredients': {'items': _feedCatalogue},
    '/feed/farm-list': _farmList,
    '/feed/milk-calves': _milkCalves,
    '/feed/analyze': _analyzeHistory,
    '/feed/mix': _mixStock,
    '/feed/plan': {'saved': true},
    '/finance/profit': {
      'profit': {
        'from': '2026-12-01',
        'to': _today,
        'totalIncomeBdt': 315000,
        'totalExpenseBdt': 272500,
        'profitBdt': 42500,
        'previousPeriod': {
          'from': '2026-11-01',
          'to': '2026-11-30',
          'totalIncomeBdt': 280000,
          'totalExpenseBdt': 252000,
          'profitBdt': 28000,
        },
        'profitChangePercent': 51.8,
      },
    },
    '/finance/charts': {
      'charts': {
        'from': '2026-12-01',
        'to': _today,
        'incomeTrend': [
          {'date': '2026-12-22', 'amountBdt': 11500},
          {'date': _today, 'amountBdt': 12000},
        ],
        'expenseTrend': [
          {'date': '2026-12-22', 'amountBdt': 8000},
          {'date': _today, 'amountBdt': 8500},
        ],
        'profitTrend': [
          {'date': _today, 'amountBdt': 3500},
        ],
      },
    },
    '/finance/reports': {
      'reports': {
        'from': '2026-12-01',
        'to': _today,
        'totalIncomeBdt': 315000,
        'totalExpenseBdt': 272500,
        'profitBdt': 42500,
        'expenseByCategory': [
          {'category': 'FEED', 'amountBdt': 140000},
        ],
        'incomeBySource': [
          {'source': 'MILK_SALES', 'amountBdt': 300000},
        ],
        'export': {
          'csvPath': '/api/mobile/finance/reports/export?format=csv',
          'pdfPath': '/api/mobile/finance/reports/export?format=pdf',
          'note': 'Export endpoints reserved for a future release.',
        },
      },
    },
    '/milk-summary': {
      'summary': {
        'date': null,
        'from': '2026-12-01',
        'to': _today,
        'totalLiters': 470,
        'morningLiters': 240,
        'eveningLiters': 230,
        'byAnimal': <Object>[],
        'byDay': <Object>[],
      },
    },
    '/deworming/animals/$_animalId/products': {
      'weightKg': 420,
      'brands': [
        {
          'id': 'p1',
          'brandNameEn': 'Almex Vet',
          'brandNameBn': 'অ্যালমেক্স ভেট',
          'companyNameBn': 'এসিআই অ্যানিমেল হেলথ',
          'dosageForm': 'BOLUS',
          'strengthText': '৬০০ মি.গ্রা.',
          'routeBn': 'মুখে',
          'labelDoseText': 'প্রতি ৫০ কেজি ওজনে ১টি বোলাস',
          'reproNoteBn': null,
          'dose': {
            'ok': true,
            'amountBn': '৮টি বোলাস',
            'basisBn': '৪২০ কেজি ওজনের হিসাবে',
          },
          'meatDays': 7,
          'milkHours': 72,
          'eggDays': null,
          'priceBdt': 120,
          'priceAsOfKey': '2026-12-01',
          'packLabel': '১টি বোলাস',
          'imageUrl': null,
        },
      ],
      'reason': null,
    },
    '/vaccination/groups': {
      'groups': [
        {
          'code': 'CALF',
          'speciesCode': 'COW',
          'unit': 'ANIMAL',
          'nameBn': 'বাছুর',
          'nameEn': 'Calf',
          'descriptionBn': null,
        },
        {
          'code': 'HEIFER',
          'speciesCode': 'COW',
          'unit': 'ANIMAL',
          'nameBn': 'বাড়ন্ত বকনা',
          'nameEn': 'Heifer',
          'descriptionBn': null,
        },
        {
          'code': 'FATTENING',
          'speciesCode': 'COW',
          'unit': 'ANIMAL',
          'nameBn': 'ফ্যাটেনিং',
          'nameEn': 'Fattening',
          'descriptionBn': null,
        },
        {
          'code': 'DAIRY',
          'speciesCode': 'COW',
          'unit': 'ANIMAL',
          'nameBn': 'দুধেল ও গর্ভবতী গাভী',
          'nameEn': 'Dairy',
          'descriptionBn': null,
        },
      ],
    },
  };

  // ----------------------------------------------------------- feed rations
  //
  // The same six animals, in the five groups `/feed/*` works with. GROWING has
  // no animal and no calf is still on milk, so those two lists are honestly
  // empty instead of filled with animals this herd does not have.

  static const _farmRef = {'id': _farmId, 'name': _farmName};

  static const _feedLabels = <String, String>{
    'CALF': 'বাছুর',
    'HEIFER': 'বাড়ন্ত বকনা',
    'GROWING': 'বাড়ন্ত পুরুষ',
    'FATTENING': 'ফ্যাটেনিং',
    'DAIRY': 'দুধেল ও গর্ভবতী গাভী',
  };

  /// Names and ingredient classes, as `/feed/ingredients` lists them.
  static const _feedCatalogue = <Map<String, dynamic>>[
    {
      'code': 'BD_WHEAT_BRAN',
      'nameBn': 'গমের ভুষি',
      'nameEn': 'Wheat bran',
      'group': 'BYPRODUCT',
      'dmPercent': 88,
      'cpPercent': 15.8,
      'tdnPercent': 70,
      'ndfPercent': 11,
      'caPercent': 0.14,
      'pPercent': 1.1,
      'meValueMjPerKg': 10.4,
      'verified': true,
      'mainPriceBdtPerKg': 38,
    },
    {
      'code': 'BD_RICE_POLISH',
      'nameBn': 'চালের কুঁড়া',
      'nameEn': 'Rice polish',
      'group': 'ENERGY_CONCENTRATE',
      'dmPercent': 90,
      'cpPercent': 12.5,
      'tdnPercent': 78,
      'ndfPercent': 25,
      'caPercent': 0.08,
      'pPercent': 1.6,
      'meValueMjPerKg': 11.2,
      'verified': true,
      'mainPriceBdtPerKg': 32,
    },
    {
      'code': 'BD_SOYBEAN_MEAL',
      'nameBn': 'সয়াবিন মিল',
      'nameEn': 'Soybean meal',
      'group': 'PROTEIN_CONCENTRATE',
      'dmPercent': 90,
      'cpPercent': 44,
      'tdnPercent': 78,
      'ndfPercent': 13,
      'caPercent': 0.35,
      'pPercent': 0.65,
      'meValueMjPerKg': 12.1,
      'verified': true,
      'mainPriceBdtPerKg': 62,
    },
    {
      'code': 'BD_MUSTARD_CAKE',
      'nameBn': 'সরিষার খৈল',
      'nameEn': 'Mustard oilcake',
      'group': 'PROTEIN_CONCENTRATE',
      'dmPercent': 91,
      'cpPercent': 32,
      'tdnPercent': 68,
      'ndfPercent': 28,
      'caPercent': 0.6,
      'pPercent': 1,
      'meValueMjPerKg': 10,
      'verified': false,
      'mainPriceBdtPerKg': 48,
    },
    {
      'code': 'BD_NAPIER_GRASS',
      'nameBn': 'নেপিয়ার ঘাস',
      'nameEn': 'Napier grass',
      'group': 'GREEN_FODDER',
      'dmPercent': 20,
      'cpPercent': 10,
      'tdnPercent': 58,
      'ndfPercent': 62,
      'caPercent': 0.4,
      'pPercent': 0.25,
      'meValueMjPerKg': 8.4,
      'verified': true,
      'mainPriceBdtPerKg': 8,
    },
  ];

  static String _feedName(String code) {
    for (final raw in _feedCatalogue) {
      if (raw['code'] == code) return '${raw['nameBn']}';
    }
    return code;
  }

  static String _feedKlass(String code) {
    for (final raw in _feedCatalogue) {
      if (raw['code'] == code) return '${raw['group']}';
    }
    return 'ENERGY_CONCENTRATE';
  }

  static double _feedRound(num value) => (value * 100).round() / 100;

  /// The animals of one group, with the weight the mix maths needs.
  static List<Map<String, dynamic>> _feedMembers(String group) =>
      switch (group) {
        'CALF' => [
          _feedMember(
            animalId: 'a6',
            name: 'বিজলী',
            tagNumber: 'BD-0029',
            sex: 'FEMALE',
            stage: 'CALF',
            ageMonths: 4,
            weightKg: 92,
            weightOn: '2026-12-19',
          ),
        ],
        'HEIFER' => [
          _feedMember(
            animalId: 'a5',
            name: 'সাদা',
            tagNumber: 'BD-0026',
            sex: 'FEMALE',
            stage: 'HEIFER',
            ageMonths: 14,
            weightKg: 210,
            weightOn: '2026-12-15',
          ),
        ],
        'FATTENING' => [
          _feedMember(
            animalId: 'a3',
            name: 'হিরোআলম',
            tagNumber: 'BD-0018',
            sex: 'MALE',
            stage: 'FATTENING',
            ageMonths: 27,
            weightKg: 298,
            weightOn: '2026-12-16',
          ),
          _feedMember(
            animalId: 'a4',
            name: 'ভজন',
            tagNumber: 'BD-0021',
            sex: 'MALE',
            stage: 'FATTENING',
            ageMonths: 30,
            ready: false,
            reasonBn: 'ওজন মাপা হয়নি — আগে ওজন মাপুন।',
            action: 'WEIGH',
          ),
        ],
        'DAIRY' => [
          _feedMember(
            animalId: 'a1',
            name: 'লক্ষ্মী',
            tagNumber: 'BD-0012',
            sex: 'FEMALE',
            stage: 'DAIRY_MILKING',
            ageMonths: 60,
            weightKg: 420,
            weightOn: '2026-12-18',
            milkKgPerDay: 12,
          ),
          _feedMember(
            animalId: 'a2',
            name: 'কালী',
            tagNumber: 'BD-0015',
            sex: 'FEMALE',
            stage: 'DAIRY_MILKING',
            ageMonths: 54,
            weightKg: 380,
            weightOn: '2026-12-17',
            milkKgPerDay: 10,
          ),
        ],
        _ => const [],
      };

  static Map<String, dynamic> _feedMember({
    required String animalId,
    required String name,
    required String tagNumber,
    required String sex,
    required String stage,
    required int ageMonths,
    double? weightKg,
    String? weightOn,
    bool ready = true,
    String? reasonBn,
    String? action,
    double? milkKgPerDay,
  }) => {
    'animalId': animalId,
    'name': name,
    'tagNumber': tagNumber,
    'photoUrl': null,
    'sex': sex,
    'stage': stage,
    'ageMonths': ageMonths,
    'breedBn': 'হলস্টাইন ক্রস',
    'weightKg': weightKg,
    'weightOn': weightOn,
    'milkKgPerDay': milkKgPerDay,
    'ready': ready,
    'reasonBn': reasonBn,
    'action': action,
  };

  /// Kilos of mix the whole group eats in a day, and what the mix is made of.
  static const _feedDayKg = <String, double>{
    'CALF': 3.5,
    'HEIFER': 4,
    'FATTENING': 14,
    'DAIRY': 24,
  };

  static const _feedShares = <String, List<(String, double)>>{
    'CALF': [
      ('BD_WHEAT_BRAN', 45),
      ('BD_SOYBEAN_MEAL', 35),
      ('BD_RICE_POLISH', 20),
    ],
    'HEIFER': [
      ('BD_WHEAT_BRAN', 40),
      ('BD_SOYBEAN_MEAL', 30),
      ('BD_RICE_POLISH', 30),
    ],
    'FATTENING': [
      ('BD_WHEAT_BRAN', 40),
      ('BD_RICE_POLISH', 35),
      ('BD_MUSTARD_CAKE', 25),
    ],
    'DAIRY': [
      ('BD_WHEAT_BRAN', 35),
      ('BD_RICE_POLISH', 25),
      ('BD_SOYBEAN_MEAL', 30),
      ('BD_MUSTARD_CAKE', 10),
    ],
  };

  /// Milk, fattening and the rest: which groups already have a mix saved.
  static bool _feedHasMix(String group) =>
      group == 'DAIRY' || group == 'FATTENING';

  static List<Map<String, dynamic>> _feedReady(String group) => [
    for (final raw in _feedMembers(group))
      if (raw['ready'] == true) raw,
  ];

  static Map<String, dynamic> _feedFormula(String group) {
    final dayKg = _feedDayKg[group] ?? 0;
    final ready = _feedReady(group);
    final per = ready.isEmpty ? 0.0 : dayKg / ready.length;
    return {
      'headCount': ready.length,
      'mix': [
        for (final (code, share)
            in _feedShares[group] ?? const <(String, double)>[])
          {
            'code': code,
            'nameBn': _feedName(code),
            'klass': _feedKlass(code),
            'sharePercent': share,
            'kgPerDay': _feedRound(dayKg * share / 100),
          },
      ],
      'mixKgPerDay': dayKg,
      'animals': [
        for (final raw in ready)
          {
            'animalId': raw['animalId'],
            'label': '${raw['name']} · ${raw['tagNumber']}',
            'roughage': [
              {
                'code': 'BD_NAPIER_GRASS',
                'nameBn': _feedName('BD_NAPIER_GRASS'),
                'klass': 'GREEN_FODDER',
                'asFedKg': _feedRound(per * 1.8),
              },
            ],
            'mixKgPerDay': _feedRound(per),
            'deviationPercent': 0,
            'farFromMix': false,
          },
      ],
      'roughageTotals': [
        {
          'code': 'BD_NAPIER_GRASS',
          'nameBn': _feedName('BD_NAPIER_GRASS'),
          'klass': 'GREEN_FODDER',
          'asFedKg': _feedRound(dayKg * 1.8),
        },
      ],
      'warningsBn': <Object>[],
    };
  }

  static List<Map<String, dynamic>> _feedDetail(String group) => [
    for (final raw in _feedReady(group))
      {
        'animalId': raw['animalId'],
        'label': '${raw['name']} · ${raw['tagNumber']}',
        'stage': raw['stage'],
        'purpose': raw['stage'] == 'DAIRY_MILKING'
            ? 'DAIRY'
            : '${raw['stage']}',
        'ageMonths': raw['ageMonths'],
        'weightKg': raw['weightKg'],
        'milkKgPerDay': raw['milkKgPerDay'],
      },
  ];

  static List<Map<String, dynamic>> _feedTiers(String group) {
    final dayKg = _feedDayKg[group] ?? 0;
    final head = _feedReady(group).length;
    const rows = <(String, String, double, double)>[
      ('ECONOMY', 'কম খরচের', 1, 16.5),
      ('BALANCED', 'মাঝারি', 1, 19),
      ('HIGH', 'বেশি পুষ্টির', 1.15, 24.5),
    ];
    return [
      for (final (tier, label, factor, price) in rows)
        {
          'tier': tier,
          'labelBn': label,
          'ok': true,
          'headCount': head,
          'unavailable': 0,
          'mixKgPerDay': _feedRound(dayKg * factor),
          'costPerDayTk': _feedRound(dayKg * factor * price),
          'mixCostPerDayTk': _feedRound(dayKg * factor * price),
          'mixPriceReady': true,
          'mixCostPerKgTk': price,
          'costPerHeadTk': head == 0
              ? 0.0
              : _feedRound(dayKg * factor * price / head),
          'topBn': <Object>[],
        },
    ];
  }

  /// The nutrient lines the mix is judged by (the dairy mix only; the fattening
  /// mix is priced the same way).
  static const _feedAnalysis = <Map<String, dynamic>>[
    {
      'nutrient': 'me',
      'nameBn': 'শক্তি',
      'unit': 'MJ',
      'avg': 98.4,
      'min': 92,
      'max': 130,
      'metCount': 2,
      'total': 2,
    },
    {
      'nutrient': 'cp',
      'nameBn': 'প্রোটিন',
      'unit': '%',
      'avg': 15.2,
      'min': 14,
      'max': 18,
      'metCount': 2,
      'total': 2,
    },
    {
      'nutrient': 'ndf',
      'nameBn': 'আঁশ',
      'unit': '%',
      'avg': 41.5,
      'min': 28,
      'max': 45,
      'metCount': 2,
      'total': 2,
    },
    {
      'nutrient': 'ca',
      'nameBn': 'ক্যালসিয়াম',
      'unit': '%',
      'avg': 0.62,
      'min': 0.6,
      'max': 0.9,
      'metCount': 1,
      'total': 2,
    },
    {
      'nutrient': 'p',
      'nameBn': 'ফসফরাস',
      'unit': '%',
      'avg': 0.41,
      'min': 0.38,
      'max': 0.7,
      'metCount': 2,
      'total': 2,
    },
  ];

  /// The weighing chart: `days` of mix at the group's own rate, or a typed weight.
  static Map<String, dynamic> _feedChart(
    String group, {
    int days = 7,
    double? totalKg,
  }) {
    final perDay = _feedDayKg[group] ?? 0;
    final total = totalKg ?? perDay * days;
    final ready = _feedReady(group);
    return {
      'totalKg': _feedRound(total),
      'days': totalKg == null ? days : null,
      'lines': [
        for (final (code, share)
            in _feedShares[group] ?? const <(String, double)>[])
          {
            'code': code,
            'nameBn': _feedName(code),
            'kg': _feedRound(total * share / 100),
          },
      ],
      'perAnimalKgPerDay': [
        for (final _ in ready)
          ready.isEmpty ? 0.0 : _feedRound(perDay / ready.length),
      ],
    };
  }

  /// The saved mix of a group, in the shape the plain GET returns it.
  static Map<String, dynamic>? _feedSaved(String group) {
    if (!_feedHasMix(group)) return null;
    return {
      'savedAt': '2026-12-20T06:20:00.000Z',
      'tier': group == 'DAIRY' ? 'BALANCED' : 'ECONOMY',
      'params': {'breedGroup': 'CROSSBRED', 'batchDays': 7},
      'formula': _feedFormula(group),
      'detail': _feedDetail(group),
      'tiers': _feedTiers(group),
      'skipped': <Object>[],
      'assumed': <Object>[],
      'fixes': <Object>[],
      'warningsBn': <Object>[],
      'dmShare': 62,
    };
  }

  /// `GET /feed/section-formula` — members, library or the saved mix; and the
  /// `POST` that works a new one out (`body != null`).
  static Map<String, dynamic> _sectionFormulaAnswer(
    Map<String, String> query, {
    Map<String, dynamic>? body,
  }) {
    final group = query['group'] ?? '${body?['group'] ?? 'DAIRY'}';
    if (body != null) {
      final days = body['batchDays'];
      final kg = body['batchKg'];
      return {
        'farm': _farmRef,
        'group': group,
        'groupLabelBn': _feedLabels[group],
        'tier': '${body['tier'] ?? 'BALANCED'}',
        'tiers': _feedTiers(group),
        'formula': _feedFormula(group),
        'detail': _feedDetail(group),
        'analysis': _feedAnalysis,
        'library': _feedLibraryRows,
        'params': {
          'breedGroup': body['breedGroup'],
          'batchDays': ?days,
          'batchKg': ?kg,
        },
        'chart': _feedChart(
          group,
          days: days is int ? days : 7,
          totalKg: kg is num ? kg.toDouble() : null,
        ),
        'skipped': <Object>[],
        'assumed': <Object>[],
        'fixes': <Object>[],
        'dmShare': 62,
        'savedAt': null,
      };
    }
    if (query['members'] == '1') {
      final members = _feedMembers(group);
      return {
        'farm': _farmRef,
        'group': group,
        'groupLabelBn': _feedLabels[group],
        'members': members,
        'milkCalves': <Object>[],
        'headCount': members.length,
        'inMixCount': _feedReady(group).length,
        'truncated': false,
        'saved': _feedSaved(group),
      };
    }
    if (query['library'] == '1') {
      return {
        'farm': _farmRef,
        'group': group,
        'library': _feedLibraryRows,
        'headCount': _feedMembers(group).length,
      };
    }
    return {
      'farm': _farmRef,
      'group': group,
      'groupLabelBn': _feedLabels[group],
      'saved': _feedSaved(group),
      'chart': _feedHasMix(group) ? _feedChart(group) : null,
      'mine': null,
    };
  }

  static List<Map<String, dynamic>> get _feedLibraryRows => [
    for (final raw in _feedCatalogue)
      {'code': raw['code'], 'nameBn': raw['nameBn'], 'unavailable': false},
  ];

  /// `GET /feed/farm-plan` — the hub's own figures for all five groups.
  static Map<String, dynamic> _farmPlan() {
    const covered = {'DAIRY': 2, 'FATTENING': 1};
    const costs = {'DAIRY': 456.0, 'FATTENING': 231.0};
    final groups = [
      for (final group in _rationGroups)
        {
          'group': group,
          'labelBn': _feedLabels[group],
          'headCount': _feedMembers(group).length,
          'coveredAnimals': covered[group] ?? 0,
          'saved': _feedHasMix(group),
          'tier': _feedHasMix(group)
              ? (group == 'DAIRY' ? 'BALANCED' : 'ECONOMY')
              : null,
          'tierLabelBn': _feedHasMix(group)
              ? (group == 'DAIRY' ? 'মাঝারি' : 'কম খরচের')
              : null,
          'savedAt': _feedHasMix(group) ? '2026-12-20T06:20:00.000Z' : null,
          'uncovered': [
            for (final raw in _feedMembers(group))
              if (raw['ready'] != true)
                {
                  'animalId': raw['animalId'],
                  'label': '${raw['tagNumber']}',
                  'messageBn': raw['reasonBn'],
                },
          ],
          'mixKgPerDay': _feedHasMix(group) ? _feedDayKg[group] : 0,
          'needsReview': false,
          'costPerDayTk': costs[group] ?? 0,
          'mixCostPerKgTk': _feedHasMix(group)
              ? (group == 'DAIRY' ? 19 : 16.5)
              : null,
          'mixPriceReady': _feedHasMix(group),
          'mix': _feedHasMix(group)
              ? (_feedFormula(group)['mix'] as List<Object>)
              : <Object>[],
          'roughage': _feedHasMix(group)
              ? (_feedFormula(group)['roughageTotals'] as List<Object>)
              : <Object>[],
        },
    ];
    return {
      'farm': _farmRef,
      'setup': {
        'animals': 6,
        'libraryCount': _feedCatalogue.length,
        'groups': [for (final group in _rationGroups) group],
        'groupsToSet': 2,
        'milkCalves': 0,
        'stockSet': true,
        'done': false,
      },
      'groups': groups,
      'milkCalves': {
        'count': 0,
        'litersPerDay': 0,
        'starterKgPerDay': 0,
        'calves': <Object>[],
      },
      'feeds': [
        {
          'code': 'BD_WHEAT_BRAN',
          'nameBn': _feedName('BD_WHEAT_BRAN'),
          'kgPerDay': 10.4,
          'kg7': 72.8,
          'onHandKg': 40,
          'daysLeft': 3.8,
          'shortKg7': 32.8,
        },
        {
          'code': 'BD_RICE_POLISH',
          'nameBn': _feedName('BD_RICE_POLISH'),
          'kgPerDay': 9.4,
          'kg7': 65.8,
          'onHandKg': 55,
          'daysLeft': 5.8,
          'shortKg7': 10.8,
        },
      ],
      'totals': {
        'costPerDayTk': 687,
        'setGroups': 2,
        'groupsWithAnimals': 4,
        'uncoveredAnimals': 3,
        'animals': 6,
        'coveredAnimals': 3,
      },
    };
  }

  /// `GET /feed/milk-calves` — this herd has none: its only calf is weaned.
  static final _milkCalves = {
    'farm': _farmRef,
    'calves': <Object>[],
    'totals': {'count': 0, 'litersPerDay': 0, 'starterKgPerDay': 0},
    'rule': {'underMonths': 3, 'underKg': 75},
    'otherCalves': <Object>[],
  };

  /// `GET|PUT /feed/farm-list` — the farm's own library choice.
  static final _farmList = {
    'codes': [for (final raw in _feedCatalogue) raw['code']],
    'own': ['BD_NAPIER_GRASS'],
    'buy': [
      'BD_WHEAT_BRAN',
      'BD_RICE_POLISH',
      'BD_SOYBEAN_MEAL',
      'BD_MUSTARD_CAKE',
    ],
    'prices': {'BD_SOYBEAN_MEAL': 62, 'BD_NAPIER_GRASS': 8},
    'custom': <Object>[],
    'preferred': <Object>[],
    'limited': <Object>[],
    'unavailable': <Object>[],
    'inferred': false,
    'updatedAt': '2026-12-20T06:10:00.000Z',
  };

  /// `GET /feed/analyze?livestockId=` — the last check the farmer made, which
  /// fills the checker's boxes back in.
  static final _analyzeHistory = {
    'items': [
      {
        'id': 'rc1',
        'at': '2026-12-21T08:15:00.000Z',
        'livestockId': _animalId,
        'purpose': 'DAIRY',
        'bodyWeightKg': 420,
        'suggestFrom': 'LIBRARY',
        'amounts': [
          {'code': 'BD_WHEAT_BRAN', 'asFedKgPerDay': 4},
          {'code': 'BD_NAPIER_GRASS', 'asFedKgPerDay': 18},
        ],
        'dmKgPerDay': 12.6,
        'roughagePercentDm': 63.5,
        'marketCostTkPerDay': 296,
        'belowCount': 0,
        'aboveCount': 0,
        'nutrients': <Object>[],
      },
    ],
    'total': 1,
  };

  /// `POST /feed/analyze` — the result of checking what the animal really gets.
  static final _analyzeResult = {
    'ok': true,
    'analysis': {
      'lines': [
        {
          'code': 'BD_WHEAT_BRAN',
          'nameBn': _feedName('BD_WHEAT_BRAN'),
          'asFedKg': 4,
          'dmKg': 3.52,
          'costTk': 152,
          'exceedsLimit': false,
        },
        {
          'code': 'BD_NAPIER_GRASS',
          'nameBn': _feedName('BD_NAPIER_GRASS'),
          'asFedKg': 18,
          'dmKg': 3.6,
          'costTk': 144,
          'exceedsLimit': false,
        },
      ],
      'nutrients': [
        {
          'nutrient': 'me',
          'nameBn': 'শক্তি',
          'unit': 'MJ',
          'achieved': 118.2,
          'min': 110,
          'max': 150,
          'status': 'OK',
        },
        {
          'nutrient': 'cp',
          'nameBn': 'প্রোটিন',
          'unit': '%',
          'achieved': 13.1,
          'min': 14,
          'max': 18,
          'status': 'BELOW_MIN',
        },
      ],
      'dmKgPerDay': 12.6,
      'targetDmKgPerDay': 13.2,
      'roughagePercentDm': 63.5,
      'marketCostTkPerDay': 296,
      'roughageBelowMin': false,
      'concentrateAboveMax': false,
    },
    'weight': {'kg': 420, 'measuredOnKey': '2026-12-18'},
    'suggestions': null,
    'changes': <Object>[],
    'belowCount': 1,
    'aboveCount': 0,
    'suggestFrom': 'LIBRARY',
    'recorded': true,
  };

  /// `GET /feed/mix` — what is made and waiting for each group.
  static final _mixStock = {
    'farm': _farmRef,
    'batchSizes': [25, 50, 100, 200],
    'groups': [
      for (final group in _rationGroups)
        if (_feedHasMix(group))
          {
            'group': group,
            'labelBn': _feedLabels[group],
            'saved': true,
            'headCount': _feedReady(group).length,
            'preparedKg': group == 'DAIRY' ? 96 : 56,
            'mixKgPerDay': _feedDayKg[group],
            'weekNeedKg': _feedRound((_feedDayKg[group] ?? 0) * 7),
            'toMakeKg': group == 'DAIRY' ? 72 : 42,
            'suggestedBatchKg': 100,
            'daysLeft': 4,
            'status': 'YELLOW',
            'recipe': const <Object>[],
          }
        else
          {
            'group': group,
            'labelBn': _feedLabels[group],
            'saved': false,
            'headCount': _feedMembers(group).length,
            'preparedKg': 0,
          },
    ],
    'plans': <Object>[],
    'batches': <Object>[],
  };

  /// `GET /feed/section-formula/check` — one animal per status it can report.
  static Map<String, dynamic> _feedCheck(String group) {
    if (!_feedHasMix(group)) {
      // The server refuses to judge a group it has no mix for (422 MIX_NOT_SET).
      throw const ApiException(
        'আগে এই দলের খাবারের মিশ্রণ ঠিক করুন।',
        statusCode: 422,
        code: 'MIX_NOT_SET',
      );
    }
    final animals = group == 'DAIRY'
        ? [
            _feedCheckRow(
              animalId: 'a1',
              label: 'লক্ষ্মী · BD-0012',
              status: 'OK',
              mixKgPerDay: 12,
              roughageKgPerDay: 21.6,
            ),
            _feedCheckRow(
              animalId: 'a2',
              label: 'কালী · BD-0015',
              status: 'LOW',
              mixKgPerDay: 12,
              roughageKgPerDay: 21.6,
              belowCount: 1,
              reasonBn: 'প্রোটিন কম',
            ),
          ]
        : [
            _feedCheckRow(
              animalId: 'a3',
              label: 'হিরোআলম · BD-0018',
              status: 'HIGH',
              mixKgPerDay: 14,
              roughageKgPerDay: 25.2,
              aboveCount: 1,
              reasonBn: 'শক্তি বেশি',
            ),
            _feedCheckRow(
              animalId: 'a4',
              label: 'ভজন · BD-0021',
              status: 'NOT_CHECKED',
              mixKgPerDay: 0,
              roughageKgPerDay: 0,
              reasonBn: 'ওজন বা দলের তথ্য নেই — মিশ্রণটি আবার হিসাব করুন।',
            ),
          ];
    final ok = animals.where((a) => a['status'] == 'OK').length;
    final low = animals.where((a) => a['status'] == 'LOW').length;
    final high = animals.where((a) => a['status'] == 'HIGH').length;
    final notChecked = animals
        .where((a) => a['status'] == 'NOT_CHECKED')
        .length;
    return {
      'farm': _farmRef,
      'group': group,
      'groupLabelBn': _feedLabels[group],
      'tier': group == 'DAIRY' ? 'BALANCED' : 'ECONOMY',
      'tierLabelBn': group == 'DAIRY' ? 'মাঝারি' : 'কম খরচের',
      'savedAt': '2026-12-20T06:20:00.000Z',
      'needsReview': false,
      'recipe': _feedFormula(group)['mix'],
      'animals': animals,
      'groupAvg': [
        {
          'nutrient': 'cp',
          'nameBn': 'প্রোটিন',
          'unit': '%',
          'avg': 13.6,
          'min': 14,
          'max': 18,
          'lowCount': low,
          'highCount': 0,
          'unknownCount': 0,
        },
        {
          'nutrient': 'me',
          'nameBn': 'শক্তি',
          'unit': 'MJ',
          'avg': 112.4,
          'min': 110,
          'max': 150,
          'lowCount': 0,
          'highCount': high,
          'unknownCount': 0,
        },
        {
          'nutrient': 'ndf',
          'nameBn': 'আঁশ',
          'unit': '%',
          'avg': 38.2,
          'min': 28,
          'max': 45,
          'lowCount': 0,
          'highCount': 0,
          'unknownCount': notChecked,
        },
        {
          'nutrient': 'ca',
          'nameBn': 'ক্যালসিয়াম',
          'unit': '%',
          'avg': 0.64,
          'min': 0.6,
          'max': 0.9,
          'lowCount': 0,
          'highCount': 0,
          'unknownCount': 0,
        },
      ],
      'summary': {
        'animals': animals.length,
        'checked': ok + low + high,
        'ok': ok,
        'low': low,
        'high': high,
        'notChecked': notChecked,
        'belowTotal': low,
        'aboveTotal': high,
      },
      'noticeBn': 'এটি রোগ নির্ণয় নয় — খাবার হিসাব মাত্র।',
    };
  }

  static Map<String, dynamic> _feedCheckRow({
    required String animalId,
    required String label,
    required String status,
    double mixKgPerDay = 0,
    double roughageKgPerDay = 0,
    int belowCount = 0,
    int aboveCount = 0,
    String? reasonBn,
  }) {
    final checked = status != 'NOT_CHECKED';
    return {
      'animalId': animalId,
      'label': label,
      'photoUrl': null,
      'mixKgPerDay': mixKgPerDay,
      'roughageKgPerDay': roughageKgPerDay,
      'dmKgPerDay': checked ? 12.6 : null,
      'targetDmKgPerDay': checked ? 13.2 : null,
      'roughagePercentDm': checked ? 63.5 : null,
      'nutrients': checked
          ? [
              {
                'nutrient': 'cp',
                'nameBn': 'প্রোটিন',
                'unit': '%',
                'achieved': status == 'LOW' ? 13.1 : 15.4,
                'min': 14,
                'max': 18,
                'status': status == 'LOW' ? 'LOW' : 'OK',
              },
            ]
          : <Object>[],
      'belowCount': belowCount,
      'aboveCount': aboveCount,
      'status': status,
      'reasonBn': reasonBn,
    };
  }

  static const _dewormPlan = {
    'available': true,
    'vetApproved': false,
    'reviewPending': true,
    'authorizedAt': null,
    'vetNoteBn': null,
    'weight': {'kg': 420, 'measuredOnKey': '2026-12-18'},
    'items': [
      {
        'id': 'dp1',
        'targetCode': 'GI_HELMINTHS',
        'targetNameBn': 'পরিপাকতন্ত্রের কৃমি (গোল কৃমি ইত্যাদি)',
        'treatmentNo': 1,
        'plannedOnKey': _today,
        'windowEndKey': null,
        'state': 'DUE',
        'instructionsBn': 'ওজন মেপে ওষুধের লেবেল অনুযায়ী ডোজ দিন। গর্ভাবস্থা ও দুধ দেওয়ার সময় পণ্যের লেবেল দেখে নিন।',
        'vetNoteBn': null,
        'needsWeight': false,
        'labelChecksBn': <Object>[],
      },
    ],
    'needsGroupSelection': false,
    'needsHistoryAnswer': false,
    'needsLactationAnswer': false,
  };

  static const _vaccinePlan = {
    'available': true,
    'vetApproved': false,
    'healthGate': 'UNKNOWN',
    'releaseHeld': true,
    'heldForVetCount': 0,
    'reviewPending': false,
    'authorizedAt': null,
    'vetNoteBn': null,
    'items': [
      {
        'id': 'vp1',
        'diseaseCode': 'FMD',
        'diseaseNameBn': 'ক্ষুরারোগ',
        'doseNo': 2,
        'plannedOnKey': '2026-12-18',
        'windowEndKey': '2026-12-20',
        'state': 'OVERDUE',
        'visitKey': null,
        'instructionsBn': 'সুস্থ ও চাপমুক্ত প্রাণীকে টিকা দিন।',
        'vetNoteBn': null,
        'chosenProduct': null,
        'suggestedProducts': <Object>[],
        'isNext': true,
        'ageAtDueDays': 732,
        'course': {
          'steps': [
            {
              'kind': 'REPEAT',
              'doseNo': 3,
              'dueOnKey': '2027-03-16',
              'windowEndKey': '2027-03-30',
              'ageAtDueDays': 912,
            },
          ],
          'repeatEveryDays': 180,
          'isRepeating': false,
        },
      },
      {
        'id': 'vp2',
        'diseaseCode': 'ANTHRAX',
        'diseaseNameBn': 'তড়কা',
        'doseNo': 2,
        'plannedOnKey': '2027-01-06',
        'windowEndKey': null,
        'state': 'UPCOMING',
        'visitKey': null,
        'instructionsBn': 'প্রাদুর্ভাবপ্রবণ এলাকায় বছরে একবার।',
        'vetNoteBn': null,
        'chosenProduct': null,
        'suggestedProducts': <Object>[],
        'isNext': false,
        'ageAtDueDays': 843,
        'course': {
          'steps': <Object>[],
          'repeatEveryDays': 365,
          'isRepeating': false,
        },
      },
    ],
    'needsGroupSelection': false,
    'needsHistoryAnswer': false,
    'needsLactationAnswer': false,
    'needsPregnancyAnswer': false,
  };

  static const _carePlan = {
    'animalId': _animalId,
    'animalLabel': 'লক্ষ্মী · BD-0012',
    'policy': {
      'enabled': true,
      'dewormWaitDays': 3,
      'vaccineGapDays': 4,
      'maxHoldDays': 14,
      'newWindowDays': 30,
    },
    'timeline': {
      'registrationKey': '2026-11-14',
      'lastDewormKey': null,
      'dewormEarliestKey': '2026-11-17',
      'vaccineEarliestKey': '2026-11-28',
      'steps': [
        {
          'code': 'REGISTER',
          'state': 'DONE',
          'fromKey': '2026-11-14',
          'doneKey': '2026-11-14',
        },
        {
          'code': 'WAIT_DEWORM',
          'state': 'DONE',
          'fromKey': '2026-11-17',
          'doneKey': '2026-11-17',
        },
        {
          'code': 'DEWORM',
          'state': 'DUE',
          'fromKey': '2026-11-17',
          'doneKey': null,
        },
        {
          'code': 'WAIT_VACCINE',
          'state': 'DONE',
          'fromKey': null,
          'doneKey': null,
        },
        {
          'code': 'VACCINE',
          'state': 'DUE',
          'fromKey': '2026-11-28',
          'doneKey': null,
        },
      ],
    },
  };
}
