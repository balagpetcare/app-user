import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/main.dart';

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
  for (final width in [320, 360, 393, 720]) {
    for (final brightness in Brightness.values) {
      for (final english in [false, true]) {
        testWidgets('public service $width ${brightness.name} $english', (
          tester,
        ) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width.toDouble(), 900);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final boundary = GlobalKey();
          await tester.pumpWidget(
            MaterialApp(
              theme: PraniDoctorUserApp.themeFor(brightness),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(english ? 1 : 1.3)),
                child: RepaintBoundary(key: boundary, child: child!),
              ),
              home: Scaffold(
                body: DoctorProfileContent(
                  profile: {
                    'name': 'Dr. Test',
                    'degree': 'DVM',
                    'services': [
                      {
                        'title': english
                            ? 'Online consultation'
                            : 'অনলাইন পরামর্শ',
                        'description': '<p>প্রাথমিক পরামর্শ ও ফলো-আপ</p>',
                        'priceBdt': 500,
                        'durationMinutes': 30,
                        'includes': ['পরামর্শ', 'ফলো-আপ'],
                        'images': <String>[],
                        'videoUrl':
                            '/api/mobile/service-videos/test/hls/master.m3u8',
                      },
                    ],
                  },
                  english: english,
                  onInstant: () {},
                  onSchedule: () {},
                  onService: (_, _) {},
                  onComplaint: () {},
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          final title = find.text(
            english ? 'Online consultation' : 'অনলাইন পরামর্শ',
          );
          await tester.ensureVisible(title);
          await tester.tap(title);
          await tester.pumpAndSettle();
          expect(find.text('প্রাথমিক পরামর্শ ও ফলো-আপ'), findsOneWidget);
          expect(tester.takeException(), isNull);
          if (const bool.fromEnvironment('PD_CAPTURE_VISUALS')) {
            await tester.runAsync(() async {
              final render =
                  boundary.currentContext!.findRenderObject()
                      as RenderRepaintBoundary;
              final image = await render.toImage();
              final bytes = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final dir = Directory('../reports/service-profile-visual')
                ..createSync(recursive: true);
              File('${dir.path}/profile-$width-${brightness.name}-$english.png')
                  .writeAsBytesSync(bytes!.buffer.asUint8List());
              image.dispose();
            });
          }
        });
      }
    }
  }
}
