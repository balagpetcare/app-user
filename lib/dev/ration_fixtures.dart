// Debug preview and widget tests only. All values are illustrative.
import '../features/auth/auth_api.dart';
import '../features/auth/secure_token_storage.dart';
import '../features/ration/models/ration_models.dart';

class FixtureTokens implements TokenStore {
  @override
  Future<String?> readAccessToken() async => 'fixture';
  @override
  Future<String?> readRefreshToken() async => null;
  @override
  Future<void> clear() async {}
  @override
  Future<void> write({
    required String accessToken,
    String? refreshToken,
  }) async {}
}

class RationFixtures {
  RationFixtures(this.scene);
  final String scene;
  final calls = <String>[];
  static const animal = {
    'id': 'sample-cow',
    'name': 'নমুনা গাভী ১',
    'farmId': 'sample-farm',
    'purpose': 'DAIRY',
    'milkKgPerDay': 8,
    'latestMeasurement': {
      'weightKg': 420,
      'measuredAt': '2026-12-01T00:00:00Z',
    },
  };
  static const feeds = <Json>[
    {
      'code': 'G',
      'nameBn': 'নেপিয়ার ঘাস',
      'nameEn': 'Napier grass',
      'group': 'GREEN_FODDER',
      'dmPercent': 20,
      'cpPercent': 10,
      'tdnPercent': 55,
      'mainPriceBdtPerKg': 4,
    },
    {
      'code': 'D',
      'nameBn': 'ধানের খড়',
      'nameEn': 'Rice straw',
      'group': 'DRY_ROUGHAGE',
      'dmPercent': 90,
      'cpPercent': 4,
      'tdnPercent': 40,
      'mainPriceBdtPerKg': 8,
    },
    {
      'code': 'C',
      'nameBn': 'গমের ভুসি',
      'nameEn': 'Wheat bran',
      'group': 'ENERGY_CONCENTRATE',
      'dmPercent': 90,
      'cpPercent': 15,
      'tdnPercent': 70,
      'mainPriceBdtPerKg': 35,
    },
    {
      'code': 'M',
      'nameBn': 'খনিজ মিশ্রণ',
      'nameEn': 'Mineral mix',
      'group': 'MINERAL',
      'dmPercent': 95,
      'cpPercent': 0,
      'tdnPercent': 0,
      'mainPriceBdtPerKg': 90,
    },
  ];
  static Json get result => {
    'coefficientVersion': 'sample',
    'weight': {'measuredAt': '2026-12-01T00:00:00Z'},
    'rations': {
      'recommended': 'BALANCED',
      'rations': [
        for (final tier in ['ECONOMY', 'BALANCED', 'HIGH'])
          {
            'tier': tier,
            'qualified': true,
            'safety': {
              'blocked': false,
              'roughagePercentDm': 55,
              'concentratePercentDm': 45,
            },
            'result': {
              'totals': {'costTk': 280},
              'lines': [
                {'code': 'G', 'nameBn': 'নেপিয়ার ঘাস', 'asFedKg': 12},
                {'code': 'D', 'nameBn': 'ধানের খড়', 'asFedKg': 3},
                {'code': 'C', 'nameBn': 'গমের ভুসি', 'asFedKg': 4},
              ],
            },
          },
      ],
    },
    'nutrition': {
      for (final tier in ['ECONOMY', 'BALANCED', 'HIGH'])
        tier: {
          'rows': [
            {'labelBn': 'প্রোটিন', 'state': 'OK'},
          ],
        },
    },
    'pdProducts': {
      'fixed': [
        {
          'code': 'PD_SAMPLE',
          'nameBn': 'নমুনা PD পণ্য',
          'gramsPerDay': 50,
          'priceEstimated': true,
        },
      ],
      'warnings': [],
    },
  };
  AuthApi createAuth() =>
      AuthApi(baseUrl: '', storage: FixtureTokens(), transport: transport);
  Future<dynamic> transport(
    String method,
    String path,
    Json? body,
    String? token,
  ) async {
    calls.add('$method $path');
    final uri = Uri.parse(path);
    final p = uri.path;
    if (scene == 'unavailable' && p == '/feed/farm-list') {
      throw const ApiException(
        'Sample unavailable',
        statusCode: 503,
        code: 'NO_ACTIVE_REQUIREMENT_SET',
      );
    }
    if (scene == 'error' && p == '/feed/farm-list') {
      throw const ApiException('Sample error', statusCode: 500);
    }
    final codes = scene == 'library-empty' ? <String>[] : ['G', 'D', 'C', 'M'];
    final Json data;
    if (p == '/animals') {
      data = {
        'animals': [animal],
      };
    } else if (p == '/feed/ingredients') {
      data = {'items': feeds};
    } else if (p == '/feed/farm-list' || p == '/feed/farm-list/add') {
      data = {
        'codes': body?['codes'] ?? codes,
        'custom': [],
        'prices': {},
        'own': codes,
        'buy': [],
        'preferred': [],
        'limited': [],
        'unavailable': [],
        'inferred': [],
        'updatedAt': '2026-12-01T00:00:00Z',
      };
    } else if (p == '/animals/sample-cow/weight') {
      final status = scene == 'weight-missing'
          ? 'MISSING'
          : scene == 'weight-stale'
          ? 'STALE'
          : 'OK';
      data = {
        'animalId': 'sample-cow',
        'purpose': 'FEED',
        'current': {
          'status': method == 'POST' ? 'OK' : status,
          'validDays': 30,
          if (status != 'MISSING' || method == 'POST')
            'kg': body?['weightKg'] ?? 420,
          if (status != 'MISSING') 'measuredAt': '2026-12-01T00:00:00Z',
        },
        'history': [],
        'rules': {},
      };
    } else if (p == '/feed/rations') {
      data = scene == 'add-feeds' || scene == 'target-high'
          ? {
              'rations': {'rations': []},
              'advice': {
                'kind': scene == 'add-feeds' ? 'ADD_FEEDS' : 'TARGET_TOO_HIGH',
                'messageBn': 'নমুনা খাবারের তথ্য যাচাই করুন।',
                if (scene == 'target-high') 'maxMilkKgPerDay': 8,
                'addFeeds': [feeds[1]],
              },
            }
          : result;
    } else if (p == '/feed/plan/sample-cow') {
      data = {
        'plan': scene == 'active-none'
            ? null
            : {
                'id': 'sample-plan',
                'livestockId': 'sample-cow',
                'selectedTier': 'BALANCED',
                'costBdtPerDay': 280,
                'status': scene == 'suspended' ? 'SUSPENDED' : 'ACTIVE',
                'ration': {
                  'lines': [
                    {'code': 'G', 'nameBn': 'নেপিয়ার ঘাস', 'asFedKg': 12},
                  ],
                },
              },
        'review': {
          'severity': scene == 'suspended'
              ? 'HARD'
              : scene == 'active-soft'
              ? 'SOFT'
              : 'NONE',
          'suspended': scene == 'suspended',
          'reasonsBn': ['নমুনা পর্যালোচনার কারণ'],
        },
        'lock': {'locked': scene == 'active-soft'},
        'lockReasons': {},
        'changeover': false,
      };
    } else if (p == '/feed/plan/sample-cow/nutrition') {
      data = {
        'plan': {},
        'nutrition': {'rows': []},
      };
    } else if (p == '/feed/pd-products/PD_SAMPLE') {
      data = {
        'item': {
          'code': 'PD_SAMPLE',
          'nameBn': 'নমুনা PD পণ্য',
          'farmer': {
            'howToFeedBn': ['নমুনা নির্দেশনা'],
          },
        },
      };
    } else if (p == '/feed/plan' || p == '/feed/draft') {
      data = {'savedAt': '2026-12-20T00:00:00Z'};
    } else {
      throw StateError('Unimplemented fixture: $method $path');
    }
    return {'ok': true, 'data': data};
  }
}
