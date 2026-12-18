import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/features/auth/secure_token_storage.dart';
import 'package:pranidoctor_user/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AuthFlowStore implements TokenStore {
  @override
  Future<void> clear() async {}
  @override
  Future<String?> readAccessToken() async => 'test-token';
  @override
  Future<String?> readRefreshToken() async => 'test-refresh';
  @override
  Future<void> write({
    required String accessToken,
    String? refreshToken,
  }) async {}
}

class AuthFlowFixture {
  final calls = <(String, Map<String, dynamic>?)>[];
  bool failSend = false;
  bool failMe = false;
  int? registerFailure;
  late final api = AuthApi(
    baseUrl: 'http://test',
    storage: AuthFlowStore(),
    transport: (method, path, body, token) async {
      calls.add((path, body));
      if (path == '/auth/register' && registerFailure != null) {
        throw ApiException('Registration failed', statusCode: registerFailure);
      }
      if (path == '/me' && failMe) {
        throw const ApiException('Profile unavailable', statusCode: 503);
      }
      if (failSend && path == '/auth/password/forgot') {
        throw const ApiException('Unavailable', statusCode: 503);
      }
      final data = switch (path) {
        '/auth/password/forgot' => {'sent': true, 'ttlSeconds': 600},
        '/auth/password/reset' => {'reset': true},
        '/auth/register' || '/auth/login' => {
          'accessToken': 'test-token',
          'refreshToken': 'test-refresh',
        },
        '/me' => {'id': 'test', 'name': 'Test Farmer', 'phone': ''},
        _ => throw StateError(path),
      };
      return {'ok': true, 'data': data};
    },
  );
  Future<AppController> controller([
    AppLanguage language = AppLanguage.english,
  ]) async =>
      AppController(await SharedPreferences.getInstance(), authApi: api)
        ..language = language;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    for (final entry in {
      'NotoSansBengali': 'assets/fonts/NotoSansBengali.ttf',
      'MaterialIcons': 'fonts/MaterialIcons-Regular.otf',
    }.entries) {
      await (FontLoader(
        entry.key,
      )..addFont(rootBundle.load(entry.value))).load();
    }
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  Future<void> reveal(WidgetTester tester, Finder finder) async {
    await tester.pumpAndSettle();
    if (finder.evaluate().isEmpty) {
      await tester.scrollUntilVisible(
        finder,
        350,
        scrollable: find.byType(Scrollable).first,
      );
    } else {
      await tester.ensureVisible(finder);
    }
    await tester.pumpAndSettle();
  }

  testWidgets(
    'mobile registration requires matching passwords and sends no OTP',
    (tester) async {
      final fixture = AuthFlowFixture();
      final controller = await fixture.controller();
      await tester.pumpWidget(
        MaterialApp(
          home: AuthScreen(controller: controller, initialRegister: true),
        ),
      );
      await tester.pumpAndSettle();
      final fields = find.byType(TextFormField);
      expect(fields, findsNWidgets(4));
      await tester.enterText(fields.at(0), 'Test Farmer');
      await tester.enterText(fields.at(1), '০১৭০০০০০০০০');
      await tester.enterText(fields.at(2), 'Password8');
      await tester.enterText(fields.at(3), 'Password9');
      tester.testTextInput.hide();
      await reveal(tester, find.text('Create account'));
      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();
      expect(find.text('Passwords do not match.'), findsOneWidget);
      expect(fixture.calls, isEmpty);
      await tester.enterText(fields.at(3), 'Password8');
      tester.testTextInput.hide();
      await reveal(tester, find.text('Create account'));
      await tester.tap(find.text('Create account'));
      await tester.pumpAndSettle();
      expect(fixture.calls.map((c) => c.$1), ['/auth/register', '/me']);
      expect(fixture.calls.first.$2, {
        'name': 'Test Farmer',
        'mobile': '01700000000',
        'password': 'Password8',
      });
    },
  );

