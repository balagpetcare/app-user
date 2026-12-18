import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/features/auth/secure_token_storage.dart';
import 'package:pranidoctor_user/main.dart'
    show AppController, AppLanguage, AuthScreen, PraniDoctorUserApp;
import 'package:shared_preferences/shared_preferences.dart';

class TestTokenStore implements TokenStore {
  String? access = 'access';
  String? refresh = 'refresh';
  @override
  Future<void> clear() async {
    access = null;
    refresh = null;
  }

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
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));
  testWidgets('profile navigation opens the authentication entry point', (
    tester,
  ) async {
    final controller = await AppController.load();
    await tester.pumpWidget(PraniDoctorUserApp(controller: controller));
    await tester.tap(find.byTooltip('প্রোফাইল'));
    await tester.pumpAndSettle();
    expect(find.text('অতিথি ব্যবহারকারী'), findsOneWidget);
    expect(find.text('লগইন / নিবন্ধন'), findsOneWidget);
  });
  test('concurrent refresh requests share one rotation', () async {
    final store = TestTokenStore();
    var rotations = 0;
    final api = AuthApi(
      baseUrl: 'http://test',
      storage: store,
      transport: (_, path, _, _) async {
        expect(path, '/auth/refresh');
        rotations++;
        await Future<void>.delayed(Duration.zero);
        return {
          'ok': true,
          'data': {'accessToken': 'new', 'refreshToken': 'new-r'},
        };
      },
    );
    await Future.wait([api.refreshSession(), api.refreshSession()]);
    expect(rotations, 1);
    expect(store.refresh, 'new-r');
  });
  test(
    'refresh preserves tokens on a network failure and clears rejected tokens',
    () async {
      final store = TestTokenStore();
      var status = 0;
      final api = AuthApi(
        baseUrl: 'http://test',
        storage: store,
        transport: (_, _, _, _) async =>
            throw ApiException('Refresh failed', statusCode: status),
      );
      await expectLater(api.refreshSession(), throwsA(isA<ApiException>()));
      expect(store.access, 'access');
      status = 401;
      await expectLater(api.refreshSession(), throwsA(isA<ApiException>()));
      expect(store.access, isNull);
    },
  );
  test(
    'credential change clears both tokens after server confirmation',
    () async {
      final store = TestTokenStore();
      final api = AuthApi(
        baseUrl: 'http://test',
        storage: store,
        transport: (method, path, body, token) async {
          expect(method, 'PATCH');
          expect(path, '/me');
          expect(token, 'access');
          expect(body, {
            'mobile': '01700000000',
            'currentPassword': 'password',
          });
          return {
            'ok': true,
            'data': {'reauthenticationRequired': true},
          };
        },
      );
      await api.changeCredentials(
        mobile: '01700000000',
        currentPassword: 'password',
      );
      expect(store.access, isNull);
      expect(store.refresh, isNull);
    },
  );

  test('failed credential change preserves session', () async {
    final store = TestTokenStore();
    final api = AuthApi(
      baseUrl: 'http://test',
      storage: store,
      transport: (_, _, _, _) async =>
          throw const ApiException('Invalid password', statusCode: 401),
    );
    await expectLater(
      api.changeCredentials(
        email: 'test@example.test',
        currentPassword: 'wrong',
      ),
      throwsA(isA<ApiException>()),
    );
    expect(store.access, 'access');
  });

  testWidgets('registration validates and submits optional identifiers', (
    tester,
  ) async {
    final store = TestTokenStore();
    final calls = <String>[];
    final api = AuthApi(
      baseUrl: 'http://test',
      storage: store,
      transport: (method, path, body, token) async {
        calls.add(path);
        if (path == '/auth/register') {
          expect(body?['email'], 'test@example.test');
          expect(body?.containsKey('mobile'), false);
          return {
            'ok': true,
            'data': {'accessToken': 'new', 'refreshToken': 'new-r'},
          };
        }
        return {
          'ok': true,
          'data': {'id': '1', 'name': 'Test', 'phone': ''},
        };
      },
    );
    final controller = AppController(
      await SharedPreferences.getInstance(),
      authApi: api,
    )..language = AppLanguage.english;
    await tester.pumpWidget(
      MaterialApp(home: AuthScreen(controller: controller)),
    );
    await tester.scrollUntilVisible(
      find.text('Create a new account'),
      350,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('Create a new account'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Create account'),
      350,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(0), 'Test');
    await tester.enterText(fields.at(1), 'test@example.test');
    await tester.enterText(fields.at(2), 'Password8');
    await tester.enterText(fields.at(3), 'Password8');
    tester.testTextInput.hide();
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('Create account'),
      350,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Create account'));
    await tester.pumpAndSettle();
    expect(calls, ['/auth/register', '/me']);
    expect(controller.user?.name, 'Test');
  });
}
