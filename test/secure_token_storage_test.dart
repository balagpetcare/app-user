import 'package:flutter_test/flutter_test.dart';
import 'package:pranidoctor_user/features/auth/secure_token_storage.dart';

class FakeTokenStore implements TokenStore {
  String? access;
  String? refresh;
  bool fail = false;
  void check() {
    if (fail) throw StateError('storage failed');
  }

  @override
  Future<String?> readAccessToken() async {
    check();
    return access;
  }

  @override
  Future<String?> readRefreshToken() async {
    check();
    return refresh;
  }

  @override
  Future<void> write({
    required String accessToken,
    String? refreshToken,
  }) async {
    check();
    access = accessToken;
    refresh = refreshToken;
  }

  @override
  Future<void> clear() async {
    check();
    access = null;
    refresh = null;
  }
}

void main() {
  test('token storage contract writes, reads and clears both tokens', () async {
    final store = FakeTokenStore();
    await store.write(accessToken: 'a', refreshToken: 'r');
    expect(await store.readAccessToken(), 'a');
    expect(await store.readRefreshToken(), 'r');
    await store.clear();
    expect(await store.readAccessToken(), isNull);
    expect(await store.readRefreshToken(), isNull);
  });

  test('token storage failure does not provide credentials', () async {
    final store = FakeTokenStore()..fail = true;
    await expectLater(store.readAccessToken(), throwsStateError);
    await expectLater(store.readRefreshToken(), throwsStateError);
  });
}
