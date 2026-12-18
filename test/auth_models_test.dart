import 'package:flutter_test/flutter_test.dart';
import 'package:pranidoctor_user/features/auth/auth_models.dart';

void main() {
  test('token DTO parses required and optional tokens', () {
    final tokens = AuthTokens.fromJson({
      'accessToken': 'access',
      'refreshToken': 'refresh',
    });
    expect(tokens.accessToken, 'access');
    expect(tokens.refreshToken, 'refresh');
  });

  test('token DTO rejects missing access token', () {
    expect(() => AuthTokens.fromJson({}), throwsFormatException);
  });

  test('user DTO parses backend profile fields', () {
    final user = AuthUser.fromJson({
      'id': 'u1',
      'name': 'Rahim',
      'phone': '01700000000',
      'email': null,
      'locale': 'bn-BD',
      'role': 'customer',
      'profileComplete': false,
    });
    expect(user.name, 'Rahim');
    expect(user.phone, '01700000000');
    expect(user.role, 'customer');
  });

  test('response envelope rejects error envelope', () {
    expect(() => authObject({'ok': false, 'error': {}}), throwsFormatException);
    expect(
      authObject({
        'ok': true,
        'data': {'sent': true},
      })['sent'],
      true,
    );
  });
}
