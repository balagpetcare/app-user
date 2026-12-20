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

File _materialFont() {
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
            ByteData.sublistView(await _materialFont().readAsBytes()),
          ),
        ))
        .load();
  });
  for (final width in [320, 360, 393, 720]) {
    for (final brightness in Brightness.values) {
      for (final language in AppLanguage.values) {
        testWidgets(
          'emergency profiles $width ${brightness.name} ${language.name}',
          (tester) async {
            tester.view.devicePixelRatio = 1;
            tester.view.physicalSize = Size(width.toDouble(), 800);
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            final boundary = GlobalKey();
            final bn = language == AppLanguage.bengali;
            var openedProfile = false;
            final api = AuthApi(
              baseUrl: '',
              storage: _Store(),
              transport: (method, path, body, token) async {
                if (path == '/api/telemed/instant/species') {
                  return {
                    'species': [
                      {
                        'code': 'CAT',
                        'bookingSpecies': 'cat',
                        'group': 'PET',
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
                      'items': [],
                      'suggestedDoctors': [
                        {
                          'doctorId': 'd1',
                          'name': 'Dr. Test',
                          'degree': 'DVM',
                          'rating': 0,
                          'ratingCount': 0,
                          'availabilityReason': 'BUSY',
                        },
                      ],
                    },
                  };
                }
                openedProfile = true;
                throw StateError(
                  'Profile transport not needed for navigation test',
                );
              },
            );
            await tester.pumpWidget(
              MaterialApp(
                theme: PraniDoctorUserApp.themeFor(brightness),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(bn ? 1.3 : 1)),
                  child: RepaintBoundary(key: boundary, child: child!),
                ),
                home: EmergencyDoctorSearch(api: api, language: language),
              ),
            );
            await tester.pumpAndSettle();
            final cat = find.text(bn ? 'বিড়াল' : 'Cat');
            await tester.ensureVisible(cat);
            await tester.tap(cat);
            await tester.pumpAndSettle();
            final search = find.text(
              bn ? 'প্রস্তুত ডাক্তার খুঁজুন' : 'Find available doctors',
            );
            await tester.ensureVisible(search);
            await tester.tap(search);
            await tester.pumpAndSettle();
            expect(find.text('Dr. Test'), findsOneWidget);
            expect(
              find.text(
                bn
                    ? 'বর্তমানে অন্য জরুরি সেবায় ব্যস্ত'
                    : 'Currently handling an emergency',
              ),
              findsOneWidget,
            );
            expect(tester.takeException(), isNull);
            if (const bool.fromEnvironment('PD_CAPTURE_VISUALS')) {
              await tester.runAsync(() async {
                final render =
                    boundary.currentContext!.findRenderObject()
                        as RenderRepaintBoundary;
                final image = await render.toImage(pixelRatio: 1);
                final bytes = await image.toByteData(
                  format: ui.ImageByteFormat.png,
                );
                final dir = Directory('../reports/emergency-discovery-visual')
                  ..createSync(recursive: true);
                File(
                  '${dir.path}/profiles-$width-${brightness.name}-${language.name}.png',
                ).writeAsBytesSync(bytes!.buffer.asUint8List());
                image.dispose();
              });
            }
            await tester.tap(find.text('Dr. Test'));
            await tester.pumpAndSettle();
            expect(openedProfile, isTrue);
            expect(find.byType(DoctorProfileScreen), findsOneWidget);
          },
        );
      }
    }
  }
}
