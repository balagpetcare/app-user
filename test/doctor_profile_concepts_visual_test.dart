import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/design_preview/doctor_profile_concepts.dart';
import 'package:pranidoctor_user/main.dart' show PraniDoctorUserApp;

File materialFont() {
  var dir = File(Platform.resolvedExecutable).parent;
  while (true) {
    for (final suffix in [
      'material_fonts/materialicons-regular.otf',
      'artifacts/material_fonts/materialicons-regular.otf',
    ]) {
      final file = File('${dir.path}/$suffix');
      if (file.existsSync()) return file;
    }
    if (dir.parent.path == dir.path) throw StateError('Material font missing');
    dir = dir.parent;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader(
      'NotoSansBengali',
    )..addFont(rootBundle.load('assets/fonts/NotoSansBengali.ttf'))).load();
    await (FontLoader('MaterialIcons')..addFont(
          Future.value(
            ByteData.sublistView(await materialFont().readAsBytes()),
          ),
        ))
        .load();
  });

  const capture = bool.fromEnvironment('PD_CAPTURE_CONCEPTS');
  for (final state in ProfilePreviewState.values) {
    testWidgets('sample state ${state.name}', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(393, 850);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          theme: PraniDoctorUserApp.themeFor(Brightness.light),
          home: RepaintBoundary(
            key: key,
            child: DoctorProfileConceptPreview(dataState: state),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 100));
      expect(tester.takeException(), isNull);
      if (capture) {
        await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 1);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final dir = Directory('../reports/doctor-profile-concepts')
            ..createSync(recursive: true);
          File('${dir.path}/state-${state.name}-393-light-bn.png')
              .writeAsBytesSync(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
      if (state == ProfilePreviewState.error ||
          state == ProfilePreviewState.disconnected) {
        await tester.tap(find.text('আবার চেষ্টা করুন'));
        await tester.pumpAndSettle();
        expect(find.text('মাস্টার ডাক্তার আইডি'), findsOneWidget);
      }
      if (state == ProfilePreviewState.empty) {
        expect(find.text('এখনও কোনো সেবা প্রকাশিত হয়নি।'), findsOneWidget);
      }
      if (state == ProfilePreviewState.doctorOffline) {
        expect(find.text('অফলাইন'), findsOneWidget);
      }
    });
  }

  for (final scenario in [
    ('overview', ProfileConcept.overview, false, 0),
    ('tabs-overview', ProfileConcept.tabs, false, 0),
    ('tabs-services', ProfileConcept.tabs, true, 0),
    ('home-service', ProfileConcept.service, false, 1),
  ]) {
    testWidgets('review frame ${scenario.$1}', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(393, 850);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final key = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          theme: PraniDoctorUserApp.themeFor(Brightness.light),
          home: RepaintBoundary(
            key: key,
            child: DoctorProfileConceptPreview(
              initial: scenario.$2,
              startOnServicesTab: scenario.$3,
              initialService: scenario.$4,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      if (capture) {
        await tester.runAsync(() async {
          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 1);
          final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
          final dir = Directory('../reports/doctor-profile-concepts')
            ..createSync(recursive: true);
          File('${dir.path}/${scenario.$1}-393-light-bn-1.0.png')
              .writeAsBytesSync(bytes!.buffer.asUint8List());
          image.dispose();
        });
      }
    });
  }

  testWidgets('select service and return to the overview', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: PraniDoctorUserApp.themeFor(Brightness.light),
        home: const DoctorProfileConceptPreview(),
      ),
    );
    await tester.ensureVisible(find.text('হোম ভিজিট'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('হোম ভিজিট'));
    await tester.pumpAndSettle();
    expect(find.text('এলাকা যাচাই করুন'), findsOneWidget);
    await tester.tap(find.text('এলাকা যাচাই করুন'));
    await tester.pumpAndSettle();
    expect(find.text('ডিজাইন প্রিভিউ'), findsOneWidget);
    await tester.tap(find.text('বন্ধ করুন'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('সেবাসমূহ'), findsOneWidget);
  });

  testWidgets('switch between overview and services tabs', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: PraniDoctorUserApp.themeFor(Brightness.light),
        home: const DoctorProfileConceptPreview(initial: ProfileConcept.tabs),
      ),
    );
    await tester.tap(find.text('সেবা'));
    await tester.pumpAndSettle();
    expect(find.text('সেবাসমূহ'), findsOneWidget);
    await tester.tap(find.text('পরিচিতি'));
    await tester.pumpAndSettle();
    expect(find.text('ডাক্তার সম্পর্কে'), findsOneWidget);
  });

  for (final width in [320, 360, 393, 720]) {
    for (final brightness in Brightness.values) {
      for (final english in [false, true]) {
        for (final concept in ProfileConcept.values) {
          testWidgets(
            'concept $width ${brightness.name} $english ${concept.name}',
            (tester) async {
              tester.view.devicePixelRatio = 1;
              tester.view.physicalSize = Size(width.toDouble(), 850);
              addTearDown(tester.view.resetPhysicalSize);
              addTearDown(tester.view.resetDevicePixelRatio);
              final key = GlobalKey();
              await tester.pumpWidget(
                MaterialApp(
                  theme: PraniDoctorUserApp.themeFor(brightness),
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context).copyWith(
                      textScaler: TextScaler.linear(english ? 1 : 1.3),
                    ),
                    child: RepaintBoundary(key: key, child: child!),
                  ),
                  home: DoctorProfileConceptPreview(
                    initial: concept,
                    english: english,
                  ),
                ),
              );
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
              if (capture) {
                await tester.runAsync(() async {
                  final boundary =
                      key.currentContext!.findRenderObject()!
                          as RenderRepaintBoundary;
                  final image = await boundary.toImage(pixelRatio: 1);
                  final bytes = await image.toByteData(
                    format: ui.ImageByteFormat.png,
                  );
                  final dir = Directory('../reports/doctor-profile-concepts')
                    ..createSync(recursive: true);
                  File(
                    '${dir.path}/${concept.name}-$width-${brightness.name}-${english ? 'en' : 'bn-1.3'}.png',
                  ).writeAsBytesSync(bytes!.buffer.asUint8List());
                  image.dispose();
                });
              }
            },
          );
        }
      }
    }
  }
}
