import 'package:flutter_test/flutter_test.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/features/auth/auth_state.dart';
import 'package:pranidoctor_user/features/auth/secure_token_storage.dart';

class FakeStore implements TokenStore {
  String? access = 'old-access';
  String? refresh = 'old-refresh';
  @override
  Future<String?> readAccessToken() async => access;
  @override
  Future<String?> readRefreshToken() async => refresh;
  @override
  Future<void> write({
    required String accessToken,
    String? refreshToken,
  }) async {
    access = accessToken;
    refresh = refreshToken;
  }

  @override
  Future<void> clear() async {
    access = null;
    refresh = null;
  }
}

void main() {
  test('auth state loads user and logs out', () async {
    final store = FakeStore();
    final api = AuthApi(
      baseUrl: 'http://test',
      storage: store,
      transport: (method, path, body, token) async {
        if (path == '/me') {
          return {
            'ok': true,
            'data': {
              'id': '1',
              'name': 'Rahim',
              'phone': '017',
              'role': 'customer',
            },
          };
        }
        return {
          'ok': true,
          'data': {'message': 'Logged out successfully'},
        };
      },
    );
    final session = AuthSession(api);
    await session.load();
    expect(session.state.user?.name, 'Rahim');
    await session.logout();
    expect(session.state.user, isNull);
  });

  test('refresh response replaces both stored tokens', () async {
    final store = FakeStore();
    final api = AuthApi(
      baseUrl: 'http://test',
      storage: store,
      transport: (method, path, body, token) async {
        if (path == '/me') {
          return {
            'ok': false,
            'error': {'message': 'expired'},
          };
        }
        return {
          'ok': true,
          'data': {'accessToken': 'new-access', 'refreshToken': 'new-refresh'},
        };
      },
    );
    await api.refreshSession();
    expect(store.access, 'new-access');
    expect(store.refresh, 'new-refresh');
  });
}
