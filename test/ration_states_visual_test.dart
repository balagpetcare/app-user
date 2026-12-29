import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/features/auth/secure_token_storage.dart';
import 'package:pranidoctor_user/features/ration/ration.dart';

class _Tokens implements TokenStore {
  @override
  Future<String?> readAccessToken() async => 'fixture';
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

String _bn(String bn, String en) => bn;
const _capture = bool.fromEnvironment('RATION_CAPTURE');

Future<void> capture(WidgetTester tester, GlobalKey key, String name) async {
  if (!_capture) return;
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject() as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final directory = Directory('ration/screenshots')
      ..createSync(recursive: true);
    await File('${directory.path}/$name.png')
        .writeAsBytes(bytes!.buffer.asUint8List());
    image.dispose();
  });
}

void main() {
  setUpAll(() async {
    await (FontLoader(
      'NotoSansBengali',
    )..addFont(rootBundle.load('assets/fonts/NotoSansBengali.ttf'))).load();
    final icons = File(
      'C:/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
    );
    if (icons.existsSync()) {
      final bytes = await icons.readAsBytes();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(Future.value(bytes.buffer.asByteData()))).load();
    }
  });
  for (final width in [320, 360, 393, 720]) {
    for (final dark in [false, true]) {
      for (final scale in [1.0, 1.3]) {
        for (final state in ['components', 'no-ration', 'wizard']) {
          testWidgets('$state $width $dark $scale', (tester) async {
            tester.view.devicePixelRatio = 1;
            tester.view.physicalSize = Size(width.toDouble(), 900);
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            final key = GlobalKey();
            final session = ValueNotifier<String?>('fixture');
            final auth = AuthApi(
              baseUrl: '',
              storage: _Tokens(),
              transport: (method, path, body, token) async {
                final data = switch (path) {
                  '/animals' => {
                    'animals': [
                      {'id': 'a1', 'name': 'টেস্ট গাভী ১', 'farmId': 'f1'},
                    ],
                  },
                  '/feed/ingredients' => {
                    'items': [
                      {
                        'code': 'G',
                        'nameBn': 'নেপিয়ার ঘাস',
                        'group': 'GREEN_FODDER',
                      },
                    ],
                  },
                  '/feed/farm-list' => {
                    'codes': [],
                    'custom': [],
                    'prices': {},
                    'own': [],
                    'buy': [],
                    'preferred': [],
                    'limited': [],
                    'unavailable': [],
                  },
                  _ => {
                    'current': {
                      'status': 'OK',
                      'kg': 420,
                      'measuredAt': '2026-12-20T00:00:00Z',
                    },
                  },
                };
                return {'ok': true, 'data': data};
              },
            );
            final Widget home = switch (state) {
              'components' => Scaffold(
                appBar: AppBar(title: const Text('রেশন — স্টাইল ও কম্পোনেন্ট')),
                body: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    const RationAnimalCard(
                      name: 'টেস্ট গাভী ১',
                      description: 'দুধেল',
                      measuredAt: 'ওজন মাপার তারিখ',
                    ),
                    const SizedBox(height: 16),
                    const TierMark(RationTier.high),
                    const RationStatus(
                      'নিজের আছে',
                      Icons.check,
                      tone: RationTone.success,
                    ),
                    const RationStatus(
                      'কিনব',
                      Icons.shopping_cart_outlined,
                      tone: RationTone.info,
                    ),
                    const RationStateCard(
                      title: 'খাদ্য-ভাণ্ডার খালি',
                      message: 'খাবার বাছাই করুন।',
                      icon: Icons.info_outline,
                    ),
                    RationButton('পরের ধাপ', onPressed: () {}),
                    RationButton(
                      'আগের ধাপ',
                      kind: RationButtonKind.outline,
                      onPressed: () {},
                    ),
                    RationButton(
                      'তালিকা বদলান',
                      kind: RationButtonKind.text,
                      onPressed: () {},
                    ),
                  ],
                ),
              ),
              'no-ration' => NoRationPage(
                advice: RationAdvice.fromJson({
                  'kind': 'ADD_FEEDS',
                  'messageBn': 'বাছাই করা খাবারে চাহিদা মেটে না।',
                  'addFeeds': [
                    {
                      'code': 'D',
                      'nameBn': 'ধানের খড়',
                      'klass': 'DRY_ROUGHAGE',
                    },
                  ],
                }),
                animalName: 'টেস্ট গাভী ১',
                description: 'দুধেল',
                catalogue: const [],
                tr: _bn,
                onAdd: (_) async {},
                onChoose: () {},
                onTarget: () {},
              ),
              _ => RationFlow(
                api: RationApi(auth),
                session: session,
                userId: () => session.value,
                tr: _bn,
                farmId: 'f1',
              ),
            };
            await tester.pumpWidget(
              RepaintBoundary(
                key: key,
                child: MaterialApp(
                  debugShowCheckedModeBanner: false,
                  theme: ThemeData(
                    useMaterial3: true,
                    fontFamily: 'NotoSansBengali',
                    brightness: dark ? Brightness.dark : Brightness.light,
                    colorScheme:
                        ColorScheme.fromSeed(
                          seedColor: RationColors.primary,
                          brightness: dark ? Brightness.dark : Brightness.light,
                        ).copyWith(
                          primary: dark
                              ? const Color(0xff6bd6a7)
                              : RationColors.primary,
                        ),
                  ),
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context)
                        .copyWith(textScaler: TextScaler.linear(scale)),
                    child: RationTheme(child: child!),
                  ),
                  home: home,
                ),
              ),
            );
            await tester.pumpAndSettle();
            if (state == 'wizard') {
              await tester.tap(find.text('টেস্ট গাভী ১'));
              await tester.pumpAndSettle();
              await tester.tap(find.text('পরের ধাপ'));
              await tester.pumpAndSettle();
              await tester.tap(find.text('ওজন ঠিক আছে'));
              await tester.pumpAndSettle();
              await tester.ensureVisible(find.text('মোটাতাজা করছি'));
              await tester.pumpAndSettle();
              await tester.tap(find.text('মোটাতাজা করছি'));
              await tester.pumpAndSettle();
              await tester.tap(find.text('পরের ধাপ'));
              await tester.pumpAndSettle();
              expect(find.text('খাদ্য-ভাণ্ডার খালি'), findsOneWidget);
            }
            expect(tester.takeException(), isNull);
            await capture(
              tester,
              key,
              '$state-$width-${dark ? "dark" : "light"}-$scale',
            );
          });
        }
      }
    }
  }
}
