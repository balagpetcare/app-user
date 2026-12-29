import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pranidoctor_user/features/auth/auth_api.dart';
import 'package:pranidoctor_user/features/auth/secure_token_storage.dart';
import 'package:pranidoctor_user/main.dart';

import 'support/discovery_animals.dart';
import 'support/precache_discovery_art.dart';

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
          'emergency search $width ${brightness.name} ${language.name}',
          (tester) async {
            tester.view.devicePixelRatio = 1;
            tester.view.physicalSize = Size(width.toDouble(), 800);
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            final key = GlobalKey();
            final api = AuthApi(
              baseUrl: '',
              storage: _Store(),
              transport: (method, path, body, token) async {
                if (path.endsWith('/species')) {
                  return {'species': discoveryAnimals};
                }
                if (path == '/doctor-discovery') {
                  expect((body as Map)['species'], 'cat');
                  expect((body as Map)['mode'], 'EMERGENCY_CALL');
                  return {
                    'ok': true,
                    'data': {
                      'items': [
                        {
                          'doctorId': 'd1',
                          'name': 'Dr. Samira',
                          'offeringId': null,
                          'priceBdt': '500.00',
                        },
                      ],
                    },
                  };
                }
                if (path.endsWith('/wallet')) return {'balanceBdt': 900};
                throw StateError('Unexpected path $path');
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
                  child: RepaintBoundary(key: key, child: child!),
                ),
                home: EmergencyDoctorSearch(api: api, language: language),
              ),
            );
            await tester.pumpAndSettle();
            await precacheDiscoveryArt(tester, key.currentContext!);
            final cat = find.text(
              language == AppLanguage.bengali ? 'বিড়াল' : 'Cat',
            );
            await tester.ensureVisible(cat);
            await tester.tap(cat);
            await tester.pumpAndSettle();
            expect(find.text('Dr. Samira'), findsOneWidget);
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
                final dir = Directory('../reports/animal-discovery-visual')
                  ..createSync(recursive: true);
                File(
                  '${dir.path}/search-$width-${brightness.name}-${language.name}.png',
                ).writeAsBytesSync(bytes!.buffer.asUint8List());
                image.dispose();
              });
            }
            expect(tester.takeException(), isNull);
            await tester.pumpWidget(const SizedBox.shrink());
          },
        );
      }
    }
  }

  for (final width in [320, 360, 393, 720]) {
    for (final brightness in Brightness.values) {
      for (final language in AppLanguage.values) {
        testWidgets(
          'emergency booking $width ${brightness.name} ${language.name}',
          (tester) async {
            tester.view.devicePixelRatio = 1;
            tester.view.physicalSize = Size(width.toDouble(), 800);
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetDevicePixelRatio);
            final key = GlobalKey();
            Map<String, dynamic>? submitted;
            final api = AuthApi(
              baseUrl: '',
              storage: _Store(),
              transport: (method, path, body, token) async {
                if (path.endsWith('/species')) {
                  return {
                    'species': [
                      {
                        'code': 'CAT',
                        'bookingSpecies': 'cat',
                        'labelBn': 'বিড়াল',
                        'labelEn': 'Cat',
                      },
                      {
                        'code': 'DOG',
                        'bookingSpecies': 'dog',
                        'labelBn': 'কুকুর',
                        'labelEn': 'Dog',
                      },
                    ],
                  };
                }
                if (path.endsWith('/wallet')) return {'balanceBdt': 900};
                if (path == '/animals') {
                  return {
                    'ok': true,
                    'data': {'animals': <Object>[]},
                  };
                }
                if (path == '/api/telemed/instant/requests') {
                  submitted = body;
                  return {'consultationId': 'c1', 'status': 'AWAITING_DOCTOR'};
                }
                if (path.endsWith('/c1')) {
                  return {
                    'status': 'AWAITING_DOCTOR',
                    'respondBy': DateTime.now()
                        .add(const Duration(minutes: 10))
                        .toIso8601String(),
                  };
                }
                throw StateError('Unexpected path $path');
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
                  child: RepaintBoundary(key: key, child: child!),
                ),
                home: DoctorBookingScreen(
                  api: api,
                  language: language,
                  doctorId: 'd1',
                  doctorName: language == AppLanguage.bengali
                      ? 'ডা. সামিরা রহমান'
                      : 'Dr. Samira Rahman',
                  instant: true,
                  fee: '500.00',
                  initialSpecies: 'CAT',
                  service: {
                    'id': 'o1',
                    'title': language == AppLanguage.bengali
                        ? 'জরুরি সেবা'
                        : 'Emergency care',
                  },
                ),
              ),
            );
            await tester.pumpAndSettle();
            await tester.runAsync(() async {
              await precacheImage(
                const AssetImage(
                  'assets/images/animals/category_cat_photo.webp',
                ),
                key.currentContext!,
              );
            });
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
            await expectLater(
              find.byKey(key),
              matchesGoldenFile(
                '../../reports/emergency-ui/booking-$width-${brightness.name}-${language.name}.png',
              ),
            );
            if (Platform.environment['PD_CAPTURE_VISUALS'] == '1') {
              await tester.runAsync(() async {
                final boundary =
                    key.currentContext!.findRenderObject()!
                        as RenderRepaintBoundary;
                final image = await boundary.toImage(pixelRatio: 1);
                final bytes = await image.toByteData(
                  format: ui.ImageByteFormat.png,
                );
                final dir = Directory('../reports/emergency-ui')
                  ..createSync(recursive: true);
                File(
                  '${dir.path}/booking-$width-${brightness.name}-${language.name}.png',
                ).writeAsBytesSync(bytes!.buffer.asUint8List());
                image.dispose();
              });
            }
            final start = find.textContaining(
              language == AppLanguage.bengali
                  ? 'জরুরি কল শুরু করুন'
                  : 'Start urgent call',
            );
            await tester.ensureVisible(start);
            await tester.tap(start);
            await tester.pumpAndSettle();
            final boxes = find.byType(Checkbox);
            for (var i = 0; i < boxes.evaluate().length; i++) {
              final box = boxes.at(i);
              await tester.ensureVisible(box);
              await tester.pumpAndSettle();
              await tester.tap(box);
              await tester.pump();
            }
            await tester.pumpAndSettle();
            await tester.tap(
              find.textContaining(
                language == AppLanguage.bengali ? 'পরিশোধ করুন' : 'Pay ৳',
              ),
            );
            await tester.pumpAndSettle();
            expect(submitted, containsPair('payWith', 'WALLET'));
            expect(submitted, containsPair('animalSpeciesCode', 'CAT'));
            expect(submitted, containsPair('offeringId', 'o1'));
            expect(tester.takeException(), isNull);
            await tester.pumpWidget(const SizedBox.shrink());
          },
        );
      }
    }
  }
}
