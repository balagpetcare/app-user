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

class FeedTestStore implements TokenStore {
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

class FeedFixture extends AuthApi {
  FeedFixture() : super(baseUrl: 'http://test', storage: FeedTestStore());
  final calls = <(String, String, Map<String, dynamic>?)>[];
  @override
  Future<Map<String, dynamic>> animalWeight(
    String id, {
    double? knownKg,
    bool fattening = false,
  }) async => {
    'current': {'status': 'OK', 'kg': knownKg ?? 400},
  };
  @override
  Future<Map<String, dynamic>> registryGet(String path) async => switch (path) {
    '/farms' => {
      'farms': [
        {'id': 'farm', 'name': 'দুগ্ধ খামার'},
      ],
    },
    '/animals' => {
      'animals': [
        {'id': 'animal', 'farmId': 'farm', 'name': 'গাভী ১'},
      ],
    },
    _ => throw StateError(path),
  };

  @override
  Future<Map<String, dynamic>> feedRequest(
    String method,
    String route, {
    Map<String, String> query = const {},
    Map<String, dynamic>? body,
  }) async {
    calls.add((method, route, body));
    return switch (route) {
      '/feed/farm-list' => {
        'codes': ['grass'],
        'custom': [],
        'prices': <String, dynamic>{},
        'own': ['grass'],
        'buy': [],
        'preferred': [],
        'limited': [],
        'unavailable': [],
      },
      '/feed/ingredients' => {
        'items': [
          {'code': 'grass', 'nameBn': 'নেপিয়ার ঘাস', 'nameEn': 'Napier grass'},
        ],
      },
      '/feed/analyze' => {
        'analysis': {
          'dmKgPerDay': 2,
          'targetDmKgPerDay': 8,
          'nutrients': [
            {'nutrient': 'cp', 'achieved': 10, 'status': 'BELOW_MIN'},
          ],
        },
        'changes': [],
      },
      '/feed/section-formula' => {
        'saved': null,
        if (method == 'POST')
          'formula': {
            'mix': [
              {
                'code': 'grain',
                'nameBn': 'শস্য',
                'kgPerDay': 2,
                'sharePercent': 100,
              },
            ],
            'animals': [
              {'animalId': 'animal', 'label': 'গাভী ১', 'mixKgPerDay': 2},
            ],
          },
        'tiers': [],
      },
      '/feed/today' => {
        'date': '2026-12-17',
        'slots': [
          {
            'index': 0,
            'name': 'সকাল',
            'time': '৭টা',
            'percent': 40,
            'fed': false,
          },
        ],
        'groups': [
          {
            'group': 'DAIRY',
            'labelBn': 'দুধেল গাভী',
            'leftOut': 0,
            'mix': [
              {'code': 'grain', 'nameBn': 'শস্য', 'kgPerDay': 5},
            ],
            'animals': [
              {'label': 'গাভী ১', 'mixKgPerDay': 2, 'roughage': []},
            ],
          },
        ],
        'milkCalves': [],
        'stock': {'short': []},
      },
      '/feed/store' => {
        'items': [
          {
            'code': 'grass',
            'nameBn': 'নেপিয়ার ঘাস',
            'onHandKg': 20,
            'dailyNeedKg': 4,
            'daysLeft': 5,
          },
        ],
        'shopping': [],
      },
      '/feed/store/ledger' => {},
      _ => throw StateError(route),
    };
  }
}

class InterruptedFeedFixture extends FeedFixture {
  bool offline = true;

  @override
  Future<Map<String, dynamic>> registryGet(String path) async {
    if (offline) throw const ApiException('No internet connection.');
    return super.registryGet(path);
  }
}

class ExpiredFeedFixture extends FeedFixture {
  @override
  Future<Map<String, dynamic>> registryGet(String path) async {
    throw const ApiException('Session expired.', statusCode: 401);
  }
}

Future<AppController> fixture(FeedFixture api, AppLanguage language) async =>
    AppController(await SharedPreferences.getInstance(), authApi: api)
      ..language = language
      ..user = const AuthUser(id: 'test', name: 'Test', phone: '000');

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

  testWidgets('farm list recovers after a connection failure', (tester) async {
    final api = InterruptedFeedFixture();
    final controller = await fixture(api, AppLanguage.english);
    await tester.pumpWidget(MaterialApp(
      home: FeedManagementScreen(controller: controller),
    ));
    await tester.pumpAndSettle();
    expect(find.text('Try again'), findsOneWidget);
    expect(controller.user, isNotNull);
    api.offline = false;
    await tester.tap(find.text('Try again'));
    await tester.pumpAndSettle();
    expect(find.text('Try again'), findsNothing);
    expect(find.text('দুগ্ধ খামার'), findsWidgets);
  });

