import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/features/auth/secure_token_storage.dart';
import 'package:pranidoctor_user/main.dart';

class _Store implements TokenStore {
  @override
  Future<String?> readAccessToken() async => 'test';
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() async {
    await (FontLoader(
      'NotoSansBengali',
    )..addFont(rootBundle.load('assets/fonts/NotoSansBengali.ttf'))).load();
    await (FontLoader(
      'MaterialIcons',
    )..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'))).load();
  });
  for (final width in [320, 360, 393, 720]) {
    for (final brightness in Brightness.values) {
      for (final language in AppLanguage.values) {
        testWidgets(
          'emergency cards $width ${brightness.name} ${language.name}',
          (tester) async {
            tester.view.devicePixelRatio = 1;
            tester.view.physicalSize = Size(width.toDouble(), 900);
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            final boundary = GlobalKey();
            final api = AuthApi(
              baseUrl: '',
              storage: _Store(),
              transport: (method, path, body, token) async {
                if (path == '/api/telemed/instant/species') {
                  return {
                    'species': [
                      {
                        'code': 'cat',
                        'group': 'PET',
                        'bookingSpecies': 'cat',
                        'labelBn': 'বিড়াল',
                        'labelEn': 'Cat',
                      },
                    ],
                  };
                }
                if (path == '/doctor-discovery') {
                  return {
                    'ok': true,
                    'data': {
                      'items': [
                        {
                          'doctorId': 'd1',
                          'name': 'Dr. Rahman',
                          'degree': 'DVM',
                          'rating': 4.8,
                          'ratingCount': 12,
                          'priceBdt': '550.00',
                          'emergencyCoverage': 8,
                          'emergencyTotal': 8,
                        },
                        {
                          'doctorId': 'd2',
                          'name': 'Dr. Islam',
                          'degree': 'DVM',
                          'ratingCount': 0,
                          'priceBdt': '500.00',
                          'emergencyCoverage': 6,
                          'emergencyTotal': 8,
                        },
                      ],
                    },
                  };
                }
                throw StateError(path);
              },
            );
            await tester.pumpWidget(
              MaterialApp(
                theme: PraniDoctorUserApp.themeFor(brightness),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context).copyWith(
                    textScaler: TextScaler.linear(
                      language == AppLanguage.bengali ? 1.3 : 1,
                    ),
                  ),
                  child: RepaintBoundary(key: boundary, child: child!),
                ),
                home: EmergencyDoctorSearch(api: api, language: language),
              ),
            );
            await tester.pumpAndSettle();
            await tester.tap(
              find.text(language == AppLanguage.bengali ? 'বিড়াল' : 'Cat'),
            );
            await tester.pumpAndSettle();
            final search = find.text(
              language == AppLanguage.bengali
                  ? 'প্রস্তুত ডাক্তার খুঁজুন'
                  : 'Find available doctors',
            );
            await tester.ensureVisible(search);
            await tester.tap(search);
            await tester.pumpAndSettle();
            expect(find.text('Dr. Rahman'), findsOneWidget);
            if (const bool.fromEnvironment('PD_CAPTURE_VISUALS')) {
              await tester.runAsync(() async {
                final render =
                    boundary.currentContext!.findRenderObject()
                        as RenderRepaintBoundary;
                final image = await render.toImage(pixelRatio: 1);
                final bytes = await image.toByteData(
                  format: ui.ImageByteFormat.png,
                );
                final dir = Directory('../reports/doctor-approval-visual')
                  ..createSync(recursive: true);
                File(
                  '${dir.path}/user-emergency-$width-${brightness.name}-${language.name}.png',
                ).writeAsBytesSync(bytes!.buffer.asUint8List());
                image.dispose();
              });
            }
            await tester.tap(find.text('Dr. Rahman'));
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          },
        );
      }
    }
  }
}
