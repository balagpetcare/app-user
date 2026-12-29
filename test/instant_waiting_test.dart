import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart' show FontLoader, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/main.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/features/auth/secure_token_storage.dart';

class WaitingFixtureApi extends AuthApi {
  WaitingFixtureApi()
    : super(baseUrl: 'https://example.invalid', storage: SecureTokenStorage());
  @override
  Future<Map<String, dynamic>> telemedRequest(
    String method,
    String path, [
    Map<String, dynamic>? body,
  ]) async {
    final now = DateTime.now().toUtc();
    return {
      'status': 'AWAITING_DOCTOR',
      'responseWindowSeconds': 600,
      'serverNow': now.toIso8601String(),
      'respondBy': now.add(const Duration(minutes: 8)).toIso8601String(),
    };
  }
}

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
            'waiting_${width.toInt()}_${brightness.name}_${english ? 'en' : 'bn13'}';
        testWidgets(name, (tester) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width, 800);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final api = WaitingFixtureApi();
          addTearDown(api.dispose);
          final boundary = GlobalKey();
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
                  child: InstantWaitingScreen(
                    api: api,
                    id: 'consult1',
                    language: english
                        ? AppLanguage.english
                        : AppLanguage.bengali,
                    doctorName: english ? 'Dr. Rahman' : 'ডা. রহমান',
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 100));
          expect(
            find.text(
              english ? 'Waiting for the doctor' : 'ডাক্তারের সাড়ার অপেক্ষা',
            ),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
          if (const bool.fromEnvironment('CAPTURE_WAITING')) {
            await tester.runAsync(() async {
              final render =
                  boundary.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary;
              final image = await render.toImage(pixelRatio: 1);
              final bytes = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final dir = Directory('test/evidence/waiting');
              await dir.create(recursive: true);
              await File('${dir.path}/$name.png')
                  .writeAsBytes(bytes!.buffer.asUint8List());
              image.dispose();
            });
          }
          await tester.pumpWidget(const SizedBox.shrink());
        });
      }
    }
  }
}
