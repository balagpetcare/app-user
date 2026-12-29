import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/dev/ration_preview_main.dart';
import 'package:pranidoctor_user/features/ration/ration.dart';

import 'ration_preview_host.dart';

const captureLayouts = bool.fromEnvironment('RATION_CAPTURE_LAYOUTS');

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
  for (final scene in previewScenes) {
    for (final width in [320, 360, 393, 720]) {
      for (final dark in [false, true]) {
        for (final scale in [1.0, 1.3]) {
          for (final english in [false, true]) {
            testWidgets('$scene $width dark=$dark scale=$scale en=$english', (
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
                      fontFamily: 'NotoSansBengali',
                      colorScheme: ColorScheme.fromSeed(
                        seedColor: RationColors.primary,
                        brightness: dark ? Brightness.dark : Brightness.light,
                      ),
                    ),
                    builder: (context, child) => RationTheme(
                      child: MediaQuery(
                        data: MediaQuery.of(context)
                            .copyWith(textScaler: TextScaler.linear(scale)),
                        child: child!,
                      ),
                    ),
                    home: PreviewRouteHost(scene: scene, english: english),
                  ),
                ),
              );
              await tester.pumpAndSettle();
              expect(tester.takeException(), isNull);
              if (captureLayouts && !english) {
                await tester.runAsync(() async {
                  final boundary =
                      key.currentContext!.findRenderObject()!
                          as RenderRepaintBoundary;
                  final image = await boundary.toImage(pixelRatio: 1);
                  final bytes = await image.toByteData(
                    format: ui.ImageByteFormat.png,
                  );
                  final dir = Directory('ration/screenshots/preview/layout')
                    ..createSync(recursive: true);
                  final mode = dark ? 'dark' : 'light';
                  await File('${dir.path}/$scene-$width-$mode-$scale.png')
                      .writeAsBytes(bytes!.buffer.asUint8List());
                  image.dispose();
                });
              }
            });
          }
        }
      }
    }
  }
}
