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
        testWidgets('emergency search $width ${brightness.name} ${language.name}', (
          tester,
        ) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = Size(width.toDouble(), 800);
          addTearDown(tester.view.resetPhysicalSize);
          addTearDown(tester.view.resetDevicePixelRatio);
          final key = GlobalKey();
          Map<String, dynamic>? query;
          final api = AuthApi(
            baseUrl: '',
            storage: _Store(),
            transport: (method, path, body, token) async {
              if (path.endsWith('/species')) {
                return {'species': discoveryAnimals};
              }
              if (path == '/doctor-discovery') {
                query = body;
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
          expect(find.byIcon(Icons.check_circle), findsOneWidget);
          expect(tester.takeException(), isNull);
          await expectLater(
            find.byKey(key),
            matchesGoldenFile(
              '../../reports/animal-discovery-visual/emergency-$width-${brightness.name}-${language.name}.png',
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
              final dir = Directory('../reports/animal-discovery-visual')
                ..createSync(recursive: true);
              File(
                '${dir.path}/search-$width-${brightness.name}-${language.name}.png',
              ).writeAsBytesSync(bytes!.buffer.asUint8List());
              image.dispose();
            });
          }
          final search = find.text(
            language == AppLanguage.bengali
                ? 'প্রস্তুত ডাক্তার খুঁজুন'
                : 'Find available doctors',
          );
          await tester.ensureVisible(search);
          await tester.tap(search);
          await tester.pumpAndSettle();
          expect(query, containsPair('species', 'cat'));
          expect(query, containsPair('mode', 'EMERGENCY_CALL'));
          await tester.tap(find.text('Dr. Samira'));
          await tester.pumpAndSettle();
          await tester.tap(
            find.text(
              language == AppLanguage.bengali
                  ? 'জরুরি পরামর্শ নিন'
                  : 'Request emergency consultation',
            ),
          );
          await tester.pumpAndSettle();
          expect(
            find.text(language == AppLanguage.bengali ? 'বিড়াল' : 'Cat'),
            findsWidgets,
          );
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
        });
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
            final button = find.text(
              language == AppLanguage.bengali
                  ? 'ওয়ালেট দিয়ে বুক করুন'
                  : 'Book with wallet',
            );
            await tester.ensureVisible(button);
            await tester.tap(button);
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
