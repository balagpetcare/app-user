import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/main.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/features/auth/secure_token_storage.dart';

class _Store implements TokenStore {
  @override
  Future<void> clear() async {}
  @override
  Future<String?> readAccessToken() async => 'test-token';
  @override
  Future<String?> readRefreshToken() async => null;
  @override
  Future<void> write({
    required String accessToken,
    String? refreshToken,
  }) async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    final loader = FontLoader('NotoSansBengali')
      ..addFont(rootBundle.load('assets/fonts/NotoSansBengali.ttf'));
    await loader.load();
  });
  for (final width in [320, 360, 393, 720]) {
    for (final brightness in Brightness.values) {
      for (final english in [false, true]) {
        testWidgets('live tracking $width ${brightness.name} $english', (
          tester,
        ) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width.toDouble(), 800);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final key = GlobalKey();
          final api = AuthApi(
            baseUrl: '',
            storage: _Store(),
            transport: (method, path, body, token) async => {
              'ok': true,
              'data': {
                'status': 'IN_PROGRESS',
                'lat': 23.8103,
                'lng': 90.4125,
                'at': DateTime.now().toIso8601String(),
                'ageSec': 0,
                'distanceKm': 2.4,
                'servicePin': {'lat': 23.8200, 'lng': 90.4200},
                'pollIntervalSec': 30,
              },
            },
          );
          await tester.pumpWidget(
            MaterialApp(
              theme: PraniDoctorUserApp.themeFor(brightness),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(english ? 1 : 1.3)),
                child: RepaintBoundary(key: key, child: child!),
              ),
              home: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: LiveBookingTracking(
                    api: api,
                    language: english
                        ? AppLanguage.english
                        : AppLanguage.bengali,
                    bookingId: 'booking-1',
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.text(
              english ? 'Doctor live location' : 'ডাক্তারের লাইভ অবস্থান',
            ),
            findsOneWidget,
          );
          expect(
            find.text(
              english ? 'Location is updating.' : 'অবস্থান আপডেট হচ্ছে।',
            ),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
          if (Platform.environment['PD_CAPTURE_VISUALS'] == '1') {
            await tester.runAsync(() async {
              final boundary =
                  key.currentContext!.findRenderObject()!
                      as RenderRepaintBoundary;
              final image = await boundary.toImage(pixelRatio: 1);
              final bytes = await image.toByteData(
                format: ui.ImageByteFormat.png,
              );
              final dir = Directory('../reports/live-tracking-visual')
                ..createSync(recursive: true);
              File(
                '${dir.path}/live-$width-${brightness.name}-${english ? 'en' : 'bn'}.png',
              ).writeAsBytesSync(bytes!.buffer.asUint8List());
              image.dispose();
            });
          }
        });
      }
    }
  }
}
