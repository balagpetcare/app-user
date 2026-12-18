import 'package:flutter_test/flutter_test.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/features/auth/secure_token_storage.dart';

class _Store implements TokenStore {
  String? token = 'session-a';
  @override
  Future<String?> readAccessToken() async => token;
  @override
  Future<String?> readRefreshToken() async => null;
  @override
  Future<void> clear() async => token = null;
  @override
  Future<void> write({
    required String accessToken,
    String? refreshToken,
  }) async => token = accessToken;
}

void main() {
  test(
    'catalog requests are coalesced and cleared on session change',
    () async {
      final store = _Store();
      var calls = 0;
      final api = AuthApi(
        baseUrl: '',
        storage: store,
        transport: (method, path, body, token) async {
          if (method == 'POST') return null;
          calls++;
          return {
            'ok': true,
            'data': {
              'items': [
                {'id': 'item-$calls'},
              ],
            },
          };
        },
      );
      final results = await Future.wait([
        api.discoveryCatalog('cat', 'ONLINE'),
        api.discoveryCatalog('cat', 'ONLINE'),
      ]);
      expect(calls, 1);
      (results.first['items'] as List).clear();
      expect(
        (await api.discoveryCatalog('cat', 'ONLINE'))['items'],
        isNotEmpty,
      );
      expect(calls, 1);
      store.token = 'session-b';
      await api.discoveryCatalog('cat', 'ONLINE');
      expect(calls, 2);
      await api.logout();
      await expectLater(
        api.discoveryCatalog('cat', 'ONLINE'),
        throwsA(isA<ApiException>()),
      );
    },
  );
}
