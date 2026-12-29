import 'package:flutter_test/flutter_test.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/features/auth/secure_token_storage.dart';

class _Token implements TokenStore {
  @override
  Future<String?> readAccessToken() async => 'token';

  @override
  dynamic noSuchMethod(Invocation invocation) => null;
}

/// The app refuses any route missing from its own list before it reaches the
/// server, and the page tests use a fixture that skips that list. A page can
/// therefore pass its tests and still never work on a phone; these are the
/// writes the farm pages make.
const _writes = <(String, String)>[
  ('POST', '/feed/section-formula'),
  ('POST', '/feed/mix'),
  ('POST', '/feed/today'),
  ('POST', '/feed/analyze'),
  ('POST', '/feed/quick-check'),
  ('POST', '/feed/plan'),
  ('POST', '/feed/farm-list/add'),
  ('PUT', '/feed/farm-list'),
  ('POST', '/feed/store/ledger'),
  ('POST', '/farm-ops/farms/farm-1/animals/animal-1/sex'),
  ('POST', '/farm-ops/farms/farm-1/animals/animal-1/stage'),
  ('POST', '/farm-ops/farms/farm-1/animals/animal-1/reproduction'),
  ('POST', '/farm-ops/farms/farm-1/stages/bulk'),
  ('POST', '/farm-ops/farms/farm-1/sheds/assign'),
  ('POST', '/farm-ops/farms/farm-1/payroll/member-1/attendance'),
  ('POST', '/animals/animal-1/weight'),
  ('POST', '/animals/animal-1/weight/preview'),
  ('POST', '/animals/animal-1/photos'),
  ('PATCH', '/animals/animal-1/deactivate'),
  ('POST', '/milk'),
  ('POST', '/site/sections'),
  ('PUT', '/site'),
  ('GET', '/feed/section-formula?farmId=farm-1&group=DAIRY&members=1'),
  ('GET', '/feed/section-formula/check?farmId=farm-1&group=DAIRY'),
  ('GET', '/feed/milk-calves?farmId=farm-1'),
  ('GET', '/feed/farm-plan?farmId=farm-1'),
  ('GET', '/farm-ops/farms/farm-1/herd-status'),
  ('GET', '/animals?unassigned=true'),
  ('PATCH', '/animals/animal-1'),
];

void main() {
  for (final (method, path) in _writes) {
    test('$method $path reaches the server', () async {
      final sent = <String>[];
      final api = AuthApi(
        baseUrl: 'http://localhost',
        storage: _Token(),
        transport: (m, p, body, token) async {
          sent.add('$m $p');
          return {'ok': true, 'data': <String, dynamic>{}};
        },
      );
      await api.planningRequest(method, path);
      expect(sent, ['$method $path']);
    });
  }
}
