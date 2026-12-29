import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/services.dart';

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/main.dart';

void main() {
  setUpAll(() async {
    await (FontLoader(
      'NotoSansBengali',
    )..addFont(rootBundle.load('assets/fonts/NotoSansBengali.ttf'))).load();
    var dir = File(Platform.resolvedExecutable).parent;
    while (true) {
      final files = [
        File('${dir.path}/material_fonts/materialicons-regular.otf'),
        File('${dir.path}/artifacts/material_fonts/materialicons-regular.otf'),
      ];
      final font = files.where((f) => f.existsSync()).firstOrNull;
      if (font != null) {
        await (FontLoader('MaterialIcons')..addFont(
              Future.value(ByteData.sublistView(await font.readAsBytes())),
            ))
            .load();
        break;
      }
      if (dir.parent.path == dir.path) {
        throw StateError('Material font missing');
      }
      dir = dir.parent;
    }
  });
  for (final width in [320.0, 360.0, 393.0, 720.0]) {
    for (final dark in [false, true]) {
      for (final english in [false, true]) {
        testWidgets('hub $width dark=$dark english=$english', (tester) async {
          await tester.binding.setSurfaceSize(Size(width, 800));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          var selected = '';
          final key = GlobalKey();
          await tester.pumpWidget(
            MaterialApp(
              theme: PraniDoctorUserApp.themeFor(
                dark ? Brightness.dark : Brightness.light,
              ),
              home: MediaQuery(
                data: MediaQueryData(
                  size: Size(width, 800),
                  textScaler: TextScaler.linear(english ? 1 : 1.3),
                ),
                child: RepaintBoundary(
                  key: key,
                  child: TelemedicineHub(
                    language: english
                        ? AppLanguage.english
                        : AppLanguage.bengali,
                    onDoctors: () => selected = 'doctor',
                    onAppointments: () => selected = 'appointments',
                    onMessages: () => selected = 'messages',
                    onScan: () => selected = 'scan',
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          if (Platform.environment['PD_CAPTURE_HUB'] == '1') {
            await tester.runAsync(() async {
              final boundary =
                  key.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary;
              final image = await boundary.toImage();
              final data = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final file = File(
                '../reports/telemedicine-hub/user-${width.toInt()}-${dark ? 'dark' : 'light'}-${english ? 'en' : 'bn'}.png',
              );
              await file.create(recursive: true);
              await file.writeAsBytes(data!.buffer.asUint8List());
              image.dispose();
            });
          }
          for (final (index, expected) in [
            'doctor',
            'appointments',
            'messages',
          ].indexed) {
            final tile = find.byType(ListTile).at(index);
            await tester.ensureVisible(tile);
            await tester.pumpAndSettle();
            await tester.tap(tile);
            expect(selected, expected);
          }
        });
      }
    }
  }
}