  testWidgets('expired session clears farm data and requests sign in', (
    tester,
  ) async {
    final controller = await fixture(ExpiredFeedFixture(), AppLanguage.english);
    await tester.pumpWidget(MaterialApp(
      home: FeedManagementScreen(controller: controller),
    ));
    await tester.pumpAndSettle();
    expect(controller.user, isNull);
    expect(find.text('Sign in'), findsOneWidget);
    expect(find.text('দুগ্ধ খামার'), findsNothing);
  });

  testWidgets('feed analysis sends actual quantities and authenticated route', (
    tester,
  ) async {
    final api = FeedFixture();
    final controller = await fixture(api, AppLanguage.english);
    await tester.pumpWidget(
      MaterialApp(
        home: FeedWorkspace(
          controller: controller,
          page: 'analyze',
          farmId: 'farm',
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Select an animal'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('গাভী ১').last);
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Napier grass'));
    await tester.tap(find.text('Napier grass'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextFormField).first, '8');
    final amount = find.byType(TextFormField).last;
    await tester.ensureVisible(amount);
    await tester.enterText(amount, '১০');
    final submit = find.text('Analyze ration');
    await tester.ensureVisible(submit);
    await tester.tap(submit);
    await tester.pumpAndSettle();
    expect(api.calls.last.$2, '/feed/analyze');
    expect(api.calls.last.$3?['amounts'], [
      {'code': 'grass', 'asFedKgPerDay': 10.0},
    ]);
    expect(find.text('Analysis results'), findsOneWidget);
  });

  testWidgets('section ration requires confirmation before saving', (
    tester,
  ) async {
    final api = FeedFixture();
    final controller = await fixture(api, AppLanguage.english);
    await tester.pumpWidget(
      MaterialApp(
        home: FeedWorkspace(
          controller: controller,
          page: 'formula',
          farmId: 'farm',
        ),
      ),
    );
    await tester.pumpAndSettle();
    final calculate = find.text('Calculate options');
    await tester.ensureVisible(calculate);
    await tester.tap(calculate);
    await tester.pumpAndSettle();
    expect(api.calls.last.$3?['save'], false);
    final save = find.text('Save this tier');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(api.calls.last.$3?['save'], false);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    expect(api.calls.last.$3?['save'], true);
  });

  testWidgets('feeding confirmation posts the selected slot', (tester) async {
    final api = FeedFixture();
    final controller = await fixture(api, AppLanguage.english);
    await tester.pumpWidget(
      MaterialApp(
        home: FeedWorkspace(
          controller: controller,
          page: 'today',
          farmId: 'farm',
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Mark as fed'));
    await tester.pumpAndSettle();
    expect(api.calls.where((c) => c.$1 == 'POST'), isEmpty);
    await tester.tap(find.text('Confirm'));
    await tester.pumpAndSettle();
    final post = api.calls.firstWhere((c) => c.$1 == 'POST');
    expect(post.$3, {'farmId': 'farm', 'slot': 0, 'fed': true});
  });

  testWidgets('library save retains source and availability fields', (
    tester,
  ) async {
    final api = FeedFixture();
    final controller = await fixture(api, AppLanguage.english);
    await tester.pumpWidget(
      MaterialApp(
        home: FeedWorkspace(controller: controller, page: 'library'),
      ),
    );
    await tester.pumpAndSettle();
    final save = find.text('Save feed library');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    final put = api.calls.firstWhere((c) => c.$1 == 'PUT');
    expect(put.$3?['own'], ['grass']);
    expect(put.$3?['unavailable'], isEmpty);
  });

  for (final width in [320, 360, 393, 720]) {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      for (final language in [AppLanguage.bengali, AppLanguage.english]) {
        testWidgets('feed visual $width ${brightness.name} ${language.name}', (
          tester,
        ) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width.toDouble(), 800);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final controller = await fixture(FeedFixture(), language);
          final boundary = GlobalKey();
          for (final page in [
            'hub',
            'library',
            'analyze',
            'formula',
            'stock',
            'today',
          ]) {
            final screen = page == 'hub'
                ? FeedManagementScreen(controller: controller)
                : FeedWorkspace(
                    key: ValueKey(page),
                    controller: controller,
                    page: page,
                    farmId: 'farm',
                  );
            await tester.pumpWidget(
              MaterialApp(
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
            expect(tester.takeException(), isNull, reason: page);
            if (const bool.fromEnvironment('PD_CAPTURE_FEED')) {
              await tester.runAsync(() async {
                final render =
                    boundary.currentContext!.findRenderObject()
                        as RenderRepaintBoundary;
                final image = await render.toImage(pixelRatio: 1);
                final bytes = await image.toByteData(
                  format: ui.ImageByteFormat.png,
                );
                final dir = Directory('../reports/farm-flutter-visual')
                  ..createSync(recursive: true);
                File(
                  '${dir.path}/$page-$width-${brightness.name}-${language.name}.png',
                ).writeAsBytesSync(bytes!.buffer.asUint8List());
                image.dispose();
              });
            }
          }
        });
      }
    }
  }
}
