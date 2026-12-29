import 'package:flutter_test/flutter_test.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/features/auth/secure_token_storage.dart';
import 'package:pranidoctor_user/features/shop/shop.dart';

class _Store implements TokenStore {
  @override
  Future<void> clear() async {}

  @override
  Future<String?> readAccessToken() async => 'test-access';

  @override
  Future<String?> readRefreshToken() async => 'test-refresh';

  @override
  Future<void> write({
    required String accessToken,
    String? refreshToken,
  }) async {}
}

/// The shop replies in the `{ ok, data }` envelope; [ShopApi] must unwrap it, or every screen
/// draws its header over an empty body (found on the emulator, not by the fixture tests).
void main() {
  test('ShopApi.unwraps the ok/data envelope', () async {
    final api = AuthApi(
      baseUrl: 'http://test',
      storage: _Store(),
      transport: (method, path, body, token) async => {
        'ok': true,
        'data': {
          'departments': [
            {
              'key': 'medicine',
              'nameBn': 'ওষুধ',
              'nameEn': 'Medicine',
              'drawing': 'medicine.png',
              'count': 10,
              'subs': const <Object>[],
            },
          ],
          'shelves': const <Object>[],
          'delivery': {'feeBdt': 60, 'freeOverBdt': 1000},
          'paymentMethods': ['COD'],
        },
      },
    );
    final home = await ShopApi(api).home();
    expect(home.departments.single.key, 'medicine');
    expect(home.deliveryFeeBdt, 60);
    expect(home.paymentMethods, ['COD']);
  });

  test('ShopApi.refuses a reply without an ok envelope', () async {
    final api = AuthApi(
      baseUrl: 'http://test',
      storage: _Store(),
      transport: (method, path, body, token) async => {'departments': []},
    );
    expect(ShopApi(api).home(), throwsA(isA<FormatException>()));
  });
}
