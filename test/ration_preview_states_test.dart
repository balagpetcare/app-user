import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/features/pd_ui/pd_ui.dart';
import 'package:pranidoctor_user/features/ration/ration.dart';

import 'ration_preview_host.dart';

const capturePreview = bool.fromEnvironment('RATION_CAPTURE');

Future<void> captureState(
  WidgetTester tester,
  GlobalKey key,
  String scene,
) async {
  if (!capturePreview) return;
  await tester.runAsync(() async {
    final boundary =
        key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = await boundary.toImage(pixelRatio: 1);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final dir = Directory('ration/screenshots/preview/widget')
      ..createSync(recursive: true);
    await File('${dir.path}/$scene-393-light.png')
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

  for (final scene in [
    'library-full',
    'weight-stale',
    'active-soft',
    'suspended',
    'target-high',
    'lock-info',
    'emergency',
  ]) {
    testWidgets('fixture $scene', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(393, 900);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final key = GlobalKey();
      await tester.pumpWidget(
        RepaintBoundary(
          key: key,
          child: MaterialApp(
            theme: ThemeData(
              useMaterial3: true,
              fontFamily: 'NotoSansBengali',
              colorScheme: ColorScheme.fromSeed(
                seedColor: RationColors.primary,
              ),
            ),
            builder: (_, child) => RationTheme(child: child!),
            home: PreviewRouteHost(scene: scene),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await captureState(tester, key, scene);
      switch (scene) {
        case 'library-full':
          expect(find.text('খাদ্য-ভাণ্ডার'), findsOneWidget);
          expect(find.textContaining('নিজের আছে'), findsWidgets);
          await tester.tap(find.textContaining('কিনব').first);
          await tester.pumpAndSettle();
          expect(find.text('ভাণ্ডার সংরক্ষণ করুন'), findsOneWidget);
        case 'weight-stale':
          expect(find.text('পুরোনো ওজন'), findsOneWidget);
          await tester.tap(find.text('ওজন মাপুন'));
          await tester.pumpAndSettle();
          expect(find.text('ওজন লিখুন'), findsOneWidget);
        case 'active-soft':
          expect(find.text('পুনর্মূল্যায়ন দরকার'), findsOneWidget);
          await tester.tap(find.text('বিস্তারিত'));
          await tester.pumpAndSettle();
          expect(find.text('ঠিক আছে, বুঝেছি'), findsOneWidget);
          await tester.tap(find.text('ঠিক আছে, বুঝেছি'));
          await tester.pumpAndSettle();
        case 'suspended':
          expect(find.text('রেশন স্থগিত'), findsOneWidget);
          await tester.tap(find.text('নতুন রেশন বানান'));
          await tester.pumpAndSettle();
          expect(find.text('রেশন বানান'), findsOneWidget);
        case 'target-high':
          expect(find.text('দুধের লক্ষ্য বেশি'), findsOneWidget);
          await tester.tap(find.text('লক্ষ্য যাচাই করুন'));
          await tester.pumpAndSettle();
          expect(find.text('কোন কোন খাবার দেবেন?'), findsOneWidget);
        case 'lock-info':
          expect(find.text('এখন দানাদার বদলানো যাবে না'), findsOneWidget);
          await tester.tap(find.text('ঠিক আছে, বুঝেছি'));
          await tester.pumpAndSettle();
        case 'emergency':
          final confirm = find.widgetWithText(PdButton, 'নিশ্চিত করুন');
          expect(tester.widget<PdButton>(confirm).onPressed, isNull);
          await tester.tap(find.text('অন্য কারণ'));
          await tester.pumpAndSettle();
          expect(tester.widget<PdButton>(confirm).onPressed, isNull);
          await tester.enterText(find.byType(TextField), 'নমুনা কারণ');
          await tester.pumpAndSettle();
          expect(tester.widget<PdButton>(confirm).onPressed, isNotNull);
          await tester.tap(confirm);
          await tester.pumpAndSettle();
      }
      expect(tester.takeException(), isNull);
    });
  }

  testWidgets('add feeds selection controls callback', (tester) async {
    List<String>? added;
    await tester.pumpWidget(
      MaterialApp(
        home: NoRationPage(
          advice: RationAdvice.fromJson({
            'kind': 'ADD_FEEDS',
            'addFeeds': [
              {'code': 'D', 'nameBn': 'ধানের খড়'},
            ],
          }),
          animalName: 'নমুনা গাভী',
          description: 'দুধেল',
          catalogue: const [],
          tr: (bn, en) => bn,
          onAdd: (codes) async => added = codes,
          onChoose: () {},
          onTarget: () {},
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('ধানের খড়'));
    await tester.pumpAndSettle();
    final button = find.text('ভাণ্ডারে যোগ করে আবার হিসাব করুন');
    await tester.ensureVisible(button);
    expect(
      tester
          .widget<RationButton>(
            find.ancestor(of: button, matching: find.byType(RationButton)),
          )
          .onPressed,
      isNull,
    );
    await tester.tap(find.text('ধানের খড়'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(button);
    await tester.tap(button);
    await tester.pumpAndSettle();
    expect(added, ['D']);
  });

  testWidgets('result shows the recommended tier and opens sample product', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(393, 900);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final key = GlobalKey();
    await tester.pumpWidget(
      RepaintBoundary(
        key: key,
        child: MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: ThemeData(useMaterial3: true, fontFamily: 'NotoSansBengali'),
          builder: (_, child) => RationTheme(child: child!),
          home: const PreviewRouteHost(scene: 'result'),
        ),
      ),
    );
    await tester.pumpAndSettle();
    // Page 13 shows the recommended tier; the three tiers are chosen in step 5.
    expect(find.text('মাঝারি রেশন'), findsOneWidget);
    final product = find.text('নমুনা PD পণ্য');
    await tester.scrollUntilVisible(
      product,
      250,
      scrollable: find.byType(Scrollable).last,
    );
    await tester.pumpAndSettle();
    await captureState(tester, key, 'result-product');
    await tester.ensureVisible(product);
    await tester.tap(product);
    await tester.pumpAndSettle();
    expect(find.text('পণ্যের বিস্তারিত'), findsOneWidget);
    expect(find.text('নমুনা নির্দেশনা'), findsOneWidget);
  });
}