  testWidgets(
    'registration errors identify duplicates and recover after profile failure',
    (tester) async {
      final fixture = AuthFlowFixture()..registerFailure = 409;
      final controller = await fixture.controller();
      await tester.pumpWidget(
        MaterialApp(
          home: AuthScreen(controller: controller, initialRegister: true),
        ),
      );
      await tester.pumpAndSettle();
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), 'Test Farmer');
      await tester.enterText(fields.at(1), 'farmer@example.test');
      await tester.enterText(fields.at(2), 'Password8');
      await tester.enterText(fields.at(3), 'Password8');
      tester.testTextInput.hide();
      final create = find.text('Create account');
      await reveal(tester, create);
      await tester.tap(create);
      await tester.pumpAndSettle();
      expect(
        find.text('An account already uses this contact. Sign in instead.'),
        findsOneWidget,
      );
      fixture.registerFailure = null;
      fixture.failMe = true;
      await reveal(tester, create);
      await tester.tap(create);
      await tester.pumpAndSettle();
      expect(
        find.text('Your account was created. Please sign in to continue.'),
        findsOneWidget,
      );
      expect(find.text('Sign in'), findsWidgets);
    },
  );

  for (final id in ['farmer@example.test', '01700000000']) {
    testWidgets('recovery sends and resets via the selected channel', (
      tester,
    ) async {
      final fixture = AuthFlowFixture();
      final controller = await fixture.controller();
      await tester.pumpWidget(
        MaterialApp(
          home: PasswordRecoveryScreen(
            controller: controller,
            initialIdentifier: id,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Send code'));
      await tester.pumpAndSettle();
      expect(fixture.calls.single.$2, {
        'identifier': id,
        'channel': id.contains('@') ? 'email' : 'sms',
      });
      final fields = find.byType(TextFormField);
      await tester.enterText(fields.at(0), '১২৩৪৫৬');
      await tester.enterText(fields.at(1), 'Password8');
      await tester.enterText(fields.at(2), 'Password8');
      tester.testTextInput.hide();
      await reveal(tester, find.text('Reset password'));
      await tester.tap(find.text('Reset password'));
      await tester.pumpAndSettle();
      expect(fixture.calls.last.$1, '/auth/password/reset');
      expect(fixture.calls.last.$2, {
        'identifier': id,
        'code': '123456',
        'newPassword': 'Password8',
      });
    });
  }

  testWidgets(
    'recovery is reachable from sign in and can retry a failed request',
    (tester) async {
      final fixture = AuthFlowFixture()..failSend = true;
      final controller = await fixture.controller();
      await tester.pumpWidget(
        MaterialApp(home: AuthScreen(controller: controller)),
      );
      await tester.pumpAndSettle();
      final link = find.text('Forgot password?');
      await reveal(tester, link);
      await tester.tap(link);
      await tester.pumpAndSettle();
      await tester.enterText(
        find.byType(TextFormField).first,
        'farmer@example.test',
      );
      tester.testTextInput.hide();
      final send = find.text('Send code');
      await reveal(tester, send);
      await tester.tap(send);
      await tester.pumpAndSettle();
      expect(
        find.text('Could not request a code. Try again later.'),
        findsOneWidget,
      );
      fixture.failSend = false;
      await reveal(tester, send);
      await tester.tap(send);
      await tester.pumpAndSettle();
      expect(find.text('Set a new password'), findsOneWidget);
    },
  );

  testWidgets('keyboard insets keep registration focused on the form', (
    tester,
  ) async {
    final controller = await AuthFlowFixture().controller();
    await tester.pumpWidget(
      MaterialApp(
        home: AuthScreen(controller: controller, initialRegister: true),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsOneWidget);
    tester.view.viewInsets = const FakeViewPadding(bottom: 250);
    addTearDown(tester.view.resetViewInsets);
    await tester.pumpAndSettle();
    expect(find.byType(Image), findsNothing);
    final contact = find.byType(TextFormField).at(1);
    await reveal(tester, contact);
    await tester.enterText(contact, 'farmer@example.test');
    expect(tester.takeException(), isNull);
  });

  for (final width in [320, 360, 393, 720]) {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      for (final language in AppLanguage.values) {
        testWidgets('auth visuals $width ${brightness.name} ${language.name}', (
          tester,
        ) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width.toDouble(), 800);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);
          final controller = await AuthFlowFixture().controller(language);
          final boundary = GlobalKey();
          Future<void> capture(String name) async {
            expect(tester.takeException(), isNull);
            if (const bool.fromEnvironment('PD_AUTH_CAPTURE')) {
              await tester.runAsync(() async {
                final render =
                    boundary.currentContext!.findRenderObject()
                        as RenderRepaintBoundary;
                final image = await render.toImage(pixelRatio: 1);
                final bytes = await image.toByteData(
                  format: ui.ImageByteFormat.png,
                );
                final dir = Directory('../reports/auth-flow-visual')
                  ..createSync(recursive: true);
                File(
                  '${dir.path}/$name-$width-${brightness.name}-${language.name}.png',
                ).writeAsBytesSync(bytes!.buffer.asUint8List());
                image.dispose();
              });
            }
          }

          Future<void> show(Widget screen, String name) async {
            await tester.pumpWidget(
              MaterialApp(
                key: ValueKey(name),
                theme: PraniDoctorUserApp.themeFor(brightness),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: TextScaler.linear(
                      language == AppLanguage.bengali ? 1.3 : 1,
                    ),
                  ),
                  child: RepaintBoundary(key: boundary, child: child!),
                ),
                home: screen,
              ),
            );
            await tester.pumpAndSettle();
            await capture(name);
          }

          await show(AuthScreen(controller: controller), 'login');
          await show(
            AuthScreen(controller: controller, initialRegister: true),
            'register',
          );
          final contact = find.byType(TextFormField).at(1);
          await reveal(tester, contact);
          await tester.enterText(contact, 'farmer@example.test');
          await tester.pumpAndSettle();
          await capture('register-active');
          await show(
            PasswordRecoveryScreen(controller: controller),
            'recovery',
          );
          await show(
            PasswordRecoveryScreen(
              controller: controller,
              initialIdentifier: 'farmer@example.test',
            ),
            'recovery-entry',
          );
          final send = find.text(
            language == AppLanguage.bengali ? 'কোড পাঠান' : 'Send code',
          );
          await reveal(tester, send);
          await tester.tap(send);
          await tester.pumpAndSettle();
          expect(
            find.text(
              language == AppLanguage.bengali
                  ? 'নতুন পাসওয়ার্ড দিন'
                  : 'Set a new password',
            ),
            findsOneWidget,
          );
          await tester.drag(find.byType(ListView), const Offset(0, 1800));
          await tester.pumpAndSettle();
          await capture('recovery-code');
        });
      }
    }
  }
}
