import 'package:flutter_test/flutter_test.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/features/auth/secure_token_storage.dart';

class _Store implements TokenStore {
  @override
  Future<void> clear() async {}
  @override
  Future<String?> readAccessToken() async => 'fixture';
  @override
  Future<String?> readRefreshToken() async => null;
  @override
  Future<void> write({
    required String accessToken,
    String? refreshToken,
  }) async {}
}

void main() {
  test('every farm feed route reaches the transport', () async {
    final seen = <String>[];
    final api = AuthApi(
      baseUrl: 'http://test',
      storage: _Store(),
      transport: (method, path, body, token) async {
        seen.add('$method $path');
        return <String, dynamic>{'ok': true, 'data': <String, dynamic>{}};
      },
    );
    Future<void> call(String method, String path) =>
        api.planningRequest(method, path, body: method == 'GET' ? null : {});

    await call('GET', '/feed/farm-plan?farmId=f1');
    await call('GET', '/feed/ingredients');
    await call('GET', '/feed/farm-list');
    await call('GET', '/feed/mix?farmId=f1');
    await call('GET', '/feed/milk-calves?farmId=f1');
    await call('GET', '/feed/analyze?limit=10');
    await call('GET', '/feed/section-formula/check?farmId=f1');
    await call('GET', '/feed/pd-products/PD_SAMPLE');
    await call('GET', '/feed/plan/p1');
    await call('GET', '/feed/plan/p1/nutrition');
    await call('POST', '/feed/analyze');
    await call('POST', '/feed/draft');
    await call('POST', '/feed/rations');
    await call('POST', '/feed/mix');
    await call('POST', '/feed/plan');
    await call('PUT', '/feed/farm-list');
    await call('PUT', '/feed/store/item');

    expect(seen, hasLength(17));
  });

  test('unknown feed route is still refused', () async {
    final api = AuthApi(
      baseUrl: 'http://test',
      storage: _Store(),
      transport: (method, path, body, token) async => <String, dynamic>{},
    );
    expect(
      () => api.planningRequest('GET', '/feed/secret'),
      throwsArgumentError,
    );
  });
}
