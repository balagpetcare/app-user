import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/main.dart';
import 'package:telemed_mobile/telemed_mobile.dart';

void main() {
  setUpAll(() async {
    await (FontLoader(
      'NotoSansBengali',
    )..addFont(rootBundle.load('assets/fonts/NotoSansBengali.ttf'))).load();
    try {
      await (FontLoader(
        'MaterialIcons',
      )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
    } catch (_) {}
  });
  for (final width in [320.0, 360.0, 393.0, 720.0]) {
    for (final brightness in [Brightness.light, Brightness.dark]) {
      for (final english in [false, true]) {
        final name =
            'notice_${width.toInt()}_${brightness.name}_${english ? 'en' : 'bn13'}';
        testWidgets(name, (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width, 800);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final boundary = GlobalKey();
          var opened = false;
          const item = PraniNotification(
            id: 'refund_1',
            title: 'টাকা ওয়ালেটে ফেরত এসেছে',
            body: 'পরামর্শের টাকা আপনার ওয়ালেটে যোগ হয়েছে।',
            type: 'SYSTEM',
            createdAt: null,
            read: false,
            metadata: {'kind': 'wallet_refund'},
          );
          await tester.pumpWidget(
            MaterialApp(
              theme: PraniDoctorUserApp.themeFor(brightness),
              home: MediaQuery(
                data: MediaQueryData(
                  size: Size(width, 800),
                  textScaler: TextScaler.linear(english ? 1 : 1.3),
                ),
                child: RepaintBoundary(
                  key: boundary,
                  child: PraniNotificationDetail(
                    item: item,
                    english: english,
                    onAction: (_) => opened = true,
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          if (const bool.fromEnvironment('CAPTURE_NOTICE')) {
            await tester.runAsync(() async {
              final render =
                  boundary.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary;
              final image = await render.toImage(pixelRatio: 1);
              final bytes = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final dir = Directory('test/evidence/notice');
              await dir.create(recursive: true);
              await File('${dir.path}/$name.png')
                  .writeAsBytes(bytes!.buffer.asUint8List());
              image.dispose();
            });
          }
          await tester.tap(
            find.text(english ? 'Open wallet' : 'ওয়ালেট খুলুন'),
          );
          await tester.pump();
          expect(opened, isTrue);
        });
      }
    }
  }
}
