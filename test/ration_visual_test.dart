import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/features/ration/ration.dart';

String bn(String a, String b) => a;
String en(String a, String b) => b;

Json fixture() => {
  'rations': {
    'recommended': 'BALANCED',
    'rations': [
      for (final tier in ['ECONOMY', 'BALANCED', 'HIGH'])
        {
          'tier': tier,
          'qualified': true,
          'safety': {
            'roughagePercentDm': 55,
            'concentratePercentDm': 45,
            'blocked': false,
          },
          'result': {
            'totals': {'costTk': 280},
            'lines': [
              {
                'code': 'GRASS',
                'nameBn': 'নেপিয়ার ঘাস',
                'nameEn': 'Napier grass',
                'asFedKg': 12,
              },
              {
                'code': 'STRAW',
                'nameBn': 'ধানের খড়',
                'nameEn': 'Rice straw',
                'asFedKg': 2.5,
              },
            ],
          },
        },
    ],
  },
  'nutrition': {
    'BALANCED': {
      'rows': [
        {'labelBn': 'প্রোটিন', 'state': 'OK'},
      ],
    },
  },
};

void main() {
  setUpAll(() async {
    final loader = FontLoader('NotoSansBengali')
      ..addFont(rootBundle.load('assets/fonts/NotoSansBengali.ttf'));
    await loader.load();
    final iconFile = File(
      'C:/flutter/bin/cache/artifacts/material_fonts/materialicons-regular.otf',
    );
    if (iconFile.existsSync()) {
      final bytes = await iconFile.readAsBytes();
      await (FontLoader(
        'MaterialIcons',
      )..addFont(Future.value(bytes.buffer.asByteData()))).load();
    }
  });
  const capture = bool.fromEnvironment('RATION_CAPTURE');
  for (final width in [320, 360, 393, 720]) {
    for (final dark in [false, true]) {
      for (final scale in [1.0, 1.3]) {
        testWidgets('result $width ${dark ? "dark" : "light"} $scale', (
          tester,
        ) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width.toDouble(), 900);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final key = GlobalKey();
          await tester.pumpWidget(
            RepaintBoundary(
              key: key,
              child: MaterialApp(
                debugShowCheckedModeBanner: false,
                theme: ThemeData(
                  useMaterial3: true,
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
                  fontFamily: 'NotoSansBengali',
                ),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(scale)),
                  child: RationTheme(child: child!),
                ),
                home: RationResultPage(
                  result: RationResult.fromJson(fixture()),
                  animalName: 'টেস্ট গাভী ১',
                  animalDescription: 'দুধেল · ওজন নিশ্চিত',
                  tr: bn,
                  onSave: (_) async {},
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(find.text('মাঝারি রেশন'), findsOneWidget);
          expect(tester.takeException(), isNull);
          if (capture) {
            final boundary =
                key.currentContext!.findRenderObject() as RenderRepaintBoundary;
            await tester.runAsync(() async {
              final image = await boundary.toImage(pixelRatio: 1);
              final bytes = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final dir = Directory('ration/screenshots')
                ..createSync(recursive: true);
              await File(
                '${dir.path}/result-$width-${dark ? "dark" : "light"}-$scale.png',
              ).writeAsBytes(bytes!.buffer.asUint8List());
              image.dispose();
            });
          }
        });
      }
    }
  }
  testWidgets('advice adds selected codes and target offers edit', (
    tester,
  ) async {
    List<String>? added;
    await tester.pumpWidget(
      MaterialApp(
        home: RationTheme(
          child: NoRationPage(
            advice: RationAdvice.fromJson({
              'kind': 'ADD_FEEDS',
              'addFeeds': [
                {
                  'code': 'STRAW',
                  'nameBn': 'ধানের খড়',
                  'klass': 'DRY_ROUGHAGE',
                },
              ],
            }),
            animalName: 'গাভী',
            description: 'দুধেল',
            catalogue: [],
            tr: bn,
            onAdd: (codes) async {
              added = codes;
            },
            onChoose: () {},
            onTarget: () {},
          ),
        ),
      ),
    );
    await tester.ensureVisible(find.text('ভাণ্ডারে যোগ করে আবার হিসাব করুন'));
    await tester.tap(find.text('ভাণ্ডারে যোগ করে আবার হিসাব করুন'));
    expect(added, ['STRAW']);
  });
}
