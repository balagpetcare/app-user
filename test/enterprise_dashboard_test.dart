import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/features/auth/auth_models.dart';
import 'package:pranidoctor_user/features/auth/secure_token_storage.dart';
import 'package:pranidoctor_user/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

class DashboardTestStore implements TokenStore {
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

class DashboardFixture {
  final calls = <String>[];
  bool fail = false;
  bool read = false;
  final settings = <String, dynamic>{
    'pushEnabled': true,
    'treatmentReminderEnabled': true,
    'vaccineReminderEnabled': true,
    'orderServiceEnabled': true,
    'marketingEnabled': false,
  };
  Completer<void>? delay;

  Future<dynamic> request(
    String method,
    String path,
    Map<String, dynamic>? body,
    String? token,
  ) async {
    calls.add('$method $path');
    if (delay != null) await delay!.future;
    if (fail) throw const ApiException('Offline');
    final Map<String, dynamic> data;
    if (path == '/profile/dashboard-context') {
      data = {
        'farmSummary': {'animalCount': 12, 'activeAnimalCount': 10},
      };
    } else if (path.startsWith('/notifications?')) {
      data = {
        'items': [
          {
            'title': 'Visit update',
            'body': 'Your visit is scheduled.',
            'readAt': read ? '2026-12-17T00:00:00Z' : null,
          },
        ],
        'total': 1,
      };
    } else if (path == '/notifications/settings') {
      if (method == 'PUT' && body != null) settings.addAll(body);
      data = {'settings': Map<String, dynamic>.from(settings)};
    } else if (path.startsWith('/providers/doctors?')) {
      data = {
        'doctors': [
          {'id': 'doctor-1', 'name': 'Test Doctor', 'areaText': 'Dhaka'},
        ],
        'pagination': {'hasMore': false},
      };
    } else if (path == '/notifications/read-all' && method == 'PATCH') {
      read = true;
      data = {'updatedCount': 1};
    } else {
      throw StateError('Unexpected test request');
    }
    return {'ok': true, 'data': data};
  }
}

Future<AppController> makeController(DashboardFixture fixture) async {
  final prefs = await SharedPreferences.getInstance();
  return AppController(
    prefs,
    authApi: AuthApi(
      baseUrl: 'http://test',
      storage: DashboardTestStore(),
      transport: fixture.request,
    ),
  );
}

const testUser = AuthUser(id: 'customer-1', name: 'Test Farmer', phone: '');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final font = FontLoader('NotoSansBengali')
      ..addFont(rootBundle.load('assets/fonts/NotoSansBengali.ttf'));
    await font.load();
    final icons = FontLoader('MaterialIcons')
      ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
    await icons.load();
  });
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets(
    'guest makes no private requests; signed in dashboard and inbox use contracts',
    (tester) async {
      final fixture = DashboardFixture();
      final controller = await makeController(fixture);
      await tester.pumpWidget(PraniDoctorUserApp(controller: controller));
      await tester.pumpAndSettle();
      expect(fixture.calls, isEmpty);
      await controller.setUser(testUser);
      await tester.pumpAndSettle();
      expect(find.text('12'), findsOneWidget);
      expect(find.text('10'), findsOneWidget);
      await tester.tap(find.text('ইনবক্স').last);
      await tester.pumpAndSettle();
      expect(find.text('Visit update'), findsOneWidget);
      await tester.tap(find.text('সব পড়া হয়েছে চিহ্নিত করুন'));
      await tester.pumpAndSettle();
      expect(fixture.read, isTrue);
      expect(find.text('অপঠিত'), findsNothing);
      expect(fixture.calls, contains('PATCH /notifications/read-all'));
      controller.clearUser();
      await tester.pumpAndSettle();
      expect(find.text('Visit update'), findsNothing);
    },
  );

  testWidgets(
    'dashboard errors can be retried and stale responses are discarded',
    (tester) async {
      final fixture = DashboardFixture()..fail = true;
      final controller = await makeController(fixture)
        ..user = testUser;
      await tester.pumpWidget(PraniDoctorUserApp(controller: controller));
      await tester.pumpAndSettle();
      expect(find.text('আবার চেষ্টা করুন'), findsWidgets);
      fixture.fail = false;
      fixture.delay = Completer<void>();
      await tester.tap(find.text('আবার চেষ্টা করুন').first);
      await tester.pump();
      expect(find.byType(CircularProgressIndicator), findsWidgets);
      controller.clearUser();
      await tester.pump();
      fixture.delay!.complete();
      await tester.pumpAndSettle();
      expect(find.text('12'), findsNothing);
      expect(find.text('খামারের তথ্য দেখতে লগইন করুন।'), findsOneWidget);
    },
  );

  testWidgets('service navigation opens the public doctor directory', (
    tester,
  ) async {
    final fixture = DashboardFixture();
    final controller = await makeController(fixture);
    await tester.pumpWidget(PraniDoctorUserApp(controller: controller));
    await tester.tap(find.text('সেবা').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('ডাক্তারের পরামর্শ'));
    await tester.pumpAndSettle();
    expect(find.text('Test Doctor'), findsOneWidget);
    expect(fixture.calls, contains('GET /providers/doctors?limit=20&offset=0'));
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(find.text('ডাক্তারের পরামর্শ'), findsOneWidget);
  });

  testWidgets('notification preferences save the verified setting', (
    tester,
  ) async {
    final fixture = DashboardFixture();
    final controller = await makeController(fixture)
      ..user = testUser;
    await tester.pumpWidget(PraniDoctorUserApp(controller: controller));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('প্রোফাইল'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('সেটিংস'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('সেটিংস'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('টিকার রিমাইন্ডার'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.widgetWithText(SwitchListTile, 'টিকার রিমাইন্ডার'),
        matching: find.byType(Switch),
      ),
    );
    await tester.pumpAndSettle();
    expect(fixture.settings['vaccineReminderEnabled'], isFalse);
    expect(fixture.calls, contains('PUT /notifications/settings'));
  });

  for (final width in [320, 360, 393, 720]) {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      for (final language in AppLanguage.values) {
        testWidgets(
          'dashboard visual $width ${brightness.name} ${language.name}',
          (tester) async {
            tester.view.devicePixelRatio = 1;
            tester.view.physicalSize = Size(width.toDouble(), 800);
            addTearDown(tester.view.resetDevicePixelRatio);
            addTearDown(tester.view.resetPhysicalSize);
            final fixture = DashboardFixture();
            final controller = await makeController(fixture)
              ..language = language
              ..appearance = brightness == Brightness.dark
                  ? AppAppearance.dark
                  : AppAppearance.light;
            final boundary = GlobalKey();
            Future<void> capture(String name) async {
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
              if (const bool.fromEnvironment('PD_DASHBOARD_CAPTURE')) {
                await tester.runAsync(() async {
                  final render =
                      boundary.currentContext!.findRenderObject()
                          as RenderRepaintBoundary;
                  final image = await render.toImage(pixelRatio: 1);
                  final bytes = await image.toByteData(
                    format: ui.ImageByteFormat.png,
                  );
                  final directory = Directory('../reports/dashboard-visual')
                    ..createSync(recursive: true);
                  File(
                    '${directory.path}/$name-$width-${brightness.name}-${language.name}.png',
                  ).writeAsBytesSync(bytes!.buffer.asUint8List());
                  image.dispose();
                });
              }
            }

            await tester.pumpWidget(
              MediaQuery(
                data: MediaQueryData(
                  size: Size(width.toDouble(), 800),
                  textScaler: TextScaler.linear(
                    language == AppLanguage.bengali ? 1.3 : 1,
                  ),
                ),
                child: RepaintBoundary(
                  key: boundary,
                  child: PraniDoctorUserApp(controller: controller),
                ),
              ),
            );
            await capture('guest-home');
            await tester.tap(
              find.byTooltip(language == AppLanguage.bengali ? 'মেনু' : 'Menu'),
            );
            await capture('drawer');
            await tester.binding.handlePopRoute();
            await tester.pumpAndSettle();
            await controller.setUser(testUser);
            await capture('customer-home');
            await tester.tap(find.text(T.of(language, 'services')).last);
            await capture('services');
            await tester.tap(find.text(T.of(language, 'vet')));
            await capture('doctor-directory');
            await tester.pageBack();
            await tester.pumpAndSettle();
            await tester.tap(find.text(T.of(language, 'inbox')).last);
            await capture('inbox');
            await tester.tap(find.byTooltip(T.of(language, 'profile')));
            await capture('profile');
            await tester.tap(find.text(T.of(language, 'settings')));
            await capture('settings');
          },
        );
      }
    }
  }
}
