import 'package:flutter_test/flutter_test.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/features/auth/secure_token_storage.dart';

class _Store implements TokenStore {
  @override
  Future<String?> readAccessToken() async => 'test-access';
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

void main() {
  test('telemedicine uses authenticated raw API responses', () async {
    final api = AuthApi(
      baseUrl: 'http://test',
      storage: _Store(),
      transport: (method, path, body, token) async {
        expect(path, '/api/telemed/chat/inbox');
        expect(token, 'test-access');
        return {'conversations': []};
      },
    );
    expect(await api.telemedRequest('GET', '/api/telemed/chat/inbox'), {
      'conversations': [],
    });
    await expectLater(
      api.telemedRequest('GET', '/api/mobile/me'),
      throwsArgumentError,
    );
  });
}
